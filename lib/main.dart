import 'package:daget_watch_app/screens/alertscreen.dart';
import 'package:daget_watch_app/screens/helpabout.dart';
import 'package:daget_watch_app/screens/historyscreen.dart';
import 'package:daget_watch_app/screens/homescreen.dart';
import 'package:daget_watch_app/screens/locationscreen.dart';
import 'package:daget_watch_app/screens/reportredtide.dart';
import 'package:daget_watch_app/screens/settingsscreen.dart';
import 'package:daget_watch_app/screens/splashscreen.dart';
import 'package:daget_watch_app/screens/test_control.dart';
import 'package:daget_watch_app/screens/water-sample.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'authentications/authentication-gate.dart';
import 'authentications/email-verification.dart';
import 'authentications/loginpage.dart';
import 'authentications/registerpage.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const DagetWatchApp());
}

class DagetWatchApp extends StatelessWidget {
  const DagetWatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      colorSchemeSeed: const Color(0xFF3E0108),
      textTheme: GoogleFonts.interTextTheme(),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );

    return MaterialApp(
      title: 'DagetWatch',
      debugShowCheckedModeBanner: false,
      theme: theme,
      // Start at splash; it will route to AuthGate etc.
      home: const SplashScreen(),
      routes: {
        '/splash': (_) => const SplashScreen(),
        '/auth': (_) => const AuthGate(),
        '/login': (_) => const LoginPage(),
        '/register': (_) => const RegisterPage(),
        '/testing': (_) => const WaterSampleScreen(),
        '/verify': (_) => const VerifyEmailPage(),
        '/home': (_) => const HomeScreen(),
        '/history': (_) => const HistoryScreen(),
        '/alerts': (_) => const AlertsRealtimeScreen(),
        '/settings': (_) => const SettingsScreen(),
        '/about': (_) => const HelpScreen(),
        '/control': (_) => const ControlScreen(),
        '/location': (_) => const LocationScreen(),
        '/report/new': (_) => const ReportRedTideScreen(),
      },
    );
  }
}
