import 'package:dio/dio.dart';
import '../core/constants.dart';
import '../models/attendance_model.dart';
import 'auth_service.dart';

class AttendanceService {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  Future<TodayAttendanceSummary> getTodaySummary() async {
    try {
      final response = await _dio.get(
        '/attendance/today.php',
        options: Options(headers: await AuthService().getAuthHeaders()),
      );

      final body = response.data;
      if (body['status'] == true) {
        final data = body['data'] ?? {};
        final todayJson = data['today'];
        final logsList = (data['logs'] as List? ?? [])
            .map((e) => AttendanceRecord.fromJson(Map<String, dynamic>.from(e)))
            .toList();

        return TodayAttendanceSummary(
          today: todayJson != null
              ? AttendanceRecord.fromJson(Map<String, dynamic>.from(todayJson))
              : null,
          logs: logsList,
        );
      } else {
        throw Exception(body['message'] ?? 'Gagal memuat data kehadiran.');
      }
    } on DioException catch (e) {
      throw Exception(await _handleDioError(e));
    }
  }

  Future<void> submitClockIn({
    required double latitude,
    required double longitude,
    String? justification,
    String? selfieBase64,
  }) async {
    try {
      final response = await _dio.post(
        '/attendance/clock_in.php',
        data: {
          'latitude': latitude,
          'longitude': longitude,
          'justification': justification ?? '',
          'selfie_base64': selfieBase64 ?? '',
        },
        options: Options(headers: await AuthService().getAuthHeaders()),
      );

      final body = response.data;
      if (body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal melakukan Clock In.');
      }
    } on DioException catch (e) {
      throw Exception(await _handleDioError(e));
    }
  }

  Future<void> submitClockOut() async {
    try {
      final response = await _dio.post(
        '/attendance/clock_out.php',
        options: Options(headers: await AuthService().getAuthHeaders()),
      );

      final body = response.data;
      if (body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal melakukan Clock Out.');
      }
    } on DioException catch (e) {
      throw Exception(await _handleDioError(e));
    }
  }

  Future<void> submitLeaveRequest({
    required String status, // 'Sakit' atau 'Izin'
    required String documentBase64,
  }) async {
    try {
      final response = await _dio.post(
        '/attendance/submit_leave.php',
        data: {
          'status': status,
          'document_base64': documentBase64,
        },
        options: Options(headers: await AuthService().getAuthHeaders()),
      );

      final body = response.data;
      if (body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal mengirim pengajuan.');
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
          ? 'Koneksi ke server XAMPP gagal. Pastikan Apache berjalan.'
          : 'Terjadi kesalahan pada server.',
    );
  }
}
