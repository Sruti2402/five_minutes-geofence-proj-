import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

class PayrollDashboardScreen extends StatefulWidget {
  const PayrollDashboardScreen({super.key});

  @override
  State<PayrollDashboardScreen> createState() =>
      _PayrollDashboardScreenState();
}

class _PayrollDashboardScreenState
    extends State<PayrollDashboardScreen> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> payrolls = [];
  bool loading = true;

  double totalPayroll = 0;
  double totalNetPayroll = 0;
  double totalDeductions = 0;

  int paidCount = 0;
  int pendingCount = 0;

  @override
  void initState() {
    super.initState();
    fetchPayrolls();
  }

  // ================= FETCH PAYROLL =================
  Future<void> fetchPayrolls() async {
    setState(() => loading = true);

    try {
      final response = await supabase
          .from('payroll')
          .select('''
            id,
            base_salary,
            bonus,
            deduction,
            status,
            created_at,
            employees (
              full_name,
              department
            )
          ''')
          .order('created_at', ascending: false);

      final data = List<Map<String, dynamic>>.from(response);

      double payrollSum = 0;
      double totalNetPay = 0;
      double deductionSum = 0;

      int paid = 0;
      int pending = 0;

      for (var p in data) {
        final salary = (p['base_salary'] ?? 0).toDouble();
        final bonus = (p['bonus'] ?? 0).toDouble();
        final deduction = (p['deduction'] ?? 0).toDouble();

        final status =
            (p['status'] ?? 'Pending').toString().toLowerCase();

        final netPay = salary + bonus - deduction;

        payrollSum += (salary + bonus);
        totalNetPay += netPay;
        deductionSum += deduction;

        if (status == 'paid') {
          paid++;
        } else {
          pending++;
        }
      }

      if (!mounted) return;

      setState(() {
        payrolls = data;
        totalPayroll = payrollSum;
        totalNetPayroll = totalNetPay;
        totalDeductions = deductionSum;
        paidCount = paid;
        pendingCount = pending;
        loading = false;
      });
    } catch (e) {
      setState(() => loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  // ================= STATUS COLOR =================
  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return Colors.green;
      case 'pending':
        return Colors.blue;
      case 'rejected':
        return Colors.deepPurple;
      default:
        return Colors.grey;
    }
  }

  String money(double v) => "₹${v.toStringAsFixed(0)}";

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text("Payroll Management"),
        actions: [
          IconButton(
            onPressed: fetchPayrolls,
            icon: const Icon(Icons.refresh),
          )
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: fetchPayrolls,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ================= HEADER =================
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: AppTheme.glassCard,
                      child: const Text(
                        "Payroll Dashboard",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ================= STATS =================
                    Row(
                      children: [
                        _kpi("Total", money(totalPayroll), Colors.blue),
                        _kpi("Net Payroll", money(totalNetPayroll), Colors.purple),
                        _kpi("Paid", paidCount.toString(), Colors.green),
                        _kpi("Pending", pendingCount.toString(), Colors.orange),
                        _kpi("Deduction", money(totalDeductions), Colors.red),
                      ],
                    ),

                    const SizedBox(height: 20),

                    const Text(
                      "Employee Payroll",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // ================= LIST =================
                    ...payrolls.map((p) {
                      final emp = p['employees'] ?? {};

                      final name = emp['full_name'] ?? 'Unknown';
                      final department = emp['department'] ?? '';

                      final salary = (p['base_salary'] ?? 0).toDouble();
                      final bonus = (p['bonus'] ?? 0).toDouble();
                      final deduction = (p['deduction'] ?? 0).toDouble();

                      final net = salary + bonus - deduction;

                      final status =
                          (p['status'] ?? 'Pending').toString();

                      final color = getStatusColor(status);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(16),
                        decoration: AppTheme.glassCard,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  child: Icon(Icons.person),
                                ),
                                const SizedBox(width: 12),

                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(department),
                                    ],
                                  ),
                                ),

                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    status,
                                    style: TextStyle(
                                      color: color,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                              ],
                            ),

                            const SizedBox(height: 12),

                            _row("Salary", money(salary)),
                            _row("Bonus", money(bonus)),
                            _row("Deduction", money(deduction)),

                            const Divider(),

                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "Net Pay",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  money(net),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            )
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
    );
  }

  // ================= WIDGETS =================
  Widget _kpi(String title, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(12),
        decoration: AppTheme.glassCard,
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(title),
          ],
        ),
      ),
    );
  }

  Widget _row(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title),
          Text(value),
        ],
      ),
    );
  }
}