import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../models/report_model.dart';
import '../../models/task_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/report_service.dart';
import '../../services/task_service.dart';
import '../auth/login_screen.dart';

class LaporanHarianScreen extends StatefulWidget {
  final UserModel user;

  const LaporanHarianScreen({super.key, required this.user});

  @override
  State<LaporanHarianScreen> createState() => LaporanHarianScreenState();
}

class LaporanHarianScreenState extends State<LaporanHarianScreen> {
  final ReportService _reportService = ReportService();
  final TaskService _taskService = TaskService();

  late DateTime _startDate;
  late DateTime _endDate;
  late DateTime _selectedDay;

  bool _isLoading = true;
  bool _isExporting = false;
  DailyReportResponse? _report;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = now;
    _selectedDay = _nearestWorkday(now);
    loadDailyReport();
  }

  DateTime _nearestWorkday(DateTime dt) {
    DateTime cursor = DateTime(dt.year, dt.month, dt.day);
    while (cursor.weekday == DateTime.saturday ||
        cursor.weekday == DateTime.sunday) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return cursor;
  }

  Future<void> loadDailyReport() async {
    setState(() => _isLoading = true);
    try {
      final res = await _reportService.getDailyReport(
        date: DateFormat('yyyy-MM-dd').format(_selectedDay),
      );
      if (!mounted) return;
      setState(() => _report = res);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked;
        if (_startDate.isAfter(_endDate)) {
          _endDate = _startDate;
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate.isBefore(_startDate) ? _startDate : _endDate,
      firstDate: _startDate,
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _endDate = picked);
    }
  }

  void _applyDateRangeFilter() {
    setState(() {
      if (_selectedDay.isBefore(_startDate) || _selectedDay.isAfter(_endDate)) {
        _selectedDay = _nearestWorkday(_endDate);
      }
    });
    loadDailyReport();
  }

  bool get _canGoPrevious {
    DateTime prev = _selectedDay.subtract(const Duration(days: 1));
    while (
        prev.weekday == DateTime.saturday || prev.weekday == DateTime.sunday) {
      prev = prev.subtract(const Duration(days: 1));
    }
    final startOnly =
        DateTime(_startDate.year, _startDate.month, _startDate.day);
    return !prev.isBefore(startOnly);
  }

  bool get _canGoNext {
    DateTime next = _selectedDay.add(const Duration(days: 1));
    while (
        next.weekday == DateTime.saturday || next.weekday == DateTime.sunday) {
      next = next.add(const Duration(days: 1));
    }
    final endOnly = DateTime(_endDate.year, _endDate.month, _endDate.day);
    return !next.isAfter(endOnly);
  }

  void _goPreviousDay() {
    if (!_canGoPrevious) return;
    DateTime prev = _selectedDay.subtract(const Duration(days: 1));
    while (
        prev.weekday == DateTime.saturday || prev.weekday == DateTime.sunday) {
      prev = prev.subtract(const Duration(days: 1));
    }
    setState(() => _selectedDay = prev);
    loadDailyReport();
  }

  void _goNextDay() {
    if (!_canGoNext) return;
    DateTime next = _selectedDay.add(const Duration(days: 1));
    while (
        next.weekday == DateTime.saturday || next.weekday == DateTime.sunday) {
      next = next.add(const Duration(days: 1));
    }
    setState(() => _selectedDay = next);
    loadDailyReport();
  }

  Future<void> _handleDownloadXls() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    try {
      final path = await _reportService.downloadXlsReport(
        startDate: DateFormat('yyyy-MM-dd').format(_startDate),
        endDate: DateFormat('yyyy-MM-dd').format(_endDate),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('File laporan XLS berhasil diunduh.'),
          backgroundColor: Color(0xFF0F9D68),
        ),
      );

      final openRes = await OpenFilex.open(path);
      if (openRes.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'File tersimpan di $path (tidak ada aplikasi pembuka Excel: ${openRes.message})'),
            backgroundColor: const Color(0xFFD97706),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Konfirmasi Logout',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari aplikasi?',
          style: TextStyle(color: Color(0xFF475569), fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('Batal', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await AuthService().logout();
              if (!mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text('Ya, Logout'),
          ),
        ],
      ),
    );
  }

  void _openTaskDetailSheet(DailyInternReportItem item) {
    if (item.task == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _InternTaskDetailSheet(
        item: item,
        task: item.task!,
        formattedDate:
            DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(_selectedDay),
        taskService: _taskService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAdmin = widget.user.role == 'Admin';

    return RefreshIndicator(
      onRefresh: loadDailyReport,
      color: const Color(0xFF1A64E8),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: Laporan + Badge HRD/Admin + Logout
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text(
                      'Laporan',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: isAdmin
                            ? const Color(0xFFE0E7FF)
                            : const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.user.role,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isAdmin
                              ? const Color(0xFF1A64E8)
                              : const Color(0xFF16A34A),
                        ),
                      ),
                    ),
                  ],
                ),
                InkWell(
                  onTap: _showLogoutDialog,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.logout_rounded,
                            size: 16, color: Color(0xFFDC2626)),
                        SizedBox(width: 5),
                        Text(
                          'Logout',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Kartu FILTER RANGE TANGGAL EXPORT + Unduh XLS
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x080F172A),
                    blurRadius: 14,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'FILTER RANGE TANGGAL EXPORT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Start',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            _buildDateBox(
                              label: DateFormat('dd MMM yyyy', 'id_ID')
                                  .format(_startDate),
                              onTap: _pickStartDate,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'End',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            _buildDateBox(
                              label: DateFormat('dd MMM yyyy', 'id_ID')
                                  .format(_endDate),
                              onTap: _pickEndDate,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: ElevatedButton(
                          onPressed: _applyDateRangeFilter,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1A64E8),
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.zero,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child:
                              const Icon(Icons.filter_alt_outlined, size: 20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Tombol Hijau "Unduh XLS"
                  SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: _isExporting ? null : _handleDownloadXls,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F9D68),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isExporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.download_rounded, size: 20),
                      label: Text(
                        _isExporting ? 'Mengunduh XLS...' : 'Unduh XLS',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Bar Navigasi Harian: ← Previous | Senin, 16 Nov 2026 - Tampilan Per Hari | Next →
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x080F172A),
                    blurRadius: 12,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _buildNavPillButton(
                    label: '← Previous',
                    enabled: _canGoPrevious,
                    onTap: _goPreviousDay,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          DateFormat('EEEE, dd MMM yyyy', 'id_ID')
                              .format(_selectedDay),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Tampilan Per Hari',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildNavPillButton(
                    label: 'Next →',
                    enabled: _canGoNext,
                    onTap: _goNextDay,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Daftar Status Kehadiran & Pekerjaan Intern per Hari
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 50),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF1A64E8)),
                ),
              )
            else if (_report == null || _report!.items.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Center(
                  child: Text(
                    'Belum ada data intern pada tanggal ini.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  ),
                ),
              )
            else ...[
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x080F172A),
                      blurRadius: 14,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _report!.items.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  itemBuilder: (_, idx) => _buildInternRow(_report!.items[idx]),
                ),
              ),
              const SizedBox(height: 12),

              // Footer Rekap Harian
              Text(
                _buildFooterSummary(_report!),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _buildFooterSummary(DailyReportResponse r) {
    final parts = <String>[
      '${r.hadirCount} Hadir',
      '${r.izinCount} Izin',
    ];
    if (r.sakitCount > 0) {
      parts.add('${r.sakitCount} Sakit');
    }
    parts.add('${r.alfaCount} Alfa');
    return 'Rekap Harian • ${parts.join(', ')}';
  }

  Widget _buildDateBox({
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined,
                size: 14, color: Color(0xFF1A64E8)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavPillButton({
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: enabled ? const Color(0xFFEFF6FF) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          softWrap: false,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: enabled ? const Color(0xFF1A64E8) : const Color(0xFF94A3B8),
          ),
        ),
      ),
    );
  }

  Widget _buildInternRow(DailyInternReportItem item) {
    final status = item.attendanceStatus;
    final bool isHadir = status == 'Hadir';
    final bool isAlfa = status == 'Alfa';

    final Color avatarBg;
    final Color avatarFg;
    final Color badgeBg;
    final Color badgeFg;

    if (isHadir) {
      avatarBg = const Color(0xFFE0E7FF);
      avatarFg = const Color(0xFF1A64E8);
      badgeBg = const Color(0xFFDCFCE7);
      badgeFg = const Color(0xFF16A34A);
    } else if (isAlfa) {
      avatarBg = const Color(0xFFFEE2E2);
      avatarFg = const Color(0xFFDC2626);
      badgeBg = const Color(0xFFFEE2E2);
      badgeFg = const Color(0xFFDC2626);
    } else if (status == 'Belum Absen') {
      avatarBg = const Color(0xFFF1F5F9);
      avatarFg = const Color(0xFF64748B);
      badgeBg = const Color(0xFFF1F5F9);
      badgeFg = const Color(0xFF64748B);
    } else {
      // Izin / Sakit
      avatarBg = const Color(0xFFFEF3C7);
      avatarFg = const Color(0xFFD97706);
      badgeBg = const Color(0xFFFEF3C7);
      badgeFg = const Color(0xFFD97706);
    }

    final String timeRange;
    if (item.clockInTime != null) {
      final outStr =
          item.clockOutTime != null ? '${item.clockOutTime} WIB' : '-- : --';
      timeRange = '${item.clockInTime} → $outStr';
    } else {
      timeRange = '-- : -- → -- : --';
    }

    final String emptyNote = isAlfa
        ? 'Tidak tercatat absensi'
        : (status == 'Belum Absen'
            ? 'Belum melakukan absensi'
            : 'Tidak ada laporan task');

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: avatarBg,
            child: Text(
              item.initials,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: avatarFg,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.namaLengkap,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded,
                        size: 13, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 5),
                    Text(
                      timeRange,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (item.hasTask && item.task != null)
                  InkWell(
                    onTap: () => _openTaskDetailSheet(item),
                    child: const Text(
                      'Lihat Detail Pekerjaan ›',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A64E8),
                      ),
                    ),
                  )
                else
                  Text(
                    emptyNote,
                    style: const TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              status,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: badgeFg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InternTaskDetailSheet extends StatefulWidget {
  final DailyInternReportItem item;
  final DailyTaskDetail task;
  final String formattedDate;
  final TaskService taskService;

  const _InternTaskDetailSheet({
    required this.item,
    required this.task,
    required this.formattedDate,
    required this.taskService,
  });

  @override
  State<_InternTaskDetailSheet> createState() => _InternTaskDetailSheetState();
}

class _InternTaskDetailSheetState extends State<_InternTaskDetailSheet> {
  bool _isOpeningFile = false;

  Future<void> _openAttachment() async {
    if (_isOpeningFile) return;
    setState(() => _isOpeningFile = true);

    try {
      final detail = await widget.taskService.getTaskDetail(
        taskId: widget.task.id,
      );

      final base64Data = detail.attachmentBase64;
      if (base64Data == null || base64Data.isEmpty) {
        throw Exception('File lampiran tidak ditemukan di server.');
      }

      final rawBase64 =
          base64Data.contains(',') ? base64Data.split(',').last : base64Data;
      final bytes = base64Decode(rawBase64);

      final tempDir = await getTemporaryDirectory();
      final safeName = (detail.attachmentName ?? 'lampiran_tugas.pdf')
          .replaceAll(RegExp(r'[^\w\.\-]'), '_');
      final filePath = '${tempDir.path}/$safeName';
      final file = File(filePath);
      await file.writeAsBytes(bytes, flush: true);

      final result = await OpenFilex.open(filePath);
      if (result.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tidak ada aplikasi pembuka file: ${result.message}'),
            backgroundColor: const Color(0xFFD97706),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isOpeningFile = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isPdf =
        (widget.task.attachmentName ?? '').toLowerCase().endsWith('.pdf');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Detail Pekerjaan • ${widget.item.namaLengkap}',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.formattedDate} • ${widget.item.clockInTime ?? '--:--'} → ${widget.item.clockOutTime ?? '--:--'} WIB',
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const Divider(height: 24, color: Color(0xFFE2E8F0)),
          const Text(
            'Judul Pekerjaan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.task.title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Keterangan Pekerjaan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              widget.task.description,
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF334155),
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Lampiran Dokumen',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          if (widget.task.hasAttachment &&
              widget.task.attachmentName != null &&
              widget.task.attachmentName!.isNotEmpty)
            InkWell(
              onTap: _openAttachment,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    Icon(
                      isPdf
                          ? Icons.picture_as_pdf_rounded
                          : Icons.description_rounded,
                      size: 24,
                      color: isPdf
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF1D4ED8),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.task.attachmentName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _isOpeningFile
                                ? 'Membuka dokumen...'
                                : 'Ketuk untuk membuka dokumen',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1A64E8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isOpeningFile)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      const Icon(Icons.open_in_new_rounded,
                          size: 18, color: Color(0xFF1A64E8)),
                  ],
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'Tidak ada lampiran dokumen',
                style: TextStyle(
                  fontSize: 12.5,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A64E8),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Tutup',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
