import 'package:dio/dio.dart';
import '../core/constants.dart';
import '../models/user_model.dart';
import 'auth_service.dart';

class UserService {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  Future<List<UserModel>> getUsers({String search = ''}) async {
    try {
      final response = await _dio.get(
        '/users/index.php',
        queryParameters: search.isNotEmpty ? {'search': search} : null,
        options: Options(headers: await AuthService().getAuthHeaders()),
      );

      final body = response.data;
      if (body['status'] == true) {
        final List list = body['data'] ?? [];
        return list.map((item) => UserModel.fromJson(item)).toList();
      } else {
        throw Exception(body['message'] ?? 'Gagal mengambil data user.');
      }
    } on DioException catch (e) {
      throw Exception(await _handleDioError(e));
    }
  }

  Future<String> createUser({
    required String namaLengkap,
    required String email,
    required String role,
  }) async {
    try {
      final response = await _dio.post(
        '/users/create.php',
        data: {
          'nama_lengkap': namaLengkap,
          'email': email,
          'role': role,
        },
        options: Options(headers: await AuthService().getAuthHeaders()),
      );

      final body = response.data;
      if (body['status'] == true) {
        return body['message'] ?? 'User berhasil ditambahkan.';
      } else {
        throw Exception(body['message'] ?? 'Gagal menambahkan user.');
      }
    } on DioException catch (e) {
      throw Exception(await _handleDioError(e));
    }
  }

  Future<String> updateUser({
    required int id,
    required String namaLengkap,
    required String email,
    required String role,
  }) async {
    try {
      final response = await _dio.post(
        '/users/update.php',
        data: {
          'id': id,
          'nama_lengkap': namaLengkap,
          'email': email,
          'role': role,
        },
        options: Options(headers: await AuthService().getAuthHeaders()),
      );

      final body = response.data;
      if (body['status'] == true) {
        return body['message'] ?? 'User berhasil diperbarui.';
      } else {
        throw Exception(body['message'] ?? 'Gagal memperbarui user.');
      }
    } on DioException catch (e) {
      throw Exception(await _handleDioError(e));
    }
  }

  Future<String> deleteUser(int id) async {
    try {
      final response = await _dio.post(
        '/users/delete.php',
        data: {'id': id},
        options: Options(headers: await AuthService().getAuthHeaders()),
      );

      final body = response.data;
      if (body['status'] == true) {
        return body['message'] ?? 'User berhasil dihapus.';
      } else {
        throw Exception(body['message'] ?? 'Gagal menghapus user.');
      }
    } on DioException catch (e) {
      throw Exception(await _handleDioError(e));
    }
  }

  Future<String> _handleDioError(DioException e) async {
    final response = e.response;
    final body = response?.data;
    return AuthService().messageForHttpError(
      statusCode: response?.statusCode,
      serverMessage: body is Map ? body['message']?.toString() : null,
      fallback: response == null
          ? 'Tidak dapat terhubung ke server XAMPP. Pastikan Apache aktif.'
          : 'Terjadi kesalahan pada server.',
    );
  }
}
