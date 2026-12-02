import 'dart:async';

import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) {
      return _configuredBaseUrl;
    }
    return 'http://127.0.0.1:8000/api/v1';
  }

  String? _token;
  Map<String, dynamic>? currentProfile;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    required String role,
  }) async {
    final response = await _Network.post(
      _uri('/auth/login'),
      headers: _headers,
      body: jsonEncode({
        'email': email.trim().toLowerCase(),
        'password': password,
        'role': role == 'user' ? 'client' : role,
      }),
    );

    final body = _decode(response);
    _token = body['access_token'] as String?;
    currentProfile = Map<String, dynamic>.from(body['user'] as Map);

    return currentProfile!;
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String invitationCode = '',
  }) async {
    final response = await _Network.post(
      _uri('/auth/register'),
      headers: _headers,
      body: jsonEncode({
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'role': role == 'user' ? 'client' : role,
        if (invitationCode.trim().isNotEmpty) 'invitation_code': invitationCode.trim(),
      }),
    );

    final body = _decode(response);
    _token = body['access_token'] as String?;
    currentProfile = Map<String, dynamic>.from(body['user'] as Map);

    return currentProfile!;
  }

  Future<List<Map<String, dynamic>>> getCases() async {
    final response = await _Network.get(
      _uri('/cases'),
      headers: _headers,
    );
    final body = _decode(response);
    return (body as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getHearings() async {
    final response = await _Network.get(
      _uri('/hearings'),
      headers: _headers,
    );
    final body = _decode(response);
    return (body as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final response = await _Network.get(
      _uri('/notifications'),
      headers: _headers,
    );
    final body = _decode(response);
    return (body as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<Map<String, dynamic>> createCase(
    Map<String, dynamic> payload,
  ) async {
    final response = await _Network.post(
      _uri('/cases'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> updateCaseStatus(
    int caseId,
    String status,
  ) async {
    final response = await _Network.patch(
      _uri('/cases/$caseId/status'),
      headers: _headers,
      body: jsonEncode({'status': status}),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> createHearing(
    int caseId,
    Map<String, dynamic> payload,
  ) async {
    final response = await _Network.post(
      _uri('/hearings/case/$caseId'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> updateHearing(
    int hearingId,
    Map<String, dynamic> payload,
  ) async {
    final response = await _Network.patch(
      _uri('/hearings/$hearingId'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<List<Map<String, dynamic>>> getTimeline(int caseId) async {
    final response = await _Network.get(
      _uri('/cases/$caseId/timeline'),
      headers: _headers,
    );
    final body = _decode(response);
    return (body as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> searchClients(
    String query,
  ) async {
    final response = await _Network.get(
      _uri('/clients/search?q=${Uri.encodeQueryComponent(query)}'),
      headers: _headers,
    );
    final body = _decode(response);
    return (body as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getCourts() async {
    final response = await _Network.get(
      _uri('/courts'),
      headers: _headers,
    );
    final body = _decode(response);
    return (body as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<Map<String, dynamic>> getCalendarStatus() async {
    final response = await _Network.get(
      _uri('/calendar/status'),
      headers: _headers,
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<String> startCalendarConnection() async {
    final response = await _Network.post(
      _uri('/calendar/connect'),
      headers: _headers,
    );
    final body = Map<String, dynamic>.from(_decode(response) as Map);
    return body['authorization_url'] as String;
  }

  Future<Map<String, dynamic>> syncCalendar() async {
    final response = await _Network.post(
      _uri('/calendar/sync'),
      headers: _headers,
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<void> disconnectCalendar() async {
    final response = await _Network.delete(
      _uri('/calendar/disconnect'),
      headers: _headers,
    );
    _decode(response);
  }

  // Registers this signed-in user's Firebase device token.
  Future<void> registerDeviceToken(
    String token,
    String platform,
  ) async {
    if (token.isEmpty) return;

    final response = await _Network.post(
      _uri('/notifications/devices'),
      headers: _headers,
      body: jsonEncode({
        'token': token,
        'platform': platform,
      }),
    );

    _decode(response);
  }

  Future<void> markNotificationRead(
    int notificationId,
  ) async {
    final response = await _Network.patch(
      _uri('/notifications/$notificationId/read'),
      headers: _headers,
    );
    _decode(response);
  }

  Future<Map<String, dynamic>> inviteClient(String email) async {
    final response = await _Network.post(
      _uri('/clients/invitations'),
      headers: _headers,
      body: jsonEncode({'email': email.trim().toLowerCase()}),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<List<Map<String, dynamic>>> discoverLawyers(String category) async {
    final query = category.trim().isEmpty ? '' : '?category=${Uri.encodeQueryComponent(category.trim())}';
    final response = await _Network.get(_uri('/clients/lawyers/discover$query'), headers: _headers);
    return (_decode(response) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> unregisterDeviceToken(String token) async {
    final response = await _Network.delete(
      _uri('/notifications/devices'),
      headers: _headers,
      body: jsonEncode({'token': token}),
    );
    _decode(response);
  }

  void clearSession() {
    _token = null;
    currentProfile = null;
  }

  dynamic _decode(http.Response response) {
    dynamic body;

    try {
      body = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
    } catch (_) {
      body = <String, dynamic>{
        'detail': response.body,
      };
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      final detail = body is Map ? body['detail'] : null;

      throw ApiException(
        detail?.toString() ??
            'Server request failed (${response.statusCode}).',
      );
    }

    return body;
  }
}

class ApiException implements Exception {
  final String message;

  const ApiException(this.message);

  @override
  String toString() => message;
}

/// Applies an upper bound to network waits so a disconnected backend does not
/// leave an action spinning indefinitely. No API payloads or routes are changed.
class _Network {
  static const _timeout = Duration(seconds: 30);

  static Future<http.Response> get(Uri url, {Map<String, String>? headers}) =>
      http.get(url, headers: headers).timeout(_timeout);

  static Future<http.Response> post(Uri url, {Map<String, String>? headers, Object? body}) =>
      http.post(url, headers: headers, body: body).timeout(_timeout);

  static Future<http.Response> patch(Uri url, {Map<String, String>? headers, Object? body}) =>
      http.patch(url, headers: headers, body: body).timeout(_timeout);

  static Future<http.Response> delete(Uri url, {Map<String, String>? headers, Object? body}) =>
      http.delete(url, headers: headers, body: body).timeout(_timeout);
}
