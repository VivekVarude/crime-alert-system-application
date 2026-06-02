import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'services/supabase_service.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/map_screen.dart';
import 'screens/report_crime_screen.dart';
import 'screens/tip_crime_screen.dart';
import 'screens/alerts_screen.dart';
import 'screens/moderation_screen.dart';
import 'screens/statistics_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/my_reports_screen.dart';
import 'screens/emergency_hub_screen.dart';
import 'screens/admin_panel_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await SupabaseService.init();
  } catch (e) {
    debugPrint('Supabase error: $e');
  }
  
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    debugPrint('Firebase error: $e');
  }
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Crime Alert",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5B4BFF)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
      ),
      home: const LoginScreen(),
      routes: {
        '/login': (_) => const LoginScreen(),
        '/signup': (_) => const SignupScreen(),
        '/home': (_) => const HomeScreen(),
        '/map': (_) => const MapScreen(),
        '/report-crime': (_) => const ReportCrimeScreen(),
        '/submit-tip': (_) => const TipCrimeScreen(),
        '/alerts': (_) => const AlertsScreen(),
        '/need-help': (_) => const AlertsScreen(),
        '/help-requests': (_) => const AlertsScreen(),
        '/my-reports': (_) => const MyReportsScreen(),
        '/emergency': (_) => const EmergencyHubScreen(),
        '/moderation': (_) => const ModerationScreen(),
        '/statistics': (_) => const StatisticsScreen(),
        '/admin-panel': (_) => const AdminPanelScreen(),
        '/profile': (_) => const ProfileScreen(),
      },
    );
  }
}
