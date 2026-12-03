import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

import 'hr_login_screen.dart';
import 'employee_login_screen.dart';
import 'hr_dashboard_screen.dart';
import 'employee_management_screen.dart';
import 'attendance_monitoring_screen.dart';
import 'leave_approval_screen.dart';
import 'shift_roster_screen.dart';
import 'payroll_dashboard_screen.dart';
import 'reports_analytics_screen.dart';
import 'live_workforce_map_screen.dart';
import 'geofence_attendance_screen.dart';
import 'approval_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // =====================================================
  // SUPABASE INITIALIZATION
  // =====================================================

  await Supabase.initialize(
    url: 'https://zdyiqeitliwyjrnmaoyd.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpkeWlxZWl0bGl3eWpybm1hb3lkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzk5NDc0NzQsImV4cCI6MjA5NTUyMzQ3NH0.-FMH9E-5izcIZC92qAZT0OKt9wgGgdE2M1S5M7NiRRk',
  );

  runApp(const HRManagementApp());
}

class HRManagementApp extends StatelessWidget {
  const HRManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'HR Management System',

      theme: AppTheme.darkTheme,

      // =====================================================
      // START SCREEN
      // =====================================================

      initialRoute: '/login',

      // =====================================================
      // ROUTES
      // =====================================================

      routes: {
        // ================= AUTH =================

        '/login': (context) => const HRLoginScreen(),

        '/employee-login': (context) => const EmployeeLoginScreen(),

        // ================= MAIN DASHBOARD =================

        '/dashboard': (context) {
          final hrEmail = ModalRoute.of(context)?.settings.arguments;
          if (hrEmail is! String || hrEmail.trim().isEmpty) {
            return const HRLoginScreen();
          }
          return HRDashboardScreen(hrEmail: hrEmail);
        },

        // ================= EMPLOYEE MODULES =================

        '/employees': (context) => const EmployeeManagementScreen(),

        '/attendance': (context) => const AttendanceMonitoringScreen(),

        '/leave': (context) => const LeaveApprovalScreen(),

        '/roster': (context) => const ShiftRosterScreen(),

        '/payroll': (context) => const PayrollDashboardScreen(),

        '/reports': (context) => const ReportsAnalyticsScreen(),

        // ================= LIVE WORKFORCE MAP =================

        '/map': (context) => const LiveWorkforceMapScreen(),

        // ================= GEOFENCE ATTENDANCE =================

        '/geofence': (context) => const GeofenceAttendanceScreen(),

        // ================= APPROVALS =================

        '/approvals': (context) => const ApprovalScreen(),
      },

      // =====================================================
      // UNKNOWN ROUTE
      // =====================================================

      onUnknownRoute: (settings) {
        return MaterialPageRoute(
          builder: (_) => const HRLoginScreen(),
        );
      },
    );
  }
}
