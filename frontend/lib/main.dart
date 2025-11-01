import 'package:flutter/material.dart';
import 'screens/calculator_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/master_admin_dashboard_screen.dart';
import 'config/colors.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reel Calculator',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.brightYellow,
          primary: AppColors.brightYellow,
          secondary: AppColors.amberYellow,
          surface: AppColors.darkCharcoal,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.black,
          foregroundColor: AppColors.brightYellow,
          elevation: 0,
        ),
        scaffoldBackgroundColor: AppColors.black,
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: AppColors.darkCharcoal,
          elevation: 8,
        ),
        cardTheme: CardTheme(
          color: AppColors.darkCharcoal,
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      initialRoute: '/calculator',
      routes: {
        '/calculator': (context) => const CalculatorScreen(),
        '/dashboard': (context) => const DashboardScreen(),
        '/admin': (context) => const AdminDashboardScreen(),
        '/master-admin': (context) => const MasterAdminDashboardScreen(),
      },
      debugShowCheckedModeBanner: false,
    );
  }
}
