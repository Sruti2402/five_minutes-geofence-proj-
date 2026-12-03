
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Change this import to the same AppTheme import path used by your
// other working HR screens, if necessary.
import '../../theme.dart';

class ReportsAnalyticsScreen extends StatefulWidget {
  const ReportsAnalyticsScreen({super.key});

  @override
  State<ReportsAnalyticsScreen> createState() =>
      _ReportsAnalyticsScreenState();
}

class _ReportsAnalyticsScreenState extends State<ReportsAnalyticsScreen> {
  final supabase = Supabase.instance.client;

  bool isLoading = true;
  String? errorMessage;

  List<Map<String, dynamic>> employees = [];
  List<Map<String, dynamic>> attendance = [];
  List<Map<String, dynamic>> leaves = [];
  List<Map<String, dynamic>> assignments = [];
  List<Map<String, dynamic>> shifts = [];

  DateTime selectedMonth = DateTime.now();

  @override
  void initState() {
    super.initState();
    loadReports();
  }

  Future<List<Map<String, dynamic>>> fetchAll(String table) async {
    const batchSize = 1000;
    int offset = 0;
    final List<Map<String, dynamic>> rows = [];

    while (true) {
      final response = await supabase
          .from(table)
          .select()
          .range(offset, offset + batchSize - 1);

      final batch = List<Map<String, dynamic>>.from(response);
      rows.addAll(batch);

      if (batch.length < batchSize) break;
      offset += batchSize;
    }

    return rows;
  }

  Future<void> loadReports() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final result = await Future.wait([
        fetchAll('employees'),
        fetchAll('attendance'),
        fetchAll('leave_requests'),
        fetchAll('shift_assignments'),
        fetchAll('shifts'),
      ]);

      if (!mounted) return;

      final loadedAttendance = result[1];
      // If the device's current month has no attendance, open the latest
      // month that actually has records instead of showing an empty report.
      DateTime? latestWorkDate;
      for (final row in loadedAttendance) {
        final value = row['work_date'];
        if (value == null) continue;
        final parsed = DateTime.tryParse(value.toString());
        if (parsed != null &&
            (latestWorkDate == null || parsed.isAfter(latestWorkDate))) {
          latestWorkDate = parsed;
        }
      }

      setState(() {
        employees = result[0];
        attendance = loadedAttendance;
        leaves = result[2];
        assignments = result[3];
        shifts = result[4];
        if (latestWorkDate != null &&
            !loadedAttendance.any((row) => inMonth(row['work_date'], DateTime.now()))) {
          selectedMonth = DateTime(latestWorkDate.year, latestWorkDate.month);
        }
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = e.toString();
        isLoading = false;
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

  bool inMonth(dynamic value, DateTime month) {
    if (value == null) return false;
    final date = dateOnly(value);
    return date.year == month.year && date.month == month.month;
  }

  bool inSelectedMonth(dynamic value) => inMonth(value, selectedMonth);

  String statusOf(Map<String, dynamic> record) =>
      (record['status'] ?? '').toString().trim().toLowerCase();

  DateTime? parseTime(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  Map<String, dynamic>? findShift(dynamic shiftId) {
    for (final shift in shifts) {
      if (shift['id'].toString() == shiftId.toString()) {
        return shift;
      }
    }
    return null;
  }

  Map<String, dynamic>? findAssignment(
    dynamic employeeId,
    dynamic workDate,
  ) {
    final key = dateKey(dateOnly(workDate));

    for (final assignment in assignments) {
      if (assignment['employee_id'].toString() ==
              employeeId.toString() &&
          dateKey(dateOnly(assignment['work_date'])) == key) {
        return assignment;
      }
    }
    return null;
  }

  DateTime? scheduledStart(Map<String, dynamic> record) {
    final assignment = findAssignment(
      record['employee_id'],
      record['work_date'],
    );

    if (assignment == null) return null;

    final shift = findShift(assignment['shift_id']);
    if (shift == null || shift['start_time'] == null) return null;

    final date = dateOnly(record['work_date']);
    final parts = shift['start_time'].toString().split(':');

    if (parts.length < 2) return null;

    return DateTime(
      date.year,
      date.month,
      date.day,
      int.parse(parts[0]),
      int.parse(parts[1]),
    );
  }

  bool isLate(Map<String, dynamic> record) {
    final checkIn = parseTime(record['check_in']);
    if (checkIn == null) return false;

    final start = scheduledStart(record);

    // Fall back to the stored status if no shift assignment exists.
    if (start == null) {
      return statusOf(record) == 'late';
    }

    return checkIn.isAfter(start.add(const Duration(minutes: 5)));
  }

  bool isAttended(Map<String, dynamic> record) {
    return record['check_in'] != null &&
        statusOf(record) != 'absent';
  }

  List<Map<String, dynamic>> get monthlyRecords =>
      attendance.where((r) => inSelectedMonth(r['work_date'])).toList();

  void debugMonthlyData() {
    debugPrint('========== MONTHLY DEBUG ==========');
    debugPrint('Selected month: $monthLabel');
    debugPrint('Total records loaded: ${attendance.length}');
    debugPrint('Filtered monthly records: ${monthlyRecords.length}');
    debugPrint('Present: $monthlyPresent');
    debugPrint('Late: $monthlyLate');
    debugPrint('Absent: $monthlyAbsent');
    debugPrint('Working hours: $workingHours');
    debugPrint('===================================');
  }

  List<Map<String, dynamic>> get todayRecords {
    final today = dateKey(DateTime.now());
    return attendance.where((r) {
      return dateKey(dateOnly(r['work_date'])) == today;
    }).toList();
  }

  int get pendingLeaves => leaves.where((r) =>
      (r['status'] ?? '').toString().trim().toLowerCase() == 'pending').length;

  int get todayPresent =>
      todayRecords.where((r) => isAttended(r) && !isLate(r)).length;

  int get todayLate =>
      todayRecords.where((r) => isAttended(r) && isLate(r)).length;

  int get todayAbsent => todayRecords.where((r) =>
      statusOf(r) == 'absent').length;

  int get monthlyPresent => monthlyRecords.where((r) =>
      isAttended(r) && !isLate(r) && statusOf(r) != 'wfh').length;

  int get monthlyLate => monthlyRecords.where((r) =>
      isAttended(r) && isLate(r)).length;

  int get monthlyAbsent => monthlyRecords.where((r) =>
      statusOf(r) == 'absent').length;

  int get monthlyWfh => monthlyRecords.where((r) =>
      statusOf(r) == 'wfh').length;

  int get monthlyAttended =>
      monthlyPresent + monthlyLate + monthlyWfh;

  // attendance has a UNIQUE(employee_id, work_date) constraint, so each
  // row represents one employee's recorded workday.
  int get monthlyScheduled => monthlyRecords.length;

  double? get attendanceRate {
    if (monthlyScheduled == 0) return null;
    return (monthlyAttended / monthlyScheduled * 100).clamp(0, 100);
  }

  double get workingHours {
    double minutes = 0;

    for (final record in monthlyRecords) {
      final start = parseTime(record['check_in']);
      final end = parseTime(record['check_out']);

      if (start == null || end == null) continue;

      final difference = end.difference(start).inMinutes;

      if (difference > 0 && difference <= 1440) {
        minutes += difference;
      }
    }

    return minutes / 60;
  }

  Map<String, int> get departmentCounts {
    final Map<String, int> result = {};

    for (final employee in employees) {
      final name = (employee['department'] ?? 'Unassigned').toString();
      result[name] = (result[name] ?? 0) + 1;
    }

    return result;
  }

  String get monthLabel {
    const names = [
      'January', 'February', 'March', 'April',
      'May', 'June', 'July', 'August',
      'September', 'October', 'November', 'December'
    ];
    return '${names[selectedMonth.month - 1]} ${selectedMonth.year}';
  }

  Future<void> changeMonth() async {
    final value = await showDatePicker(
      context: context,
      initialDate: selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Select a month',
    );

    if (value != null) {
      setState(() {
        selectedMonth = DateTime(value.year, value.month);
      });

      debugMonthlyData();
    }
  }

  // ---------------------------------------------------------
  // COMPACT THEME-BASED UI
  // ---------------------------------------------------------

  Widget sectionHeading(String title, {String? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
  }

  Widget metricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 17),
              ),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget panel({required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppTheme.border),
      ),
      child: child,
    );
  }

  Widget monthSelector() {
    return InkWell(
      onTap: changeMonth,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_month_outlined,
              size: 15,
              color: AppTheme.accent,
            ),
            const SizedBox(width: 7),
            Text(
              monthLabel,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down,
              color: AppTheme.textSecondary,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget attendancePanel() {
    final rate = attendanceRate;

    return panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Attendance rate',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                rate == null ? 'N/A' : '${rate.toStringAsFixed(1)}%',
                style: const TextStyle(
                  color: AppTheme.accent,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: rate == null ? 0 : rate / 100,
              minHeight: 7,
              backgroundColor: AppTheme.card,
              valueColor:
                  const AlwaysStoppedAnimation(AppTheme.secondary),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            rate == null
                ? 'No recorded workdays for this month.'
                : '$monthlyAttended attended out of $monthlyScheduled recorded employee-days',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget departmentPanel() {
    final entries = departmentCounts.entries.toList();

    if (entries.isEmpty) {
      return panel(
        child: const Text(
          'No department data available.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
        ),
      );
    }

    return panel(
      child: Column(
        children: entries.map((entry) {
          final fraction = employees.isEmpty
              ? 0.0
              : entry.value / employees.length;

          return Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.key,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    Text(
                      '${entry.value}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 5,
                    backgroundColor: AppTheme.card,
                    valueColor: const AlwaysStoppedAnimation(
                      AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget monthlyBreakdown() {
    return panel(
      child: Column(
        children: [
          _breakdownRow('Present', monthlyPresent, AppTheme.success),
          const SizedBox(height: 13),
          _breakdownRow('Late arrivals', monthlyLate, AppTheme.warning),
          const SizedBox(height: 13),
          _breakdownRow('Absent', monthlyAbsent, AppTheme.danger),
        ],
      ),
    );
  }

  Widget _breakdownRow(String label, int count, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
            ),
          ),
        ),
        Text(
          '$count',
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget buildDashboard() {
    return RefreshIndicator(
      color: AppTheme.accent,
      backgroundColor: AppTheme.surface,
      onRefresh: loadReports,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final columns = wide ? 4 : 2;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            children: [
              // HEADER
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reports & Analytics',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Workforce performance overview',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh reports',
                    onPressed: loadReports,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.accent,
                      size: 21,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 23),

              sectionHeading('Workforce overview'),

              GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: wide ? 2.0 : 1.55,
                children: [
                  metricCard(
                    title: 'Total employees',
                    value: '${employees.length}',
                    icon: Icons.groups_outlined,
                    color: AppTheme.primary,
                  ),
                  metricCard(
                    title: 'Pending leaves',
                    value: '$pendingLeaves',
                    icon: Icons.pending_actions_outlined,
                    color: AppTheme.warning,
                  ),
                  metricCard(
                    title: 'Present today',
                    value: '${todayPresent + todayLate}',
                    icon: Icons.check_circle_outline,
                    color: AppTheme.success,
                  ),
                  metricCard(
                    title: 'Late today',
                    value: '$todayLate',
                    icon: Icons.schedule_rounded,
                    color: AppTheme.warning,
                  ),
                  metricCard(
                    title: 'Attendance records',
                    value: '${attendance.length}',
                    icon: Icons.receipt_long_outlined,
                    color: AppTheme.secondary,
                  ),
                ],
              ),

              const SizedBox(height: 23),

              sectionHeading(
                "Today's attendance",
                trailing: dateKey(DateTime.now()),
              ),

              GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: wide ? 2.0 : 1.55,
                children: [
                  metricCard(
                    title: 'Present',
                    value: '$todayPresent',
                    icon: Icons.verified_outlined,
                    color: AppTheme.success,
                  ),
                  metricCard(
                    title: 'Late arrivals',
                    value: '$todayLate',
                    icon: Icons.access_time_rounded,
                    color: AppTheme.warning,
                  ),
                  metricCard(
                    title: 'Absent',
                    value: '$todayAbsent',
                    icon: Icons.person_off_outlined,
                    color: AppTheme.danger,
                  ),
                  metricCard(
                    title: 'Total attended',
                    value: '${todayPresent + todayLate}',
                    icon: Icons.fact_check_outlined,
                    color: AppTheme.secondary,
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // MONTHLY REPORT
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Monthly performance',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  monthSelector(),
                ],
              ),

              const SizedBox(height: 5),
              Text(
                '${attendance.length} attendance records loaded • ${employees.length} employees',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 11),

              attendancePanel(),

              const SizedBox(height: 12),

              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: monthlyBreakdown()),
                    const SizedBox(width: 12),
                    Expanded(
                      child: panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Working hours',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${workingHours.toStringAsFixed(1)} hrs',
                              style: const TextStyle(
                                color: AppTheme.accent,
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'Total recorded hours',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              else ...[
                monthlyBreakdown(),
                const SizedBox(height: 12),
                panel(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.hourglass_bottom_rounded,
                        color: AppTheme.secondary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Total working hours',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Text(
                        '${workingHours.toStringAsFixed(1)} hrs',
                        style: const TextStyle(
                          color: AppTheme.accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 23),

              sectionHeading('Department distribution'),

              departmentPanel(),

              const SizedBox(height: 16),

              // EXPLANATION
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.16),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: AppTheme.accent,
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Attendance figures are calculated from the loaded attendance records. '
                        'The monthly rate uses recorded employee-days as its denominator. '
                        'Late arrivals use a five-minute grace period against the assigned shift, '
                        'or the stored status when no assignment is available.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppTheme.accent,
                ),
              )
            : errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: AppTheme.danger,
                            size: 35,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Unable to load reports',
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
                            onPressed: loadReports,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : buildDashboard(),
      ),
    );
  }
}
