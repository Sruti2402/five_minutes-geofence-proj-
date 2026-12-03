import 'dart:ui';
import 'package:flutter/material.dart';

class ApprovalPage extends StatelessWidget {
  const ApprovalPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [

          // =========================
          // BACKGROUND
          // =========================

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
              280,
              Colors.blueAccent.withValues(alpha: 0.18),
            ),
          ),

          // BOTTOM GLOW
          Positioned(
            bottom: -140,
            right: -100,
            child: glowCircle(
              320,
              Colors.cyan.withValues(alpha: 0.12),
            ),
          ),

          // =========================
          // CONTENT
          // =========================

          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),

              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),

                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 20,
                    sigmaY: 20,
                  ),

                  child: Container(

                    width: 420,

                    padding: const EdgeInsets.all(35),

                    decoration: BoxDecoration(

                      borderRadius:
                          BorderRadius.circular(32),

                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [

                          Colors.white.withValues(
                            alpha: 0.10,
                          ),

                          Colors.white.withValues(
                            alpha: 0.03,
                          ),
                        ],
                      ),

                      border: Border.all(
                        color: Colors.white.withValues(
                          alpha: 0.10,
                        ),
                      ),

                      boxShadow: [

                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: 0.35,
                          ),

                          blurRadius: 40,

                          offset: const Offset(0, 25),
                        ),
                      ],
                    ),

                    child: const Column(
                      mainAxisSize: MainAxisSize.min,

                      children: [

                        // ICON

                        Icon(
                          Icons.hourglass_top_rounded,
                          size: 95,
                          color: Colors.cyanAccent,
                        ),

                        SizedBox(height: 28),

                        // TITLE

                        Text(
                          "Waiting For HR Approval",

                          textAlign: TextAlign.center,

                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        SizedBox(height: 16),

                        // DESCRIPTION

                        Text(
                          "Your registration request has been sent successfully to HR.\n\nYou will be able to login once your account gets approved.",

                          textAlign: TextAlign.center,

                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                            height: 1.6,
                          ),
                        ),

                        SizedBox(height: 30),

                        // STATUS CHIP

                        Chip(
                          label: Text(
                            "Pending Approval",
                            style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          backgroundColor:
                              Colors.cyanAccent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================
  // GLOW EFFECT
  // =========================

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