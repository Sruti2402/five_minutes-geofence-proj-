import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'hr_profile_lookup.dart';
import 'hr_profile_screen.dart';

class HRDashboardScreen extends StatefulWidget {
  final String hrEmail;

  const HRDashboardScreen({
    super.key,
    required this.hrEmail,
  });

  @override
  State<HRDashboardScreen> createState() => _HRDashboardScreenState();
}

class _HRDashboardScreenState extends State<HRDashboardScreen> {
  final supabase = Supabase.instance.client;

  bool isLoading = true;

  String hrName = '';
  String hrEmail = '';
  String? profileError;

  // ============================================================
  // DATE FILTER
  // ============================================================

  int selectedMonth = DateTime.now().month;
  int selectedYear = DateTime.now().year;

  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  List<int> availableYears = [];

  // ============================================================
  // DASHBOARD DATA
  // ============================================================

  int totalEmployees = 0;
  int presentEmployees = 0;
  int absentEmployees = 0;
  int pendingLeaves = 0;

  double attendanceRate = 0;

  List<Map<String, dynamic>> leaveRequests = [];

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  // ============================================================
  // DATE HELPERS
  // ============================================================

  DateTime get selectedMonthStart {
    return DateTime(
      selectedYear,
      selectedMonth,
      1,
    );
  }

  DateTime get selectedMonthEnd {
    if (selectedMonth == 12) {
      return DateTime(
        selectedYear + 1,
        1,
        1,
      );
    }

    return DateTime(
      selectedYear,
      selectedMonth + 1,
      1,
    );
  }

  String formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  // ============================================================
  // BUILD YEAR LIST
  // ============================================================

  void buildAvailableYears(
    List<Map<String, dynamic>> employees,
  ) {
    final currentYear = DateTime.now().year;

    final years = <int>{
      currentYear,
      currentYear - 1,
      currentYear - 2,
      currentYear - 3,
      currentYear - 4,
    };

    for (final employee in employees) {
      final joiningDate = employee['joining_date']?.toString();

      if (joiningDate != null && joiningDate.length >= 4) {
        final year = int.tryParse(
          joiningDate.substring(0, 4),
        );

        if (year != null) {
          years.add(year);
        }
      }
    }

    availableYears = years.toList()..sort();

    // Always make sure selected year exists.
    if (!availableYears.contains(selectedYear)) {
      availableYears.add(selectedYear);
      availableYears.sort();
    }
  }

  // ============================================================
  // LOAD DASHBOARD
  // ============================================================

  Future<void> loadDashboard() async {
    if (mounted) {
      setState(() {
        isLoading = true;
      });
    }

    try {
      // ----------------------------------------------------------
      // SELECTED MONTH RANGE
      // ----------------------------------------------------------

      final startDate = formatDate(
        selectedMonthStart,
      );

      final endDate = formatDate(
        selectedMonthEnd,
      );

      final normalizedHrEmail = widget.hrEmail.trim().toLowerCase();
      if (normalizedHrEmail.isEmpty) {
        throw const FormatException(
          'No signed-in HR email was provided. Please sign in again.',
        );
      }

      final hrResponse = await fetchHrProfileByEmail(
        supabase,
        normalizedHrEmail,
      );

      if (hrResponse == null) {
        throw const FormatException(
          'Your HR profile was not found. Ask an administrator to verify '
          'that your login email matches your hr_admins record.',
        );
      }

      final databaseHrName =
          (hrResponse['full_name'] ?? normalizedHrEmail).toString().trim();
      final databaseHrEmail =
          (hrResponse['email'] ?? normalizedHrEmail).toString().trim();

      // ----------------------------------------------------------
      // EMPLOYEES
      // ----------------------------------------------------------

      final employeeResponse = await supabase.from('employees').select(
            'id, employee_code, full_name, email, phone, '
            'department, designation, salary, joining_date, '
            'status, hr_id',
          );

      final employees = List<Map<String, dynamic>>.from(
        employeeResponse,
      );

      buildAvailableYears(employees);

      // ----------------------------------------------------------
      // TOTAL EMPLOYEES FOR SELECTED MONTH
      //
      // An employee counts only if they had already joined
      // by the end of the selected month.
      //
      // Example:
      // Employee joined June 2026
      // Selecting May 2026 should NOT count them.
      // ----------------------------------------------------------

      final employeesForMonth = employees.where((employee) {
        final joiningDate = employee['joining_date']?.toString();

        if (joiningDate == null || joiningDate.isEmpty) {
          return true;
        }

        return joiningDate.compareTo(endDate) < 0;
      }).toList();

      // ----------------------------------------------------------
      // ATTENDANCE
      //
      // IMPORTANT:
      // This assumes:
      //
      // attendance
      // ├── employee_id
      // ├── work_date
      // ├── status
      // ├── check_in
      // └── check_out
      // ----------------------------------------------------------

      List<Map<String, dynamic>> attendanceRows = [];

      try {
        final attendanceResponse = await supabase
            .from('attendance')
            .select(
              'id, employee_id, work_date, '
              'check_in, check_out, status, '
              'latitude, longitude',
            )
            .gte(
              'work_date',
              startDate,
            )
            .lt(
              'work_date',
              endDate,
            )
            .order(
              'work_date',
              ascending: true,
            );

        attendanceRows = List<Map<String, dynamic>>.from(
          attendanceResponse,
        );
      } catch (e) {
        debugPrint(
          'Attendance query error: $e',
        );
      }

      // ----------------------------------------------------------
      // UNIQUE EMPLOYEES
      //
      // If an employee has multiple attendance records,
      // don't count the same person multiple times.
      // ----------------------------------------------------------

      final presentEmployeeIds = <String>{};
      final absentEmployeeIds = <String>{};

      for (final attendance in attendanceRows) {
        final employeeId = attendance['employee_id']?.toString();

        if (employeeId == null) continue;

        final status = attendance['status']?.toString().toLowerCase().trim();

        if (status == 'present' || status == 'late') {
          presentEmployeeIds.add(
            employeeId,
          );
        }

        if (status == 'absent') {
          absentEmployeeIds.add(
            employeeId,
          );
        }
      }

      // ----------------------------------------------------------
      // PRESENT / ABSENT
      // ----------------------------------------------------------

      final present = presentEmployeeIds.length;

      final absent = absentEmployeeIds.length;

      // ----------------------------------------------------------
      // ATTENDANCE RATE
      //
      // Present + Late employees / employees for selected month
      // ----------------------------------------------------------

      double calculatedAttendanceRate = 0;

      if (employeesForMonth.isNotEmpty) {
        calculatedAttendanceRate = (present / employeesForMonth.length) * 100;

        if (calculatedAttendanceRate > 100) {
          calculatedAttendanceRate = 100;
        }
      }

      // ----------------------------------------------------------
      // EMPLOYEE LOOKUP
      // ----------------------------------------------------------

      final employeeMap = <String, Map<String, dynamic>>{
        for (final employee in employees) employee['id'].toString(): employee,
      };

      // ----------------------------------------------------------
      // LEAVE REQUESTS
      //
      // We want leaves that OVERLAP the selected month.
      //
      // Example:
      //
      // Leave:
      // April 29 → May 3
      //
      // It must appear in BOTH April and May.
      // ----------------------------------------------------------

      List<Map<String, dynamic>> leaves = [];

      try {
        final leaveResponse = await supabase
            .from('leave_requests')
            .select(
              'id, employee_id, leave_type, reason, '
              'start_date, end_date, total_days, '
              'status, created_at',
            )
            .lt(
              'start_date',
              endDate,
            )
            .gte(
              'end_date',
              startDate,
            )
            .order(
              'created_at',
              ascending: false,
            );

        leaves = List<Map<String, dynamic>>.from(
          leaveResponse,
        );
      } catch (e) {
        debugPrint(
          'Leave query error: $e',
        );
      }

      // ----------------------------------------------------------
      // ENRICH LEAVE DATA WITH EMPLOYEE INFORMATION
      // ----------------------------------------------------------

      final enrichedLeaves = leaves.map((leave) {
        final employee = employeeMap[leave['employee_id']?.toString()];

        return {
          ...leave,
          'employee_name':
              employee?['full_name']?.toString() ?? 'Unknown Employee',
          'employee_email': employee?['email']?.toString() ?? '',
          'employee_department': employee?['department']?.toString() ?? '',
          'employee_designation': employee?['designation']?.toString() ?? '',
        };
      }).toList();

      // ----------------------------------------------------------
      // PENDING LEAVES
      // ----------------------------------------------------------

      final pending = enrichedLeaves.where((leave) {
        return (leave['status'] ?? '').toString().toLowerCase().trim() ==
            'pending';
      }).length;

      // ----------------------------------------------------------
      // UPDATE UI
      // ----------------------------------------------------------

      if (!mounted) return;

      setState(() {
        hrName = databaseHrName;
        hrEmail = databaseHrEmail;
        profileError = null;

        totalEmployees = employeesForMonth.length;

        presentEmployees = present;

        absentEmployees = absent;

        pendingLeaves = pending;

        attendanceRate = calculatedAttendanceRate;

        leaveRequests = enrichedLeaves;

        isLoading = false;
      });
    } catch (e) {
      debugPrint(
        'Dashboard error: $e',
      );

      if (!mounted) return;

      setState(() {
        isLoading = false;
        profileError = e.toString().replaceFirst('FormatException: ', '');
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to load dashboard data.',
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  void openHRProfile() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HRProfileScreen(hrEmail: widget.hrEmail),
      ),
    );
  }

  // ============================================================
  // CHANGE MONTH
  // ============================================================

  Future<void> changeMonth(int? month) async {
    if (month == null) return;

    setState(() {
      selectedMonth = month;
    });

    await loadDashboard();
  }

  // ============================================================
  // CHANGE YEAR
  // ============================================================

  Future<void> changeYear(int? year) async {
    if (year == null) return;

    setState(() {
      selectedYear = year;
    });

    await loadDashboard();
  }

  // ============================================================
  // LEAVE ACTIONS
  // ============================================================

  Future<void> approveLeave(int id) async {
    try {
      await supabase.from('leave_requests').update({
        'status': 'Approved',
      }).eq(
        'id',
        id,
      );

      await loadDashboard();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to approve leave.',
          ),
        ),
      );
    }
  }

  Future<void> rejectLeave(int id) async {
    try {
      await supabase.from('leave_requests').update({
        'status': 'Rejected',
      }).eq(
        'id',
        id,
      );

      await loadDashboard();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to reject leave.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // INITIAL
  // ============================================================

  String getInitial(dynamic name) {
    final value = name?.toString().trim() ?? '';

    if (value.isEmpty) {
      return '?';
    }

    return value.substring(0, 1).toUpperCase();
  }

  // ============================================================
  // STATUS COLOR
  // ============================================================

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return const Color(0xFF4ADE80);

      case 'rejected':
        return const Color(0xFFEF4444);

      default:
        return const Color(0xFFFBBF24);
    }
  }

  // ============================================================
  // KPI CARD
  // ============================================================

  Widget kpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 15,
      ),
      constraints: const BoxConstraints(minHeight: 86),
      decoration: BoxDecoration(
        color: const Color(0xFF101E32),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: 0.11,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: color,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MODULE ITEM
  // ============================================================

  Widget moduleItem({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 14,
        ),
        constraints: const BoxConstraints(minHeight: 66),
        decoration: BoxDecoration(
          color: const Color(0xFF101E32),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withValues(
                  alpha: 0.11,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: color,
                size: 19,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: Colors.white30,
              size: 17,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SECTION HEADER
  // ============================================================

  Widget sectionHeader(
    String title, {
    String? action,
    VoidCallback? onAction,
  }) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            letterSpacing: 0.1,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: 7,
                vertical: 2,
              ),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              action,
              style: const TextStyle(
                color: Color(0xFF60A5FA),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  // ============================================================
  // SIDEBAR
  // ============================================================

  Widget sidebar() {
    return Container(
      width: 224,
      color: const Color(0xFF081629),
      child: Column(
        children: [
          const SizedBox(height: 20),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              borderRadius: BorderRadius.circular(11),
              boxShadow: [
                BoxShadow(
                  color: const Color(
                    0xFF2563EB,
                  ).withValues(
                    alpha: 0.25,
                  ),
                  blurRadius: 16,
                ),
              ],
            ),
            child: const Icon(
              Icons.groups_rounded,
              color: Colors.white,
              size: 23,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'HR ADMIN',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 24),
          sidebarItem(
            Icons.dashboard_rounded,
            'Overview',
            true,
            () {},
          ),
          sidebarItem(
            Icons.people_alt_outlined,
            'Employees',
            false,
            () => Navigator.pushNamed(
              context,
              '/employees',
            ),
          ),
          sidebarItem(
            Icons.access_time_rounded,
            'Attendance',
            false,
            () => Navigator.pushNamed(
              context,
              '/attendance',
            ),
          ),
          sidebarItem(
            Icons.event_note_outlined,
            'Leave Requests',
            false,
            () => Navigator.pushNamed(
              context,
              '/leave',
            ),
          ),
          sidebarItem(
            Icons.account_balance_wallet_outlined,
            'Payroll',
            false,
            () => Navigator.pushNamed(
              context,
              '/payroll',
            ),
          ),
          sidebarItem(
            Icons.bar_chart_rounded,
            'Reports',
            false,
            () => Navigator.pushNamed(
              context,
              '/reports',
            ),
          ),
          sidebarItem(
            Icons.location_on_outlined,
            'Live Workforce',
            false,
            () => Navigator.pushNamed(
              context,
              '/map',
            ),
          ),
          sidebarItem(
            Icons.calendar_month_outlined,
            'Shift Roster',
            false,
            () => Navigator.pushNamed(
              context,
              '/roster',
            ),
          ),
          const Spacer(),
          InkWell(
            onTap: openHRProfile,
            borderRadius: BorderRadius.circular(11),
            child: Container(
              margin: const EdgeInsets.all(13),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1C34),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 31,
                    height: 31,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.person,
                      size: 17,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hrName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hrEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget sidebarItem(
    IconData icon,
    String title,
    bool selected,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 1,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
          ),
          decoration: BoxDecoration(
            color: selected
                ? const Color(
                    0xFF1557C7,
                  )
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? Colors.white
                    : const Color(
                        0xFF7F91AA,
                      ),
              ),
              const SizedBox(width: 11),
              Text(
                title,
                style: TextStyle(
                  color: selected
                      ? Colors.white
                      : const Color(
                          0xFF9AAAC0,
                        ),
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // LEAVE TABLE
  // ============================================================

  Widget leaveTable() {
    if (leaveRequests.isEmpty) {
      return Container(
        height: 90,
        decoration: BoxDecoration(
          color: const Color(0xFF0B1628),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(
              alpha: 0.06,
            ),
          ),
        ),
        child: const Center(
          child: Text(
            'No leave requests for this month',
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 13,
            ),
          ),
        ),
      );
    }

    final visibleLeaves = leaveRequests.take(6).toList();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF101E32),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(
            alpha: 0.06,
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            Container(
              height: 46,
              color: const Color(
                0xFF142943,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
              ),
              child: const Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      'EMPLOYEE',
                      style: TextStyle(
                        color: Color(
                          0xFF64748B,
                        ),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'LEAVE TYPE',
                      style: TextStyle(
                        color: Color(
                          0xFF64748B,
                        ),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'REASON',
                      style: TextStyle(
                        color: Color(
                          0xFF64748B,
                        ),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 85,
                    child: Text(
                      'STATUS',
                      style: TextStyle(
                        color: Color(
                          0xFF64748B,
                        ),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: Text(
                      'ACTION',
                      style: TextStyle(
                        color: Color(
                          0xFF64748B,
                        ),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ...visibleLeaves.map(
              (leave) {
                final status = (leave['status'] ?? 'Pending').toString();

                final color = statusColor(
                  status,
                );

                final isPending = status.toLowerCase() == 'pending';

                return Container(
                  height: 62,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withValues(
                          alpha: 0.04,
                        ),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF2563EB,
                                ).withValues(
                                  alpha: 0.13,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  getInitial(
                                    leave['employee_name'],
                                  ),
                                  style: const TextStyle(
                                    color: Color(
                                      0xFF60A5FA,
                                    ),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(
                              width: 8,
                            ),
                            Expanded(
                              child: Text(
                                leave['employee_name']?.toString() ??
                                    'Unknown Employee',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Text(
                          leave['leave_type']?.toString() ?? '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(
                              0xFFCBD5E1,
                            ),
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          leave['reason']?.toString() ?? '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(
                              0xFF94A3B8,
                            ),
                            fontSize: 11,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 85,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(
                                alpha: 0.10,
                              ),
                              borderRadius: BorderRadius.circular(
                                20,
                              ),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                color: color,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 110,
                        child: isPending
                            ? Row(
                                children: [
                                  actionButton(
                                    'Approve',
                                    const Color(
                                      0xFF10B981,
                                    ),
                                    () => approveLeave(
                                      leave['id'],
                                    ),
                                  ),
                                  const SizedBox(
                                    width: 5,
                                  ),
                                  actionButton(
                                    'Reject',
                                    const Color(
                                      0xFFEF4444,
                                    ),
                                    () => rejectLeave(
                                      leave['id'],
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                '—',
                                style: TextStyle(
                                  color: Color(
                                    0xFF475569,
                                  ),
                                  fontSize: 12,
                                ),
                              ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ACTION BUTTON
  // ============================================================

  Widget actionButton(
    String text,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 7,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: color.withValues(
            alpha: 0.10,
          ),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: color.withValues(
              alpha: 0.30,
            ),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // DATE SELECTOR
  // ============================================================

  Widget dateSelector() {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0B1628),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: Colors.white.withValues(
            alpha: 0.08,
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            size: 14,
            color: Color(0xFF60A5FA),
          ),
          const SizedBox(width: 6),
          DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: selectedMonth,
              isDense: true,
              dropdownColor: const Color(
                0xFF0B1628,
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down,
                size: 15,
                color: Color(0xFF64748B),
              ),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              items: [
                for (int month = 1; month <= 12; month++)
                  DropdownMenuItem<int>(
                    value: month,
                    child: Text(
                      monthNames[month - 1],
                    ),
                  ),
              ],
              onChanged: changeMonth,
            ),
          ),
          Container(
            width: 1,
            height: 19,
            margin: const EdgeInsets.symmetric(
              horizontal: 5,
            ),
            color: Colors.white.withValues(
              alpha: 0.08,
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: selectedYear,
              isDense: true,
              dropdownColor: const Color(
                0xFF0B1628,
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down,
                size: 15,
                color: Color(0xFF64748B),
              ),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              items: availableYears
                  .map(
                    (year) => DropdownMenuItem<int>(
                      value: year,
                      child: Text('$year'),
                    ),
                  )
                  .toList(),
              onChanged: changeYear,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MAIN UI
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor: const Color(0xFF07111F),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF3B82F6),
              ),
            )
          : profileError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.account_circle_outlined,
                          color: Color(0xFFF87171),
                          size: 48,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Unable to load the HR dashboard',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          profileError!,
                          style: const TextStyle(
                            color: Color(0xFF94A3B8),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: loadDashboard,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : Row(
                  children: [
                    sidebar(),
                    Expanded(
                      child: Column(
                        children: [
                          // ==================================================
                          // TOP BAR
                          // ==================================================

                          Container(
                            height: 76,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF071225,
                              ),
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.white.withValues(
                                    alpha: 0.06,
                                  ),
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'HR Analytics',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(
                                      height: 2,
                                    ),
                                    Text(
                                      'Overview & workforce insights',
                                      style: TextStyle(
                                        color: Color(
                                          0xFF64748B,
                                        ),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),

                                const Spacer(),

                                // MONTH + YEAR
                                dateSelector(),

                                const SizedBox(
                                  width: 7,
                                ),

                                IconButton(
                                  onPressed: loadDashboard,
                                  tooltip: 'Refresh',
                                  splashRadius: 20,
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 19,
                                    color: Color(
                                      0xFF94A3B8,
                                    ),
                                  ),
                                ),

                                const SizedBox(
                                  width: 3,
                                ),

                                IconButton(
                                  tooltip: 'My HR Profile',
                                  onPressed: openHRProfile,
                                  icon: const CircleAvatar(
                                    radius: 17,
                                    backgroundColor: Color(0xFF2563EB),
                                    child: Icon(
                                      Icons.person,
                                      color: Colors.white,
                                      size: 17,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // ==================================================
                          // CONTENT
                          // ==================================================

                          Expanded(
                            child: LayoutBuilder(
                              builder: (
                                context,
                                constraints,
                              ) {
                                return SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(
                                    28,
                                    24,
                                    28,
                                    32,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // ==================================================
                                      // KPI CARDS
                                      // ==================================================

                                      GridView.count(
                                        crossAxisCount:
                                            constraints.maxWidth > 1250
                                                ? 5
                                                : constraints.maxWidth > 850
                                                    ? 3
                                                    : 2,
                                        crossAxisSpacing: 14,
                                        mainAxisSpacing: 14,
                                        childAspectRatio:
                                            constraints.maxWidth > 1250
                                                ? 2.65
                                                : constraints.maxWidth > 850
                                                    ? 2.45
                                                    : 2.8,
                                        shrinkWrap: true,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        children: [
                                          kpiCard(
                                            title: 'Total Employees',
                                            value: totalEmployees.toString(),
                                            icon: Icons.people_alt_rounded,
                                            color: const Color(
                                              0xFF3B82F6,
                                            ),
                                          ),
                                          kpiCard(
                                            title: 'Present',
                                            value: presentEmployees.toString(),
                                            icon: Icons.check_circle_rounded,
                                            color: const Color(
                                              0xFF4ADE80,
                                            ),
                                          ),
                                          kpiCard(
                                            title: 'Absent',
                                            value: absentEmployees.toString(),
                                            icon: Icons.cancel_rounded,
                                            color: const Color(
                                              0xFFEF4444,
                                            ),
                                          ),
                                          kpiCard(
                                            title: 'Pending Leaves',
                                            value: pendingLeaves.toString(),
                                            icon: Icons.pending_actions_rounded,
                                            color: const Color(
                                              0xFFFBBF24,
                                            ),
                                          ),
                                          kpiCard(
                                            title: 'Attendance Rate',
                                            value:
                                                '${attendanceRate.toStringAsFixed(1)}%',
                                            icon: Icons.trending_up_rounded,
                                            color: const Color(
                                              0xFF06B6D4,
                                            ),
                                          ),
                                        ],
                                      ),

                                      const SizedBox(
                                        height: 18,
                                      ),

                                      // ==================================================
                                      // MODULES
                                      // ==================================================

                                      sectionHeader(
                                        'Management Modules',
                                      ),

                                      const SizedBox(
                                        height: 9,
                                      ),

                                      GridView.count(
                                        crossAxisCount:
                                            constraints.maxWidth > 1200
                                                ? 4
                                                : constraints.maxWidth > 800
                                                    ? 3
                                                    : 2,
                                        crossAxisSpacing: 14,
                                        mainAxisSpacing: 14,
                                        childAspectRatio: 3.35,
                                        shrinkWrap: true,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        children: [
                                          moduleItem(
                                            title: 'Employees',
                                            icon: Icons.people_alt_outlined,
                                            color: const Color(
                                              0xFF3B82F6,
                                            ),
                                            onTap: () => Navigator.pushNamed(
                                              context,
                                              '/employees',
                                            ),
                                          ),
                                          moduleItem(
                                            title: 'Attendance',
                                            icon: Icons.access_time_rounded,
                                            color: const Color(
                                              0xFF4ADE80,
                                            ),
                                            onTap: () => Navigator.pushNamed(
                                              context,
                                              '/attendance',
                                            ),
                                          ),
                                          moduleItem(
                                            title: 'Leave Approval',
                                            icon: Icons.event_note_outlined,
                                            color: const Color(
                                              0xFFFBBF24,
                                            ),
                                            onTap: () => Navigator.pushNamed(
                                              context,
                                              '/leave',
                                            ),
                                          ),
                                          moduleItem(
                                            title: 'Shift Roster',
                                            icon: Icons.calendar_month_outlined,
                                            color: const Color(
                                              0xFFA78BFA,
                                            ),
                                            onTap: () => Navigator.pushNamed(
                                              context,
                                              '/roster',
                                            ),
                                          ),
                                          moduleItem(
                                            title: 'Payroll',
                                            icon: Icons
                                                .account_balance_wallet_outlined,
                                            color: const Color(
                                              0xFF06B6D4,
                                            ),
                                            onTap: () => Navigator.pushNamed(
                                              context,
                                              '/payroll',
                                            ),
                                          ),
                                          moduleItem(
                                            title: 'Reports',
                                            icon: Icons.bar_chart_rounded,
                                            color: const Color(
                                              0xFFF472B6,
                                            ),
                                            onTap: () => Navigator.pushNamed(
                                              context,
                                              '/reports',
                                            ),
                                          ),
                                          moduleItem(
                                            title: 'Live Workforce',
                                            icon: Icons.location_on_outlined,
                                            color: const Color(
                                              0xFF22D3EE,
                                            ),
                                            onTap: () => Navigator.pushNamed(
                                              context,
                                              '/map',
                                            ),
                                          ),
                                          moduleItem(
                                            title: 'Settings',
                                            icon: Icons.settings_outlined,
                                            color: const Color(
                                              0xFF94A3B8,
                                            ),
                                            onTap: () {},
                                          ),
                                        ],
                                      ),

                                      const SizedBox(
                                        height: 18,
                                      ),

                                      // ==================================================
                                      // LEAVE REQUESTS
                                      // ==================================================

                                      sectionHeader(
                                        'Leave Requests',
                                        action: 'View All',
                                        onAction: () => Navigator.pushNamed(
                                          context,
                                          '/leave',
                                        ),
                                      ),

                                      const SizedBox(
                                        height: 8,
                                      ),

                                      leaveTable(),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}
