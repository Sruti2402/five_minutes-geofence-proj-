import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

class GeofenceTab extends StatefulWidget {
  final String employeeEmail;

  const GeofenceTab({
    super.key,
    required this.employeeEmail,
  });

  @override
  State<GeofenceTab> createState() => _GeofenceTabState();
}

class _GeofenceTabState extends State<GeofenceTab> {
  final supabase = Supabase.instance.client;

  bool loading = true;
  double? officeLat;
  double? officeLng;
  double? currentLat;
  double? currentLng;

  @override
  void initState() {
    super.initState();
    loadLocation();
  }

  Future<void> loadLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final employeeId = prefs.getInt('employee_id');

      if (employeeId == null) {
        debugPrint('Employee ID not found');
        if (mounted) setState(() => loading = false);
        return;
      }

      // Load office location
      final employee = await supabase
          .from('employees')
          .select('latitude, longitude')
          .eq('email', widget.employeeEmail)
          .maybeSingle();

      if (employee != null) {
        officeLat = (employee['latitude'] as num?)?.toDouble();
        officeLng = (employee['longitude'] as num?)?.toDouble();
      }

      // Get current user location
      if (officeLat != null && officeLng != null) {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        currentLat = position.latitude;
        currentLng = position.longitude;
      }
    } catch (e) {
      debugPrint('Geofence error: $e');
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final hasOfficeLocation = officeLat != null && officeLng != null;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Location Info
          Card(
            child: ListTile(
              leading: const Icon(Icons.business, color: Colors.blue),
              title: const Text("Stored Office Location"),
              subtitle: Text(
                hasOfficeLocation
                    ? "${officeLat!.toStringAsFixed(6)}, ${officeLng!.toStringAsFixed(6)}"
                    : "No office location configured",
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Map
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: hasOfficeLocation
                  ? _buildMap()
                  : Container(
                      color: Theme.of(context).cardColor,
                      child: const Center(
                        child: Text(
                          "No location available",
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 16),

          // Action Buttons
          if (hasOfficeLocation)
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _openInGoogleMaps,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open in Google Maps'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _refreshLocation,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh Location'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildMap() {
    final officePoint = LatLng(officeLat!, officeLng!);
    final userPoint = currentLat != null && currentLng != null
        ? LatLng(currentLat!, currentLng!)
        : officePoint;

    final mapCenter = userPoint; // Center on user by default

    return FlutterMap(
      options: MapOptions(
        initialCenter: mapCenter,
        initialZoom: 15,
        minZoom: 5,
        maxZoom: 18,
      ),
      children: [
        // OpenStreetMap Tiles
        TileLayer(
          urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
          userAgentPackageName: 'com.example.app',
        ),

        // Office Marker
        MarkerLayer(
          markers: [
            Marker(
              point: officePoint,
              width: 50,
              height: 50,
              child: const Icon(
                Icons.location_city,
                color: Colors.red,
                size: 40,
              ),
            ),

            // Current Location Marker
            if (currentLat != null && currentLng != null)
              Marker(
                point: userPoint,
                width: 50,
                height: 50,
                child: const Icon(
                  Icons.person_pin_circle,
                  color: Colors.blue,
                  size: 40,
                ),
              ),
          ],
        ),

        // Line between user and office
        if (currentLat != null && currentLng != null)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [userPoint, officePoint],
                strokeWidth: 4.0,
                color: Colors.blue.withValues(alpha: 0.8),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _openInGoogleMaps() async {
    if (officeLat == null || officeLng == null) return;

    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$officeLat,$officeLng',
    );

    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Could not launch URL: $e');
    }
  }

  Future<void> _refreshLocation() async {
    setState(() => loading = true);
    await loadLocation();
  }
}