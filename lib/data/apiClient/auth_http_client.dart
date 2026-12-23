import 'dart:convert';

import 'package:http/http.dart' as http;

/// Wraps [http.Client] so that any authenticated request (one carrying an
/// `Authorization: Bearer` header) which comes back `401` — meaning the
/// backend rejected it as an expired/invalid token, as "User not found", or
/// because the account was signed in on another device (see
/// api/utils.py::api_exception_handler and
/// apps/accounts/authentication.py on the Django side, all of which return
/// 401) — invokes [onUnauthenticated] so the app can clear the local session
/// and route back to the login screen. Requests without an Authorization
/// header (login, register, OTP, forgot-password, ...) are left untouched so
/// their own screens can surface the real error.
///
/// The server's machine-readable `code` is passed along, because being signed
/// out for being on a second phone needs a different explanation from a
/// session that simply expired — one is a rule, the other is routine.
class AuthHttpClient extends http.BaseClient {
  AuthHttpClient({
    required this.onUnauthenticated,
    required this.refreshToken,
    http.Client? inner,
  }) : _inner = inner ?? http.Client();

  final http.Client _inner;
  final Future<void> Function(String? code) onUnauthenticated;

  /// Exchanges the stored refresh token for a fresh access token and saves
  /// it, returning the new token or null if it could not be renewed.
  final Future<String?> Function() refreshToken;

  static bool _handlingExpiry = false;

  /// One refresh at a time. Several screens polling at once all get 401 on
  /// the same expired token; without this they would each start their own
  /// refresh and all but one of the resulting tokens would be discarded.
  static Future<String?>? _inFlightRefresh;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);

    if (response.statusCode != 401 ||
        !request.headers.containsKey('Authorization')) {
      return response;
    }

    // A response body is a single-subscription stream: reading it here would
    // leave the caller with an empty body. So buffer it, read the code, and
    // hand back an identical response rebuilt from those bytes.
    final bytes = await response.stream.toBytes();
    String? code;
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map && decoded['code'] is String) {
        code = decoded['code'] as String;
      }
    } catch (_) {
      // A 401 with a non-JSON body is still a 401; the reason is just unknown.
    }

    // An expired token is not the same as being bumped off by another phone.
    // The first is routine and the refresh token exists precisely to fix it
    // without troubling the vendor; the second is a rule being enforced, and
    // renewing through it would defeat the one-device-at-a-time guarantee.
    if (code != 'session_superseded') {
      final retried = await _retryWithFreshToken(request);
      if (retried != null) return retried;
    }

    _handleExpiredSession(code);

    return http.StreamedResponse(
      Stream.value(bytes),
      response.statusCode,
      contentLength: bytes.length,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  /// Renew the token and send the request again, once.
  ///
  /// Returns null when the session genuinely cannot be renewed, which is
  /// the caller's signal to sign out.
  Future<http.StreamedResponse?> _retryWithFreshToken(
      http.BaseRequest request) async {
    // Only a plain request can be replayed. A multipart body is a consumed
    // stream by now, so an upload cannot be retried -- it still gets the
    // benefit of the refresh, just on the vendor's next attempt.
    if (request is! http.Request) return null;

    String? token;
    try {
      token = await (_inFlightRefresh ??= refreshToken());
    } catch (_) {
      token = null;
    } finally {
      _inFlightRefresh = null;
    }
    if (token == null || token.isEmpty) return null;

    final replay = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..headers['Authorization'] = 'Bearer $token'
      ..bodyBytes = request.bodyBytes
      ..followRedirects = request.followRedirects
      ..maxRedirects = request.maxRedirects
      ..persistentConnection = request.persistentConnection;

    final retried = await _inner.send(replay);
    // Still refused with a brand-new token: the problem is not expiry.
    if (retried.statusCode == 401) return null;
    return retried;
  }

  void _handleExpiredSession(String? code) {
    if (_handlingExpiry) return;
    _handlingExpiry = true;
    onUnauthenticated(code).whenComplete(() => _handlingExpiry = false);
  }
}
