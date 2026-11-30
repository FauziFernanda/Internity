class DailyTaskDetail {
  final int id;
  final String title;
  final String description;
  final String? attachmentName;
  final String? attachmentBase64;
  final bool hasAttachment;
  final String createdAt;

  DailyTaskDetail({
    required this.id,
    required this.title,
    required this.description,
    this.attachmentName,
    this.attachmentBase64,
    this.hasAttachment = false,
    required this.createdAt,
  });

  factory DailyTaskDetail.fromJson(Map<String, dynamic> json) {
    final base64Str = json['attachment_base64']?.toString();
    final hasDocFlag = json['has_attachment'] == true ||
        json['has_attachment'] == 1 ||
        (base64Str != null && base64Str.isNotEmpty);

    return DailyTaskDetail(
      id: int.tryParse(json['id'].toString()) ?? 0,
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      attachmentName: json['attachment_name']?.toString(),
      attachmentBase64: base64Str,
      hasAttachment: hasDocFlag,
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class DailyTaskDayItem {
  final String date;
  final String attendanceStatus; // Hadir, Izin, Sakit, Alfa, Belum Absen
  final String? clockInTime;
  final String? clockOutTime;
  final bool hasTask;
  final DailyTaskDetail? task;

  DailyTaskDayItem({
    required this.date,
    required this.attendanceStatus,
    this.clockInTime,
    this.clockOutTime,
    required this.hasTask,
    this.task,
  });

  factory DailyTaskDayItem.fromJson(Map<String, dynamic> json) {
    return DailyTaskDayItem(
      date: json['date']?.toString() ?? '',
      attendanceStatus: json['attendance_status']?.toString() ?? 'Alfa',
      clockInTime: json['clock_in_time']?.toString(),
      clockOutTime: json['clock_out_time']?.toString(),
      hasTask: json['has_task'] == true,
      task: json['task'] != null
          ? DailyTaskDetail.fromJson(json['task'] as Map<String, dynamic>)
          : null,
    );
  }
}

class TaskHistoryResponse {
  final List<DailyTaskDayItem> items;
  final int page;
  final int limit;
  final int totalItems;
  final int totalPages;

  TaskHistoryResponse({
    required this.items,
    required this.page,
    required this.limit,
    required this.totalItems,
    required this.totalPages,
  });

  factory TaskHistoryResponse.fromJson(Map<String, dynamic> json) {
    final rawList = (json['items'] as List<dynamic>? ?? []);
    return TaskHistoryResponse(
      items: rawList
          .map((e) => DailyTaskDayItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      page: int.tryParse(json['page'].toString()) ?? 1,
      limit: int.tryParse(json['limit'].toString()) ?? 5,
      totalItems: int.tryParse(json['total_items'].toString()) ?? 0,
      totalPages: int.tryParse(json['total_pages'].toString()) ?? 1,
    );
  }
}