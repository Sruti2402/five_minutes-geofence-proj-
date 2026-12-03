import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'theme.dart';

class ApprovalScreen extends StatefulWidget {
  const ApprovalScreen({super.key});

  @override
  State<ApprovalScreen> createState() => _ApprovalScreenState();
}

class _ApprovalScreenState extends State<ApprovalScreen> {
  List<Map<String, dynamic>> employees = [];
  bool isLoading = true;

  final supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    fetchPendingEmployees();
  }

  // ==============================
  // FETCH PENDING EMPLOYEES
  // ==============================
  Future<void> fetchPendingEmployees() async {
    setState(() => isLoading = true);

    try {
      final response = await supabase
          .from('register')
          .select()
          .eq('approval_status', 'pending')
          .order('created_at', ascending: false);

      final data = List<Map<String, dynamic>>.from(response);

      if (!mounted) return;

      setState(() {
        employees = data;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Fetch error: $e")),
      );
    }
  }

  // ==============================
  // APPROVE EMPLOYEE
  // ==============================
  Future<void> approveEmployee(int id) async {
    try {
      await supabase
          .from('register')
          .update({'approval_status': 'approved'})
          .eq('id', id);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Employee Approved")),
      );

      fetchPendingEmployees();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  // ==============================
  // REJECT EMPLOYEE
  // ==============================
  Future<void> rejectEmployee(int id) async {
    try {
      await supabase
          .from('register')
          .update({'approval_status': 'rejected'})
          .eq('id', id);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Employee Rejected")),
      );

      fetchPendingEmployees();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  // ==============================
  // UI
  // ==============================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text("Employee Approvals"),
        actions: [
          IconButton(
            onPressed: fetchPendingEmployees,
            icon: const Icon(Icons.refresh),
          )
        ],
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator())

          : employees.isEmpty
              ? _emptyState()

              : RefreshIndicator(
                  onRefresh: fetchPendingEmployees,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: employees.length,
                    itemBuilder: (context, index) {
                      final e = employees[index];

                      return _employeeCard(e);
                    },
                  ),
                ),
    );
  }

  // ==============================
  // EMPLOYEE CARD
  // ==============================
  Widget _employeeCard(Map<String, dynamic> e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.glassCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppTheme.accent,
                child: const Icon(Icons.person, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e['full_name'] ?? 'No Name',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(e['email'] ?? ''),
                  ],
                ),
              )
            ],
          ),

          const SizedBox(height: 14),

          _info("Department", e['department']),
          _info("Designation", e['designation']),
          _info("Phone", e['phone']),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => approveEmployee(e['id']),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.success,
                  ),
                  child: const Text("Approve"),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => rejectEmployee(e['id']),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.danger,
                  ),
                  child: const Text("Reject"),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }

  // ==============================
  // INFO ROW
  // ==============================
  Widget _info(String title, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            "$title: ",
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Expanded(
            child: Text(value?.toString() ?? 'N/A'),
          ),
        ],
      ),
    );
  }

  // ==============================
  // EMPTY STATE
  // ==============================
  Widget _emptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.verified_user, size: 80, color: Colors.grey),
          SizedBox(height: 10),
          Text(
            "No Pending Approvals",
            style: TextStyle(fontSize: 18),
          ),
        ],
      ),
    );
  }
}