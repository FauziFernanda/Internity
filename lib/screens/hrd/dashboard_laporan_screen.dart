import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/report_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/report_service.dart';
import '../auth/login_screen.dart';

class DashboardLaporanScreen extends StatefulWidget {
  final UserModel user;

  const DashboardLaporanScreen({super.key, required this.user});

  @override
  State<DashboardLaporanScreen> createState() => DashboardLaporanScreenState();
}

class DashboardLaporanScreenState extends State<DashboardLaporanScreen> {
  final ReportService _reportService = ReportService();

  String _selectedPeriod = 'harian'; // 'harian' | 'mingguan' | 'bulanan'
  DateTime _anchorDate = DateTime.now();
  bool _isLoading = true;
  DashboardReportData? _data;
  int? _selectedBarIndex;

  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  Future<void> loadDashboard() async {
    setState(() => _isLoading = true);
    try {
      final res = await _reportService.getDashboardStats(
        period: _selectedPeriod,
        anchorDate: DateFormat('yyyy-MM-dd').format(_anchorDate),
      );
      if (!mounted) return;
      setState(() {
        _data = res;
        _selectedBarIndex =
            res.traffic.isNotEmpty ? res.traffic.length - 1 : null;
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

  Future<void> _pickAnchorDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _anchorDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _anchorDate = picked);
      loadDashboard();
    }
  }

  String _formatKpiScopeLabel(DashboardReportData data) {
    if (data.period == 'harian') {
      return 'Ringkasan Harian: ${data.kpiStartDate}';
    } else if (data.period == 'mingguan') {
      return 'Ringkasan Minggu Ini: ${data.kpiStartDate} s/d ${data.kpiEndDate}';
    } else {
      return 'Ringkasan Bulan Ini: ${data.kpiStartDate} s/d ${data.kpiEndDate}';
    }
  }

  String _formatChartTitle(DashboardReportData data) {
    if (data.period == 'harian') {
      return 'Grafik Tren 7 Hari Kerja Terakhir';
    } else if (data.period == 'mingguan') {
      return 'Grafik Tren 4 Minggu Terakhir';
    } else {
      return 'Grafik Tren 6 Bulan Terakhir';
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
            child: const Text('Batal', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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

  @override
  Widget build(BuildContext context) {
    final bool isAdmin = widget.user.role == 'Admin';

    return RefreshIndicator(
      onRefresh: loadDashboard,
      color: const Color(0xFF1A64E8),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: Dashboard + Badge HRD/Admin + Logout
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text(
                      'Dashboard',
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

            // Filter Periode: Harian | Mingguan | Bulanan + Tanggal Acuan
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'FILTER TRAFIK KEHADIRAN',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: Color(0xFF475569),
                        ),
                      ),
                      InkWell(
                        onTap: _pickAnchorDate,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_today_outlined,
                                  size: 12, color: Color(0xFF1A64E8)),
                              const SizedBox(width: 5),
                              Text(
                                DateFormat('dd MMM yyyy', 'id_ID')
                                    .format(_anchorDate),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        _buildPeriodTab('Harian', 'harian'),
                        _buildPeriodTab('Mingguan', 'mingguan'),
                        _buildPeriodTab('Bulanan', 'bulanan'),
                      ],
                    ),
                  ),
                  if (_data != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _formatKpiScopeLabel(_data!),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF1A64E8)),
                ),
              )
            else if (_data != null) ...[
              // 4 Kartu KPI Utama (2x2 Grid)
              Row(
                children: [
                  Expanded(
                    child: _buildKpiCard(
                      title: 'Tingkat Kehadiran',
                      value: '${_data!.attendanceRate}%',
                      subtitle: _data!.belumAbsen > 0
                          ? '${_data!.totalInterns} Intern (${_data!.belumAbsen} blm absen)'
                          : '${_data!.totalInterns} Intern terdaftar',
                      icon: Icons.trending_up_rounded,
                      accentColor: const Color(0xFF1A64E8),
                      bgAccent: const Color(0xFFE0E7FF),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildKpiCard(
                      title: 'Total Hadir',
                      value: '${_data!.totalHadir}',
                      subtitle:
                          '${_data!.tepatWaktu} Tepat • ${_data!.terlambat} Telat',
                      icon: Icons.check_circle_outline_rounded,
                      accentColor: const Color(0xFF16A34A),
                      bgAccent: const Color(0xFFDCFCE7),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildKpiCard(
                      title: 'Izin, Sakit & Alfa',
                      value: '${_data!.izinSakit + _data!.alfa}',
                      subtitle:
                          '${_data!.izinSakit} Izin/Sakit • ${_data!.alfa} Alfa',
                      icon: Icons.event_busy_outlined,
                      accentColor: const Color(0xFFDC2626),
                      bgAccent: const Color(0xFFFEE2E2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildKpiCard(
                      title: 'Task Terkumpul',
                      value: '${_data!.totalTasks}',
                      subtitle: _selectedPeriod == 'harian'
                          ? 'Laporan hari terpilih'
                          : (_selectedPeriod == 'mingguan'
                              ? 'Laporan minggu ini'
                              : 'Laporan bulan ini'),
                      icon: Icons.task_alt_rounded,
                      accentColor: const Color(0xFFD97706),
                      bgAccent: const Color(0xFFFEF3C7),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Kartu Grafik Trafik Kehadiran
              _buildTrafficChartCard(_data!),
              const SizedBox(height: 16),

              // Kartu Ringkasan Kedisiplinan & Tugas Per Intern
              _buildInternDisciplineCard(_data!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodTab(String label, String value) {
    final bool isSelected = _selectedPeriod == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_selectedPeriod == value) return;
          setState(() => _selectedPeriod = value);
          loadDashboard();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF1A64E8) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: isSelected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required Color bgAccent,
  }) {
    return Container(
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: bgAccent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrafficChartCard(DashboardReportData data) {
    int maxTotal = 1;
    for (final b in data.traffic) {
      if (b.total > maxTotal) maxTotal = b.total;
    }

    final TrafficBucket? activeBucket = (_selectedBarIndex != null &&
            _selectedBarIndex! >= 0 &&
            _selectedBarIndex! < data.traffic.length)
        ? data.traffic[_selectedBarIndex!]
        : null;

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
          Text(
            _formatChartTitle(data),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Rentang ${data.chartStartDate} s/d ${data.chartEndDate}',
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _buildLegendDot('Tepat Waktu', const Color(0xFF16A34A)),
              _buildLegendDot('Terlambat', const Color(0xFFF59E0B)),
              _buildLegendDot('Izin/Sakit', const Color(0xFF3B82F6)),
              _buildLegendDot('Alfa', const Color(0xFFEF4444)),
            ],
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 165,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(data.traffic.length, (idx) {
                final b = data.traffic[idx];
                final bool isSelected = _selectedBarIndex == idx;
                const double maxBarHeight = 120.0;

                double hTepat = (b.tepatWaktu / maxTotal) * maxBarHeight;
                double hTelat = (b.terlambat / maxTotal) * maxBarHeight;
                double hIzin = (b.izinSakit / maxTotal) * maxBarHeight;
                double hAlfa = (b.alfa / maxTotal) * maxBarHeight;

                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedBarIndex = idx),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '${b.hadir}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? const Color(0xFF1A64E8)
                                : const Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: data.traffic.length <= 4 ? 32 : 22,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            border: isSelected
                                ? Border.all(
                                    color: const Color(0xFF0F172A), width: 1.5)
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: b.total == 0
                                ? Container(
                                    height: 6,
                                    color: const Color(0xFFE2E8F0),
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (hAlfa > 0)
                                        Container(
                                          height: hAlfa,
                                          color: const Color(0xFFEF4444),
                                        ),
                                      if (hIzin > 0)
                                        Container(
                                          height: hIzin,
                                          color: const Color(0xFF3B82F6),
                                        ),
                                      if (hTelat > 0)
                                        Container(
                                          height: hTelat,
                                          color: const Color(0xFFF59E0B),
                                        ),
                                      if (hTepat > 0)
                                        Container(
                                          height: hTepat,
                                          color: const Color(0xFF16A34A),
                                        ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          b.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isSelected
                                ? const Color(0xFF1A64E8)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),

          if (activeBucket != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activeBucket.fullLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Hadir: ${activeBucket.hadir} • Izin/Sakit: ${activeBucket.izinSakit} • Alfa: ${activeBucket.alfa} • Task: ${activeBucket.tasks}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLegendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
        ),
      ],
    );
  }

  Widget _buildInternDisciplineCard(DashboardReportData data) {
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
          const Text(
            'Rekap Kedisiplinan & Task Intern',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatKpiScopeLabel(data),
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          if (data.interns.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Belum ada data intern terdaftar.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: data.interns.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 18, color: Color(0xFFF1F5F9)),
              itemBuilder: (_, idx) {
                final intern = data.interns[idx];
                final bool isGood = intern.attendanceRate >= 80;
                return Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: const Color(0xFFE0E7FF),
                      child: Text(
                        intern.initials,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1A64E8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            intern.namaLengkap,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Hadir ${intern.hadir}/${intern.totalDays} hari • ${intern.totalTasks} Task terkumpul',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isGood
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${intern.attendanceRate}%',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: isGood
                              ? const Color(0xFF16A34A)
                              : const Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
