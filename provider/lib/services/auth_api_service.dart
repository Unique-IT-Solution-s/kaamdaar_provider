
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AuthApiService {
  static const String _baseUrl =
      'http://192.168.1.20:4000/api/v1/auth';

  static const FlutterSecureStorage _storage =
      FlutterSecureStorage();

  static const String _tokenKey = 'kaamdaar_access_token';

  static const Duration _timeout = Duration(seconds: 30);

  static Future<void> saveAccessToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  static Future<String?> getAccessToken() async {
    return _storage.read(key: _tokenKey);
  }

  static Future<void> clearSession() async {
    await _storage.delete(key: _tokenKey);
  }

  static Future<Map<String, String>> _authHeaders() async {
    final token = await getAccessToken();

    if (token == null || token.isEmpty) {
      throw Exception('Please login again. Token not found.');
    }

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'accesstoken': token,
      'Authorization': 'Bearer $token',
      'x-access-token': token,
    };
  }

  // REQUEST OTP
  static Future<Map<String, dynamic>> requestOtp({
    required String phone,
  }) async {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/otp/request'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'phone': phone.trim(),
          }),
        )
        .timeout(_timeout);

    return _decodeResponse(response);
  }

  // VERIFY OTP
  static Future<Map<String, dynamic>> verifyOtp({
    required String phone,
    required String sessionInfo,
    required String code,
  }) async {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/otp/verify'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'phone': phone.trim(),
            'sessionInfo': sessionInfo,
            'code': code.trim(),
            'platform': 'ANDROID',
          }),
        )
        .timeout(_timeout);

    final result = _decodeResponse(response);

    final data = result['data'];

    final token = data is Map
        ? data['accessToken']?.toString()
        : result['accessToken']?.toString();

    if (token != null && token.isNotEmpty && token != 'null') {
      await saveAccessToken(token);
    }

    return result;
  }

  // GET LOGGED-IN USER
  static Future<Map<String, dynamic>> getMe() async {
    final response = await http
        .get(
          Uri.parse('$_baseUrl/me'),
          headers: await _authHeaders(),
        )
        .timeout(_timeout);

    return _decodeResponse(response);
  }

  // UPDATE PROFILE
  static Future<Map<String, dynamic>> updateProfile({
    required String firstName,
    required String lastName,
    required String email,
  }) async {
    final response = await http
        .patch(
          Uri.parse('$_baseUrl/updateProfileController'),
          headers: await _authHeaders(),
          body: jsonEncode({
            'firstName': firstName,
            'lastName': lastName,
            'email': email,
          }),
        )
        .timeout(_timeout);

    return _decodeResponse(response);
  }

  // LOGOUT
  static Future<Map<String, dynamic>> logout() async {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/logout'),
          headers: await _authHeaders(),
        )
        .timeout(_timeout);

    final result = _decodeResponse(response);
    await clearSession();

    return result;
  }

  // LOGOUT ALL DEVICES
  static Future<Map<String, dynamic>> logoutAll() async {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/logout-all'),
          headers: await _authHeaders(),
        )
        .timeout(_timeout);

    final result = _decodeResponse(response);
    await clearSession();

    return result;
  }

  static Map<String, dynamic> _decodeResponse(
    http.Response response,
  ) {
    dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw Exception(
        'Invalid server response (${response.statusCode}).',
      );
    }

    if (decoded is! Map) {
      throw Exception('Unexpected API response format.');
    }

    final result = Map<String, dynamic>.from(decoded);

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        result['message']?.toString() ??
            'Request failed (${response.statusCode}).',
      );
    }

    return result;
  }
}
