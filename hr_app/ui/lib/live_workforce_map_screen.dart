import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geocoding/geocoding.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LiveWorkforceMapScreen extends StatefulWidget {
  const LiveWorkforceMapScreen({super.key});

  @override
  State<LiveWorkforceMapScreen> createState() =>
      _LiveWorkforceMapScreenState();
}

class _LiveWorkforceMapScreenState
    extends State<LiveWorkforceMapScreen> {
  final supabase = Supabase.instance.client;

  List employees = [];

  bool isLoading = true;

  final double officeLat = 12.9716;
  final double officeLng = 80.2206;

  @override
  void initState() {
    super.initState();
    fetchEmployees();
  }

  Future<void> fetchEmployees() async {
    try {
      final response = await supabase
          .from('employees')
          .select()
          .order('id');

      setState(() {
        employees = response;
        isLoading = false;
      });
    } catch (e) {
      debugPrint(e.toString());

      setState(() {
        isLoading = false;
      });
    }
  }

  // =========================================
  // GET LOCATION NAME FROM LAT LNG
  // =========================================

  Future<String> getLocationName(
    double lat,
    double lng,
  ) async {
    try {
      List<Placemark> placemarks =
          await placemarkFromCoordinates(
        lat,
        lng,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;

        String area =
            place.subLocality?.isNotEmpty == true
                ? place.subLocality!
                : "Unknown Area";

        String city =
            place.locality?.isNotEmpty == true
                ? place.locality!
                : "Chennai";

        return "$area, $city";
      }

      return "Unknown Location";
    } catch (e) {
      debugPrint(
        "Geocoding Error: ${e.toString()}",
      );

      return "Unknown Location";
    }
  }

  // =========================================
  // STATUS COLOR
  // =========================================

  Color getStatusColor(double distance) {
    if (distance <= 200) {
      return Colors.green;
    } else if (distance <= 500) {
      return Colors.orange;
    } else {
      return Colors.red;
    }
  }

  // =========================================
  // CALCULATE DISTANCE
  // =========================================

  double calculateDistance(
    double lat,
    double lng,
  ) {
    const Distance distance = Distance();

    return distance.as(
      LengthUnit.Meter,
      LatLng(lat, lng),
      LatLng(officeLat, officeLng),
    );
  }

  // =========================================
  // BUILD UI
  // =========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050B18),

      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1220),
        elevation: 0,

        title: const Text(
          "Live Workforce Map",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),

        actions: [
          IconButton(
            onPressed: fetchEmployees,
            icon: const Icon(
              Icons.refresh,
              color: Colors.white,
            ),
          ),
        ],
      ),

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : Column(
              children: [
                // =================================
                // MAP
                // =================================

                Expanded(
                  flex: 2,

                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(
                        officeLat,
                        officeLng,
                      ),
                      initialZoom: 12,
                    ),

                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',

                        userAgentPackageName:
                            'com.example.hrapp',
                      ),

                      MarkerLayer(
                        markers: [
                          // OFFICE MARKER

                          Marker(
                            point: LatLng(
                              officeLat,
                              officeLng,
                            ),

                            width: 90,
                            height: 90,

                            child: const Column(
                              children: [
                                Icon(
                                  Icons.business,
                                  color: Colors.blue,
                                  size: 42,
                                ),

                                SizedBox(height: 4),

                                Text(
                                  "Office",
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // EMPLOYEE MARKERS

                          ...employees.map((employee) {
                            final lat =
                                (employee['latitude']
                                        as num)
                                    .toDouble();

                            final lng =
                                (employee['longitude']
                                        as num)
                                    .toDouble();

                            final distance =
                                calculateDistance(
                              lat,
                              lng,
                            );

                            return Marker(
                              point: LatLng(
                                lat,
                                lng,
                              ),

                              width: 80,
                              height: 80,

                              child: Icon(
                                Icons.location_on,
                                color:
                                    getStatusColor(
                                  distance,
                                ),
                                size: 38,
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                ),

                // =================================
                // EMPLOYEE LIST
                // =================================

                Expanded(
                  flex: 2,

                  child: ListView.builder(
                    itemCount: employees.length,

                    itemBuilder: (context, index) {
                      final employee =
                          employees[index];

                      final lat =
                          (employee['latitude']
                                  as num)
                              .toDouble();

                      final lng =
                          (employee['longitude']
                                  as num)
                              .toDouble();

                      final distance =
                          calculateDistance(
                        lat,
                        lng,
                      );

                      return FutureBuilder<String>(
                        future: getLocationName(
                          lat,
                          lng,
                        ),

                        builder:
                            (context, snapshot) {
                          final location =
                              snapshot.data ??
                                  "Loading location...";

                          return Container(
                            margin:
                                const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),

                            padding:
                                const EdgeInsets.all(
                              16,
                            ),

                            decoration:
                                BoxDecoration(
                              color:
                                  const Color(
                                0xFF111827,
                              ),

                              borderRadius:
                                  BorderRadius
                                      .circular(
                                22,
                              ),
                            ),

                            child: Row(
                              children: [
                                // AVATAR

                                CircleAvatar(
                                  radius: 30,

                                  backgroundColor:
                                      getStatusColor(
                                    distance,
                                  ),

                                  child: Text(
                                    employee[
                                            'full_name']
                                        [0],

                                    style:
                                        const TextStyle(
                                      color:
                                          Colors
                                              .white,

                                      fontSize:
                                          22,

                                      fontWeight:
                                          FontWeight
                                              .bold,
                                    ),
                                  ),
                                ),

                                const SizedBox(
                                  width: 15,
                                ),

                                // DETAILS

                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,

                                    children: [
                                      Text(
                                        employee[
                                            'full_name'],

                                        style:
                                            const TextStyle(
                                          color: Colors
                                              .white,

                                          fontSize:
                                              18,

                                          fontWeight:
                                              FontWeight
                                                  .bold,
                                        ),
                                      ),

                                      const SizedBox(
                                        height: 4,
                                      ),

                                      Text(
                                        employee[
                                            'designation'],

                                        style:
                                            const TextStyle(
                                          color: Colors
                                              .grey,

                                          fontSize:
                                              14,
                                        ),
                                      ),

                                      const SizedBox(
                                        height: 6,
                                      ),

                                      Row(
                                        children: [
                                          Container(
                                            padding:
                                                const EdgeInsets.symmetric(
                                              horizontal:
                                                  10,
                                              vertical:
                                                  4,
                                            ),

                                            decoration:
                                                BoxDecoration(
                                              color:
                                                  Colors
                                                      .blue
                                                      .withValues(
                                                alpha: 0.2,
                                              ),

                                              borderRadius:
                                                  BorderRadius.circular(
                                                10,
                                              ),
                                            ),

                                            child: Text(
                                              employee[
                                                  'department'],

                                              style:
                                                  const TextStyle(
                                                color:
                                                    Colors
                                                        .cyan,

                                                fontWeight:
                                                    FontWeight.bold,
                                              ),
                                            ),
                                          ),

                                          const SizedBox(
                                            width: 10,
                                          ),

                                          Container(
                                            padding:
                                                const EdgeInsets.symmetric(
                                              horizontal:
                                                  10,
                                              vertical:
                                                  4,
                                            ),

                                            decoration:
                                                BoxDecoration(
                                              color:
                                                  getStatusColor(
                                                distance,
                                              ).withValues(
                                                alpha: 0.2,
                                              ),

                                              borderRadius:
                                                  BorderRadius.circular(
                                                10,
                                              ),
                                            ),

                                            child: Text(
                                              distance <=
                                                      200
                                                  ? "Inside"
                                                  : "Outside",

                                              style:
                                                  TextStyle(
                                                color:
                                                    getStatusColor(
                                                  distance,
                                                ),

                                                fontWeight:
                                                    FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),

                                      const SizedBox(
                                        height: 8,
                                      ),

                                      Row(
                                        children: [
                                          const Icon(
                                            Icons
                                                .location_on,
                                            color: Colors
                                                .grey,
                                            size: 16,
                                          ),

                                          const SizedBox(
                                            width: 4,
                                          ),

                                          Expanded(
                                            child:
                                                Text(
                                              location,

                                              overflow:
                                                  TextOverflow
                                                      .ellipsis,

                                              style:
                                                  const TextStyle(
                                                color:
                                                    Colors
                                                        .white70,

                                                fontSize:
                                                    13,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                // DISTANCE

                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .end,

                                  children: [
                                    Text(
                                      "${distance.toStringAsFixed(0)} m",

                                      style:
                                          TextStyle(
                                        color:
                                            getStatusColor(
                                          distance,
                                        ),

                                        fontSize:
                                            16,

                                        fontWeight:
                                            FontWeight
                                                .bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}