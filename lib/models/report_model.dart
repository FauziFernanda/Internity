import 'task_model.dart';

class TrafficBucket {
  final String label;
  final String fullLabel;
  final int tepatWaktu;
  final int terlambat;
  final int hadir;
  final int izinSakit;
  final int alfa;
  final int tasks;

  TrafficBucket({
    required this.label,
    required this.fullLabel,
    required this.tepatWaktu,
    required this.terlambat,
    required this.hadir,
    required this.izinSakit,
    required this.alfa,
    required this.tasks,
  });

  int get total => hadir + izinSakit + alfa;

  factory TrafficBucket.fromJson(Map<String, dynamic> json) {
    return TrafficBucket(
      label: json['label']?.toString() ?? '',
      fullLabel: json['full_label']?.toString() ?? '',
      tepatWaktu: int.tryParse(json['tepat_waktu']?.toString() ?? '0') ?? 0,
      terlambat: int.tryParse(json['terlambat']?.toString() ?? '0') ?? 0,
      hadir: int.tryParse(json['hadir']?.toString() ?? '0') ?? 0,
      izinSakit: int.tryParse(json['izin_sakit']?.toString() ?? '0') ?? 0,
      alfa: int.tryParse(json['alfa']?.toString() ?? '0') ?? 0,
      tasks: int.tryParse(json['tasks']?.toString() ?? '0') ?? 0,
    );
  }
}

class InternPeriodSummary {
  final int userId;
  final String namaLengkap;
  final String email;
  final int hadir;
  final int tepatWaktu;
  final int terlambat;
  final int izinSakit;
  final int alfa;
  final int totalDays;
  final int totalTasks;
  final double attendanceRate;

  InternPeriodSummary({
    required this.userId,
    required this.namaLengkap,
    required this.email,
    required this.hadir,
    required this.tepatWaktu,
    required this.terlambat,
    required this.izinSakit,
    required this.alfa,
    required this.totalDays,
    required this.totalTasks,
    required this.attendanceRate,
  });

  String get initials {
    final parts = namaLengkap.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  factory InternPeriodSummary.fromJson(Map<String, dynamic> json) {
    return InternPeriodSummary(
      userId: int.tryParse(json['user_id']?.toString() ?? '0') ?? 0,
      namaLengkap: json['nama_lengkap']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      hadir: int.tryParse(json['hadir']?.toString() ?? '0') ?? 0,
      tepatWaktu: int.tryParse(json['tepat_waktu']?.toString() ?? '0') ?? 0,
      terlambat: int.tryParse(json['terlambat']?.toString() ?? '0') ?? 0,
      izinSakit: int.tryParse(json['izin_sakit']?.toString() ?? '0') ?? 0,
      alfa: int.tryParse(json['alfa']?.toString() ?? '0') ?? 0,
      totalDays: int.tryParse(json['total_days']?.toString() ?? '0') ?? 0,
      totalTasks: int.tryParse(json['total_tasks']?.toString() ?? '0') ?? 0,
      attendanceRate: double.tryParse(json['attendance_rate']?.toString() ?? '0') ?? 0.0,
    );
  }
}

class DashboardReportData {
  final String period;
  final String kpiStartDate;
  final String kpiEndDate;
  final String chartStartDate;
  final String chartEndDate;
  final int totalInterns;
  final double attendanceRate;
  final int totalHadir;
  final int tepatWaktu;
  final int terlambat;
  final int izinSakit;
  final int alfa;
  final int belumAbsen;
  final int totalTasks;
  final List<TrafficBucket> traffic;
  final List<InternPeriodSummary> interns;

  DashboardReportData({
    required this.period,
    required this.kpiStartDate,
    required this.kpiEndDate,
    required this.chartStartDate,
    required this.chartEndDate,
    required this.totalInterns,
    required this.attendanceRate,
    required this.totalHadir,
    required this.tepatWaktu,
    required this.terlambat,
    required this.izinSakit,
    required this.alfa,
    required this.belumAbsen,
    required this.totalTasks,
    required this.traffic,
    required this.interns,
  });

  factory DashboardReportData.fromJson(Map<String, dynamic> json) {
    final summary = (json['summary'] as Map<String, dynamic>?) ?? {};
    final rawTraffic = (json['traffic'] as List<dynamic>? ?? []);
    final rawInterns = (json['interns'] as List<dynamic>? ?? []);

    final fallbackStart = json['start_date']?.toString() ?? '';
    final fallbackEnd = json['end_date']?.toString() ?? '';

    return DashboardReportData(
      period: json['period']?.toString() ?? 'harian',
      kpiStartDate: json['kpi_start_date']?.toString() ?? fallbackStart,
      kpiEndDate: json['kpi_end_date']?.toString() ?? fallbackEnd,
      chartStartDate: json['chart_start_date']?.toString() ?? fallbackStart,
      chartEndDate: json['chart_end_date']?.toString() ?? fallbackEnd,
      totalInterns: int.tryParse(summary['total_interns']?.toString() ?? '0') ?? 0,
      attendanceRate: double.tryParse(summary['attendance_rate']?.toString() ?? '0') ?? 0.0,
      totalHadir: int.tryParse(summary['total_hadir']?.toString() ?? '0') ?? 0,
      tepatWaktu: int.tryParse(summary['tepat_waktu']?.toString() ?? '0') ?? 0,
      terlambat: int.tryParse(summary['terlambat']?.toString() ?? '0') ?? 0,
      izinSakit: int.tryParse(summary['izin_sakit']?.toString() ?? '0') ?? 0,
      alfa: int.tryParse(summary['alfa']?.toString() ?? '0') ?? 0,
      belumAbsen: int.tryParse(summary['belum_absen']?.toString() ?? '0') ?? 0,
      totalTasks: int.tryParse(summary['total_tasks']?.toString() ?? '0') ?? 0,
      traffic: rawTraffic
          .map((e) => TrafficBucket.fromJson(e as Map<String, dynamic>))
          .toList(),
      interns: rawInterns
          .map((e) => InternPeriodSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DailyInternReportItem {
  final int userId;
  final String namaLengkap;
  final String email;
  final String attendanceStatus;
  final String rawStatus;
  final String? clockInTime;
  final String? clockOutTime;
  final bool hasTask;
  final DailyTaskDetail? task;

  DailyInternReportItem({
    required this.userId,
    required this.namaLengkap,
    required this.email,
    required this.attendanceStatus,
    required this.rawStatus,
    this.clockInTime,
    this.clockOutTime,
    required this.hasTask,
    this.task,
  });

  String get initials {
    final parts = namaLengkap.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  factory DailyInternReportItem.fromJson(Map<String, dynamic> json) {
    return DailyInternReportItem(
      userId: int.tryParse(json['user_id']?.toString() ?? '0') ?? 0,
      namaLengkap: json['nama_lengkap']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      attendanceStatus: json['attendance_status']?.toString() ?? 'Alfa',
      rawStatus: json['raw_status']?.toString() ?? 'Alfa',
      clockInTime: json['clock_in_time']?.toString(),
      clockOutTime: json['clock_out_time']?.toString(),
      hasTask: json['has_task'] == true,
      task: json['task'] != null
          ? DailyTaskDetail.fromJson(json['task'] as Map<String, dynamic>)
          : null,
    );
  }
}

class DailyReportResponse {
  final String date;
  final List<DailyInternReportItem> items;
  final int hadirCount;
  final int izinCount;
  final int sakitCount;
  final int alfaCount;

  DailyReportResponse({
    required this.date,
    required this.items,
    required this.hadirCount,
    required this.izinCount,
    required this.sakitCount,
    required this.alfaCount,
  });

  factory DailyReportResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? []);
    return DailyReportResponse(
      date: json['date']?.toString() ?? '',
      items: rawItems
          .map((e) => DailyInternReportItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      hadirCount: int.tryParse(json['hadir_count']?.toString() ?? '0') ?? 0,
      izinCount: int.tryParse(json['izin_count']?.toString() ?? '0') ?? 0,
      sakitCount: int.tryParse(json['sakit_count']?.toString() ?? '0') ?? 0,
      alfaCount: int.tryParse(json['alfa_count']?.toString() ?? '0') ?? 0,
    );
  }
}
