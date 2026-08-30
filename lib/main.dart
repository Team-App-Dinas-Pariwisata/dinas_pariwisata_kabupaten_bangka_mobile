import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/app_config.dart';
import 'core/app_theme.dart';
import 'core/session_controller.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/applicant/applicant_shell.dart';
import 'screens/public/public_shell.dart';
import 'screens/staff/staff_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  await Firebase.initializeApp();
  final session = SessionController();
  await session.restore();
  runApp(SiParikApp(session: session));
}

class SiParikApp extends StatelessWidget {
  final SessionController session;
  const SiParikApp({super.key, required this.session});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: AppConfig.appName,
          theme: buildAppTheme(),
          home: _home(),
        ),
      );

  Widget _home() {
    if (!session.initialized) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    switch (session.user?.role) {
      case 'admin': return AdminShell(session: session);
      case 'pengguna': return StaffShell(session: session);
      case 'pengaju': return ApplicantShell(session: session);
      default: return PublicShell(session: session);
    }
  }
}
