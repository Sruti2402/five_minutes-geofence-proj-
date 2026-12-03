import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geocoding/geocoding.dart';

import 'theme.dart';

class EmployeeProfileScreen extends StatefulWidget {
  final int employeeId;

  const EmployeeProfileScreen({
    super.key,
    required this.employeeId,
  });

  @override
  State<EmployeeProfileScreen> createState() =>
      _EmployeeProfileScreenState();
}

class _EmployeeProfileScreenState
    extends State<EmployeeProfileScreen> {
  final supabase = Supabase.instance.client;

  Map<String, dynamic>? employee;
  List<Map<String, dynamic>> attendanceLogs = [];

  bool isLoading = true;

  String locationName = "Loading location...";

  @override
  void initState() {
    super.initState();
    fetchEmployeeData();
  }

  // ================= FETCH DATA =================
  Future<void> fetchEmployeeData() async {
    setState(() => isLoading = true);

    try {
      final employeeResponse = await supabase
          .from('employees')
          .select()
          .eq('id', widget.employeeId)
          .single();

      final attendanceResponse = await supabase
          .from('attendance')
          .select()
          .eq('employee_id', widget.employeeId)
          .order('created_at', ascending: false);

      final logs = List<Map<String, dynamic>>.from(attendanceResponse);

      if (!mounted) return;

      setState(() {
        employee = Map<String, dynamic>.from(employeeResponse);
        attendanceLogs = logs;
        isLoading = false;
      });

      // AFTER EMPLOYEE LOAD → GET LOCATION
      await loadLocation();
    } catch (e) {
      setState(() => isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  // ================= REVERSE GEOCODING =================
  Future<void> loadLocation() async {
    try {
      final lat = (employee?['latitude'] ?? 0).toDouble();
      final lng = (employee?['longitude'] ?? 0).toDouble();

      if (lat == 0 || lng == 0) {
        setState(() {
          locationName = "Location not available";
        });
        return;
      }

      List<Placemark> placemarks =
          await placemarkFromCoordinates(lat, lng);

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;

        final street = place.street ?? '';
        final area = place.subLocality ?? '';
        final city = place.locality ?? '';

        setState(() {
          locationName = [street, area, city]
              .where((e) => e.isNotEmpty)
              .join(', ');
        });
      } else {
        setState(() {
          locationName = "Unknown Location";
        });
      }
    } catch (e) {
      debugPrint("Location error: $e");
      setState(() {
        locationName = "Unknown Location";
      });
    }
  }

  // ================= STATS =================
  String getAttendancePercentage() {
    if (attendanceLogs.isEmpty) return "0%";

    final present = attendanceLogs.where((e) {
      return (e['status'] ?? '')
              .toString()
              .toLowerCase() ==
          'present';
    }).length;

    final percent = (present / attendanceLogs.length) * 100;
    return "${percent.toStringAsFixed(0)}%";
  }

  String getLateDays() {
    return attendanceLogs.where((e) {
      return (e['status'] ?? '')
              .toString()
              .toLowerCase() ==
          'late';
    }).length.toString();
  }

  String getLeaves() {
    return attendanceLogs.where((e) {
      return (e['status'] ?? '')
              .toString()
              .toLowerCase() ==
          'on leave';
    }).length.toString();
  }

  String getHours() {
    return "${attendanceLogs.length * 8}h";
  }

  // ================= STATUS COLOR =================
  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return AppTheme.success;
      case 'late':
        return AppTheme.warning;
      case 'absent':
        return AppTheme.danger;
      case 'on leave':
        return AppTheme.secondary;
      default:
        return AppTheme.primary;
    }
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text("Employee Profile"),
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator())

          : employee == null
              ? const Center(child: Text("Employee not found"))

              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                      // ================= PROFILE HEADER =================
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: AppTheme.glassCard,
                        child: Row(
                          children: [
                            Container(
                              height: 70,
                              width: 70,
                              decoration: BoxDecoration(
                                gradient: AppTheme.primaryGradient,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 34,
                              ),
                            ),

                            const SizedBox(width: 16),

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [

                                  // NAME
                                  Text(
                                    employee!['name'] ?? 'Unknown',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),

                                  const SizedBox(height: 6),

                                  // DESIGNATION
                                  Text(
                                    "${employee!['designation'] ?? 'Employee'} • ${employee!['department'] ?? 'Department'}",
                                  ),

                                  const SizedBox(height: 8),

                                  // LOCATION (NEW FIX)
                                  Text(
                                    locationName,
                                    style: const TextStyle(
                                      color: Colors.black54,
                                      fontSize: 13,
                                    ),
                                  ),

                                  const SizedBox(height: 10),

                                  // STATUS
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: getStatusColor(
                                        employee!['status'] ?? 'Present',
                                      ).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      employee!['status'] ?? 'Present',
                                      style: TextStyle(
                                        color: getStatusColor(
                                          employee!['status'] ?? 'Present',
                                        ),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 26),

                      const Text(
                        "Performance Overview",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 16),

                      Row(
                        children: [
                          Expanded(
                            child: _statCard(
                              "Attendance",
                              getAttendancePercentage(),
                              Icons.check_circle,
                              AppTheme.success,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _statCard(
                              "Late Days",
                              getLateDays(),
                              Icons.access_time,
                              AppTheme.warning,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: _statCard(
                              "Leaves",
                              getLeaves(),
                              Icons.event,
                              AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _statCard(
                              "Hours",
                              getHours(),
                              Icons.timer,
                              AppTheme.secondary,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 30),

                      const Text(
                        "Activity Timeline",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 16),

                      ListView.builder(
                        itemCount: attendanceLogs.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemBuilder: (context, index) {
                          final log = attendanceLogs[index];

                          final status =
                              (log['status'] ?? '').toString();

                          final time =
                              log['check_in_time']?.toString() ?? '--';

                          return _timelineItem(
                            status,
                            time,
                            getStatusColor(status),
                          );
                        },
                      ),
                    ],
                  ),
                ),
    );
  }

  // ================= STAT CARD =================
  Widget _statCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.glassCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(title),
        ],
      ),
    );
  }

  // ================= TIMELINE =================
  Widget _timelineItem(
    String title,
    String time,
    Color color,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.glassCard,
      child: Row(
        children: [
          Container(
            height: 10,
            width: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title)),
          Text(time),
        ],
      ),
    );
  }
}