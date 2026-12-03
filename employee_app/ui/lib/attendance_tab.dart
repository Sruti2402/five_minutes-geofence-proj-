import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fl_chart/fl_chart.dart';

import 'theme.dart';

class AttendanceTab extends StatefulWidget {
  const AttendanceTab({super.key});

  @override
  State<AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<AttendanceTab> {
  final supabase = Supabase.instance.client;

  bool isLoading = true;
  bool hasError = false;

  List<Map<String, dynamic>> attendanceData = [];
  List<Map<String, dynamic>> filteredData = [];
  DateTime? minAttendanceDate;
  DateTime? maxAttendanceDate;

  String selectedStatus = "All";
  DateTime? startDate;
  DateTime? endDate;
  String selectedQuarter = "All Quarters";
  final TextEditingController searchController = TextEditingController();

  int currentPage = 1;
  int rowsPerPage = 10;

  String todayStatus = "Absent";
  String todayHours = "00h 00m";
  String todayCheckIn = "--";

  String employeeName = "Employee";

  final List<String> quarterOptions = [
    "All Quarters",
    "Q1 (Jan - Mar)",
    "Q2 (Apr - Jun)",
    "Q3 (Jul - Sep)",
    "Q4 (Oct - Dec)",
  ];
  final List<int> rowsPerPageOptions = [5, 10, 25, 50, 100];

  @override
  void initState() {
    super.initState();
    loadUserAndAttendance();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadUserAndAttendance() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final employeeId = prefs.getInt('employee_id') ?? 1;

      final userRes = await supabase
          .from('employees')
          .select('full_name')
          .eq('id', employeeId)
          .maybeSingle();

      if (userRes != null) {
        employeeName = userRes['full_name'] ?? "Employee";
      }

      final attRes = await supabase
          .from('attendance')
          .select()
          .eq('employee_id', employeeId)
          .order('work_date', ascending: false);

      setState(() {
        attendanceData = List<Map<String, dynamic>>.from(attRes);

        final dates = attendanceData
            .map((r) => DateTime.tryParse((r['work_date'] ?? '').toString()))
            .whereType<DateTime>()
            .toList()
          ..sort();

        minAttendanceDate = dates.isEmpty ? null : dates.first;
        maxAttendanceDate = dates.isEmpty ? null : dates.last;

        if (attendanceData.isNotEmpty) {
          final today = attendanceData.first;
          todayStatus = today['status'] ?? "Absent";
          todayHours = calculateHours(today['check_in'], today['check_out']);
          todayCheckIn = formatTime(today['check_in']);
        }

        isLoading = false;
        hasError = false;
      });

      applyFilters();
    } catch (e, st) {
      debugPrint('Attendance error: $e\n$st');
      setState(() {
        hasError = true;
        isLoading = false;
      });
    }
  }

  void applyFilters() {
    setState(() {
      filteredData = attendanceData.where((r) {
        final date = (r['work_date'] ?? '').toString();
        final status = (r['status'] ?? '').toString();

        final matchSearch =
            searchController.text.isEmpty ||
            date.toLowerCase().contains(searchController.text.toLowerCase());
        final matchStatus = selectedStatus == "All" || status == selectedStatus;
        final matchDateRange = matchesDateRange(date);
        final matchQuarter = matchesQuarter(date);

        return matchSearch && matchStatus && matchDateRange && matchQuarter;
      }).toList();
      currentPage = 1;
    });
  }

  bool matchesDateRange(String dateString) {
    final date = DateTime.tryParse(dateString);
    if (date == null) return false;

    final selectedDate = DateTime(date.year, date.month, date.day);

    if (startDate != null && selectedDate.isBefore(startDate!)) return false;
    if (endDate != null && selectedDate.isAfter(endDate!)) return false;

    return true;
  }

  bool matchesQuarter(String dateString) {
    if (selectedQuarter == "All Quarters") return true;

    final date = DateTime.tryParse(dateString);
    if (date == null) return false;

    final quarter = ((date.month - 1) ~/ 3) + 1;
    switch (selectedQuarter) {
      case "Q1 (Jan - Mar)":
        return quarter == 1;
      case "Q2 (Apr - Jun)":
        return quarter == 2;
      case "Q3 (Jul - Sep)":
        return quarter == 3;
      case "Q4 (Oct - Dec)":
        return quarter == 4;
      default:
        return true;
    }
  }

  Future<void> selectDateRange() async {
    if (minAttendanceDate == null || maxAttendanceDate == null) return;

    final initialRange = startDate != null &&
            endDate != null &&
            !startDate!.isBefore(minAttendanceDate!) &&
            !endDate!.isAfter(maxAttendanceDate!)
        ? DateTimeRange(start: startDate!, end: endDate!)
        : DateTimeRange(
            start: minAttendanceDate!,
            end: maxAttendanceDate!,
          );

    final picked = await showDateRangePicker(
      context: context,
      firstDate: minAttendanceDate!,
      lastDate: maxAttendanceDate!,
      initialDateRange: initialRange,
    );

    if (picked != null) {
      setState(() {
        startDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        endDate = DateTime(picked.end.year, picked.end.month, picked.end.day);
      });
      applyFilters();
    }
  }

  String get dateRangeText {
    if (startDate == null || endDate == null) return "Date Range";

    return "${_formatDate(startDate!)} - ${_formatDate(endDate!)}";
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  int get presentCount =>
      filteredData.where((e) => e['status'] == 'Present').length;
  int get lateCount => filteredData.where((e) => e['status'] == 'Late').length;
  int get leaveCount =>
      filteredData.where((e) => e['status'] == 'Leave').length;
  int get absentCount =>
      filteredData.where((e) => e['status'] == 'Absent').length;

  double get attendanceRate {
    if (filteredData.isEmpty) return 0;
    return ((presentCount + lateCount) / filteredData.length) * 100;
  }

  List<Map<String, dynamic>> get paginatedData {
    final start = (currentPage - 1) * rowsPerPage;
    final end = (start + rowsPerPage).clamp(0, filteredData.length);
    return filteredData.sublist(start, end);
  }

  int get totalPages =>
      filteredData.isEmpty ? 1 : (filteredData.length / rowsPerPage).ceil();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  )
                : hasError
                ? _buildError()
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1400),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isWide = constraints.maxWidth >= 900;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildTodayCard(),
                                const SizedBox(height: 20),
                                _buildFilterBar(isWide: isWide),
                                const SizedBox(height: 20),
                                _buildKpiGrid(isWide: isWide),
                                const SizedBox(height: 24),
                                _buildChartsRow(isWide: isWide),
                                const SizedBox(height: 24),
                                _buildTableCard(),
                                const SizedBox(height: 20),
                                _buildPagination(),
                                const SizedBox(height: 24),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 64,
      color: AppTheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _roundedAvatar('A'),
          const SizedBox(width: 12),
          const Text(
            'Employee Attendance',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          const Text(
            'Attendance Overview',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                employeeName,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Text(
                '● Online',
                style: TextStyle(color: AppTheme.success, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(width: 12),
          _roundedAvatar(
            employeeName.isNotEmpty ? employeeName[0].toUpperCase() : 'U',
          ),
        ],
      ),
    );
  }

  Widget _roundedAvatar(String label) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: const Color(0xFF1E3A8A),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildTodayCard() {
    return _glassCard(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _todayInfo(
            "Today",
            todayStatus,
            Icons.check_circle,
            AppTheme.success,
          ),
          _todayInfo(
            "Hours",
            todayHours,
            Icons.access_time,
            const Color(0xFF67E8F9),
          ),
          _todayInfo(
            "Check In",
            todayCheckIn,
            Icons.login,
            const Color(0xFFFBBF24),
          ),
        ],
      ),
    );
  }

  Widget _todayInfo(String title, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          title,
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 15.5,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterBar({bool isWide = true}) {
    if (!isWide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _searchField(),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _buildDateRangeButton(),
              _pillDropdown(
                value: selectedQuarter,
                items: quarterOptions,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => selectedQuarter = value);
                  applyFilters();
                },
              ),
              _pillDropdown(
                value: selectedStatus,
                items: const ["All", "Present", "Late", "Leave", "Absent"],
                onChanged: (v) => _updateFilter('status', v),
              ),
              _rowsPerPageDropdown(),
              _resetButton(),
            ],
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Expanded(child: _searchField()),
          const SizedBox(width: 12),
          _buildDateRangeButton(),
          const SizedBox(width: 12),
          _pillDropdown(
            value: selectedQuarter,
            items: quarterOptions,
            onChanged: (value) {
              if (value == null) return;
              setState(() => selectedQuarter = value);
              applyFilters();
            },
          ),
          const SizedBox(width: 12),
          _pillDropdown(
            value: selectedStatus,
            items: const ["All", "Present", "Late", "Leave", "Absent"],
            onChanged: (v) => _updateFilter('status', v),
          ),
          const SizedBox(width: 12),
          _rowsPerPageDropdown(),
          const SizedBox(width: 12),
          _resetButton(),
        ],
      ),
    );
  }

  Widget _buildDateRangeButton() {
    return GestureDetector(
      onTap: selectDateRange,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.calendar_month, color: AppTheme.primary, size: 18),
            const SizedBox(width: 8),
            Text(
              dateRangeText,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _updateFilter(String type, String? value) {
    if (value == null) return;
    setState(() {
      if (type == 'status') selectedStatus = value;
    });
    applyFilters();
  }

  Widget _searchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
      ),
      child: TextField(
        controller: searchController,
        style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13.5),
        onChanged: (_) => applyFilters(),
        decoration: InputDecoration(
          hintText: 'Search by date (YYYY-MM-DD)',
          hintStyle: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 13.5,
          ),
          prefixIcon: const Icon(
            Icons.search,
            color: AppTheme.primary,
            size: 20,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 12,
            horizontal: 16,
          ),
        ),
      ),
    );
  }

  Widget _rowsPerPageDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: rowsPerPage,
          dropdownColor: AppTheme.surface,
          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13.5),
          icon: const Icon(
            Icons.keyboard_arrow_down,
            color: AppTheme.textSecondary,
            size: 18,
          ),
          items: rowsPerPageOptions
              .map((i) => DropdownMenuItem(value: i, child: Text('$i')))
              .toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                rowsPerPage = val;
                currentPage = 1;
              });
            }
          },
        ),
      ),
    );
  }

  Widget _resetButton() {
    return GestureDetector(
      onTap: () {
        searchController.clear();
        setState(() {
          selectedStatus = "All";
          selectedQuarter = "All Quarters";
          startDate = null;
          endDate = null;
        });
        applyFilters();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.border),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.refresh, color: AppTheme.textPrimary, size: 16),
            SizedBox(width: 6),
            Text(
              'Reset',
              style: TextStyle(color: AppTheme.textPrimary, fontSize: 13.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pillDropdown<T>({
    required T value,
    required List<T> items,
    required ValueChanged<T?> onChanged,
    String? displayValue,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          dropdownColor: AppTheme.surface,
          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13.5),
          icon: const Icon(
            Icons.keyboard_arrow_down,
            color: AppTheme.textSecondary,
            size: 18,
          ),
          items: items
              .map(
                (i) => DropdownMenuItem(
                  value: i,
                  child: Text(
                    i == value && displayValue != null
                        ? displayValue
                        : i.toString(),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildKpiGrid({bool isWide = true}) {
    final rate = attendanceRate.round();

    Widget presentCard = _kpiCard("PRESENT", "$presentCount", false);
    Widget lateCard = _kpiCard("LATE", "$lateCount", false);
    Widget leaveCard = _kpiCard("LEAVE", "$leaveCount", false);
    Widget absentCard = _kpiCard("ABSENT", "$absentCount", false);
    Widget rateCard = _kpiCard("ATTENDANCE RATE", "$rate%", true);

    if (isWide) {
      return Row(
        children: [
          Expanded(child: SizedBox(height: 132, child: presentCard)),
          const SizedBox(width: 14),
          Expanded(child: SizedBox(height: 132, child: lateCard)),
          const SizedBox(width: 14),
          Expanded(child: SizedBox(height: 132, child: leaveCard)),
          const SizedBox(width: 14),
          Expanded(child: SizedBox(height: 132, child: absentCard)),
          const SizedBox(width: 14),
          Expanded(child: SizedBox(height: 132, child: rateCard)),
        ],
      );
    }

    return SizedBox(
      height: 125,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          presentCard,
          const SizedBox(width: 14),
          lateCard,
          const SizedBox(width: 14),
          leaveCard,
          const SizedBox(width: 14),
          absentCard,
          const SizedBox(width: 14),
          rateCard,
        ],
      ),
    );
  }

  Widget _kpiCard(String label, String value, bool isRate) {
    final rateValue = attendanceRate;

    return SizedBox(
      height: 132,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    color: isRate ? AppTheme.primary : AppTheme.textPrimary,
                    fontSize: 29,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
            if (isRate) ...[
              const SizedBox(height: 14),
              Center(
                child: SizedBox(
                  width: 190,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (rateValue / 100).clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: const Color(0xFF1E2937),
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChartsRow({bool isWide = true}) {
    if (!isWide) {
      return Column(
        children: [
          SizedBox(height: 280, child: _lineChartCard()),
          const SizedBox(height: 16),
          SizedBox(height: 280, child: _donutChartCard()),
        ],
      );
    }
    return SizedBox(
      height: 280,
      child: Row(
        children: [
          Expanded(flex: 2, child: _lineChartCard()),
          const SizedBox(width: 16),
          Expanded(flex: 1, child: _donutChartCard()),
        ],
      ),
    );
  }

  Widget _lineChartCard() => _darkCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Attendance Trend',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        Expanded(child: _buildLineChart()),
      ],
    ),
  );

  Widget _buildLineChart() {
    final pts = filteredData.take(14).toList().reversed.toList();
    if (pts.isEmpty) {
      return const Center(
        child: Text('No data', style: TextStyle(color: AppTheme.textSecondary)),
      );
    }

    List<FlSpot> spots = [];
    for (int i = 0; i < pts.length; i++) {
      final s = pts[i]['status'] ?? '';
      final y = s == 'Present'
          ? 92.0
          : s == 'Late'
          ? 78.0
          : s == 'Leave'
          ? 60.0
          : 0.0;
      spots.add(FlSpot(i.toDouble(), y));
    }

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 100,
        gridData: FlGridData(
          show: true,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: AppTheme.border, strokeWidth: 1),
          getDrawingVerticalLine: (_) =>
              FlLine(color: AppTheme.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (v, _) => Text(
                '${v.toInt()}',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (v, _) {
                final idx = v.toInt();
                if (idx < 0 || idx >= pts.length) return const SizedBox();
                final date = pts[idx]['work_date']?.toString() ?? '';
                return Text(
                  date.length >= 7 ? date.substring(5) : date,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 9,
                  ),
                );
              },
            ),
          ),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.4,
            color: AppTheme.primary,
            barWidth: 2.5,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.primary.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }

  Widget _donutChartCard() => _darkCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Status Distribution',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Expanded(child: _buildDonut()),
        _donutLegend(),
      ],
    ),
  );

  Widget _buildDonut() {
    if (filteredData.isEmpty) {
      return const Center(
        child: Text('No data', style: TextStyle(color: AppTheme.textSecondary)),
      );
    }
    return PieChart(
      PieChartData(
        sectionsSpace: 5,
        centerSpaceRadius: 48,
        sections: [
          PieChartSectionData(
            value: presentCount.toDouble(),
            color: AppTheme.success,
            radius: 30,
          ),
          PieChartSectionData(
            value: lateCount.toDouble(),
            color: const Color(0xFFF59E0B),
            radius: 30,
          ),
          PieChartSectionData(
            value: leaveCount.toDouble(),
            color: AppTheme.accent,
            radius: 30,
          ),
          PieChartSectionData(
            value: absentCount.toDouble(),
            color: AppTheme.danger,
            radius: 30,
          ),
        ],
      ),
    );
  }

  Widget _donutLegend() {
    final items = [
      _LegendItem('Present', AppTheme.success),
      _LegendItem('Late', const Color(0xFFF59E0B)),
      _LegendItem('Leave', AppTheme.accent),
      _LegendItem('Absent', AppTheme.danger),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: items
          .map(
            (l) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: l.color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  l.label,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          )
          .toList(),
    );
  }

  Widget _buildTableCard() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 520),
      child: _darkCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Attendance Records',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (filteredData.isNotEmpty)
                    Text(
                      'Showing ${(currentPage - 1) * rowsPerPage + 1}–${min(currentPage * rowsPerPage, filteredData.length)} of ${filteredData.length}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                ],
              ),
            ),
            const Divider(color: AppTheme.border, height: 1),
            if (filteredData.isEmpty)
              const SizedBox(
                height: 420,
                child: Center(
                  child: Text(
                    "No records found",
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        dividerColor: Colors.white.withValues(alpha: 0.06),
                      ),
                      child: DataTable(
                        headingRowHeight: 44,
                        dataRowMinHeight: 54,
                        dataRowMaxHeight: 54,
                        dividerThickness: 0.5,
                        columnSpacing: 28,
                        headingTextStyle: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                        dataTextStyle: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 13.5,
                        ),
                        columns: const [
                          DataColumn(label: Text('DATE')),
                          DataColumn(label: Text('CHECK IN')),
                          DataColumn(label: Text('CHECK OUT')),
                          DataColumn(label: Text('HOURS')),
                          DataColumn(label: Text('STATUS')),
                        ],
                        rows: paginatedData.map((item) {
                          return DataRow(
                            cells: [
                              DataCell(
                                Text(item['work_date']?.toString() ?? '--'),
                              ),
                              DataCell(Text(formatTime(item['check_in']))),
                              DataCell(Text(formatTime(item['check_out']))),
                              DataCell(
                                Text(
                                  calculateHours(
                                    item['check_in'],
                                    item['check_out'],
                                  ),
                                ),
                              ),
                              DataCell(
                                _statusChip(
                                  item['status']?.toString() ?? 'Absent',
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    Color textColor = AppTheme.danger;
    switch (status) {
      case 'Present':
        textColor = AppTheme.success;
        break;
      case 'Late':
        textColor = const Color(0xFFF59E0B);
        break;
      case 'Leave':
        textColor = AppTheme.accent;
        break;
    }
    return Text(
      status,
      style: TextStyle(
        color: textColor,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildPagination() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _pgArrow(
            Icons.chevron_left,
            currentPage > 1 ? () => setState(() => currentPage--) : null,
          ),
          const SizedBox(width: 8),
          ...List.generate(totalPages, (i) {
            final page = i + 1;
            final active = page == currentPage;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: GestureDetector(
                onTap: () => setState(() => currentPage = page),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: active ? AppTheme.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    border: active ? null : Border.all(color: AppTheme.border),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$page',
                    style: TextStyle(
                      color: active ? Colors.white : AppTheme.textSecondary,
                      fontSize: 14,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(width: 8),
          _pgArrow(
            Icons.chevron_right,
            currentPage < totalPages
                ? () => setState(() => currentPage++)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _pgArrow(IconData icon, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.border),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          color: onTap != null ? AppTheme.textSecondary : AppTheme.border,
          size: 20,
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: AppTheme.danger, size: 60),
          const SizedBox(height: 16),
          const Text(
            'Failed To Load Attendance',
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 17),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              minimumSize: const Size(140, 50),
            ),
            onPressed: () {
              setState(() => isLoading = true);
              loadUserAndAttendance();
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: AppTheme.glassCard,
          child: child,
        ),
      ),
    );
  }

  Widget _darkCard({required Widget child, EdgeInsets? padding}) {
    return Container(
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: child,
    );
  }

  String calculateHours(String? checkIn, String? checkOut) {
    if (checkIn == null || checkOut == null) return "--";
    try {
      final diff = DateTime.parse(checkOut).difference(DateTime.parse(checkIn));
      return "${diff.inHours}h ${diff.inMinutes % 60}m";
    } catch (_) {
      return "--";
    }
  }

  String formatTime(String? time) {
    if (time == null) return "--";
    try {
      final dt = DateTime.parse(time);
      return "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
    } catch (_) {
      return time;
    }
  }
}

class _LegendItem {
  final String label;
  final Color color;
  const _LegendItem(this.label, this.color);
}
