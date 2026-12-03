import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'geofence_tab.dart';
import 'theme.dart';
import 'attendance_tab.dart';
import 'home_tab.dart';
import 'notifications_tab.dart';
import 'payroll_tab.dart';
import 'login_screen.dart' as auth;
import 'shift_preferences_screen.dart';

class EmployeeDashboard extends StatefulWidget {
  final String employeeEmail;

  const EmployeeDashboard({super.key, required this.employeeEmail});

  @override
  State<EmployeeDashboard> createState() => _EmployeeDashboardState();
}

class _EmployeeDashboardState extends State<EmployeeDashboard> {
  final supabase = Supabase.instance.client;

  int currentIndex = 0;

  late final List<Widget> pages = [
    HomeTab(),
    AttendanceTab(),
    PayrollTab(),
    NotificationsTab(),
    GeofenceTab(employeeEmail: widget.employeeEmail),
    const ShiftPreferencesScreen(),
  ];

  Future<void> logout() async {
    await supabase.auth.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const auth.LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        title: const Text("Employee Panel"),
        actions: [
          IconButton(onPressed: logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: IndexedStack(index: currentIndex, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: (index) => setState(() => currentIndex = index),
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppTheme.surface,
        selectedItemColor: AppTheme.primary,
        unselectedItemColor: AppTheme.textSecondary,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(
            icon: Icon(Icons.fingerprint),
            label: "Attendance",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.attach_money),
            label: "Payroll",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.notifications),
            label: "Alerts",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.location_on),
            label: "Geofence",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: "Shifts",
          ),
        ],
      ),
    );
  }
}
