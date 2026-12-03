// payroll_tab.dart

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PayrollTab extends StatefulWidget {
  const PayrollTab({super.key});

  @override
  State<PayrollTab> createState() => _PayrollTabState();
}

class _PayrollTabState extends State<PayrollTab> {
  final supabase = Supabase.instance.client;

  bool isLoading = true;

  List<dynamic> payrollHistory = [];

  Map<String, dynamic>? latestPayroll;

  @override
  void initState() {
    super.initState();
    loadPayrollData();
  }

  // ===================================
  // LOAD PAYROLL DATA
  // ===================================

  Future<void> loadPayrollData() async {
  try {
    final user = supabase.auth.currentUser;

    if (user == null) {
      setState(() {
        isLoading = false;
      });
      return;
    }

    final employee = await supabase
        .from('employees')
        .select('id')
        .eq('email', user.email!)
        .single();

    final employeeId = employee['id'];

    final response = await supabase
        .from('payroll')
        .select()
        .eq('employee_id', employeeId)
        .order(
          'payment_date',
          ascending: false,
        );

    setState(() {
      payrollHistory = response;

      if (response.isNotEmpty) {
        latestPayroll = response.first;
      }

      isLoading = false;
    });
  } catch (e) {
    debugPrint("PAYROLL ERROR: $e");

    setState(() {
      isLoading = false;
    });
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : Stack(
              children: [
                // BACKGROUND
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF050B18),
                        Color(0xFF091428),
                        Color(0xFF050B18),
                      ],
                    ),
                  ),
                ),

                // TOP GLOW
                Positioned(
                  top: -120,
                  left: -80,
                  child: glowCircle(
                    260,
                    Colors.blueAccent.withValues(alpha: 0.15),
                  ),
                ),

                // BOTTOM GLOW
                Positioned(
                  bottom: -140,
                  right: -100,
                  child: glowCircle(
                    300,
                    Colors.cyan.withValues(alpha: 0.12),
                  ),
                ),

                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // HEADER
                        const Text(
                          "Payroll",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          "Manage your salary & payment history",
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 14,
                          ),
                        ),

                        const SizedBox(height: 30),

                        // CURRENT SALARY CARD
                        glassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 62,
                                    height: 62,
                                    decoration: BoxDecoration(
                                      borderRadius:
                                          BorderRadius.circular(20),
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF3B82F6),
                                          Color(0xFF06B6D4),
                                        ],
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.account_balance_wallet,
                                      color: Colors.white,
                                      size: 32,
                                    ),
                                  ),

                                  const SizedBox(width: 18),

                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Current Salary",
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.6,
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 6),

                                      Text(
                                        "₹${latestPayroll?['basic_salary'] ?? 0}",
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 30,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),

                              const SizedBox(height: 24),

                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  salaryInfo(
                                    title: "Bonus",
                                    value: "₹${latestPayroll?['bonus'] ?? 0}",
                                  ),

                                  salaryInfo(
                                    title: "Tax",
                                    value: "₹${latestPayroll?['deductions'] ?? 0}",
                                  ),

                                  salaryInfo(
                                    title: "Net",
                                    value: "₹${latestPayroll?['net_salary'] ?? 0}",
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 30),

                        // HISTORY TITLE
                        const Text(
                          "Salary History",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 18),

                        // HISTORY LIST
                        Expanded(
                          child: payrollHistory.isEmpty
                              ? const Center(
                                  child: Text(
                                    "No payroll history found",
                                    style: TextStyle(
                                      color: Colors.white70,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: payrollHistory.length,
                                  itemBuilder: (context, index) {
                                    final item =
                                        payrollHistory[index];

                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(
                                        bottom: 18,
                                      ),
                                      child: glassCard(
                                        child: Row(
                                          children: [
                                            // ICON
                                            Container(
                                              width: 58,
                                              height: 58,
                                              decoration:
                                                  BoxDecoration(
                                                borderRadius:
                                                    BorderRadius
                                                        .circular(
                                                  18,
                                                ),
                                                color: Colors
                                                    .cyanAccent
                                                    .withValues(
                                                  alpha: 0.12,
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.payments,
                                                color:
                                                    Colors.cyanAccent,
                                                size: 30,
                                              ),
                                            ),

                                            const SizedBox(
                                              width: 18,
                                            ),

                                            // DETAILS
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment
                                                        .start,
                                                children: [
                                                  Text(
                                                    item['payment_date']?.toString() ??
                                                      '--',
                                                    style:
                                                        const TextStyle(
                                                      color:
                                                          Colors.white,
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight
                                                              .bold,
                                                    ),
                                                  ),

                                                  const SizedBox(
                                                    height: 8,
                                                  ),

                                                  Text(
                                                    "Processed on ${item['payment_date'] ?? '--'}",
                                                    style: TextStyle(
                                                      color: Colors
                                                          .white
                                                          .withValues(
                                                        alpha: 0.55,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),

                                            // SALARY + STATUS
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment
                                                      .end,
                                              children: [
                                                    Text(
                                                      "₹${item['net_salary'] ?? 0}",
                                                      style:
                                                          const TextStyle(
                                                        color:
                                                            Colors.white,
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight
                                                                .bold,
                                                      ),
                                                    ),

                                                const SizedBox(
                                                  height: 10,
                                                ),

                                                statusChip(
                                                  item['payment_status'] ??
                                                      'Pending',
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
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

  // ===================================
  // GLASS CARD
  // ===================================

  Widget glassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 18,
          sigmaY: 18,
        ),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              colors: [
                Colors.white.withValues(alpha: 0.10),
                Colors.white.withValues(alpha: 0.04),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  // ===================================
  // SALARY INFO
  // ===================================

  Widget salaryInfo({
    required String title,
    required String value,
  }) {
    return Column(
      children: [
        Text(
          title,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.6),
          ),
        ),

        const SizedBox(height: 8),

        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ],
    );
  }

  // ===================================
  // STATUS CHIP
  // ===================================

  Widget statusChip(String status) {
    Color color;

    if (status == "Paid") {
      color = Colors.greenAccent;
    } else {
      color = Colors.orangeAccent;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ===================================
  // GLOW EFFECT
  // ===================================

  Widget glowCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color,
            blurRadius: 120,
            spreadRadius: 40,
          ),
        ],
      ),
    );
  }
}