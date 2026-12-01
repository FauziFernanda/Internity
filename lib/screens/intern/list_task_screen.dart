import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../models/task_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/task_service.dart';
import '../auth/login_screen.dart';

class ListTaskScreen extends StatefulWidget {
  final UserModel user;

  const ListTaskScreen({super.key, required this.user});

  @override
  State<ListTaskScreen> createState() => ListTaskScreenState();
}

class ListTaskScreenState extends State<ListTaskScreen> {
  final TaskService _taskService = TaskService();

  late DateTime _startDate;
  late DateTime _endDate;
  int _currentPage = 1;
  int _totalPages = 1;
  bool _isLoading = true;
  List<DailyTaskDayItem> _items = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = now;
    loadTasks(resetPage: true);
  }

  Future<void> loadTasks({bool resetPage = false}) async {
    if (resetPage) _currentPage = 1;
    setState(() => _isLoading = true);

    try {
      final res = await _taskService.getTaskHistory(
        startDate: DateFormat('yyyy-MM-dd').format(_startDate),
        endDate: DateFormat('yyyy-MM-dd').format(_endDate),
        page: _currentPage,
        limit: 5,
      );

      if (!mounted) return;
      setState(() {
        _items = res.items;
        _currentPage = res.page;
        _totalPages = res.totalPages;
      });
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

  String _formatShortDate(DateTime dt) =>
      DateFormat('dd MMM yyyy', 'id_ID').format(dt);

  String _formatCardDate(String isoDate) {
    try {
      final dt = DateTime.parse(isoDate);
      return DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(dt);
    } catch (_) {
      return isoDate;
    }
  }

  Future<void> _openTaskDetailSheet(DailyTaskDayItem item) async {
    if (item.task == null) return;
    final basicTask = item.task!;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return _TaskDetailBottomSheet(
          dayItem: item,
          basicTask: basicTask,
          formattedDate: _formatCardDate(item.date),
          taskService: _taskService,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => loadTasks(resetPage: false),
      color: const Color(0xFF1A64E8),
      child: Column(
        children: [
          // Top App Header (SISMEDIKA INTERN / List Task + Logout)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            color: Colors.white,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0E7FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.asset(
                          'assets/images/logo_sismedika.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.local_hospital_outlined,
                            color: Color(0xFF1A64E8),
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SISMEDIKA INTERN',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1A64E8),
                            letterSpacing: 0.3,
                          ),
                        ),
                        Text(
                          'List Task',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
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
          ),

          // Konten Scrollable
          Expanded(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Judul "List Task" + Badge "Intern"
                  Row(
                    children: [
                      const Text(
                        'List Task',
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
                          color: const Color(0xFFE0E7FF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          widget.user.role,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A64E8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Kartu FILTER RANGE TANGGAL
                  Container(
                    padding: const EdgeInsets.all(14),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'FILTER RANGE TANGGAL',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _buildDateBox(
                                label: _formatShortDate(_startDate),
                                onTap: _pickStartDate,
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '-',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _buildDateBox(
                                label: _formatShortDate(_endDate),
                                onTap: _pickEndDate,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 42,
                              height: 42,
                              child: ElevatedButton(
                                onPressed: () => loadTasks(resetPage: true),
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
                                    const Icon(Icons.search_rounded, size: 20),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Daftar Kartu Harian
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child:
                            CircularProgressIndicator(color: Color(0xFF1A64E8)),
                      ),
                    )
                  else if (_items.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.event_note_outlined,
                              size: 46, color: Color(0xFFCBD5E1)),
                          SizedBox(height: 10),
                          Text(
                            'Tidak ada data hari kerja pada rentang tanggal ini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    ..._items.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _buildDayTaskCard(item),
                        )),
                    const SizedBox(height: 6),

                    // Kontrol Pagination: ← Previous | Hal X dari Y | Next →
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildPaginationButton(
                          label: '← Previous',
                          enabled: _currentPage > 1,
                          onTap: () {
                            setState(() => _currentPage--);
                            loadTasks(resetPage: false);
                          },
                        ),
                        Text(
                          'Hal $_currentPage dari $_totalPages',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                        _buildPaginationButton(
                          label: 'Next →',
                          enabled: _currentPage < _totalPages,
                          isPrimary: true,
                          onTap: () {
                            setState(() => _currentPage++);
                            loadTasks(resetPage: false);
                          },
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateBox({
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined,
                size: 14, color: Color(0xFF64748B)),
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

  Widget _buildDayTaskCard(DailyTaskDayItem item) {
    final status = item.attendanceStatus;
    final bool isHadir = status == 'Hadir';
    final bool isAlfa = status == 'Alfa';

    final Color badgeBg;
    final Color badgeFg;
    if (isAlfa) {
      badgeBg = const Color(0xFFFEE2E2);
      badgeFg = const Color(0xFFDC2626);
    } else if (status == 'Belum Absen') {
      badgeBg = const Color(0xFFF1F5F9);
      badgeFg = const Color(0xFF64748B);
    } else {
      badgeBg = const Color(0xFFE0E7FF);
      badgeFg = const Color(0xFF1A64E8);
    }

    final datangStr =
        item.clockInTime != null ? '${item.clockInTime} WIB' : '--:--';
    final pulangStr =
        item.clockOutTime != null ? '${item.clockOutTime} WIB' : '--:--';

    String emptyTaskNote = 'Tidak ada absensi';
    if (status == 'Izin') {
      emptyTaskNote = 'Tidak ada task (Izin)';
    } else if (status == 'Sakit') {
      emptyTaskNote = 'Tidak ada task (Sakit)';
    } else if (status == 'Hadir') {
      emptyTaskNote = item.clockInTime == null || item.clockOutTime == null
          ? 'Tugas hanya dapat diisi setelah Clock In dan Clock Out'
          : 'Belum ada task';
    } else if (status == 'Belum Absen') {
      emptyTaskNote = 'Belum melakukan absensi hari ini';
    }

    return Container(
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris 1: Tanggal & Badge Status
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _formatCardDate(item.date),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isHadir ? '• Hadir' : status,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Baris 2: Jam Datang & Jam Pulang
          Text(
            'Datang: $datangStr  •  Pulang: $pulangStr',
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),

          // Baris 3: Link Lihat Detail Pekerjaan atau Keterangan Kosong
          if (item.hasTask && item.task != null)
            InkWell(
              onTap: () => _openTaskDetailSheet(item),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Lihat Detail Pekerjaan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A64E8),
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: Color(0xFF1A64E8),
                  ),
                ],
              ),
            )
          else
            Text(
              emptyTaskNote,
              style: const TextStyle(
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                color: Color(0xFF94A3B8),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPaginationButton({
    required String label,
    required bool enabled,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: !enabled
              ? const Color(0xFFE2E8F0)
              : isPrimary
                  ? const Color(0xFFE0E7FF)
                  : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: enabled && !isPrimary
              ? Border.all(color: const Color(0xFFE2E8F0))
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: !enabled
                ? const Color(0xFF94A3B8)
                : isPrimary
                    ? const Color(0xFF1A64E8)
                    : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }
}

/// Modal Bottom Sheet untuk menampilkan Detail Pekerjaan & Membuka Lampiran PDF/Word
class _TaskDetailBottomSheet extends StatefulWidget {
  final DailyTaskDayItem dayItem;
  final DailyTaskDetail basicTask;
  final String formattedDate;
  final TaskService taskService;

  const _TaskDetailBottomSheet({
    required this.dayItem,
    required this.basicTask,
    required this.formattedDate,
    required this.taskService,
  });

  @override
  State<_TaskDetailBottomSheet> createState() => _TaskDetailBottomSheetState();
}

class _TaskDetailBottomSheetState extends State<_TaskDetailBottomSheet> {
  bool _isOpeningFile = false;

  Future<void> _openAttachment() async {
    if (_isOpeningFile) return;
    setState(() => _isOpeningFile = true);

    try {
      final detail = await widget.taskService.getTaskDetail(
        taskId: widget.basicTask.id,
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
    final task = widget.basicTask;
    final bool isPdf =
        (task.attachmentName ?? '').toLowerCase().endsWith('.pdf');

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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Detail Pekerjaan Harian',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E7FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  '• Hadir',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A64E8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.formattedDate} • Datang ${widget.dayItem.clockInTime ?? '--:--'} • Pulang ${widget.dayItem.clockOutTime ?? '--:--'}',
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF64748B),
            ),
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
            task.title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 16),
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
              task.description,
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF334155),
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Lampiran Dokumen',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          if (task.hasAttachment &&
              task.attachmentName != null &&
              task.attachmentName!.isNotEmpty)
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
                            task.attachmentName!,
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
