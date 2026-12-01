import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../admin/management_user_screen.dart';
import '../auth/login_screen.dart';
import 'dashboard_laporan_screen.dart';
import 'laporan_harian_screen.dart';

class HrdMainScreen extends StatefulWidget {
  final UserModel user;

  const HrdMainScreen({super.key, required this.user});

  @override
  State<HrdMainScreen> createState() => _HrdMainScreenState();
}

class _HrdMainScreenState extends State<HrdMainScreen> {
  final GlobalKey<DashboardLaporanScreenState> _dashboardKey =
      GlobalKey<DashboardLaporanScreenState>();
  final GlobalKey<LaporanHarianScreenState> _laporanKey =
      GlobalKey<LaporanHarianScreenState>();

  int _selectedIndex = 0;
  Timer? _sessionTimer;
  bool _isSessionExpiredHandled = false;

  bool get _isAdmin => widget.user.role == 'Admin';

  @override
  void initState() {
    super.initState();
    _sessionTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final token = await AuthService().getValidToken();
      if (token == null && !_isSessionExpiredHandled && mounted) {
        _isSessionExpiredHandled = true;
        _sessionTimer?.cancel();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Sesi login 30 menit telah berakhir. Silakan login kembali.'),
            backgroundColor: Color(0xFFD97706),
          ),
        );
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    });
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      if (_isAdmin) const ManagementUserScreen(),
      DashboardLaporanScreen(key: _dashboardKey, user: widget.user),
      LaporanHarianScreen(key: _laporanKey, user: widget.user),
    ];

    final navItems = <BottomNavigationBarItem>[
      if (_isAdmin)
        const BottomNavigationBarItem(
          icon: Icon(Icons.manage_accounts_rounded),
          label: 'Users',
        ),
      const BottomNavigationBarItem(
        icon: Icon(Icons.bar_chart_rounded),
        label: 'Dashboard',
      ),
      const BottomNavigationBarItem(
        icon: Icon(Icons.description_outlined),
        label: 'Laporan',
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FB),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: pages,
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (idx) {
          setState(() => _selectedIndex = idx);
          if (_isAdmin) {
            if (idx == 1) _dashboardKey.currentState?.loadDashboard();
            if (idx == 2) _laporanKey.currentState?.loadDailyReport();
          } else {
            if (idx == 0) _dashboardKey.currentState?.loadDashboard();
            if (idx == 1) _laporanKey.currentState?.loadDailyReport();
          }
        },
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xFF1A64E8),
        unselectedItemColor: const Color(0xFF64748B),
        selectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
        items: navItems,
      ),
    );
  }
}