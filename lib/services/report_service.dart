import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import '../core/constants.dart';
import '../models/report_model.dart';
import 'auth_service.dart';

class ReportService {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      responseType: ResponseType.plain,
      validateStatus: (_) => true,
    ),
  );

  Map<String, dynamic> _parseBody(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is String) {
      final cleaned = raw.replaceFirst(RegExp(r'^\uFEFF+'), '').trim();
      if (cleaned.isNotEmpty) {
        try {
          final decoded = jsonDecode(cleaned);
          if (decoded is Map<String, dynamic>) return decoded;
        } catch (_) {
          return {};
        }
      }
    }
    return {};
  }

  Future<AuthHeaders> _requireAuthHeaders() async {
    final headers = await AuthService().getAuthHeaders();
    if (!headers.containsKey('Authorization')) {
      throw Exception('Sesi login telah berakhir. Silakan login kembali.');
    }
    return headers;
  }

  Future<void> _handleHttpError(
    int? statusCode,
    Map<String, dynamic> body,
    String fallbackMsg,
  ) async {
    throw Exception(await AuthService().messageForHttpError(
      statusCode: statusCode,
      serverMessage: body['message']?.toString(),
      fallback: fallbackMsg,
    ));
  }

  String _formatDioError(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Koneksi ke server melebihi batas waktu. Periksa jaringan Anda.';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'Tidak dapat terhubung ke server. Pastikan server lokal aktif.';
    }
    return 'Gagal memproses permintaan ke server.';
  }

  Future<DashboardReportData> getDashboardStats({
    required String period,
    required String anchorDate,
  }) async {
    final headers = await _requireAuthHeaders();
    try {
      final response = await _dio.get(
        '/reports/dashboard_stats.php',
        queryParameters: {
          'period': period,
          'date': anchorDate,
        },
        options: Options(headers: headers),
      );

      final body = _parseBody(response.data);
      final isSuccess = body['status'] == true || body['success'] == true;
      if (response.statusCode == 200 &&
          isSuccess &&
          body['data'] is Map<String, dynamic>) {
        return DashboardReportData.fromJson(
          body['data'] as Map<String, dynamic>,
        );
      }
      await _handleHttpError(
        response.statusCode,
        body,
        'Gagal memuat statistik dashboard.',
      );
      throw Exception('Gagal memuat statistik dashboard.');
    } on DioException catch (e) {
      throw Exception(_formatDioError(e));
    }
  }

  Future<DailyReportResponse> getDailyReport({
    required String date,
  }) async {
    final headers = await _requireAuthHeaders();
    try {
      final response = await _dio.get(
        '/reports/daily_report.php',
        queryParameters: {'date': date},
        options: Options(headers: headers),
      );

      final body = _parseBody(response.data);
      final isSuccess = body['status'] == true || body['success'] == true;
      if (response.statusCode == 200 &&
          isSuccess &&
          body['data'] is Map<String, dynamic>) {
        return DailyReportResponse.fromJson(
          body['data'] as Map<String, dynamic>,
        );
      }
      await _handleHttpError(
        response.statusCode,
        body,
        'Gagal memuat laporan harian.',
      );
      throw Exception('Gagal memuat laporan harian.');
    } on DioException catch (e) {
      throw Exception(_formatDioError(e));
    }
  }

  Future<String> downloadXlsReport({
    required String startDate,
    required String endDate,
  }) async {
    final headers = await _requireAuthHeaders();
    final dir = await getTemporaryDirectory();
    final safeStart = startDate.replaceAll(RegExp(r'[^0-9\-]'), '');
    final safeEnd = endDate.replaceAll(RegExp(r'[^0-9\-]'), '');
    final fileName = 'Laporan_Intern_${safeStart}_sd_$safeEnd.xlsx';
    final savePath = '${dir.path}/$fileName';

    final file = File(savePath);
    if (await file.exists()) {
      await file.delete();
    }

    try {
      final response = await _dio.download(
        '/reports/export_xls.php',
        savePath,
        queryParameters: {
          'start_date': safeStart,
          'end_date': safeEnd,
        },
        options: Options(
          headers: headers,
          responseType: ResponseType.stream,
        ),
      );

      if (response.statusCode != 200) {
        Map<String, dynamic> errorBody = {};
        if (await file.exists()) {
          try {
            final rawErr = await file.readAsString();
            errorBody = _parseBody(rawErr);
          } catch (_) {}
          await file.delete();
        }
        await _handleHttpError(
          response.statusCode,
          errorBody,
          'Gagal mengunduh file laporan Excel.',
        );
      }

      return savePath;
    } on DioException catch (e) {
      if (await file.exists()) {
        await file.delete();
      }
      final response = e.response;
      final body = response?.data;
      if (response?.statusCode == 401 || response?.statusCode == 403) {
        throw Exception(await AuthService().messageForHttpError(
          statusCode: response?.statusCode,
          serverMessage: body is Map ? body['message']?.toString() : null,
          fallback: 'Gagal mengunduh file laporan Excel.',
        ));
      }
      throw Exception(_formatDioError(e));
    }
  }
}
