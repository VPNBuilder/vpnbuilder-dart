import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'exceptions.dart';
import 'http_util.dart';
import 'json.dart';
import 'models.dart';
import 'platform/environment.dart' as environment;
import 'support_models.dart';
import 'token_store.dart';
import 'values.dart';
import 'version.dart' as version;
import 'wireguard_keys.dart';

/// Client for the VPNBuilder **App API** (`/v2`).
///
/// One `Future` method per API operation, named after its `operationId`.
/// Every request sends `Accept`, `X-App-Key`, the device headers
/// (`X-Device-Id`, `X-Device-Name`, `X-Device-Platform`, `X-App-Version`)
/// and `User-Agent` (not on the web, where browsers forbid it). Calls that
/// need a signed-in user also send `Authorization: Bearer <token>`.
///
/// - [login], [register], [resetPassword] and [pollDeviceToken] store the
///   returned token in [VPNBuilderConfig.tokenStore]; [logout] and
///   [deleteMe] clear it.
/// - A `401 unauthenticated` answer clears the stored token too (the token is
///   gone server-side): send the user to your sign-in screen. A
///   `401 invalid_credentials` (wrong password) does not.
/// - Every failure is a [VPNBuilderException].
///
/// Create one client per app and share it. This library only talks to the
/// API and builds configs: the tunnel itself (WireGuard or OpenVPN in a
/// platform VPN service) is your app's.
class VPNBuilderClient {
  /// Creates a client.
  ///
  /// [sleep] replaces how [waitForDeviceToken] waits between polls, for
  /// tests (for example a fake that returns at once and records the delays).
  VPNBuilderClient(this.config,
      {Future<void> Function(Duration duration)? sleep})
      : _sleep = sleep ?? _defaultSleep,
        _ownsHttp = config.httpClient == null,
        _base = Uri.parse(config.baseUrl) {
    _pool = _Pool(config.httpClient ?? http.Client());
  }

  /// This SDK's version.
  static const String sdkVersion = version.sdkVersion;

  /// Timeout of uploads (support attachments) and downloads.
  static const Duration transferTimeout = Duration(seconds: 180);

  /// The configuration the client was created with.
  final VPNBuilderConfig config;

  final Future<void> Function(Duration) _sleep;
  final bool _ownsHttp;
  final Uri _base;
  late _Pool _pool;
  final Mutex _tokenLock = Mutex();
  Future<String>? _deviceId;
  bool _closed = false;

  TokenStore get _store => config.tokenStore;

  static Future<void> _defaultSleep(Duration duration) =>
      Future<void>.delayed(duration);

  /// This install's `X-Device-Id`: [VPNBuilderConfig.deviceId] if set, else
  /// a random UUID generated on first use and kept in the token store.
  Future<String> deviceId() async {
    final pending = _deviceId ??= _resolveDeviceId();
    try {
      return await pending;
    } catch (_) {
      if (identical(_deviceId, pending)) _deviceId = null;
      rethrow;
    }
  }

  Future<String> _resolveDeviceId() async {
    final fixed = config.deviceId?.trim();
    if (fixed != null && fixed.isNotEmpty) return fixed;
    final stored = (await _store.readDeviceId())?.trim();
    if (stored != null && stored.isNotEmpty) return stored;
    final id = randomUuid();
    await _store.writeDeviceId(id);
    return id;
  }

  /// True when a user token is stored. This does not call the API: a token
  /// revoked elsewhere is only noticed on the next request.
  Future<bool> isSignedIn() async =>
      (await _store.readToken())?.isNotEmpty ?? false;

  /// Forgets the stored token without calling the API (the token stays valid
  /// on the server). Prefer [logout].
  Future<void> signOutLocally() =>
      _tokenLock.run(() => _store.writeToken(null));

  /// Drops pooled HTTP connections. Call it when your VPN tunnel goes up or
  /// down: sockets opened before the change keep their old route, so the
  /// next request (or [getIp]) could bypass the tunnel. Requests in flight
  /// finish first.
  ///
  /// Only affects the client the SDK created; a
  /// [VPNBuilderConfig.httpClient] you passed is yours to manage.
  void resetConnections() {
    if (!_ownsHttp || _closed) return;
    final old = _pool;
    _pool = _Pool(http.Client());
    old.retire();
  }

  /// Closes the HTTP client the SDK created (not one you passed). The client
  /// cannot be used afterwards.
  void close() {
    if (_closed) return;
    _closed = true;
    if (_ownsHttp) _pool.retire();
  }

  // ---------------------------------------------------------------------
  // Authentication

  /// Creates an account at this brand and signs it in
  /// (`POST /v2/auth/register`). Stores the token.
  ///
  /// [deviceName] labels the token; it defaults to
  /// [VPNBuilderConfig.deviceName].
  ///
  /// Errors: `409 account_exists` (send the user to [login]; legacy
  /// customers are migrated on their first sign-in), `403 brand_not_live`,
  /// `422 validation_failed`, `429 rate_limited`.
  Future<TokenResponse> register({
    required String name,
    required String email,
    required String password,
    String? deviceName,
  }) async =>
      _signIn(await _send('POST', ['auth', 'register'],
          body: _JsonBody({
            'name': name,
            'email': email,
            'password': password,
            'device_name': deviceName ?? config.deviceName,
          })));

  /// Signs in with email and password (`POST /v2/auth/login`). Stores the
  /// token.
  ///
  /// Errors: `401 invalid_credentials`, `422 validation_failed`,
  /// `429 rate_limited`.
  Future<TokenResponse> login({
    required String email,
    required String password,
    String? deviceName,
  }) async =>
      _signIn(await _send('POST', ['auth', 'login'],
          body: _JsonBody({
            'email': email,
            'password': password,
            'device_name': deviceName ?? config.deviceName,
          })));

  /// Revokes the current token (`POST /v2/auth/logout`) and clears it from
  /// the store.
  ///
  /// The token is cleared locally even when the call fails; a `401` is
  /// treated as success. The device's VPN credential stays valid (use
  /// [revokeDevice] for that).
  Future<void> logout() async {
    final token = await _store.readToken();
    try {
      await _send('POST', ['auth', 'logout'], auth: _Auth.required);
    } on VPNBuilderApiException catch (e) {
      if (!e.isUnauthenticated) rethrow;
    } finally {
      await _clearTokenIfUnchanged(token);
    }
  }

  /// Emails a 6-digit reset code (`POST /v2/auth/forgot-password`). Always
  /// succeeds for a well-formed email, whether or not it has an account.
  Future<void> forgotPassword(String email) async {
    await _send('POST', ['auth', 'forgot-password'],
        body: _JsonBody({'email': email}));
  }

  /// Sets a new password with the emailed [code]
  /// (`POST /v2/auth/reset-password`). Every token of the account is revoked
  /// and a new one is returned and stored.
  ///
  /// Errors: `422 invalid_reset_code`, `422 validation_failed`,
  /// `429 rate_limited`.
  Future<TokenResponse> resetPassword({
    required String email,
    required String code,
    required String password,
    String? deviceName,
  }) async =>
      _signIn(await _send('POST', ['auth', 'reset-password'],
          body: _JsonBody({
            'email': email,
            'code': code,
            'password': password,
            'device_name': deviceName ?? config.deviceName,
          })));

  // ---------------------------------------------------------------------
  // TV sign-in

  /// Starts a TV sign-in (`POST /v2/auth/device-code`). Show
  /// [DeviceCode.userCode], [DeviceCode.verificationUrl] and a QR code of
  /// [DeviceCode.verificationUrlComplete], then call [waitForDeviceToken].
  ///
  /// [deviceName] is shown to the approver and names the token (defaults to
  /// [VPNBuilderConfig.deviceName]); [platform] is free text, for example
  /// `androidtv`, `tvos` or `firetv`.
  Future<DeviceCode> startDeviceCode({
    String? deviceName,
    String? platform,
  }) async =>
      _decode(
        await _send('POST', ['auth', 'device-code'],
            body: _JsonBody({
              'device_name': deviceName ?? config.deviceName,
              'platform': platform,
            })),
        DeviceCode.fromJson,
      );

  /// Polls once for the TV's token (`POST /v2/auth/device-token`). On
  /// success the token is stored. Prefer [waitForDeviceToken], which loops.
  ///
  /// Errors: `428 authorization_pending` (poll again), `429 slow_down`
  /// (poll less often), `403 access_denied`, `410 expired_token`.
  Future<TokenResponse> pollDeviceToken(String deviceCode) async =>
      _signIn(await _send('POST', ['auth', 'device-token'],
          body: _JsonBody({'device_code': deviceCode})));

  /// Polls [pollDeviceToken] until [code] is approved, then returns the
  /// (stored) token.
  ///
  /// - Waits the code's `interval` (or [interval] when longer, at least one
  ///   second) before each poll.
  /// - `428 authorization_pending`: keeps polling.
  /// - `429 slow_down`: adds 5 seconds to the interval (RFC 8628).
  /// - `429 rate_limited`: waits `Retry-After` before the next poll.
  /// - Network errors: keeps polling (a TV's Wi-Fi may blip).
  /// - `403 access_denied` and `410 expired_token`: throws the
  ///   [VPNBuilderApiException].
  /// - After [timeout] (default: the code's `expires_in`) it throws
  ///   `410 expired_token` without polling again.
  /// - When [cancel] completes (for example when the screen closes) it
  ///   throws [WaitCancelledException]. A poll already in flight finishes
  ///   first.
  ///
  /// ```dart
  /// final code = await client.startDeviceCode(platform: 'androidtv');
  /// show(code.userCode, qr: code.verificationUrlComplete);
  /// final closed = Completer<void>(); // complete it in dispose()
  /// final result = await client.waitForDeviceToken(code, cancel: closed.future);
  /// ```
  Future<TokenResponse> waitForDeviceToken(
    DeviceCode code, {
    Duration? interval,
    Duration? timeout,
    Future<void>? cancel,
  }) async {
    const second = Duration(seconds: 1);
    var wait = Duration(seconds: code.interval);
    if (interval != null && interval > wait) wait = interval;
    if (wait < second) wait = second;
    final limit = timeout ?? Duration(seconds: code.expiresIn);

    var cancelled = false;
    final cancelSignal = cancel?.then<bool>(
      (_) => cancelled = true,
      onError: (Object _) => cancelled = true,
    );
    Future<void> pause(Duration duration) async {
      if (cancelSignal == null) return _sleep(duration);
      await Future.any<Object?>([_sleep(duration), cancelSignal]);
      if (cancelled) throw const WaitCancelledException();
    }

    var waited = Duration.zero;
    while (true) {
      if (cancelled) throw const WaitCancelledException();
      if (waited + wait > limit) {
        throw const VPNBuilderApiException(
          status: 410,
          code: VPNBuilderErrorCodes.expiredToken,
          message: 'The code has expired. Start again.',
        );
      }
      await pause(wait);
      waited += wait;
      if (cancelled) throw const WaitCancelledException();
      try {
        return await pollDeviceToken(code.deviceCode);
      } on VPNBuilderApiException catch (e) {
        switch (e.code) {
          case VPNBuilderErrorCodes.authorizationPending:
            break;
          case VPNBuilderErrorCodes.slowDown:
            wait += const Duration(seconds: 5);
          case VPNBuilderErrorCodes.rateLimited:
            // The next loop waits `wait`; top it up to Retry-After.
            final extra = (e.retryAfter ?? Duration.zero) - wait;
            if (extra > Duration.zero) {
              await pause(extra);
              waited += extra;
            }
          default:
            rethrow;
        }
      } on VPNBuilderNetworkException {
        // Keep polling; the code stays valid until it expires.
      }
    }
  }

  /// Approves a code shown on a TV, signing the TV in to this account
  /// (`POST /v2/auth/device-approve`). Case-insensitive; the dash and spaces
  /// are optional. No plan needed.
  ///
  /// Errors: `404 not_found` (unknown, expired or no longer pending).
  Future<ApprovedDevice> approveDeviceCode(String userCode) async => _decode(
        await _send('POST', ['auth', 'device-approve'],
            body: _JsonBody({'user_code': userCode}), auth: _Auth.required),
        ApprovedDevice.fromJson,
      );

  /// Rejects a pending TV code (`POST /v2/auth/device-deny`). The TV's next
  /// poll gets `403 access_denied`.
  Future<void> denyDeviceCode(String userCode) async {
    await _send('POST', ['auth', 'device-deny'],
        body: _JsonBody({'user_code': userCode}), auth: _Auth.required);
  }

  // ---------------------------------------------------------------------
  // Account

  /// The signed-in account and its effective subscription (`GET /v2/me`).
  /// Call it after a purchase and when the app returns to the foreground.
  Future<User> getMe() async =>
      _decode(await _send('GET', ['me'], auth: _Auth.required), _user);

  /// Changes the account name (`PATCH /v2/me`). A `null` [name] sends an
  /// empty body, which just returns the account.
  Future<User> updateMe({String? name}) async => _decode(
        await _send('PATCH', ['me'],
            body: _JsonBody({'name': name}), auth: _Auth.required),
        _user,
      );

  /// Permanently deletes the account after re-checking its [password]
  /// (`DELETE /v2/me`) and clears the stored token. It does **not** cancel
  /// store subscriptions: point the user to `subscription.manageUrl`.
  ///
  /// Errors: `401 invalid_credentials` (wrong password; the user stays
  /// signed in).
  Future<void> deleteMe(String password) async {
    final token = await _store.readToken();
    await _send('DELETE', ['me'],
        body: _JsonBody({'password': password}), auth: _Auth.required);
    await _clearTokenIfUnchanged(token);
  }

  /// Changes the password (`PUT /v2/me/password`). Every **other** token of
  /// the account is revoked; this one stays valid.
  ///
  /// Errors: `401 invalid_credentials` (wrong current password),
  /// `422 validation_failed`.
  Future<User> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      _decode(
        await _send('PUT', ['me', 'password'],
            body: _JsonBody({
              'current_password': currentPassword,
              'password': newPassword,
            }),
            auth: _Auth.required),
        _user,
      );

  // ---------------------------------------------------------------------
  // Servers and VPN

  /// All enabled servers, sorted by country, city and id
  /// (`GET /v2/servers`). No plan needed.
  Future<List<Server>> listServers() async => _decode(
        await _send('GET', ['servers'], auth: _Auth.required),
        (json) => readList(json, 'servers', Server.fromJson, required: true),
      );

  /// This device's VPN profile (`GET /v2/vpn/profile`): the OpenVPN
  /// template, transports, the device's credentials and, for WireGuard
  /// nodes, the WireGuard block. Fetch it before every connection, with the
  /// [serverId] about to be used (it picks the right fleet's template).
  ///
  /// Errors: `403 subscription_required` (show your paywall),
  /// `500 server_error`.
  Future<VpnProfile> getVpnProfile({int? serverId}) async => _decode(
        await _send('GET', ['vpn', 'profile'],
            query: {'server_id': serverId?.toString()}, auth: _Auth.required),
        (json) => VpnProfile.fromJson(readObject(json, 'profile')),
      );

  /// Registers this device's WireGuard public key (`PUT /v2/wireguard/key`)
  /// and returns its tunnel addresses. Prefer [registerWireGuardKey], which
  /// generates the key pair for you.
  ///
  /// Errors: `409 wireguard_key_in_use` (generate a new pair),
  /// `403 subscription_required`, `422 validation_failed`.
  Future<WireGuardAddresses> putWireguardKey(String publicKey) async => _decode(
        await _send('PUT', ['wireguard', 'key'],
            body: _JsonBody({'public_key': publicKey}), auth: _Auth.required),
        (json) => WireGuardAddresses.fromJson(readObject(json, 'wireguard')),
      );

  /// Registers a WireGuard key for this device and returns the key pair to
  /// use with its tunnel addresses.
  ///
  /// Generates a new X25519 key pair (unless you pass [keyPair]), sends its
  /// public key with [putWireguardKey] and, on `409 wireguard_key_in_use`,
  /// retries once with a fresh pair. The **private** key is never sent.
  /// Store `keyPair.privateKey` securely, then fetch the profile again
  /// ([getVpnProfile]) to get the WireGuard block with the device's address.
  Future<WireGuardRegistration> registerWireGuardKey(
      [WireGuardKeyPair? keyPair]) async {
    final first = keyPair ?? WireGuardKeyPair.generate();
    try {
      return WireGuardRegistration(
        keyPair: first,
        addresses: await putWireguardKey(first.publicKey),
      );
    } on VPNBuilderApiException catch (e) {
      if (e.code != VPNBuilderErrorCodes.wireguardKeyInUse) rethrow;
    }
    final fresh = WireGuardKeyPair.generate();
    return WireGuardRegistration(
      keyPair: fresh,
      addresses: await putWireguardKey(fresh.publicKey),
    );
  }

  /// A ready-to-import `.ovpn` file for one server (`GET /v2/vpn/ovpn`), for
  /// routers and other OpenVPN clients. It contains no credentials (use a
  /// manual credential). No plan needed.
  ///
  /// [transport] is an OpenVPN transport id (`udp`/`tcp`); it defaults to
  /// the first one.
  Future<OvpnFile> downloadOvpn({
    required int serverId,
    String? transport,
  }) async {
    final response = await _send('GET', ['vpn', 'ovpn'],
        query: {'server_id': '$serverId', 'transport': transport},
        auth: _Auth.required,
        download: true);
    return OvpnFile(
      filename: fileNameOf(response.headers['content-disposition']),
      contents: utf8.decode(response.bodyBytes, allowMalformed: true),
    );
  }

  /// The account's manual credentials, oldest first
  /// (`GET /v2/vpn/manual-credentials`). Passwords are not included.
  Future<List<ManualCredential>> listManualCredentials() async => _decode(
        await _send('GET', ['vpn', 'manual-credentials'], auth: _Auth.required),
        (json) => readList(json, 'credentials', ManualCredential.fromJson,
            required: true),
      );

  /// Creates a username and password for a router or another OpenVPN client
  /// (`POST /v2/vpn/manual-credentials`). The password is returned **only
  /// here**: show it once. Needs an active plan.
  Future<ManualCredentialWithPassword> createManualCredential(
          String label) async =>
      _decode(
        await _send('POST', ['vpn', 'manual-credentials'],
            body: _JsonBody({'label': label}), auth: _Auth.required),
        (json) => ManualCredentialWithPassword.fromJson(
            readObject(json, 'credential')),
      );

  /// Revokes a manual credential at once
  /// (`DELETE /v2/vpn/manual-credentials/{id}`).
  Future<void> deleteManualCredential(int id) async {
    await _send('DELETE', ['vpn', 'manual-credentials', '$id'],
        auth: _Auth.required);
  }

  // ---------------------------------------------------------------------
  // Devices and sessions

  /// The account's app installs, oldest first (`GET /v2/devices`). This
  /// install has `current == true`.
  Future<List<Device>> listDevices() async => _decode(
        await _send('GET', ['devices'], auth: _Auth.required),
        (json) => readList(json, 'devices', Device.fromJson, required: true),
      );

  /// Signs a lost or old device out (`DELETE /v2/devices/{id}`): revokes its
  /// VPN credential and WireGuard key, and the token that last fetched its
  /// profile.
  Future<void> revokeDevice(int id) async {
    await _send('DELETE', ['devices', '$id'], auth: _Auth.required);
  }

  /// The account's open VPN connections and its connection limit
  /// (`GET /v2/sessions`). Use it to explain a refused connection.
  Future<SessionList> listSessions() async => _decode(
        await _send('GET', ['sessions'], auth: _Auth.required),
        SessionList.fromJson,
      );

  // ---------------------------------------------------------------------
  // App

  /// Brand settings for the app (`GET /v2/app/config`): version gates,
  /// links, the announcement and the connection limit. No sign-in needed.
  ///
  /// [platform] and [version] default to the configuration's. Pass
  /// [AppChannel.direct] for an APK installed from the brand's website.
  Future<AppConfig> getAppConfig({
    DevicePlatform? platform,
    String? version,
    AppChannel? channel,
  }) async =>
      _decode(
        await _send('GET', [
          'app',
          'config'
        ], query: {
          'platform': (platform ?? config.platform).value,
          'version': version ?? config.appVersion,
          'channel': channel?.value,
        }),
        AppConfig.fromJson,
      );

  /// The public IP the request came from (`GET /v2/ip`). Called through the
  /// tunnel it is the VPN exit IP. Call [resetConnections] after the tunnel
  /// comes up so the request does not reuse a pre-tunnel socket.
  Future<String> getIp() async => _decode(
        await _send('GET', ['ip']),
        (json) => readString(json, 'ip'),
      );

  // ---------------------------------------------------------------------
  // Support

  /// Sends app logs to the brand's support team (`POST /v2/support/logs`)
  /// and returns the reference to show the user (for example `MV-7KQ2D`).
  ///
  /// Works signed in (the report is linked to the account) or signed out.
  /// Logs are at most 2 MB; do not put secrets in them. Rate limit: 5 per
  /// hour per device.
  Future<String> sendSupportLogs(SupportLogsRequest request) async => _decode(
        await _send('POST', ['support', 'logs'],
            body: _JsonBody({
              'message': request.message,
              'contact_email': request.contactEmail,
              'app_version':
                  request.appVersion ?? config.appVersion ?? 'unknown',
              'platform': request.platform ?? config.platform.value,
              'os_version': request.osVersion ?? _defaultOsVersion(),
              'device_model': request.deviceModel,
              'logs': request.logs,
            }),
            auth: _Auth.optional),
        (json) => readString(json, 'reference'),
      );

  /// The user's support tickets, newest activity first
  /// (`GET /v2/support/tickets`).
  Future<SupportTicketList> listSupportTickets() async => _decode(
        await _send('GET', ['support', 'tickets'], auth: _Auth.required),
        SupportTicketList.fromJson,
      );

  /// Opens a support ticket (`POST /v2/support/tickets`). Sent as
  /// `multipart/form-data` when there are attachments (at most 3 images or
  /// PDFs of 10 MB), else as JSON. Rate limit: 10 per hour per account.
  Future<SupportTicket> createSupportTicket(SupportTicketCreate request) async {
    final fields = {
      'message': request.message,
      'category': request.category?.value,
      'logs': request.logs,
      'app_version': request.appVersion ?? config.appVersion,
      'platform': request.platform ?? config.platform.value,
      'os_version': request.osVersion ?? _defaultOsVersion(),
      'device_model': request.deviceModel,
    };
    return _decode(
      await _send('POST', ['support', 'tickets'],
          body: _formOrJson(fields, request.attachments),
          auth: _Auth.required,
          upload: request.attachments.isNotEmpty),
      _ticket,
    );
  }

  /// A ticket and its conversation, oldest first
  /// (`GET /v2/support/tickets/{reference}`). Marks it as read.
  Future<SupportTicket> showSupportTicket(String reference) async => _decode(
        await _send('GET', ['support', 'tickets', reference],
            auth: _Auth.required),
        _ticket,
      );

  /// Adds the user's message to a ticket and reopens it if resolved
  /// (`POST /v2/support/tickets/{reference}/messages`). `logs` replace the
  /// ticket's logs. Multipart when there are attachments. Rate limit: 30
  /// per hour per account.
  Future<SupportTicket> replySupportTicket(
    String reference,
    SupportTicketReply reply,
  ) async =>
      _decode(
        await _send('POST', ['support', 'tickets', reference, 'messages'],
            body: _formOrJson(
                {'body': reply.body, 'logs': reply.logs}, reply.attachments),
            auth: _Auth.required,
            upload: reply.attachments.isNotEmpty),
        _ticket,
      );

  /// Downloads a file of a ticket conversation
  /// (`GET /v2/support/tickets/{reference}/attachments/{id}`).
  Future<SupportAttachmentDownload> downloadSupportAttachment(
    String reference,
    int id,
  ) async {
    final response = await _send(
        'GET', ['support', 'tickets', reference, 'attachments', '$id'],
        auth: _Auth.required, download: true);
    final type = response.headers['content-type']?.split(';').first.trim();
    return SupportAttachmentDownload(
      filename: fileNameOf(response.headers['content-disposition']),
      mimeType: type == null || type.isEmpty ? null : type,
      bytes: response.bodyBytes,
    );
  }

  // ---------------------------------------------------------------------
  // Plumbing

  static User _user(JsonMap json) => User.fromJson(readObject(json, 'user'));

  static SupportTicket _ticket(JsonMap json) =>
      SupportTicket.fromJson(readObject(json, 'ticket'));

  static String? _defaultOsVersion() {
    final os = environment.operatingSystem;
    final version = environment.operatingSystemVersion;
    if (os == null || version == null) return null;
    final value = '$os $version'.trim();
    return value.length > 100 ? value.substring(0, 100) : value;
  }

  Uri _uri(List<String> path, Map<String, String?> query) {
    final params = {
      for (final entry in query.entries)
        if (entry.value != null) entry.key: entry.value!,
    };
    return _base.replace(
      pathSegments: [
        ..._base.pathSegments.where((s) => s.isNotEmpty),
        'v2',
        ...path,
      ],
      queryParameters: params.isEmpty ? null : params,
    );
  }

  Future<http.Response> _send(
    String method,
    List<String> path, {
    _Body body = const _EmptyBody(),
    Map<String, String?> query = const {},
    _Auth auth = _Auth.none,
    bool upload = false,
    bool download = false,
  }) async {
    if (_closed) throw StateError('This VPNBuilderClient was closed');
    final uri = _uri(path, query);
    final stored = auth == _Auth.none ? null : await _store.readToken();
    final token = stored == null || stored.isEmpty ? null : stored;

    final headers = <String, String>{
      // Downloads accept any type, but errors still come back as JSON.
      'Accept': download ? 'application/json, */*' : 'application/json',
      'X-App-Key': config.appKey,
      'X-Device-Id': asciiHeaderValue(await deviceId(), 191, 'unknown'),
      'X-Device-Name': asciiHeaderValue(config.deviceName, 100,
          VPNBuilderConfig.defaultDeviceName(config.platform)),
      'X-Device-Platform': config.platform.value,
    };
    final appVersion = asciiHeaderValue(config.appVersion, 32, '');
    if (appVersion.isNotEmpty) headers['X-App-Version'] = appVersion;
    if (!environment.isWeb) {
      headers['User-Agent'] = asciiHeaderValue(
          config.userAgent, 255, 'vpnbuilder-dart/${version.sdkVersion}');
    }
    if (token != null) headers['Authorization'] = 'Bearer $token';

    final abort = Completer<void>();
    final request = body.toRequest(method, uri, abort.future)
      ..headers.addAll(headers);
    final timeout = upload || download ? transferTimeout : config.timeout;
    final pool = _pool;
    pool.inFlight++;
    final http.Response response;
    try {
      response = await _execute(pool.client, request).timeout(
        timeout,
        onTimeout: () {
          if (!abort.isCompleted) abort.complete();
          throw TimeoutException(
              'No response within ${timeout.inSeconds} s', timeout);
        },
      );
    } on Exception catch (e, stackTrace) {
      // http.ClientException, TimeoutException, SocketException, TLS errors…
      throw VPNBuilderNetworkException(e, stackTrace);
    } finally {
      pool.release();
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }
    final error = _apiError(response);
    // Only a real `unauthenticated` signs the user out, never
    // `invalid_credentials`, and only the token this request sent.
    if (error.isUnauthenticated && auth == _Auth.required && token != null) {
      await _clearTokenIfUnchanged(token);
    }
    throw error;
  }

  static Future<http.Response> _execute(
      http.Client client, http.BaseRequest request) async {
    final streamed = await client.send(request);
    return http.Response.fromStream(streamed);
  }

  Future<void> _clearTokenIfUnchanged(String? token) =>
      _tokenLock.run(() async {
        // A sign-in that finished meanwhile stored a new token: keep it.
        final current = await _store.readToken();
        if (current == token) await _store.writeToken(null);
      });

  Future<TokenResponse> _signIn(http.Response response) async {
    final result = _decode(response, TokenResponse.fromJson);
    await _tokenLock.run(() => _store.writeToken(result.token));
    return result;
  }

  static T _decode<T>(http.Response response, T Function(JsonMap json) parse) {
    try {
      return parse(
          asObject(jsonDecode(utf8.decode(response.bodyBytes)), 'body'));
    } catch (e) {
      throw VPNBuilderInvalidResponseException(
        status: response.statusCode,
        message: 'Unexpected response: $e',
        cause: e,
      );
    }
  }

  static VPNBuilderApiException _apiError(http.Response response) {
    final status = response.statusCode;
    final retryAfter = parseRetryAfter(response.headers['retry-after']);
    final fallbackCode = status == 401
        ? VPNBuilderErrorCodes.unauthenticated
        : status >= 500
            ? VPNBuilderErrorCodes.serverError
            : VPNBuilderErrorCodes.httpError;

    Object? error;
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map) error = body['error'];
    } catch (_) {
      // Not JSON (a proxy's HTML page, an empty body…).
    }
    if (error is! Map) {
      return VPNBuilderApiException(
        status: status,
        code: fallbackCode,
        message: 'HTTP $status',
        retryAfter: retryAfter,
      );
    }
    final code = error['code'];
    final message = error['message'];
    final fields = <String, List<String>>{};
    final rawFields = error['fields'];
    if (rawFields is Map) {
      for (final MapEntry(:key, :value) in rawFields.entries) {
        fields['$key'] = switch (value) {
          List<Object?>() => [
              for (final m in value)
                if (m != null) '$m'
            ],
          null => const [],
          _ => ['$value'],
        };
      }
    }
    return VPNBuilderApiException(
      status: status,
      code: code is String && code.isNotEmpty ? code : fallbackCode,
      message: message is String ? message : 'HTTP $status',
      fieldErrors: Map.unmodifiable(fields),
      retryAfter: retryAfter,
    );
  }

  static _Body _formOrJson(
    Map<String, String?> fields,
    List<SupportAttachmentUpload> attachments,
  ) =>
      attachments.isEmpty ? _JsonBody(fields) : _FormBody(fields, attachments);
}

enum _Auth {
  /// No `Authorization` header.
  none,

  /// Sends the token when there is one; the server ignores bad tokens.
  optional,

  /// Sends the token; a `401 unauthenticated` clears it.
  required,
}

/// An `http.Client` and its requests in flight, so [VPNBuilderClient.resetConnections]
/// can close it once they have finished.
final class _Pool {
  _Pool(this.client);

  final http.Client client;
  int inFlight = 0;
  bool _retired = false;

  void retire() {
    _retired = true;
    if (inFlight == 0) client.close();
  }

  void release() {
    inFlight--;
    if (_retired && inFlight == 0) client.close();
  }
}

sealed class _Body {
  const _Body();

  http.BaseRequest toRequest(String method, Uri uri, Future<void> abort);
}

final class _EmptyBody extends _Body {
  const _EmptyBody();

  @override
  http.BaseRequest toRequest(String method, Uri uri, Future<void> abort) =>
      http.AbortableRequest(method, uri, abortTrigger: abort);
}

final class _JsonBody extends _Body {
  const _JsonBody(this.json);

  final Map<String, Object?> json;

  @override
  http.BaseRequest toRequest(String method, Uri uri, Future<void> abort) {
    final body = {
      for (final entry in json.entries)
        if (entry.value != null) entry.key: entry.value,
    };
    return http.AbortableRequest(method, uri, abortTrigger: abort)
      ..headers['Content-Type'] = 'application/json'
      ..bodyBytes = utf8.encode(jsonEncode(body));
  }
}

final class _FormBody extends _Body {
  const _FormBody(this.fields, this.files);

  final Map<String, String?> fields;
  final List<SupportAttachmentUpload> files;

  @override
  http.BaseRequest toRequest(String method, Uri uri, Future<void> abort) {
    final request =
        http.AbortableMultipartRequest(method, uri, abortTrigger: abort);
    for (final MapEntry(:key, :value) in fields.entries) {
      if (value != null) request.fields[key] = value;
    }
    for (final file in files) {
      request.files.add(http.MultipartFile.fromBytes(
        'attachments[]',
        file.bytes,
        filename: file.filename,
        contentType: _mediaType(file.mimeType),
      ));
    }
    return request;
  }

  static http.MediaType _mediaType(String mimeType) {
    try {
      return http.MediaType.parse(mimeType);
    } on FormatException {
      return http.MediaType('application', 'octet-stream');
    }
  }
}
