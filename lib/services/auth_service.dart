import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants.dart';
import '../models/user_model.dart';

typedef AuthHeaders = Map<String, String>;

class RequestOtpResult {
  final String email;
  final int expiresIn;

  RequestOtpResult({
    required this.email,
    required this.expiresIn,
  });
}

class AuthService {
  static const String _keyUser = 'logged_in_user';
  static const String _keyToken = 'jwt_token';
  static const String _keyExpiresAt = 'jwt_expires_at';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Content-Type': 'application/json'},
      validateStatus: (_) => true,
    ),
  );

  Map<String, dynamic> _parseBody(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      return jsonDecode(raw) as Map<String, dynamic>;
    }
    return {};
  }

  Future<RequestOtpResult> requestOtp(String email) async {
    final cleanEmail = email.trim();
    final response = await _dio.post(
      '/auth/request_otp.php',
      data: {'email': cleanEmail},
    );

    final body = _parseBody(response.data);
    final isSuccess = body['status'] == true || body['success'] == true;
    if (response.statusCode != 200 || !isSuccess) {
      throw Exception(body['message'] ?? 'Gagal mengirim kode OTP.');
    }

    final data = (body['data'] as Map<String, dynamic>?) ?? {};
    final String returnedEmail = data['email']?.toString() ?? cleanEmail;
    final int expiresIn =
        int.tryParse(data['expires_in']?.toString() ?? '60') ?? 60;
    return RequestOtpResult(
      email: returnedEmail,
      expiresIn: expiresIn,
    );
  }

  Future<UserModel> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final response = await _dio.post(
      '/auth/verify_otp.php',
      data: {
        'email': email.trim(),
        'otp': otp.trim(),
        'otp_code': otp.trim(),
      },
    );

    final body = _parseBody(response.data);
    final isSuccess = body['status'] == true || body['success'] == true;
    if (response.statusCode != 200 || !isSuccess) {
      throw Exception(body['message'] ?? 'Verifikasi OTP gagal.');
    }

    final data = body['data'] as Map<String, dynamic>;
    final token = (data['token']?.toString() ?? '').trim();
    if (token.isEmpty) {
      throw Exception('Token autentikasi tidak diterima dari server.');
    }

    final int expiresInSeconds =
        int.tryParse(data['expires_in']?.toString() ?? '1800') ?? 1800;
    final userMap = data['user'] as Map<String, dynamic>;
    final user = UserModel.fromJson(userMap);

    final expiresAtMillis = DateTime.now()
        .add(Duration(seconds: expiresInSeconds))
        .millisecondsSinceEpoch;

    await _secureStorage.write(key: _keyToken, value: token);
    await _secureStorage.write(
      key: _keyExpiresAt,
      value: expiresAtMillis.toString(),
    );
    await _secureStorage.write(key: _keyUser, value: jsonEncode(userMap));
    final legacyPrefs = await SharedPreferences.getInstance();
    await legacyPrefs.remove(_keyToken);
    await legacyPrefs.remove(_keyExpiresAt);
    await legacyPrefs.remove(_keyUser);

    return user;
  }

  Future<String?> getValidToken() async {
    var token = (await _secureStorage.read(key: _keyToken))?.trim();
    var expiresAtRaw = await _secureStorage.read(key: _keyExpiresAt);
    var expiresAtMillis = int.tryParse(expiresAtRaw ?? '');

    if (token == null) {
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString(_keyToken)?.trim();
      expiresAtMillis = prefs.getInt(_keyExpiresAt);
      if (token != null && token.isNotEmpty && expiresAtMillis != null) {
        await _secureStorage.write(key: _keyToken, value: token);
        await _secureStorage.write(
          key: _keyExpiresAt,
          value: expiresAtMillis.toString(),
        );
        final legacyUser = prefs.getString(_keyUser);
        if (legacyUser != null) {
          await _secureStorage.write(key: _keyUser, value: legacyUser);
        }
      }
      await prefs.remove(_keyToken);
      await prefs.remove(_keyExpiresAt);
      await prefs.remove(_keyUser);
    }

    if (token == null || token.isEmpty || expiresAtMillis == null) {
      return null;
    }

    if (DateTime.now().millisecondsSinceEpoch >= expiresAtMillis) {
      await logout();
      return null;
    }

    return token;
  }

  Future<String?> getToken() => getValidToken();

  Future<UserModel?> getCurrentUser() async {
    final token = await getValidToken();
    if (token == null) return null;

    final userRaw = await _secureStorage.read(key: _keyUser);
    if (userRaw == null || userRaw.isEmpty) return null;

    try {
      return UserModel.fromJson(jsonDecode(userRaw) as Map<String, dynamic>);
    } catch (_) {
      await logout();
      return null;
    }
  }

  Future<UserModel?> getSavedUser() => getCurrentUser();

  Future<AuthHeaders> getAuthHeaders() async {
    final token = await getValidToken();
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await _secureStorage.delete(key: _keyToken);
    await _secureStorage.delete(key: _keyExpiresAt);
    await _secureStorage.delete(key: _keyUser);
    await prefs.remove(_keyToken);
    await prefs.remove(_keyExpiresAt);
    await prefs.remove(_keyUser);
  }

  Future<String> messageForHttpError({
    required int? statusCode,
    required String? serverMessage,
    required String fallback,
  }) async {
    if (statusCode == 401) {
      await logout();
      return 'Sesi login tidak valid atau telah berakhir. Silakan login kembali.';
    }
    if (statusCode == 403) {
      return 'Akses ditolak. Anda tidak memiliki izin untuk fitur ini.';
    }
    return serverMessage ?? fallback;
  }
}
