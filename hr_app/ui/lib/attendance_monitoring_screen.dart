
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

class AttendanceMonitoringScreen extends StatefulWidget {
  const AttendanceMonitoringScreen({super.key});

  @override
  State<AttendanceMonitoringScreen> createState() =>
      _AttendanceMonitoringScreenState();
}

class _AttendanceMonitoringScreenState
    extends State<AttendanceMonitoringScreen> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> logs = [];
  List<Map<String, dynamic>> employees = [];
  List<Map<String, dynamic>> assignments = [];
  List<Map<String, dynamic>> shifts = [];

  bool loading = true;
  bool showAllRecords = false;
  String? errorMessage;

  DateTime selectedDate = DateTime.now();

  Future<List<Map<String, dynamic>>> fetchAll(String table) async {
    const batchSize = 1000;
    int offset = 0;
    final List<Map<String, dynamic>> result = [];

    while (true) {
      final response = await supabase
          .from(table)
          .select()
          .range(offset, offset + batchSize - 1);

      final batch = List<Map<String, dynamic>>.from(response);
      result.addAll(batch);

      if (batch.length < batchSize) break;
      offset += batchSize;
    }

    return result;
  }

  @override
  void initState() {
    super.initState();
    loadAttendance();
  }

  Future<void> loadAttendance() async {
    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      // Fetch attendance and employees independently.
      final results = await Future.wait([
        fetchAll('attendance'),
        fetchAll('employees'),
      ]);

      final attendanceRows = results[0];
      final employeeRows = results[1];

      // Shift data is used to calculate late arrivals.
      List<Map<String, dynamic>> assignmentRows = [];
      List<Map<String, dynamic>> shiftRows = [];

      try {
        final shiftResults = await Future.wait([
          fetchAll('shift_assignments'),
          fetchAll('shifts'),
        ]);

        assignmentRows = shiftResults[0];
        shiftRows = shiftResults[1];
      } catch (e) {
        debugPrint('Shift information unavailable: $e');
      }

      if (!mounted) return;

      setState(() {
        logs = attendanceRows;
        employees = employeeRows;
        assignments = assignmentRows;
        shifts = shiftRows;
        loading = false;
      });
    } catch (e) {
      debugPrint('Attendance Error: $e');

      if (!mounted) return;

      setState(() {
        errorMessage = e.toString();
        loading = false;
      });
    }
  }

  DateTime dateOnly(dynamic value) {
    final date = DateTime.parse(value.toString());
    return DateTime(date.year, date.month, date.day);
  }

  String dateKey(DateTime date) {
    final d = dateOnly(date.toIso8601String());

    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String formatTime(dynamic value) {
    if (value == null) return '--';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return '--';

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  String formatDate(dynamic value) {
    if (value == null) return '--';

    final date = dateOnly(value);
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Map<String, dynamic>? employeeFor(dynamic employeeId) {
    for (final employee in employees) {
      if (employee['id'].toString() == employeeId.toString()) {
        return employee;
      }
    }
    return null;
  }

  Map<String, dynamic>? assignmentFor(
    dynamic employeeId,
    dynamic workDate,
  ) {
    for (final assignment in assignments) {
      if (assignment['employee_id'].toString() ==
              employeeId.toString() &&
          dateKey(dateOnly(assignment['work_date'])) ==
              dateKey(dateOnly(workDate))) {
        return assignment;
      }
    }

    return null;
  }

  Map<String, dynamic>? shiftFor(dynamic shiftId) {
    for (final shift in shifts) {
      if (shift['id'].toString() == shiftId.toString()) {
        return shift;
      }
    }

    return null;
  }

  bool isLate(Map<String, dynamic> record) {
    final checkIn = DateTime.tryParse(
      record['check_in']?.toString() ?? '',
    );

    if (checkIn == null) return false;

    final assignment = assignmentFor(
      record['employee_id'],
      record['work_date'],
    );

    // If no shift is assigned, retain the stored attendance status.
    if (assignment == null) {
      return record['status']
              ?.toString()
              .trim()
              .toLowerCase() ==
          'late';
    }

    final shift = shiftFor(assignment['shift_id']);
    final startTime = shift?['start_time']?.toString();

    if (startTime == null) {
      return record['status']
              ?.toString()
              .trim()
              .toLowerCase() ==
          'late';
    }

    final parts = startTime.split(':');
    if (parts.length < 2) return false;

    final workDate = dateOnly(record['work_date']);

    final shiftStart = DateTime(
      workDate.year,
      workDate.month,
      workDate.day,
      int.parse(parts[0]),
      int.parse(parts[1]),
    );

    return checkIn.isAfter(
      shiftStart.add(const Duration(minutes: 5)),
    );
  }

  String attendanceStatus(Map<String, dynamic> record) {
    final storedStatus = record['status']
        ?.toString()
        .trim()
        .toLowerCase() ?? '';

    if (storedStatus == 'absent') return 'Absent';
    if (storedStatus == 'wfh') return 'WFH';

    if (record['check_in'] == null) {
      return storedStatus.isEmpty
          ? 'Not checked in'
          : storedStatus.toUpperCase();
    }

    if (isLate(record)) return 'Late';

    return 'Present';
  }

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return AppTheme.success;
      case 'late':
        return AppTheme.warning;
      case 'absent':
        return AppTheme.danger;
      case 'wfh':
        return AppTheme.secondary;
      default:
        return AppTheme.textSecondary;
    }
  }

  List<Map<String, dynamic>> get visibleLogs {
    final result = logs.where((record) {
      if (showAllRecords) return true;

      return dateKey(dateOnly(record['work_date'])) ==
          dateKey(selectedDate);
    }).toList();

    result.sort((a, b) {
      final first = DateTime.tryParse(
        a['work_date']?.toString() ?? '',
      );
      final second = DateTime.tryParse(
        b['work_date']?.toString() ?? '',
      );

      return (second ?? DateTime(2000))
          .compareTo(first ?? DateTime(2000));
    });

    return result;
  }

  int countStatus(String status) {
    return visibleLogs.where((record) {
      return attendanceStatus(record).toLowerCase() ==
          status.toLowerCase();
    }).length;
  }

  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: AppTheme.darkTheme,
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        selectedDate = picked;
        showAllRecords = false;
      });
    }
  }

  Widget summaryCard(String title, int value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 10),
          Text(
            '$value',
            style: TextStyle(
              color: color,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget attendanceTile(Map<String, dynamic> record) {
    final employee = employeeFor(record['employee_id']);

    final name = employee?['full_name']?.toString() ??
        'Employee #${record['employee_id']}';

    final department =
        employee?['department']?.toString() ?? 'No department';

    final status = attendanceStatus(record);
    final color = statusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: color.withValues(alpha: 0.13),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$department  •  ${formatDate(record['work_date'])}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 12,
                  children: [
                    Text(
                      'In: ${formatTime(record['check_in'])}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                    Text(
                      'Out: ${formatTime(record['check_out'])}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              status,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 850 ? 4 : 2;

        return RefreshIndicator(
          color: AppTheme.accent,
          backgroundColor: AppTheme.surface,
          onRefresh: loadAttendance,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Attendance Monitoring',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: loadAttendance,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.accent,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 5),

              const Text(
                'Daily workforce attendance and check-in activity',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                ),
              ),

              const SizedBox(height: 19),

              GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 9,
                mainAxisSpacing: 9,
                childAspectRatio: 1.65,
                children: [
                  summaryCard(
                    'Present',
                    countStatus('Present'),
                    AppTheme.success,
                    Icons.check_circle_outline,
                  ),
                  summaryCard(
                    'Late',
                    countStatus('Late'),
                    AppTheme.warning,
                    Icons.access_time,
                  ),
                  summaryCard(
                    'Absent',
                    countStatus('Absent'),
                    AppTheme.danger,
                    Icons.person_off_outlined,
                  ),
                  summaryCard(
                    'WFH',
                    countStatus('WFH'),
                    AppTheme.secondary,
                    Icons.home_work_outlined,
                  ),
                ],
              ),

              const SizedBox(height: 22),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      showAllRecords
                          ? 'All attendance records'
                          : 'Attendance for ${dateKey(selectedDate)}',
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: pickDate,
                    child: const Row(
                      children: [
                        Icon(Icons.calendar_month, size: 15),
                        SizedBox(width: 5),
                        Text('Date'),
                      ],
                    ),
                  ),
                ],
              ),

              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Today'),
                    selected: !showAllRecords &&
                        dateKey(selectedDate) ==
                            dateKey(DateTime.now()),
                    onSelected: (_) {
                      setState(() {
                        showAllRecords = false;
                        selectedDate = DateTime.now();
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('All records'),
                    selected: showAllRecords,
                    onSelected: (_) {
                      setState(() => showAllRecords = true);
                    },
                  ),
                  const Spacer(),
                  Text(
                    '${visibleLogs.length} records',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 13),

              if (visibleLogs.isEmpty)
                Container(
                  padding: const EdgeInsets.all(25),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.event_busy_outlined,
                        color: AppTheme.textSecondary,
                        size: 30,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No attendance records found',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Try another date or view all records.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...visibleLogs.map(attendanceTile),

              const SizedBox(height: 12),

              Text(
                'Showing ${visibleLogs.length} of ${logs.length} attendance records',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Attendance Monitoring'),
        actions: [
          IconButton(
            onPressed: loadAttendance,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppTheme.accent,
              ),
            )
          : errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppTheme.danger,
                          size: 35,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Unable to load attendance',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 15),
                        ElevatedButton(
                          onPressed: loadAttendance,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : buildContent(),
    );
  }
}
