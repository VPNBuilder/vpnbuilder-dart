/// Every failure of a `VPNBuilderClient` call.
///
/// - [VPNBuilderApiException] (`VPNBuilderException.api`): the API answered
///   with an error, a real HTTP status and the
///   `{"error": {"code", "message", "fields"}}` envelope. Branch on [code],
///   never on [message].
/// - [VPNBuilderNetworkException] (`VPNBuilderException.network`): the
///   request never got an answer (offline, timeout, TLS failure).
/// - [VPNBuilderInvalidResponseException]
///   (`VPNBuilderException.invalidResponse`): a 2xx answer whose body could
///   not be decoded.
///
/// ```dart
/// try {
///   await client.login(email: email, password: password);
/// } on VPNBuilderException catch (e) {
///   switch (e.code) {
///     case VPNBuilderErrorCodes.invalidCredentials:
///       showError('Wrong email or password');
///     case VPNBuilderErrorCodes.validationFailed:
///       showFieldErrors(e.fieldErrors);
///     case VPNBuilderErrorCodes.rateLimited:
///       showError('Try again in ${e.retryAfter?.inSeconds} s');
///     case VPNBuilderErrorCodes.network:
///       showError('No connection');
///     default:
///       showError('Something went wrong');
///   }
/// }
/// ```
sealed class VPNBuilderException implements Exception {
  const VPNBuilderException();

  /// An error response from the API.
  const factory VPNBuilderException.api({
    required int status,
    required String code,
    required String message,
    Map<String, List<String>> fieldErrors,
    Duration? retryAfter,
  }) = VPNBuilderApiException;

  /// The request failed before a response arrived.
  factory VPNBuilderException.network(Object cause, [StackTrace? stackTrace]) =
      VPNBuilderNetworkException;

  /// A successful response whose body could not be decoded.
  const factory VPNBuilderException.invalidResponse({
    required int status,
    required String message,
    Object? cause,
  }) = VPNBuilderInvalidResponseException;

  /// HTTP status, or `null` when there was no response (network errors).
  int? get status;

  /// Machine-readable error code; see [VPNBuilderErrorCodes].
  String get code;

  /// Human-readable English message. Do not parse it.
  String get message;

  /// Field name to messages. Only filled for
  /// [VPNBuilderErrorCodes.validationFailed].
  Map<String, List<String>> get fieldErrors => const {};

  /// How long to wait before retrying (`Retry-After`), when the API said so.
  Duration? get retryAfter => null;

  /// The token is missing, unknown or revoked: the user is signed out.
  bool get isUnauthenticated => code == VPNBuilderErrorCodes.unauthenticated;

  /// The account has no active plan: show your paywall.
  bool get isSubscriptionRequired =>
      code == VPNBuilderErrorCodes.subscriptionRequired;

  /// True when no response arrived ([VPNBuilderNetworkException]).
  bool get isNetworkError => this is VPNBuilderNetworkException;

  /// The first message for [field], if any.
  String? fieldError(String field) => fieldErrors[field]?.firstOrNull;
}

/// An error response from the API.
final class VPNBuilderApiException extends VPNBuilderException {
  /// Creates an API error.
  const VPNBuilderApiException({
    required this.status,
    required this.code,
    required this.message,
    this.fieldErrors = const {},
    this.retryAfter,
  });

  @override
  final int status;

  @override
  final String code;

  @override
  final String message;

  @override
  final Map<String, List<String>> fieldErrors;

  @override
  final Duration? retryAfter;

  @override
  String toString() {
    final fields =
        fieldErrors.isEmpty ? '' : ', fields: ${fieldErrors.keys.toList()}';
    final retry = retryAfter == null ? '' : ', retryAfter: $retryAfter';
    return 'VPNBuilderException.api(status: $status, code: $code, '
        'message: $message$fields$retry)';
  }
}

/// The request failed before a response arrived (offline, timeout, TLS).
final class VPNBuilderNetworkException extends VPNBuilderException {
  /// Wraps the underlying [cause].
  VPNBuilderNetworkException(this.cause, [this.stackTrace]);

  /// The original error, for example an `http.ClientException` or a
  /// `TimeoutException`.
  final Object cause;

  /// Where [cause] was thrown, when known.
  final StackTrace? stackTrace;

  @override
  int? get status => null;

  @override
  String get code => VPNBuilderErrorCodes.network;

  @override
  String get message => '$cause';

  @override
  String toString() => 'VPNBuilderException.network($cause)';
}

/// A successful response whose body could not be decoded.
final class VPNBuilderInvalidResponseException extends VPNBuilderException {
  /// Creates an invalid-response error.
  const VPNBuilderInvalidResponseException({
    required this.status,
    required this.message,
    this.cause,
  });

  @override
  final int status;

  @override
  final String message;

  /// The decoding error, when there was one.
  final Object? cause;

  @override
  String get code => VPNBuilderErrorCodes.invalidResponse;

  @override
  String toString() =>
      'VPNBuilderException.invalidResponse(status: $status, message: $message)';
}

/// Thrown by `VPNBuilderClient.waitForDeviceToken` when its `cancel` future
/// completes. Not a [VPNBuilderException]: nothing went wrong.
final class WaitCancelledException implements Exception {
  /// Creates the exception.
  const WaitCancelledException();

  @override
  String toString() => 'WaitCancelledException: TV sign-in polling cancelled';
}

/// The error codes of the App API, plus the SDK's own [network] and
/// [invalidResponse].
abstract final class VPNBuilderErrorCodes {
  /// 400: `X-App-Key` missing or unknown.
  static const invalidAppKey = 'invalid_app_key';

  /// 401: missing, unknown or revoked token. The client clears its token.
  static const unauthenticated = 'unauthenticated';

  /// 401: wrong email/password, or wrong current password. The token is kept.
  static const invalidCredentials = 'invalid_credentials';

  /// 403: the token belongs to another brand's app.
  static const wrongBrand = 'wrong_brand';

  /// 403: the endpoint needs an active plan.
  static const subscriptionRequired = 'subscription_required';

  /// 403: the brand was suspended.
  static const brandSuspended = 'brand_suspended';

  /// 403: register while the brand is still in setup and already has 25
  /// customers.
  static const brandNotLive = 'brand_not_live';

  /// 403: TV sign-in denied by the user.
  static const accessDenied = 'access_denied';

  /// 403: generic forbidden.
  static const forbidden = 'forbidden';

  /// 404: unknown route or resource.
  static const notFound = 'not_found';

  /// 405: wrong HTTP method.
  static const methodNotAllowed = 'method_not_allowed';

  /// 409: the email already has an account at this brand.
  static const accountExists = 'account_exists';

  /// 409: another device already uses this WireGuard public key.
  static const wireguardKeyInUse = 'wireguard_key_in_use';

  /// 409: reserved, currently never returned.
  static const deviceLimit = 'device_limit';

  /// 410: TV sign-in code expired, unknown or already used.
  static const expiredToken = 'expired_token';

  /// 422: invalid input; see [VPNBuilderException.fieldErrors].
  static const validationFailed = 'validation_failed';

  /// 422: password reset code wrong, expired or out of attempts.
  static const invalidResetCode = 'invalid_reset_code';

  /// 428: TV sign-in not approved yet.
  static const authorizationPending = 'authorization_pending';

  /// 429: TV sign-in polled faster than `interval`.
  static const slowDown = 'slow_down';

  /// 429: too many requests; see [VPNBuilderException.retryAfter].
  static const rateLimited = 'rate_limited';

  /// Any other 4xx (fallback when the response has no error envelope).
  static const httpError = 'http_error';

  /// 5xx: something went wrong on the server.
  static const serverError = 'server_error';

  /// SDK only: no response (offline, timeout, TLS failure).
  static const network = 'network';

  /// SDK only: a 2xx response the SDK could not decode.
  static const invalidResponse = 'invalid_response';

  /// Every code above.
  static const all = [
    invalidAppKey,
    unauthenticated,
    invalidCredentials,
    wrongBrand,
    subscriptionRequired,
    brandSuspended,
    brandNotLive,
    accessDenied,
    forbidden,
    notFound,
    methodNotAllowed,
    accountExists,
    wireguardKeyInUse,
    deviceLimit,
    expiredToken,
    validationFailed,
    invalidResetCode,
    authorizationPending,
    slowDown,
    rateLimited,
    httpError,
    serverError,
    network,
    invalidResponse,
  ];
}
