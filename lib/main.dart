import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/constants.dart';
import 'models/user_model.dart';
import 'screens/auth/login_screen.dart';
import 'screens/hrd/hrd_main_screen.dart';
import 'screens/intern/absensi_screen.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kReleaseMode && !AppConstants.baseUrl.startsWith('https://')) {
    throw StateError('Release builds require an HTTPS SISMEDIKA_API_BASE_URL.');
  }
  await initializeDateFormatting('id_ID', null);
  runApp(const SismedikaInternApp());
}

class SismedikaInternApp extends StatelessWidget {
  const SismedikaInternApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SISMEDIKA Intern',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A64E8)),
        textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      ),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel?>(
      future: AuthService().getSavedUser(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFF6F8FB),
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF1A64E8)),
            ),
          );
        }

        final user = snapshot.data;
        if (user != null) {
          if (user.role == 'Admin' || user.role == 'HRD') {
            return HrdMainScreen(user: user);
          } else if (user.role == 'Intern') {
            return AbsensiScreen(user: user);
          }
        }
        return const LoginScreen();
      },
    );
  }
}
