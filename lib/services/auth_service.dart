import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants.dart';
import '../models/user_model.dart';

typedef AuthHeaders = Map<String, String>;

class RequestOtpResult {
  final String email;
  final int expiresIn;
  final String? devOtp;

  RequestOtpResult({
    required this.email,
    required this.expiresIn,
    this.devOtp,
  });
}

class AuthService {
  static const String _keyUser = 'logged_in_user';
  static const String _keyToken = 'jwt_token';
  static const String _keyExpiresAt = 'jwt_expires_at';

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
    final String? devOtp = data['dev_otp']?.toString();

    return RequestOtpResult(
      email: returnedEmail,
      expiresIn: expiresIn,
      devOtp: devOtp,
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

    final prefs = await SharedPreferences.getInstance();
    final expiresAtMillis = DateTime.now()
        .add(Duration(seconds: expiresInSeconds))
        .millisecondsSinceEpoch;

    await prefs.setString(_keyToken, token);
    await prefs.setInt(_keyExpiresAt, expiresAtMillis);
    await prefs.setString(_keyUser, jsonEncode(userMap));

    return user;
  }

  Future<String?> getValidToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_keyToken)?.trim();
    final expiresAtMillis = prefs.getInt(_keyExpiresAt);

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

    final prefs = await SharedPreferences.getInstance();
    final userRaw = prefs.getString(_keyUser);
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
    await prefs.remove(_keyToken);
    await prefs.remove(_keyExpiresAt);
    await prefs.remove(_keyUser);
  }
}
