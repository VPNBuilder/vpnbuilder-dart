// Models of the App API (`app-v2.yaml`). Class names follow the spec's schema
// names and the Swift and Kotlin SDKs. Timestamps are UTC `DateTime`s.

import 'json.dart';
import 'values.dart';

/// A user token and the signed-in account (`TokenResponse`).
final class TokenResponse {
  /// Creates a token response.
  const TokenResponse({required this.token, required this.user});

  /// Decodes the API's JSON.
  factory TokenResponse.fromJson(JsonMap json) => TokenResponse(
        token: readString(json, 'token'),
        user: User.fromJson(readObject(json, 'user')),
      );

  /// Sent as `Authorization: Bearer <token>`. The client stores it for you.
  final String token;

  /// The signed-in account.
  final User user;

  /// The API's JSON.
  JsonMap toJson() => {'token': token, 'user': user.toJson()};

  @override
  String toString() => 'TokenResponse(token: <redacted>, user: $user)';
}

/// The signed-in customer account (`User`).
final class User {
  /// Creates a user.
  const User({
    required this.id,
    this.name,
    required this.email,
    this.createdAt,
    required this.revenuecatAppUserId,
    required this.subscription,
    required this.connectionLimit,
  });

  /// Decodes the API's JSON.
  factory User.fromJson(JsonMap json) => User(
        id: readInt(json, 'id'),
        name: readStringOrNull(json, 'name'),
        email: readString(json, 'email'),
        createdAt: readDateOrNull(json, 'created_at'),
        revenuecatAppUserId: readString(json, 'revenuecat_app_user_id'),
        subscription: Subscription.fromJson(readObject(json, 'subscription')),
        connectionLimit: readInt(json, 'connection_limit'),
      );

  /// The account id.
  final int id;

  /// The account name.
  final String? name;

  /// The sign-in email (lower case).
  final String email;

  /// When the account was created.
  final DateTime? createdAt;

  /// `vb_<id>`. Pass it to RevenueCat `logIn` so purchases reach this
  /// account.
  final String revenuecatAppUserId;

  /// The effective plan.
  final Subscription subscription;

  /// Simultaneous connections allowed (brand setting, default 5).
  final int connectionLimit;

  /// The API's JSON.
  JsonMap toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'created_at': formatDate(createdAt),
        'revenuecat_app_user_id': revenuecatAppUserId,
        'subscription': subscription.toJson(),
        'connection_limit': connectionLimit,
      };

  @override
  String toString() => 'User(id: $id, email: $email, '
      'subscription: $subscription, connectionLimit: $connectionLimit)';
}

/// The account's effective plan (`Subscription`).
final class Subscription {
  /// Creates a subscription.
  const Subscription({
    required this.active,
    this.type,
    this.expiresAt,
    this.source,
    this.manageUrl,
  });

  /// Decodes the API's JSON.
  factory Subscription.fromJson(JsonMap json) {
    final source = readStringOrNull(json, 'source');
    return Subscription(
      active: readBool(json, 'active'),
      type: readStringOrNull(json, 'type'),
      expiresAt: readDateOrNull(json, 'expires_at'),
      source: source == null ? null : SubscriptionSource(source),
      manageUrl: readStringOrNull(json, 'manage_url'),
    );
  }

  /// Whether the plan is active. Show your paywall when false.
  final bool active;

  /// Plan name, for example `1 Month`, `1 Year`, `Lifetime Account`.
  final String? type;

  /// When the plan ends; `null` means it does not expire (or is unknown).
  final DateTime? expiresAt;

  /// Where the plan was bought.
  final SubscriptionSource? source;

  /// Where the user manages or cancels the plan.
  final String? manageUrl;

  /// The API's JSON.
  JsonMap toJson() => {
        'active': active,
        'type': type,
        'expires_at': formatDate(expiresAt),
        'source': source?.value,
        'manage_url': manageUrl,
      };

  @override
  String toString() => 'Subscription(active: $active, type: $type, '
      'expiresAt: $expiresAt, source: $source)';
}

/// A server's country.
final class ServerCountry {
  /// Creates a country.
  const ServerCountry({this.code, this.name});

  /// Decodes the API's JSON.
  factory ServerCountry.fromJson(JsonMap json) => ServerCountry(
        code: readStringOrNull(json, 'code'),
        name: readStringOrNull(json, 'name'),
      );

  /// ISO 3166-1 alpha-2 code.
  final String? code;

  /// English name.
  final String? name;

  /// The API's JSON.
  JsonMap toJson() => {'code': code, 'name': name};

  @override
  String toString() => 'ServerCountry($code, $name)';
}

/// A VPN server from `listServers` (`Server`).
final class Server {
  /// Creates a server.
  const Server({
    required this.id,
    required this.country,
    this.city,
    this.hostname,
    this.ip,
    this.latitude,
    this.longitude,
    this.load,
    this.fleet,
    this.protocols,
  });

  /// Decodes the API's JSON.
  factory Server.fromJson(JsonMap json) {
    final fleet = readStringOrNull(json, 'fleet');
    return Server(
      id: readInt(json, 'id'),
      country: ServerCountry.fromJson(readObjectOrNull(json, 'country') ?? {}),
      city: readStringOrNull(json, 'city'),
      hostname: readStringOrNull(json, 'hostname'),
      ip: readStringOrNull(json, 'ip'),
      latitude: readDoubleOrNull(json, 'latitude'),
      longitude: readDoubleOrNull(json, 'longitude'),
      load: readIntOrNull(json, 'load'),
      fleet: fleet == null ? null : Fleet(fleet),
      protocols: readStringListOrNull(json, 'protocols')
          ?.map(ServerProtocol.new)
          .toList(growable: false),
    );
  }

  /// Opaque id. Node servers are `100000 + node number`.
  final int id;

  /// The server's country.
  final ServerCountry country;

  /// City name.
  final String? city;

  /// Prefer it over [ip] for the OpenVPN `remote` when present.
  final String? hostname;

  /// IPv4 address (may hold a hostname on some legacy servers).
  final String? ip;

  /// Latitude, for a map.
  final double? latitude;

  /// Longitude, for a map.
  final double? longitude;

  /// Load percentage 0–100, or `null` when unknown or stale.
  final int? load;

  /// Only present when the platform serves the node fleet.
  final Fleet? fleet;

  /// Node servers only. [ServerProtocol.wireguard] appears once the node is
  /// ready for it.
  final List<ServerProtocol>? protocols;

  /// The host to use as the OpenVPN `remote`: [hostname], else [ip].
  String? get address {
    final host = hostname?.trim();
    if (host != null && host.isNotEmpty) return host;
    final address = ip?.trim();
    return address == null || address.isEmpty ? null : address;
  }

  /// True when this node lists WireGuard in [protocols].
  bool get supportsWireGuard =>
      protocols?.contains(ServerProtocol.wireguard) ?? false;

  /// The API's JSON.
  JsonMap toJson() => {
        'id': id,
        'country': country.toJson(),
        'city': city,
        'hostname': hostname,
        'ip': ip,
        'latitude': latitude,
        'longitude': longitude,
        'load': load,
        if (fleet != null) 'fleet': fleet!.value,
        if (protocols != null)
          'protocols': [for (final p in protocols!) p.value],
      };

  @override
  String toString() => 'Server(id: $id, city: $city, '
      'country: ${country.code}, address: $address, fleet: $fleet)';
}

/// A way to reach a server (`Transport`).
final class Transport {
  /// Creates a transport.
  const Transport({required this.id, required this.proto, required this.port});

  /// Decodes the API's JSON.
  factory Transport.fromJson(JsonMap json) => Transport(
        id: readString(json, 'id'),
        proto: readString(json, 'proto'),
        port: readInt(json, 'port'),
      );

  /// `udp`, `tcp` or `wireguard`. Use it as `transport` for `.ovpn`
  /// downloads (OpenVPN ids only).
  final String id;

  /// Value for the OpenVPN `proto` line (`udp`/`tcp`), or `wireguard`.
  final String proto;

  /// The server port.
  final int port;

  /// True for OpenVPN transports (`proto` `udp` or `tcp`).
  bool get isOpenVpn => proto == 'udp' || proto == 'tcp';

  /// The API's JSON.
  JsonMap toJson() => {'id': id, 'proto': proto, 'port': port};

  @override
  String toString() => 'Transport($id, $proto, $port)';
}

/// This device's VPN username and password. Never show them to the user.
final class VpnCredentials {
  /// Creates credentials.
  const VpnCredentials({required this.username, required this.password});

  /// Decodes the API's JSON.
  factory VpnCredentials.fromJson(JsonMap json) => VpnCredentials(
        username: readString(json, 'username'),
        password: readString(json, 'password'),
      );

  /// The VPN username.
  final String username;

  /// The VPN password.
  final String password;

  /// The API's JSON.
  JsonMap toJson() => {'username': username, 'password': password};

  @override
  String toString() =>
      'VpnCredentials(username: $username, password: <redacted>)';
}

/// Everything needed to connect from this device (`VpnProfile`).
final class VpnProfile {
  /// Creates a profile.
  const VpnProfile({
    required this.template,
    required this.transports,
    required this.credentials,
    this.fleet,
    this.wireguard,
  });

  /// Decodes the API's JSON.
  factory VpnProfile.fromJson(JsonMap json) {
    final fleet = readStringOrNull(json, 'fleet');
    final wireguard = readObjectOrNull(json, 'wireguard');
    return VpnProfile(
      template: readString(json, 'template'),
      transports:
          readList(json, 'transports', Transport.fromJson, required: true),
      credentials: VpnCredentials.fromJson(readObject(json, 'credentials')),
      fleet: fleet == null ? null : Fleet(fleet),
      wireguard:
          wireguard == null ? null : WireGuardProfile.fromJson(wireguard),
    );
  }

  /// OpenVPN client config without `remote`, `proto` and `auth-user-pass`
  /// lines. Ends with a newline.
  final String template;

  /// Transports in preference order.
  final List<Transport> transports;

  /// This device's VPN credential (the same on both fleets).
  final VpnCredentials credentials;

  /// Which fleet the template and transports are for. Only when the platform
  /// serves the node fleet.
  final Fleet? fleet;

  /// Present only for an active node serving WireGuard selected with
  /// `serverId`.
  final WireGuardProfile? wireguard;

  /// The OpenVPN transports (`udp`/`tcp`) in preference order.
  List<Transport> get openVpnTransports =>
      transports.where((t) => t.isOpenVpn).toList(growable: false);

  /// Builds the OpenVPN config for [server]: [template] plus the `remote`,
  /// `proto` and `auth-user-pass` lines. The credentials are **not** written
  /// into it; hand [credentials] to your OpenVPN library.
  ///
  /// [transport] is an OpenVPN transport from [transports]; it defaults to
  /// the first one. Throws an [ArgumentError] when the server has no host,
  /// the profile has no OpenVPN transport, or [transport] is not OpenVPN.
  String openVpnConfig(Server server, [Transport? transport]) {
    final host = server.address;
    if (host == null) {
      throw ArgumentError.value(
          server, 'server', 'Server ${server.id} has no hostname or ip');
    }
    final t = transport ?? openVpnTransports.firstOrNull;
    if (t == null) {
      throw ArgumentError('The profile has no OpenVPN transport');
    }
    if (!t.isOpenVpn) {
      throw ArgumentError.value(
          t, 'transport', 'Transport ${t.id} is not an OpenVPN transport');
    }
    final base = template.endsWith('\n') ? template : '$template\n';
    return '${base}remote $host ${t.port}\nproto ${t.proto}\nauth-user-pass\n';
  }

  /// Builds a wg-quick style WireGuard config, or `null` when the profile has
  /// no [wireguard] block or the device has no tunnel address yet (register
  /// a key with `registerWireGuardKey` and fetch the profile again).
  ///
  /// [privateKey] is the device's base64 private key (never sent to the API).
  String? wireGuardConfig(String privateKey) =>
      wireguard?.wireGuardConfig(privateKey);

  /// The API's JSON.
  JsonMap toJson() => {
        'template': template,
        'transports': [for (final t in transports) t.toJson()],
        'credentials': credentials.toJson(),
        if (fleet != null) 'fleet': fleet!.value,
        if (wireguard != null) 'wireguard': wireguard!.toJson(),
      };

  @override
  String toString() => 'VpnProfile(transports: $transports, '
      'credentials: $credentials, fleet: $fleet, wireguard: $wireguard, '
      'template: <${template.length} chars>)';
}

/// The device's WireGuard tunnel addresses (`WireGuardAddresses`).
final class WireGuardAddresses {
  /// Creates addresses.
  const WireGuardAddresses({this.address, this.addressV6, this.dns = const []});

  /// Decodes the API's JSON.
  factory WireGuardAddresses.fromJson(JsonMap json) => WireGuardAddresses(
        address: readStringOrNull(json, 'address'),
        addressV6: readStringOrNull(json, 'address_v6'),
        dns: readStringList(json, 'dns'),
      );

  /// Tunnel IPv4 with prefix (`/32`). The same on every node.
  final String? address;

  /// Tunnel IPv6 with prefix (`/128`).
  final String? addressV6;

  /// DNS servers inside the tunnel.
  final List<String> dns;

  /// The API's JSON.
  JsonMap toJson() => {'address': address, 'address_v6': addressV6, 'dns': dns};

  @override
  String toString() => 'WireGuardAddresses($address, $addressV6, dns: $dns)';
}

/// The WireGuard part of a profile (`WireGuardProfile`).
final class WireGuardProfile {
  /// Creates a WireGuard profile.
  const WireGuardProfile({
    required this.serverPublicKey,
    required this.endpoint,
    required this.allowedIps,
    this.dns = const [],
    this.address,
    this.addressV6,
    required this.persistentKeepalive,
  });

  /// Decodes the API's JSON.
  factory WireGuardProfile.fromJson(JsonMap json) => WireGuardProfile(
        serverPublicKey: readString(json, 'server_public_key'),
        endpoint: readString(json, 'endpoint'),
        allowedIps: readString(json, 'allowed_ips'),
        dns: readStringList(json, 'dns'),
        address: readStringOrNull(json, 'address'),
        addressV6: readStringOrNull(json, 'address_v6'),
        persistentKeepalive: readInt(json, 'persistent_keepalive'),
      );

  /// `[Peer] PublicKey`.
  final String serverPublicKey;

  /// `[Peer] Endpoint` (`<node IPv4>:51820`).
  final String endpoint;

  /// `[Peer] AllowedIPs`.
  final String allowedIps;

  /// `[Interface] DNS`.
  final List<String> dns;

  /// `[Interface] Address` (IPv4). `null` until the device has registered
  /// its key.
  final String? address;

  /// Second `[Interface] Address` (IPv6), when available.
  final String? addressV6;

  /// `[Peer] PersistentKeepalive` in seconds.
  final int persistentKeepalive;

  /// A wg-quick style config with [privateKey], or `null` while [address] is
  /// `null` (the device has not registered a key yet).
  String? wireGuardConfig(String privateKey) {
    final v4 = address;
    if (v4 == null) return null;
    final addresses = [v4, if (addressV6 != null) addressV6!].join(', ');
    final out = StringBuffer()
      ..write('[Interface]\n')
      ..write('PrivateKey = $privateKey\n')
      ..write('Address = $addresses\n');
    if (dns.isNotEmpty) out.write('DNS = ${dns.join(', ')}\n');
    out
      ..write('\n[Peer]\n')
      ..write('PublicKey = $serverPublicKey\n')
      ..write('Endpoint = $endpoint\n')
      ..write('AllowedIPs = $allowedIps\n')
      ..write('PersistentKeepalive = $persistentKeepalive\n');
    return out.toString();
  }

  /// The API's JSON.
  JsonMap toJson() => {
        'server_public_key': serverPublicKey,
        'endpoint': endpoint,
        'allowed_ips': allowedIps,
        'dns': dns,
        'address': address,
        'address_v6': addressV6,
        'persistent_keepalive': persistentKeepalive,
      };

  @override
  String toString() => 'WireGuardProfile(endpoint: $endpoint, '
      'address: $address, addressV6: $addressV6)';
}

/// An app install signed in to the account (`Device`).
final class Device {
  /// Creates a device.
  const Device({
    required this.id,
    this.name,
    this.platform,
    this.createdAt,
    this.lastSeenAt,
    this.current = false,
  });

  /// Decodes the API's JSON.
  factory Device.fromJson(JsonMap json) => Device(
        id: readInt(json, 'id'),
        name: readStringOrNull(json, 'name'),
        platform: readStringOrNull(json, 'platform'),
        createdAt: readDateOrNull(json, 'created_at'),
        lastSeenAt: readDateOrNull(json, 'last_seen_at'),
        current: readBool(json, 'current', fallback: false),
      );

  /// Pass to `revokeDevice`.
  final int id;

  /// The device name (`X-Device-Name`).
  final String? name;

  /// The platform (`X-Device-Platform`).
  final String? platform;

  /// When the device first fetched a profile.
  final DateTime? createdAt;

  /// When the device last fetched a profile.
  final DateTime? lastSeenAt;

  /// True for this install (the one whose `X-Device-Id` made the request).
  final bool current;

  /// The API's JSON.
  JsonMap toJson() => {
        'id': id,
        'name': name,
        'platform': platform,
        'created_at': formatDate(createdAt),
        'last_seen_at': formatDate(lastSeenAt),
        'current': current,
      };

  @override
  String toString() =>
      'Device(id: $id, name: $name, platform: $platform, current: $current)';
}

/// The server of a [Session]. All fields are `null` when the server is
/// unknown.
final class SessionServer {
  /// Creates a session server.
  const SessionServer({this.id, this.city, this.countryCode});

  /// Decodes the API's JSON.
  factory SessionServer.fromJson(JsonMap json) => SessionServer(
        id: readIntOrNull(json, 'id'),
        city: readStringOrNull(json, 'city'),
        countryCode: readStringOrNull(json, 'country_code'),
      );

  /// The server id.
  final int? id;

  /// The server's city.
  final String? city;

  /// The server's ISO country code.
  final String? countryCode;

  /// The API's JSON.
  JsonMap toJson() => {'id': id, 'city': city, 'country_code': countryCode};

  @override
  String toString() => 'SessionServer($id, $city, $countryCode)';
}

/// `{id, name}` for a device; `{id: null, name: <label>}` for a manual
/// credential.
final class SessionDevice {
  /// Creates a session device.
  const SessionDevice({this.id, this.name});

  /// Decodes the API's JSON.
  factory SessionDevice.fromJson(JsonMap json) => SessionDevice(
        id: readIntOrNull(json, 'id'),
        name: readStringOrNull(json, 'name'),
      );

  /// The device id; `null` for a manual credential.
  final int? id;

  /// The device name or the manual credential's label.
  final String? name;

  /// The API's JSON.
  JsonMap toJson() => {'id': id, 'name': name};

  @override
  String toString() => 'SessionDevice($id, $name)';
}

/// An open VPN connection of the account (`Session`).
final class Session {
  /// Creates a session.
  const Session({
    required this.server,
    this.startedAt,
    this.device,
    required this.kind,
  });

  /// Decodes the API's JSON.
  factory Session.fromJson(JsonMap json) {
    final device = readObjectOrNull(json, 'device');
    return Session(
      server: SessionServer.fromJson(readObjectOrNull(json, 'server') ?? {}),
      startedAt: readDateOrNull(json, 'started_at'),
      device: device == null ? null : SessionDevice.fromJson(device),
      kind: SessionKind(readString(json, 'kind')),
    );
  }

  /// Where the session is connected.
  final SessionServer server;

  /// When the session started.
  final DateTime? startedAt;

  /// The device or manual credential; `null` for the legacy username.
  final SessionDevice? device;

  /// Which kind of credential is connected.
  final SessionKind kind;

  /// The API's JSON.
  JsonMap toJson() => {
        'server': server.toJson(),
        'started_at': formatDate(startedAt),
        'device': device?.toJson(),
        'kind': kind.value,
      };

  @override
  String toString() => 'Session(server: $server, device: $device, kind: $kind)';
}

/// The account's open VPN sessions and its connection limit (`SessionList`).
final class SessionList {
  /// Creates a session list.
  const SessionList({
    required this.limit,
    required this.enforced,
    required this.sessions,
  });

  /// Decodes the API's JSON.
  factory SessionList.fromJson(JsonMap json) => SessionList(
        limit: readInt(json, 'limit'),
        enforced: readBool(json, 'enforced'),
        sessions: readList(json, 'sessions', Session.fromJson),
      );

  /// The brand's connection limit.
  final int limit;

  /// Whether the limit is enforced for this brand.
  final bool enforced;

  /// The open sessions, oldest first.
  final List<Session> sessions;

  /// True when the limit is enforced and the account already has [limit]
  /// open sessions.
  bool get isAtLimit => enforced && sessions.length >= limit;

  /// The API's JSON.
  JsonMap toJson() => {
        'limit': limit,
        'enforced': enforced,
        'sessions': [for (final s in sessions) s.toJson()],
      };

  @override
  String toString() => 'SessionList(limit: $limit, enforced: $enforced, '
      'sessions: ${sessions.length})';
}

/// A credential for a router or third-party OpenVPN client
/// (`ManualCredential`).
class ManualCredential {
  /// Creates a manual credential.
  const ManualCredential({
    required this.id,
    this.label,
    required this.username,
    this.createdAt,
    this.lastUsedAt,
  });

  /// Decodes the API's JSON.
  factory ManualCredential.fromJson(JsonMap json) => ManualCredential(
        id: readInt(json, 'id'),
        label: readStringOrNull(json, 'label'),
        username: readString(json, 'username'),
        createdAt: readDateOrNull(json, 'created_at'),
        lastUsedAt: readDateOrNull(json, 'last_used_at'),
      );

  /// Pass to `deleteManualCredential`.
  final int id;

  /// The user's label, for example `Home router`.
  final String? label;

  /// The VPN username.
  final String username;

  /// When it was created.
  final DateTime? createdAt;

  /// The start of the latest VPN session with it.
  final DateTime? lastUsedAt;

  /// The API's JSON.
  JsonMap toJson() => {
        'id': id,
        'label': label,
        'username': username,
        'created_at': formatDate(createdAt),
        'last_used_at': formatDate(lastUsedAt),
      };

  @override
  String toString() =>
      'ManualCredential(id: $id, label: $label, username: $username)';
}

/// A just-created manual credential with its password
/// (`ManualCredentialWithPassword`). The password is returned only once.
final class ManualCredentialWithPassword extends ManualCredential {
  /// Creates a manual credential with its password.
  const ManualCredentialWithPassword({
    required super.id,
    super.label,
    required super.username,
    super.createdAt,
    super.lastUsedAt,
    required this.password,
  });

  /// Decodes the API's JSON.
  factory ManualCredentialWithPassword.fromJson(JsonMap json) {
    final base = ManualCredential.fromJson(json);
    return ManualCredentialWithPassword(
      id: base.id,
      label: base.label,
      username: base.username,
      createdAt: base.createdAt,
      lastUsedAt: base.lastUsedAt,
      password: readString(json, 'password'),
    );
  }

  /// Shown once. It cannot be retrieved again.
  final String password;

  @override
  JsonMap toJson() => {...super.toJson(), 'password': password};

  @override
  String toString() => 'ManualCredentialWithPassword(id: $id, label: $label, '
      'username: $username, password: <redacted>)';
}

/// A downloaded `.ovpn` file.
final class OvpnFile {
  /// Creates a file.
  const OvpnFile({this.filename, required this.contents});

  /// From `Content-Disposition`, for example `acme-frankfurt.ovpn`; `null`
  /// when absent.
  final String? filename;

  /// The file's text. It contains no credentials.
  final String contents;

  @override
  String toString() =>
      'OvpnFile(filename: $filename, contents: <${contents.length} chars>)';
}

/// A TV sign-in code (`DeviceCode`).
final class DeviceCode {
  /// Creates a device code.
  const DeviceCode({
    required this.deviceCode,
    required this.userCode,
    this.verificationUrl,
    this.verificationUrlComplete,
    required this.expiresIn,
    required this.interval,
  });

  /// Decodes the API's JSON.
  factory DeviceCode.fromJson(JsonMap json) => DeviceCode(
        deviceCode: readString(json, 'device_code'),
        userCode: readString(json, 'user_code'),
        verificationUrl: readStringOrNull(json, 'verification_url'),
        verificationUrlComplete:
            readStringOrNull(json, 'verification_url_complete'),
        expiresIn: readInt(json, 'expires_in'),
        interval: readInt(json, 'interval'),
      );

  /// Secret (48 characters). Keep it on the TV and never display it.
  final String deviceCode;

  /// `XXXX-XXXX`. Show it on screen.
  final String userCode;

  /// Where the user approves the code, or `null` (then tell them to use the
  /// phone app).
  final String? verificationUrl;

  /// [verificationUrl] with `?code=<user_code>`; encode it as a QR code.
  final String? verificationUrlComplete;

  /// Lifetime of the code in seconds (600).
  final int expiresIn;

  /// Minimum seconds between polls (5).
  final int interval;

  /// The API's JSON.
  JsonMap toJson() => {
        'device_code': deviceCode,
        'user_code': userCode,
        'verification_url': verificationUrl,
        'verification_url_complete': verificationUrlComplete,
        'expires_in': expiresIn,
        'interval': interval,
      };

  @override
  String toString() =>
      'DeviceCode(deviceCode: <redacted>, userCode: $userCode, '
      'verificationUrl: $verificationUrl, expiresIn: $expiresIn, '
      'interval: $interval)';
}

/// The TV that was just approved (`ApprovedDevice`).
final class ApprovedDevice {
  /// Creates an approved device.
  const ApprovedDevice({this.deviceName, this.platform});

  /// Decodes the API's JSON.
  factory ApprovedDevice.fromJson(JsonMap json) => ApprovedDevice(
        deviceName: readStringOrNull(json, 'device_name'),
        platform: readStringOrNull(json, 'platform'),
      );

  /// The TV's name, for example `Living room TV`.
  final String? deviceName;

  /// The TV's platform, for example `androidtv`.
  final String? platform;

  /// The API's JSON.
  JsonMap toJson() => {'device_name': deviceName, 'platform': platform};

  @override
  String toString() => 'ApprovedDevice($deviceName, $platform)';
}

/// Brand links from [AppConfig]. Hide the UI for links that are `null`.
final class AppLinks {
  /// Creates links.
  const AppLinks({
    this.website,
    this.pricing,
    this.account,
    this.help,
    this.privacy,
    this.terms,
    this.supportEmail,
  });

  /// Decodes the API's JSON.
  factory AppLinks.fromJson(JsonMap json) => AppLinks(
        website: readStringOrNull(json, 'website'),
        pricing: readStringOrNull(json, 'pricing'),
        account: readStringOrNull(json, 'account'),
        help: readStringOrNull(json, 'help'),
        privacy: readStringOrNull(json, 'privacy'),
        terms: readStringOrNull(json, 'terms'),
        supportEmail: readStringOrNull(json, 'support_email'),
      );

  /// The brand website.
  final String? website;

  /// The pricing page.
  final String? pricing;

  /// The account page.
  final String? account;

  /// The help centre.
  final String? help;

  /// The privacy policy.
  final String? privacy;

  /// The terms of service.
  final String? terms;

  /// The support email address.
  final String? supportEmail;

  /// The API's JSON.
  JsonMap toJson() => {
        'website': website,
        'pricing': pricing,
        'account': account,
        'help': help,
        'privacy': privacy,
        'terms': terms,
        'support_email': supportEmail,
      };
}

/// An in-app announcement from [AppConfig].
final class Announcement {
  /// Creates an announcement.
  const Announcement({
    required this.id,
    required this.title,
    this.body,
    this.url,
  });

  /// Decodes the API's JSON.
  factory Announcement.fromJson(JsonMap json) => Announcement(
        id: readString(json, 'id'),
        title: readString(json, 'title'),
        body: readStringOrNull(json, 'body'),
        url: readStringOrNull(json, 'url'),
      );

  /// Stable id for "don't show again".
  final String id;

  /// The title.
  final String title;

  /// The text.
  final String? body;

  /// A link to more.
  final String? url;

  /// The API's JSON.
  JsonMap toJson() => {'id': id, 'title': title, 'body': body, 'url': url};

  @override
  String toString() => 'Announcement($id, $title)';
}

/// Brand settings for the app (`AppConfig`). Any value the brand has not set
/// is `null`.
final class AppConfig {
  /// Creates an app config.
  const AppConfig({
    this.latestVersion,
    this.minSupportedVersion,
    this.updateUrl,
    this.sha256,
    this.notes,
    this.links = const AppLinks(),
    this.announcement,
    required this.connectionLimit,
  });

  /// Decodes the API's JSON.
  factory AppConfig.fromJson(JsonMap json) {
    final links = readObjectOrNull(json, 'links');
    final announcement = readObjectOrNull(json, 'announcement');
    return AppConfig(
      latestVersion: readStringOrNull(json, 'latest_version'),
      minSupportedVersion: readStringOrNull(json, 'min_supported_version'),
      updateUrl: readStringOrNull(json, 'update_url'),
      sha256: readStringOrNull(json, 'sha256'),
      notes: readStringOrNull(json, 'notes'),
      links: links == null ? const AppLinks() : AppLinks.fromJson(links),
      announcement:
          announcement == null ? null : Announcement.fromJson(announcement),
      connectionLimit: readInt(json, 'connection_limit'),
    );
  }

  /// The newest version: offer an update when the app is older.
  final String? latestVersion;

  /// Force an update when the app is older.
  final String? minSupportedVersion;

  /// Store listing; for `channel=direct` Android the HTTPS URL of the APK;
  /// for Windows / Linux the URL of the installer.
  final String? updateUrl;

  /// Only for direct Android, Windows and Linux: lowercase hex SHA-256 of
  /// the file at [updateUrl]. Verify the download before installing.
  final String? sha256;

  /// Only for direct Android, Windows and Linux: release notes for
  /// [latestVersion].
  final String? notes;

  /// Brand links.
  final AppLinks links;

  /// The current announcement, or `null`. Remember dismissed ones by
  /// [Announcement.id].
  final Announcement? announcement;

  /// Simultaneous connections allowed.
  final int connectionLimit;

  /// The API's JSON.
  JsonMap toJson() => {
        'latest_version': latestVersion,
        'min_supported_version': minSupportedVersion,
        'update_url': updateUrl,
        if (sha256 != null) 'sha256': sha256,
        if (notes != null) 'notes': notes,
        'links': links.toJson(),
        'announcement': announcement?.toJson(),
        'connection_limit': connectionLimit,
      };

  @override
  String toString() => 'AppConfig(latestVersion: $latestVersion, '
      'minSupportedVersion: $minSupportedVersion, '
      'connectionLimit: $connectionLimit)';
}
