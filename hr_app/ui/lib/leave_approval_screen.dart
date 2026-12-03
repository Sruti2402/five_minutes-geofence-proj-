import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

class LeaveApprovalScreen extends StatefulWidget {
  const LeaveApprovalScreen({super.key});

  @override
  State<LeaveApprovalScreen> createState() => _LeaveApprovalScreenState();
}

class _LeaveApprovalScreenState extends State<LeaveApprovalScreen> {
  List<Map<String, dynamic>> leaves = [];
  bool loading = true;
  int _loadGeneration = 0;
  final Set<int> _updatingLeaveIds = <int>{};

  final supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    load();
  }

  // ================= LOAD DATA =================

  Future<void> load() async {
    if (!mounted) return;

    final generation = ++_loadGeneration;
    setState(() => loading = true);

    try {
      final balanceResponse = await supabase
          .from('employee_leave_balances')
          .select('employee_id, leave_target, leave_used, leave_remaining');

      final balances = <int, Map<String, dynamic>>{
        for (final row in List<Map<String, dynamic>>.from(balanceResponse))
          if (row['employee_id'] is num)
            (row['employee_id'] as num).toInt(): row,
      };

      final res = await supabase.from('leave_requests').select('''
            id,
            employee_id,
            leave_type,
            reason,
            start_date,
            end_date,
            total_days,
            status,
            created_at,
            employees (
              full_name,
              department
            )
          ''').order('created_at', ascending: false);

      if (!mounted || generation != _loadGeneration) return;

      final loadedLeaves = List<Map<String, dynamic>>.from(res).map((leave) {
        final employeeId = leave['employee_id'];
        final balance = employeeId is num ? balances[employeeId.toInt()] : null;

        return {
          ...leave,
          'leave_balance': balance,
        };
      }).toList();

      setState(() {
        leaves = loadedLeaves;
        loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;

      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  // ================= UPDATE STATUS =================

  Future<void> update(int id, String status) async {
    if (_updatingLeaveIds.contains(id)) return;

    setState(() => _updatingLeaveIds.add(id));

    try {
      await supabase
          .from('leave_requests')
          .update({'status': status}).eq('id', id);

      await load();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Leave $status")),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message.toLowerCase().contains('annual leave')
                ? 'Cannot approve this request: the employee does not have enough annual leave balance.'
                : 'Unable to update leave: ${e.message}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Unable to update leave: $e")),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingLeaveIds.remove(id));
      }
    }
  }

  String formatDate(dynamic value) {
    if (value == null) return 'Not provided';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return value.toString();

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  // ================= STATUS COLOR =================

  Color getColor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'approved':
        return const Color.fromARGB(255, 51, 76, 94);
      case 'rejected':
        return const Color.fromARGB(255, 19, 49, 75);
      default:
        return Colors.orange;
    }
  }

  Map<String, dynamic> getEmployee(Map<String, dynamic> leave) {
    final employee = leave['employees'];
    return employee is Map<String, dynamic>
        ? employee
        : const <String, dynamic>{};
  }

  Widget _balanceItem(String label, dynamic value) {
    final days = value is num ? value.toInt() : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$days days',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text("Leave Approvals"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: load,
          ),
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : leaves.isEmpty
              ? const Center(
                  child: Text(
                    "No Leave Requests Found",
                    style: TextStyle(fontSize: 16),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: leaves.length,
                    itemBuilder: (context, index) {
                      final leave = leaves[index];

                      final employee = getEmployee(leave);
                      final balance = leave['leave_balance'];

                      final status =
                          (leave['status'] ?? 'Pending').toString().trim();

                      final color = getColor(status);
                      final id = leave['id'];
                      final isUpdating =
                          id is int && _updatingLeaveIds.contains(id);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: AppTheme.glassCard,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ================= EMPLOYEE =================

                            Text(
                              employee['full_name'] ?? 'Unknown Employee',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 4),

                            Text(
                              employee['department'] ?? '',
                              style: const TextStyle(
                                color: Colors.white70,
                              ),
                            ),

                            const Divider(height: 24),

                            // ================= LEAVE INFO =================

                            Text(
                              "Leave Type: ${leave['leave_type'] ?? ''}",
                            ),

                            const SizedBox(height: 6),

                            Text(
                              "Dates: ${formatDate(leave['start_date'])} - ${formatDate(leave['end_date'])}",
                            ),

                            const SizedBox(height: 6),

                            Text(
                              "Requested Days: ${leave['total_days'] ?? 'Not provided'}",
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),

                            const SizedBox(height: 6),

                            Text(
                              "Reason: ${leave['reason'] ?? ''}",
                            ),

                            if (balance is Map<String, dynamic>) ...[
                              const Divider(height: 24),
                              const Text(
                                'Annual Leave Balance',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _balanceItem(
                                    'Entitled',
                                    balance['leave_target'],
                                  ),
                                  _balanceItem(
                                    'Taken',
                                    balance['leave_used'],
                                  ),
                                  _balanceItem(
                                    'Remaining',
                                    balance['leave_remaining'],
                                  ),
                                ],
                              ),
                            ],

                            const SizedBox(height: 12),

                            // ================= STATUS =================

                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(
                                  alpha: 0.15,
                                ),
                                borderRadius: BorderRadius.circular(
                                  20,
                                ),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // ================= ACTIONS =================

                            if (status.trim().toLowerCase() == 'pending')
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color.fromARGB(
                                            255, 76, 129, 175),
                                      ),
                                      onPressed: id is int && !isUpdating
                                          ? () => update(id, 'Approved')
                                          : null,
                                      child: const Text(
                                        "Approve",
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color.fromARGB(
                                            255, 44, 55, 91),
                                      ),
                                      onPressed: id is int && !isUpdating
                                          ? () => update(id, 'Rejected')
                                          : null,
                                      child: const Text(
                                        "Reject",
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
