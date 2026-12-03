import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

class GeofenceAttendanceScreen extends StatefulWidget {
  const GeofenceAttendanceScreen({super.key});

  @override
  State<GeofenceAttendanceScreen> createState() =>
      _GeofenceAttendanceScreenState();
}

class _GeofenceAttendanceScreenState
    extends State<GeofenceAttendanceScreen> {
  final supabase = Supabase.instance.client;

  bool isLoading = true;

  double? employeeLat;
  double? employeeLng;

  double officeLat = 12.9716;
  double officeLng = 77.5946;

  double distance = 0;

  bool canMarkAttendance = false;

  String locationStatus = "Checking location...";

  // SAMPLE EMPLOYEE ID
  int employeeId = 1;

  @override
  void initState() {
    super.initState();
    checkLocation();
  }

  // ================= LOCATION =================

  Future<void> checkLocation() async {
    setState(() => isLoading = true);

    try {
      bool serviceEnabled =
          await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        setState(() {
          locationStatus =
              "Location services are disabled";
          isLoading = false;
        });

        return;
      }

      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission =
            await Geolocator.requestPermission();
      }

      if (permission ==
              LocationPermission.denied ||
          permission ==
              LocationPermission.deniedForever) {
        setState(() {
          locationStatus =
              "Location permission denied";
          isLoading = false;
        });

        return;
      }

      // ================= GET POSITION =================

      Position position =
          await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      employeeLat = position.latitude;
      employeeLng = position.longitude;

      // ================= DISTANCE =================

      distance = Geolocator.distanceBetween(
        employeeLat!,
        employeeLng!,
        officeLat,
        officeLng,
      );

      canMarkAttendance = distance <= 500;

      locationStatus = canMarkAttendance
          ? "Inside Office Range"
          : "Outside Office Range";

      // ================= SAVE LIVE LOCATION =================

      await supabase
          .from('employee_locations')
          .upsert({
        'employee_id': employeeId,
        'latitude': employeeLat,
        'longitude': employeeLng,
        'location_name': locationStatus,
        'updated_at':
            DateTime.now().toIso8601String(),
      });

      setState(() {
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        locationStatus = e.toString();
        isLoading = false;
      });
    }
  }

  // ================= CHECK IN =================

  Future<void> checkIn() async {
    try {
      await supabase.from('attendance').insert({
        'employee_id': employeeId,
        'work_date':
            DateTime.now().toIso8601String(),
        'check_in_time':
            TimeOfDay.now().format(context),
        'status': 'Present',
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text("Attendance Marked Successfully"),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
        ),
      );
    }
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,

      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: const Text(
          "Geofence Attendance",
        ),

        actions: [
          IconButton(
            onPressed: checkLocation,
            icon: const Icon(Icons.refresh),
          )
        ],
      ),

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : Center(
              child: Container(
                width: 420,

                margin: const EdgeInsets.all(20),

                padding: const EdgeInsets.all(24),

                decoration: AppTheme.glassCard,

                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Icon(
                      canMarkAttendance
                          ? Icons.location_on
                          : Icons.location_off,
                      size: 80,
                      color: canMarkAttendance
                          ? Colors.green
                          : Colors.red,
                    ),

                    const SizedBox(height: 20),

                    Text(
                      locationStatus,

                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: canMarkAttendance
                            ? Colors.green
                            : Colors.red,
                      ),
                    ),

                    const SizedBox(height: 20),

                    Text(
                      "Distance from office: ${distance.toStringAsFixed(2)} meters",

                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white70,
                      ),
                    ),

                    const SizedBox(height: 14),

                    Text(
                      "Latitude: ${employeeLat ?? 0}",
                      style: const TextStyle(
                        color: Colors.white70,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      "Longitude: ${employeeLng ?? 0}",
                      style: const TextStyle(
                        color: Colors.white70,
                      ),
                    ),

                    const SizedBox(height: 30),

                    SizedBox(
                      width: double.infinity,
                      height: 55,

                      child: ElevatedButton(
                        onPressed:
                            canMarkAttendance
                                ? checkIn
                                : null,

                        style:
                            ElevatedButton.styleFrom(
                          backgroundColor:
                              canMarkAttendance
                                  ? Colors.blue
                                  : Colors.grey,
                        ),

                        child: Text(
                          canMarkAttendance
                              ? "Check In"
                              : "Outside 500m Range",
                          style: const TextStyle(
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}