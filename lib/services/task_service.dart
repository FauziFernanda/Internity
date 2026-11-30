import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants.dart';
import '../models/task_model.dart';

class TaskService {
  Future<TaskHistoryResponse> getTaskHistory({
    required int userId,
    required String startDate,
    required String endDate,
    int page = 1,
    int limit = 5,
  }) async {
    final uri = Uri.parse(
      '${AppConstants.baseUrl}/tasks/list_tasks.php'
      '?user_id=$userId&start_date=$startDate&end_date=$endDate&page=$page&limit=$limit',
    );
    final response = await http.get(uri);
    final body = jsonDecode(response.body) as Map<String, dynamic>;

    final isSuccess = body['status'] == true || body['success'] == true;
    if (response.statusCode == 200 && isSuccess) {
      return TaskHistoryResponse.fromJson(
          body['data'] as Map<String, dynamic>);
    } else {
      throw Exception(body['message'] ?? 'Gagal memuat daftar tugas.');
    }
  }

  Future<DailyTaskDetail> getTaskDetail({
    required int userId,
    required int taskId,
  }) async {
    final uri = Uri.parse(
      '${AppConstants.baseUrl}/tasks/task_detail.php'
      '?user_id=$userId&task_id=$taskId',
    );
    final response = await http.get(uri);
    final body = jsonDecode(response.body) as Map<String, dynamic>;

    final isSuccess = body['status'] == true || body['success'] == true;
    if (response.statusCode == 200 && isSuccess) {
      return DailyTaskDetail.fromJson(
          body['data']['task'] as Map<String, dynamic>);
    } else {
      throw Exception(body['message'] ?? 'Gagal memuat detail pekerjaan.');
    }
  }

  Future<void> submitTask({
    required int userId,
    required String title,
    required String description,
    String? attachmentName,
    String? attachmentBase64,
  }) async {
    final uri = Uri.parse('${AppConstants.baseUrl}/tasks/submit_task.php');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'user_id': userId,
        'title': title,
        'description': description,
        'attachment_name': attachmentName ?? '',
        'attachment_base64': attachmentBase64 ?? '',
      }),
    );

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final isSuccess = body['status'] == true || body['success'] == true;
    final isHttpOk = response.statusCode == 200 || response.statusCode == 201;

    if (!isHttpOk || !isSuccess) {
      throw Exception(body['message'] ?? 'Gagal menyimpan tugas.');
    }
  }
}