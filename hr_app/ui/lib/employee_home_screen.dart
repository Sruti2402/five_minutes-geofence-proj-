import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

class EmployeeHomeScreen extends StatefulWidget {
  final Map<String, dynamic> employee;

  const EmployeeHomeScreen({
    super.key,
    required this.employee,
  });

  @override
  State<EmployeeHomeScreen> createState() => _EmployeeHomeScreenState();
}

class _EmployeeHomeScreenState extends State<EmployeeHomeScreen> {
  final _supabase = Supabase.instance.client;

  late final Map<String, dynamic> _employee;
  int? _employeeId;
  List<Map<String, dynamic>> _attendance = [];
  Object? _attendanceError;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _employee = Map<String, dynamic>.unmodifiable(widget.employee);
    final id = _employee['id'];
    if (id is int) {
      _employeeId = id;
    } else if (id is num) {
      _employeeId = id.toInt();
    }
    _loadAttendance();
  }

  Future<void> _loadAttendance() async {
    setState(() {
      _isLoading = true;
      _attendanceError = null;
    });

    try {
      final employeeId = _employeeId;
      if (employeeId == null) {
        throw const FormatException(
          'The employee profile has an invalid employee ID.',
        );
      }

      final attendanceResponse = await _supabase
          .from('attendance')
          .select()
          .eq('employee_id', employeeId)
          .order('work_date', ascending: false)
          .limit(10);
      final attendance = List<Map<String, dynamic>>.from(attendanceResponse);
      if (!mounted) return;
      setState(() {
        _attendance = attendance;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _attendanceError = error;
        _isLoading = false;
      });
    }
  }

  String _employeeValue(String field, {String fallback = 'Not provided'}) {
    final value = _employee[field]?.toString().trim();
    return value == null || value.isEmpty ? fallback : value;
  }

  String _attendanceDate(Map<String, dynamic> record) {
    final value =
        record['work_date']?.toString() ?? record['created_at']?.toString();
    if (value == null || value.isEmpty) return 'Date not provided';

    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/'
        '${parsed.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Employee Home'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => Navigator.of(context)
                .pushNamedAndRemoveUntil('/employee-login', (_) => false),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.account_circle_outlined,
                          size: 48,
                          color: AppTheme.accent,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Welcome, ${_employeeValue('full_name')}',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 24),
                        _ProfileDetail(
                          label: 'Employee Code',
                          value: _employeeValue('employee_code'),
                        ),
                        _ProfileDetail(
                          label: 'Email',
                          value: _employeeValue('email'),
                        ),
                        _ProfileDetail(
                          label: 'Phone',
                          value: _employeeValue('phone'),
                        ),
                        _ProfileDetail(
                          label: 'Department',
                          value: _employeeValue('department'),
                        ),
                        _ProfileDetail(
                          label: 'Designation',
                          value: _employeeValue('designation'),
                        ),
                        _ProfileDetail(
                          label: 'Status',
                          value: _employeeValue('status'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recent Attendance',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        if (_attendanceError != null)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Unable to load your attendance: '
                                '$_attendanceError',
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              TextButton(
                                onPressed: _loadAttendance,
                                child: const Text('Retry'),
                              ),
                            ],
                          )
                        else if (_attendance.isEmpty)
                          const Text('No attendance records yet.')
                        else
                          for (final record in _attendance)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.event_available_outlined,
                                color: AppTheme.accent,
                              ),
                              title: Text(
                                _attendanceDate(record),
                              ),
                              subtitle: Text(
                                'Check-in: '
                                '${record['check_in_time'] ?? '—'}'
                                '  •  Check-out: '
                                '${record['check_out_time'] ?? '—'}',
                              ),
                              trailing: Text(
                                record['status']?.toString() ?? '—',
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
}

class _ProfileDetail extends StatelessWidget {
  final String label;
  final String value;

  const _ProfileDetail({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
