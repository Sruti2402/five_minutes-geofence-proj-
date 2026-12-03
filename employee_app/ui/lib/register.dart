import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'approval.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() =>
      _RegisterPageState();
}

class _RegisterPageState
    extends State<RegisterPage> {

  // SUPABASE CLIENT

  final supabase =
      Supabase.instance.client;

  // CONTROLLERS

  final TextEditingController
      nameController =
      TextEditingController();

  final TextEditingController
      emailController =
      TextEditingController();

  final TextEditingController
      passwordController =
      TextEditingController();

  final TextEditingController
      confirmPasswordController =
      TextEditingController();

  bool isLoading = false;

  @override
  void dispose() {

    nameController.dispose();

    emailController.dispose();

    passwordController.dispose();

    confirmPasswordController.dispose();

    super.dispose();
  }

  // REGISTER FUNCTION

  Future<void> registerUser() async {

    // EMPTY FIELD CHECK

    if (nameController.text.isEmpty ||
        emailController.text.isEmpty ||
        passwordController.text.isEmpty ||
        confirmPasswordController
            .text
            .isEmpty) {

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content:
              Text("Please fill all fields"),
        ),
      );

      return;
    }

    // PASSWORD MATCH CHECK

    if (passwordController.text !=
        confirmPasswordController.text) {

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content:
              Text("Passwords do not match"),
        ),
      );

      return;
    }

    setState(() {
      isLoading = true;
    });

    try {

      // CHECK IF USER ALREADY EXISTS

      final existingUser =
          await supabase
              .from('employees')
              .select()
              .eq(
                'email',
                emailController.text
                    .trim(),
              )
              .maybeSingle();

      if (existingUser != null) {

        if (!mounted) return;

        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content:
                Text("User already exists"),
          ),
        );

        setState(() {
          isLoading = false;
        });

        return;
      }

      // INSERT NEW USER

      await supabase
          .from('employees')
          .insert({

        'name':
            nameController.text.trim(),

        'email':
            emailController.text
                .trim(),

        'password_hash':
            passwordController.text
                .trim(),

      });

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Registration Successful",
          ),
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) =>
              const ApprovalPage(),
        ),
      );

    } catch (e) {

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content:
              Text("Error: $e"),
        ),
      );
    }

    if (!mounted) return;

    setState(() {
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      body: Stack(
        children: [

          // BACKGROUND

          Container(
            decoration:
                const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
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
              300,
              Colors.blueAccent
                  .withValues(
                alpha: 0.18,
              ),
            ),
          ),

          // BOTTOM GLOW

          Positioned(
            bottom: -140,
            right: -100,
            child: glowCircle(
              340,
              Colors.cyan.withValues(
                alpha: 0.12,
              ),
            ),
          ),

          // REGISTER CARD

          SafeArea(
            child: Center(
              child:
                  SingleChildScrollView(
                padding:
                    const EdgeInsets.all(
                        24),

                child: ClipRRect(
                  borderRadius:
                      BorderRadius
                          .circular(34),

                  child: BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: 20,
                      sigmaY: 20,
                    ),

                    child: Container(
                      width: 420,

                      padding:
                          const EdgeInsets
                              .symmetric(
                        horizontal: 32,
                        vertical: 38,
                      ),

                      decoration:
                          BoxDecoration(
                        borderRadius:
                            BorderRadius
                                .circular(
                          34,
                        ),

                        gradient:
                            LinearGradient(
                          begin: Alignment
                              .topLeft,
                          end: Alignment
                              .bottomRight,
                          colors: [
                            Colors.white
                                .withValues(
                              alpha: 0.10,
                            ),
                            Colors.white
                                .withValues(
                              alpha: 0.03,
                            ),
                          ],
                        ),

                        border:
                            Border.all(
                          color: Colors
                              .white
                              .withValues(
                            alpha: 0.10,
                          ),
                        ),

                        boxShadow: [
                          BoxShadow(
                            color: Colors
                                .black
                                .withValues(
                              alpha: 0.35,
                            ),

                            blurRadius: 40,

                            offset:
                                const Offset(
                              0,
                              25,
                            ),
                          ),
                        ],
                      ),

                      child: Column(
                        mainAxisSize:
                            MainAxisSize.min,

                        children: [

                          // LOGO

                          Container(
                            width: 100,
                            height: 100,

                            padding:
                                const EdgeInsets
                                    .all(18),

                            decoration:
                                BoxDecoration(
                              shape:
                                  BoxShape.circle,

                              gradient:
                                  LinearGradient(
                                colors: [
                                  Colors
                                      .blueAccent
                                      .withValues(
                                    alpha: 0.35,
                                  ),
                                  Colors.cyan
                                      .withValues(
                                    alpha: 0.15,
                                  ),
                                ],
                              ),

                              border:
                                  Border.all(
                                color: Colors
                                    .white
                                    .withValues(
                                  alpha: 0.12,
                                ),
                              ),

                              boxShadow: [
                                BoxShadow(
                                  color: Colors
                                      .blueAccent
                                      .withValues(
                                    alpha: 0.35,
                                  ),

                                  blurRadius:
                                      30,
                                  spreadRadius:
                                      2,
                                ),
                              ],
                            ),

                            child: ClipRRect(
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                100,
                              ),

                              child: Image.asset(
                                'assets/logo.png',
                                fit:
                                    BoxFit.contain,
                              ),
                            ),
                          ),

                          const SizedBox(
                              height: 30),

                          const Text(
                            "Create Account",
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight:
                                  FontWeight
                                      .w700,
                              color:
                                  Colors.white,
                            ),
                          ),

                          const SizedBox(
                              height: 10),

                          Text(
                            "Register to continue your workflow",
                            style: TextStyle(
                              color: Colors
                                  .white
                                  .withValues(
                                alpha: 0.60,
                              ),
                              fontSize: 14,
                            ),
                          ),

                          const SizedBox(
                              height: 34),

                          buildField(
                            controller:
                                nameController,
                            hint:
                                "Full Name",
                            icon: Icons
                                .person_outline,
                          ),

                          const SizedBox(
                              height: 18),

                          buildField(
                            controller:
                                emailController,
                            hint: "Email",
                            icon: Icons
                                .email_outlined,
                          ),

                          const SizedBox(
                              height: 18),

                          buildField(
                            controller:
                                passwordController,
                            hint:
                                "Password",
                            icon: Icons
                                .lock_outline,
                            isPassword:
                                true,
                          ),

                          const SizedBox(
                              height: 18),

                          buildField(
                            controller:
                                confirmPasswordController,
                            hint:
                                "Confirm Password",
                            icon: Icons
                                .lock_outline,
                            isPassword:
                                true,
                          ),

                          const SizedBox(
                              height: 32),

                          SizedBox(
                            width:
                                double.infinity,
                            height: 60,

                            child:
                                ElevatedButton(
                              style:
                                  ElevatedButton
                                      .styleFrom(
                                backgroundColor:
                                    Colors
                                        .transparent,

                                shadowColor:
                                    Colors
                                        .transparent,

                                padding:
                                    EdgeInsets
                                        .zero,

                                shape:
                                    RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius
                                          .circular(
                                    20,
                                  ),
                                ),
                              ),

                              onPressed:
                                  isLoading
                                      ? null
                                      : registerUser,

                              child: Ink(
                                decoration:
                                    BoxDecoration(
                                  borderRadius:
                                      BorderRadius
                                          .circular(
                                    20,
                                  ),

                                  gradient:
                                      const LinearGradient(
                                    colors: [
                                      Color(
                                          0xFF3B82F6),
                                      Color(
                                          0xFF06B6D4),
                                    ],
                                  ),

                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors
                                          .blueAccent
                                          .withValues(
                                        alpha:
                                            0.45,
                                      ),

                                      blurRadius:
                                          22,

                                      offset:
                                          const Offset(
                                        0,
                                        8,
                                      ),
                                    ),
                                  ],
                                ),

                                child: Container(
                                  alignment:
                                      Alignment
                                          .center,

                                  child: isLoading
                                      ? const CircularProgressIndicator(
                                          color: Colors
                                              .white,
                                        )
                                      : const Text(
                                          "REGISTER",
                                          style:
                                              TextStyle(
                                            fontSize:
                                                16,
                                            fontWeight:
                                                FontWeight.bold,
                                            letterSpacing:
                                                1.2,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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

  // INPUT FIELD

  Widget buildField({
    required TextEditingController
        controller,
    required String hint,
    required IconData icon,
    bool isPassword = false,
  }) {

    return TextField(
      controller: controller,

      obscureText: isPassword,

      style: const TextStyle(
        color: Colors.white,
      ),

      decoration: InputDecoration(
        hintText: hint,

        hintStyle: TextStyle(
          color: Colors.white
              .withValues(
            alpha: 0.45,
          ),
        ),

        prefixIcon: Icon(
          icon,
          color:
              Colors.cyanAccent,
        ),

        filled: true,

        fillColor:
            Colors.white.withValues(
          alpha: 0.05,
        ),

        contentPadding:
            const EdgeInsets.symmetric(
          vertical: 20,
        ),

        enabledBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
                  18),

          borderSide: BorderSide(
            color: Colors.white
                .withValues(
              alpha: 0.08,
            ),
          ),
        ),

        focusedBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
                  18),

          borderSide:
              const BorderSide(
            color:
                Colors.cyanAccent,
            width: 1.4,
          ),
        ),
      ),
    );
  }

  // GLOW EFFECT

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