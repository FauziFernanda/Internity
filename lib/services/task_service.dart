import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants.dart';
import '../models/task_model.dart';
import 'auth_service.dart';

class TaskService {
  final http.Client _client;

  TaskService({http.Client? client}) : _client = client ?? http.Client();

  Future<Map<String, String>> _requiredAuthHeaders() async {
    final headers = await AuthService().getAuthHeaders();
    if (!headers.containsKey('Authorization')) {
      throw Exception('Sesi login telah berakhir. Silakan login kembali.');
    }
    return headers;
  }

  Map<String, dynamic> _parseBody(String responseBody) {
    final decoded = jsonDecode(responseBody);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Format respons server tidak valid.');
  }

  Future<String> _errorMessage(
    http.Response response,
    Map<String, dynamic> body,
    String fallback,
  ) {
    return AuthService().messageForHttpError(
      statusCode: response.statusCode,
      serverMessage: body['message']?.toString(),
      fallback: fallback,
    );
  }

  Future<TaskHistoryResponse> getTaskHistory({
    required String startDate,
    required String endDate,
    int page = 1,
    int limit = 5,
  }) async {
    final uri = Uri.parse('${AppConstants.baseUrl}/tasks/list_tasks.php')
        .replace(queryParameters: {
      'start_date': startDate,
      'end_date': endDate,
      'page': page.toString(),
      'limit': limit.toString(),
    });
    final response =
        await _client.get(uri, headers: await _requiredAuthHeaders());
    final body = _parseBody(response.body);

    final isSuccess = body['status'] == true || body['success'] == true;
    if (response.statusCode == 200 && isSuccess) {
      return TaskHistoryResponse.fromJson(
        body['data'] as Map<String, dynamic>,
      );
    }
    throw Exception(await _errorMessage(
      response,
      body,
      'Gagal memuat daftar tugas.',
    ));
  }

  Future<DailyTaskDetail> getTaskDetail({
    required int taskId,
  }) async {
    final uri = Uri.parse('${AppConstants.baseUrl}/tasks/task_detail.php')
        .replace(queryParameters: {
      'task_id': taskId.toString(),
    });
    final response =
        await _client.get(uri, headers: await _requiredAuthHeaders());
    final body = _parseBody(response.body);

    final isSuccess = body['status'] == true || body['success'] == true;
    if (response.statusCode == 200 && isSuccess) {
      return DailyTaskDetail.fromJson(
        body['data']['task'] as Map<String, dynamic>,
      );
    }
    throw Exception(await _errorMessage(
      response,
      body,
      'Gagal memuat detail pekerjaan.',
    ));
  }

  Future<void> submitTask({
    required String title,
    required String description,
    String? attachmentName,
    String? attachmentBase64,
  }) async {
    final uri = Uri.parse('${AppConstants.baseUrl}/tasks/submit_task.php');
    final response = await _client.post(
      uri,
      headers: await _requiredAuthHeaders(),
      body: jsonEncode({
        'title': title,
        'description': description,
        'attachment_name': attachmentName ?? '',
        'attachment_base64': attachmentBase64 ?? '',
      }),
    );

    final body = _parseBody(response.body);
    final isSuccess = body['status'] == true || body['success'] == true;
    final isHttpOk = response.statusCode == 200 || response.statusCode == 201;
    if (!isHttpOk || !isSuccess) {
      throw Exception(await _errorMessage(
        response,
        body,
        'Gagal menyimpan tugas.',
      ));
    }
  }
}
