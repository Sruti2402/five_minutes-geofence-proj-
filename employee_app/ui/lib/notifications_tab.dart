// notifications_tab.dart

import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationsTab extends StatefulWidget {
  const NotificationsTab({super.key});

  @override
  State<NotificationsTab> createState() =>
      _NotificationsTabState();
}

class _NotificationsTabState
    extends State<NotificationsTab> {

  final supabase =
      Supabase.instance.client;

  bool isLoading = true;

  List<dynamic> notifications = [];

  @override
  void initState() {
    super.initState();
    loadNotifications();
  }

  // =====================================
  // LOAD NOTIFICATIONS
  // =====================================

  Future<void> loadNotifications() async {

    try {

      final user =
          supabase.auth.currentUser;

      if (user == null) {

        setState(() {
          isLoading = false;
        });

        return;
      }

      final response = await supabase
          .from('notifications')
          .select()
          .eq(
            'employee_id',
            user.id,
          )
          .order(
            'created_at',
            ascending: false,
          );

      setState(() {

        notifications = response;

        isLoading = false;
      });

    } catch (e) {

      if (kDebugMode) {
        print(
          "NOTIFICATION ERROR: $e",
        );
      }

      setState(() {
        isLoading = false;
      });
    }
  }

  // =====================================
  // ICON MAPPER
  // =====================================

  IconData getIcon(
    String iconName,
  ) {

    switch (iconName) {

      case "check_circle":
        return Icons.check_circle;

      case "payments":
        return Icons.payments;

      case "location_on":
        return Icons.location_on;

      case "event_available":
        return Icons.event_available;

      case "system_update":
        return Icons.system_update;

      default:
        return Icons.notifications;
    }
  }

  // =====================================
  // COLOR MAPPER
  // =====================================

  Color getColor(
    String colorName,
  ) {

    switch (colorName) {

      case "green":
        return Colors.greenAccent;

      case "orange":
        return Colors.orangeAccent;

      case "purple":
        return Colors.purpleAccent;

      case "blue":
        return Colors.blueAccent;

      case "cyan":
        return Colors.cyanAccent;

      default:
        return Colors.cyanAccent;
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) {

    return Scaffold(

      backgroundColor:
          const Color(0xFF050B18),

      body: Stack(
        children: [

          // BACKGROUND

          Container(
            decoration:
                const BoxDecoration(

              gradient: LinearGradient(

                begin:
                    Alignment.topLeft,

                end:
                    Alignment.bottomRight,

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

              Colors.blueAccent
                  .withValues(
                alpha: 0.15,
              ),
            ),
          ),

          // BOTTOM GLOW

          Positioned(

            bottom: -140,
            right: -100,

            child: glowCircle(

              300,

              Colors.cyan.withValues(
                alpha: 0.12,
              ),
            ),
          ),

          SafeArea(

            child: Padding(

              padding:
                  const EdgeInsets.all(
                22,
              ),

              child: Column(

                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,

                children: [

                  // HEADER

                  const Text(

                    "Notifications",

                    style: TextStyle(

                      color:
                          Colors.white,

                      fontSize: 30,

                      fontWeight:
                          FontWeight.bold,
                    ),
                  ),

                  const SizedBox(
                    height: 8,
                  ),

                  Text(

                    "Stay updated with recent activities",

                    style: TextStyle(

                      color: Colors
                          .white
                          .withValues(
                        alpha: 0.6,
                      ),

                      fontSize: 14,
                    ),
                  ),

                  const SizedBox(
                    height: 30,
                  ),

                  // LOADING

                  if (isLoading)

                    const Expanded(

                      child: Center(

                        child:
                            CircularProgressIndicator(),
                      ),
                    )

                  // EMPTY

                  else if (
                      notifications.isEmpty)

                    const Expanded(

                      child: Center(

                        child: Text(

                          "No Notifications",

                          style:
                              TextStyle(

                            color:
                                Colors.white70,

                            fontSize:
                                18,
                          ),
                        ),
                      ),
                    )

                  // LIST

                  else

                    Expanded(

                      child:
                          ListView.builder(

                        itemCount:
                            notifications.length,

                        itemBuilder:
                            (
                          context,
                          index,
                        ) {

                          final item =
                              notifications[
                                  index];

                          final Color
                              itemColor =
                              getColor(

                            item['color_theme'] ??
                                "cyan",
                          );

                          return Padding(

                            padding:
                                const EdgeInsets.only(
                              bottom: 18,
                            ),

                            child:
                                glassCard(

                              child: Row(

                                crossAxisAlignment:
                                    CrossAxisAlignment.start,

                                children: [

                                  // ICON

                                  Container(

                                    width: 58,
                                    height: 58,

                                    decoration:
                                        BoxDecoration(

                                      borderRadius:
                                          BorderRadius.circular(
                                        18,
                                      ),

                                      color:
                                          itemColor.withValues(
                                        alpha: 0.15,
                                      ),
                                    ),

                                    child: Icon(

                                      getIcon(
                                        item['icon_key'] ??
                                            "",
                                      ),

                                      color:
                                          itemColor,

                                      size: 30,
                                    ),
                                  ),

                                  const SizedBox(
                                    width: 18,
                                  ),

                                  // TEXT

                                  Expanded(

                                    child: Column(

                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,

                                      children: [

                                        Row(
                                          children: [

                                            Expanded(

                                              child:
                                                  Text(

                                                item['title'] ??
                                                    "",

                                                style:
                                                    const TextStyle(

                                                  color:
                                                      Colors.white,

                                                  fontSize:
                                                      18,

                                                  fontWeight:
                                                      FontWeight.bold,
                                                ),
                                              ),
                                            ),

                                            Text(

                                              item['created_at'] !=
                                                      null

                                                  ? item['created_at']
                                                      .toString()
                                                      .substring(
                                                        0,
                                                        10,
                                                      )

                                                  : "",

                                              style:
                                                  TextStyle(

                                                color: Colors
                                                    .white
                                                    .withValues(
                                                  alpha: 0.45,
                                                ),

                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),

                                        const SizedBox(
                                          height: 10,
                                        ),

                                        Text(

                                          item['message'] ??
                                              "",

                                          style:
                                              TextStyle(

                                            color:
                                                Colors.white.withValues(
                                              alpha: 0.68,
                                            ),

                                            height: 1.5,
                                          ),
                                        ),
                                      ],
                                    ),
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

  // =====================================
  // GLASS CARD
  // =====================================

  Widget glassCard({
    required Widget child,
  }) {

    return ClipRRect(

      borderRadius:
          BorderRadius.circular(28),

      child: BackdropFilter(

        filter: ImageFilter.blur(

          sigmaX: 18,
          sigmaY: 18,
        ),

        child: Container(

          padding:
              const EdgeInsets.all(22),

          decoration: BoxDecoration(

            borderRadius:
                BorderRadius.circular(
              28,
            ),

            gradient: LinearGradient(

              colors: [

                Colors.white
                    .withValues(
                  alpha: 0.10,
                ),

                Colors.white
                    .withValues(
                  alpha: 0.04,
                ),
              ],
            ),

            border: Border.all(

              color: Colors.white
                  .withValues(
                alpha: 0.08,
              ),
            ),
          ),

          child: child,
        ),
      ),
    );
  }

  // =====================================
  // GLOW EFFECT
  // =====================================

  Widget glowCircle(
    double size,
    Color color,
  ) {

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