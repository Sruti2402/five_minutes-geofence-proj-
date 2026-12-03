import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'add_employee_screen.dart';

class EmployeeManagementScreen extends StatefulWidget {
  const EmployeeManagementScreen({super.key});

  @override
  State<EmployeeManagementScreen> createState() =>
      _EmployeeManagementScreenState();
}

class _EmployeeManagementScreenState extends State<EmployeeManagementScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  List<Map<String, dynamic>> employees = [];
  List<String> departments = [];

  bool isLoading = true;

  // ============================================================
  // THEME
  // ============================================================

  static const Color background = Color(0xFF020817);
  static const Color surface = Color(0xFF081426);
  static const Color card = Color(0xFF0B1628);
  static const Color input = Color(0xFF0D1B30);

  static const Color primary = Color(0xFF2563EB);
  static const Color primaryLight = Color(0xFF60A5FA);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();
    loadData();
  }

  // ============================================================
  // LOAD EMPLOYEES + DEPARTMENTS
  // ============================================================

  Future<void> loadData() async {
    if (mounted) {
      setState(() {
        isLoading = true;
      });
    }

    try {
      await Future.wait([
        fetchEmployees(),
        fetchDepartments(),
      ]);
    } catch (e) {
      if (mounted) {
        showMessage(
          'Unable to load employee data: $e',
          isError: true,
        );
      }
    }

    if (mounted) {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> fetchEmployees() async {
    final response =
        await supabase.from('employees').select().order('id', ascending: true);

    if (!mounted) return;

    setState(() {
      employees = List<Map<String, dynamic>>.from(response);
    });
  }

  Future<void> fetchDepartments() async {
    final response = await supabase.from('employees').select('department');

    final Set<String> uniqueDepartments = {};

    for (final row in response) {
      final department = row['department']?.toString().trim() ?? '';

      if (department.isNotEmpty) {
        uniqueDepartments.add(department);
      }
    }

    if (!mounted) return;

    setState(() {
      departments = uniqueDepartments.toList()..sort();
    });
  }

  double? parseNumericValue(
    String input, {
    bool allowCurrencyFormat = false,
  }) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final normalized = trimmed.replaceAll(',', '');
    final sanitized = allowCurrencyFormat
        ? normalized.replaceAll(
            RegExp(r'[^0-9.\-]'),
            '',
          )
        : normalized;

    return double.tryParse(sanitized);
  }

  // ============================================================
  // ADD EMPLOYEE
  // ============================================================

  Future<void> createEmployee({
    required String employeeCode,
    required String fullName,
    required String email,
    required String phone,
    required String department,
    required String designation,
    required String salary,
    required String latitude,
    required String longitude,
  }) async {
    try {
      final cleanCode = employeeCode.trim();
      final cleanName = fullName.trim();
      final cleanEmail = email.trim().toLowerCase();
      final cleanPhone = phone.trim();
      final cleanDepartment = department.trim();
      final cleanDesignation = designation.trim();

      final salaryValue = parseNumericValue(
        salary,
        allowCurrencyFormat: true,
      );

      final latitudeValue = parseNumericValue(
        latitude,
      );

      final longitudeValue = parseNumericValue(
        longitude,
      );

      // ------------------------------------------------------------
      // VALIDATION
      // ------------------------------------------------------------

      if (cleanCode.isEmpty) {
        throw Exception('Employee code is required.');
      }

      if (cleanName.isEmpty) {
        throw Exception('Full name is required.');
      }

      if (cleanEmail.isEmpty) {
        throw Exception('Email is required.');
      }

      if (cleanPhone.isEmpty) {
        throw Exception('Phone number is required.');
      }

      if (cleanDepartment.isEmpty) {
        throw Exception('Department is required.');
      }

      if (cleanDesignation.isEmpty) {
        throw Exception('Designation is required.');
      }

      if (salaryValue == null) {
        throw Exception('Enter a valid salary.');
      }

      if (salaryValue < 0) {
        throw Exception('Salary cannot be negative.');
      }

      if (latitudeValue == null) {
        throw Exception('Enter a valid latitude.');
      }

      if (longitudeValue == null) {
        throw Exception('Enter a valid longitude.');
      }

      if (latitudeValue < -90 || latitudeValue > 90) {
        throw Exception(
          'Latitude must be between -90 and 90.',
        );
      }

      if (longitudeValue < -180 || longitudeValue > 180) {
        throw Exception(
          'Longitude must be between -180 and 180.',
        );
      }

      // ------------------------------------------------------------
      // CHECK EMPLOYEE CODE
      // ------------------------------------------------------------

      final existingCode = await supabase
          .from('employees')
          .select('id')
          .eq('employee_code', cleanCode)
          .maybeSingle();

      if (existingCode != null) {
        throw Exception(
          'Employee code "$cleanCode" already exists.',
        );
      }

      // ------------------------------------------------------------
      // CHECK EMPLOYEE EMAIL
      // ------------------------------------------------------------

      final existingEmail = await supabase
          .from('employees')
          .select('id')
          .eq('email', cleanEmail)
          .maybeSingle();

      if (existingEmail != null) {
        throw Exception(
          'An employee with this email already exists.',
        );
      }

      // ------------------------------------------------------------
      // INSERT EMPLOYEE
      // ------------------------------------------------------------

      final employeeResponse = await supabase
          .from('employees')
          .insert({
            'employee_code': cleanCode,
            'full_name': cleanName,
            'email': cleanEmail,
            'phone': cleanPhone,
            'department': cleanDepartment,
            'designation': cleanDesignation,
            'salary': salaryValue,
            'latitude': latitudeValue,
            'longitude': longitudeValue,
          })
          .select()
          .single();

      final int employeeId = employeeResponse['id'];

      // ------------------------------------------------------------
      // CREATE LOGIN IN registered_users
      // ------------------------------------------------------------

      try {
        await supabase.from('registered_users').insert({
          'employee_id': employeeId,
          'username': cleanEmail,
          'email': cleanEmail,
          'password': 'password123',
          'role': 'employee',
          'is_active': true,
        });
      } catch (authError) {
        // Roll back employee if login creation fails

        await supabase.from('employees').delete().eq('id', employeeId);

        throw Exception(
          'Employee was not created because the login account '
          'could not be created: $authError',
        );
      }

      // ------------------------------------------------------------
      // REFRESH EMPLOYEE LIST
      // ------------------------------------------------------------

      await loadData();

      if (!mounted) return;

      Navigator.of(context).pop();

      showMessage(
        '$cleanName was added successfully.',
      );
    } catch (e) {
      if (!mounted) return;

      showMessage(
        e.toString().replaceFirst(
              'Exception: ',
              '',
            ),
        isError: true,
      );
    }
  }

  // ============================================================
  // OPEN ADD EMPLOYEE SCREEN
  // ============================================================

  Future<void> openAddEmployeeScreen() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddEmployeeScreen(
          departments: departments,
        ),
      ),
    );

    if (result == true) {
      await loadData();
    }
  }

  // ============================================================
  // ADD EMPLOYEE DIALOG
  // ============================================================

  void showAddEmployeeDialog() {
    final formKey = GlobalKey<FormState>();

    final employeeCodeController = TextEditingController();

    final fullNameController = TextEditingController();

    final emailController = TextEditingController();

    final phoneController = TextEditingController();

    final designationController = TextEditingController();

    final salaryController = TextEditingController();

    final latitudeController = TextEditingController();

    final longitudeController = TextEditingController();

    String? selectedDepartment;

    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
            context,
            setDialogState,
          ) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 35,
                vertical: 25,
              ),
              child: Container(
                width: 900,
                constraints: const BoxConstraints(
                  maxWidth: 900,
                  maxHeight: 760,
                ),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: 0.08,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: 0.45,
                      ),
                      blurRadius: 40,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // ==================================================
                    // HEADER
                    // ==================================================

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 20,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFF0C1A30),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: primary.withValues(
                                alpha: 0.15,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.person_add_alt_1_rounded,
                              color: primaryLight,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Add New Employee',
                                  style: TextStyle(
                                    color: textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Create a complete employee profile and login account',
                                  style: TextStyle(
                                    color: textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: isSaving
                                ? null
                                : () {
                                    Navigator.pop(
                                      dialogContext,
                                    );
                                  },
                            icon: const Icon(
                              Icons.close_rounded,
                              color: textSecondary,
                              size: 23,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ==================================================
                    // FORM
                    // ==================================================

                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          26,
                          22,
                          26,
                          10,
                        ),
                        child: Form(
                          key: formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // ========================================
                              // SECTION 1
                              // ========================================

                              sectionHeader(
                                Icons.person_outline_rounded,
                                'Personal Information',
                              ),

                              const SizedBox(height: 14),

                              Row(
                                children: [
                                  Expanded(
                                    child: buildTextField(
                                      controller: employeeCodeController,
                                      label: 'Employee Code',
                                      hint: 'EMP001',
                                      icon: Icons.badge_outlined,
                                      requiredField: true,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: buildTextField(
                                      controller: fullNameController,
                                      label: 'Full Name',
                                      hint: 'John Doe',
                                      icon: Icons.person_outline,
                                      requiredField: true,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),

                              Row(
                                children: [
                                  Expanded(
                                    child: buildTextField(
                                      controller: emailController,
                                      label: 'Email Address',
                                      hint: 'john@company.com',
                                      icon: Icons.email_outlined,
                                      keyboardType: TextInputType.emailAddress,
                                      requiredField: true,
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Email is required';
                                        }

                                        final emailRegex = RegExp(
                                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                        );

                                        if (!emailRegex.hasMatch(
                                          value.trim(),
                                        )) {
                                          return 'Enter a valid email';
                                        }

                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: buildTextField(
                                      controller: phoneController,
                                      label: 'Phone Number',
                                      hint: '+91 9876543210',
                                      icon: Icons.phone_outlined,
                                      keyboardType: TextInputType.phone,
                                      requiredField: true,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 28),

                              // ========================================
                              // SECTION 2
                              // ========================================

                              sectionHeader(
                                Icons.work_outline_rounded,
                                'Job Information',
                              ),

                              const SizedBox(height: 14),

                              Row(
                                children: [
                                  Expanded(
                                    child: buildDepartmentDropdown(
                                      selectedDepartment: selectedDepartment,
                                      onChanged: (value) {
                                        setDialogState(() {
                                          selectedDepartment = value;
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: buildTextField(
                                      controller: designationController,
                                      label: 'Designation',
                                      hint: 'Software Engineer',
                                      icon: Icons.work_outline,
                                      requiredField: true,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),

                              SizedBox(
                                width: double.infinity,
                                child: buildTextField(
                                  controller: salaryController,
                                  label: 'Salary',
                                  hint: '50000',
                                  icon: Icons.currency_rupee_rounded,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  requiredField: true,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Salary is required';
                                    }

                                    final salary = parseNumericValue(
                                      value,
                                      allowCurrencyFormat: true,
                                    );

                                    if (salary == null) {
                                      return 'Enter a valid salary';
                                    }

                                    if (salary < 0) {
                                      return 'Salary cannot be negative';
                                    }

                                    return null;
                                  },
                                ),
                              ),

                              const SizedBox(height: 28),

                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF0B2A20,
                                  ).withValues(
                                    alpha: 0.5,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF22C55E,
                                    ).withValues(
                                      alpha: 0.15,
                                    ),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      color: Color(0xFF4ADE80),
                                      size: 18,
                                    ),
                                    SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        'The employee email will be the login ID. '
                                        'The initial password is password123.',
                                        style: TextStyle(
                                          color: Color(0xFF86EFAC),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 28),

                              // ========================================
                              // SECTION 3
                              // ========================================

                              sectionHeader(
                                Icons.location_on_outlined,
                                'Work Location',
                              ),

                              const SizedBox(height: 5),

                              const Text(
                                'These coordinates are used by the employee geofence.',
                                style: TextStyle(
                                  color: textMuted,
                                  fontSize: 11,
                                ),
                              ),

                              const SizedBox(height: 14),

                              Row(
                                children: [
                                  Expanded(
                                    child: buildTextField(
                                      controller: latitudeController,
                                      label: 'Latitude',
                                      hint: '13.0827',
                                      icon: Icons.location_on_outlined,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                      requiredField: true,
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Latitude is required';
                                        }

                                        final latitude = double.tryParse(
                                          value.trim(),
                                        );

                                        if (latitude == null) {
                                          return 'Invalid latitude';
                                        }

                                        if (latitude < -90 || latitude > 90) {
                                          return 'Must be between -90 and 90';
                                        }

                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: buildTextField(
                                      controller: longitudeController,
                                      label: 'Longitude',
                                      hint: '80.2707',
                                      icon: Icons.location_on_outlined,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                      requiredField: true,
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Longitude is required';
                                        }

                                        final longitude = double.tryParse(
                                          value.trim(),
                                        );

                                        if (longitude == null) {
                                          return 'Invalid longitude';
                                        }

                                        if (longitude < -180 ||
                                            longitude > 180) {
                                          return 'Must be between -180 and 180';
                                        }

                                        return null;
                                      },
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // ==================================================
                    // FOOTER
                    // ==================================================

                    Container(
                      padding: const EdgeInsets.fromLTRB(
                        26,
                        15,
                        26,
                        20,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(
                              alpha: 0.07,
                            ),
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: isSaving
                                ? null
                                : () {
                                    Navigator.pop(
                                      dialogContext,
                                    );
                                  },
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            height: 44,
                            child: ElevatedButton.icon(
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      if (!formKey.currentState!.validate()) {
                                        return;
                                      }

                                      if (selectedDepartment == null ||
                                          selectedDepartment!.trim().isEmpty) {
                                        showMessage(
                                          'Please select a department.',
                                          isError: true,
                                        );
                                        return;
                                      }

                                      setDialogState(() {
                                        isSaving = true;
                                      });

                                      await createEmployee(
                                        employeeCode:
                                            employeeCodeController.text,
                                        fullName: fullNameController.text,
                                        email: emailController.text,
                                        phone: phoneController.text,
                                        department: selectedDepartment!,
                                        designation: designationController.text,
                                        salary: salaryController.text,
                                        latitude: latitudeController.text,
                                        longitude: longitudeController.text,
                                      );

                                      if (mounted) {
                                        setDialogState(() {
                                          isSaving = false;
                                        });
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                              icon: isSaving
                                  ? const SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.add_rounded,
                                      size: 19,
                                    ),
                              label: Text(
                                isSaving ? 'Adding...' : 'Add Employee',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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
        );
      },
    );
  }

  // ============================================================
  // SECTION HEADER
  // ============================================================

  Widget sectionHeader(
    IconData icon,
    String title,
  ) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: primary.withValues(
              alpha: 0.12,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: primaryLight,
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            color: textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // TEXT FIELD
  // ============================================================

  Widget buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool requiredField = false,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator ??
          (requiredField
              ? (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '$label is required';
                  }

                  return null;
                }
              : null),
      style: const TextStyle(
        color: textPrimary,
        fontSize: 14,
      ),
      cursorColor: primaryLight,
      decoration: InputDecoration(
        labelText: requiredField ? '$label *' : label,
        hintText: hint,
        prefixIcon: Icon(
          icon,
          color: textMuted,
          size: 20,
        ),
        suffixIcon: suffixIcon,
        labelStyle: const TextStyle(
          color: textSecondary,
          fontSize: 13,
        ),
        floatingLabelStyle: const TextStyle(
          color: primaryLight,
          fontSize: 13,
        ),
        hintStyle: const TextStyle(
          color: Color(0xFF475569),
          fontSize: 12,
        ),
        filled: true,
        fillColor: input,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(
            color: Colors.white.withValues(
              alpha: 0.07,
            ),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(
            color: Colors.white.withValues(
              alpha: 0.07,
            ),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(
            color: primary,
            width: 1.3,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(
            color: Color(0xFFEF4444),
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(
            color: Color(0xFFEF4444),
          ),
        ),
        errorStyle: const TextStyle(
          color: Color(0xFFF87171),
          fontSize: 10,
        ),
      ),
    );
  }

  // ============================================================
  // DEPARTMENT DROPDOWN
  // ============================================================

  Widget buildDepartmentDropdown({
    required String? selectedDepartment,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: selectedDepartment,
      dropdownColor: const Color(0xFF101D33),
      style: const TextStyle(
        color: textPrimary,
        fontSize: 14,
      ),
      icon: const Icon(
        Icons.keyboard_arrow_down_rounded,
        color: textSecondary,
      ),
      decoration: InputDecoration(
        labelText: 'Department *',
        prefixIcon: const Icon(
          Icons.business_outlined,
          color: textMuted,
          size: 20,
        ),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontSize: 13,
        ),
        floatingLabelStyle: const TextStyle(
          color: primaryLight,
          fontSize: 13,
        ),
        filled: true,
        fillColor: input,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(
            color: Colors.white.withValues(
              alpha: 0.07,
            ),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(
            color: Colors.white.withValues(
              alpha: 0.07,
            ),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(
            color: primary,
            width: 1.3,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(
            color: Color(0xFFEF4444),
          ),
        ),
      ),
      items: departments.isEmpty
          ? const []
          : departments.map(
              (department) {
                return DropdownMenuItem<String>(
                  value: department,
                  child: Text(
                    department,
                    style: const TextStyle(
                      color: textPrimary,
                      fontSize: 14,
                    ),
                  ),
                );
              },
            ).toList(),
      onChanged: onChanged,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Department is required';
        }

        return null;
      },
    );
  }

  // ============================================================
  // DELETE EMPLOYEE
  // ============================================================

  Future<void> deleteEmployee(
    int employeeId,
    String employeeName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: surface,
          title: const Text(
            'Delete Employee?',
            style: TextStyle(
              color: textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'Are you sure you want to delete $employeeName?',
            style: const TextStyle(
              color: textSecondary,
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  false,
                );
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  fontSize: 13,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
              ),
              onPressed: () {
                Navigator.pop(
                  context,
                  true,
                );
              },
              child: const Text(
                'Delete',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      // Delete the employee login record
      await supabase.from('registered_users').delete().eq(
            'employee_id',
            employeeId,
          );

      // Delete employee
      await supabase.from('employees').delete().eq(
            'id',
            employeeId,
          );

      await loadData();

      if (!mounted) return;

      showMessage(
        '$employeeName was deleted.',
      );
    } catch (e) {
      if (!mounted) return;

      showMessage(
        'Unable to delete employee: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // EMPLOYEE CARD
  // ============================================================

  Widget employeeCard(
    Map<String, dynamic> employee,
  ) {
    final name = employee['full_name']?.toString() ?? 'Unknown Employee';

    final code = employee['employee_code']?.toString() ?? '—';

    final department = employee['department']?.toString() ?? '—';

    final designation = employee['designation']?.toString() ?? '—';

    final email = employee['email']?.toString() ?? '—';

    final phone = employee['phone']?.toString() ?? '—';

    final salary = employee['salary']?.toString() ?? '0';

    final id = employee['id'] as int;

    return Container(
      margin: const EdgeInsets.only(
        bottom: 12,
      ),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(
            alpha: 0.07,
          ),
        ),
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: primary.withValues(
                alpha: 0.13,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(
                  color: primaryLight,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),

          const SizedBox(width: 14),

          // Name
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: primary.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(
                          5,
                        ),
                      ),
                      child: Text(
                        code,
                        style: const TextStyle(
                          color: primaryLight,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  designation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          // Department
          Expanded(
            flex: 2,
            child: Text(
              department,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: primaryLight,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          // Email
          Expanded(
            flex: 3,
            child: Text(
              email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: textSecondary,
                fontSize: 11,
              ),
            ),
          ),

          // Phone
          Expanded(
            flex: 2,
            child: Text(
              phone,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: textSecondary,
                fontSize: 11,
              ),
            ),
          ),

          // Salary
          SizedBox(
            width: 90,
            child: Text(
              '₹$salary',
              style: const TextStyle(
                color: textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          // Delete
          IconButton(
            tooltip: 'Delete employee',
            onPressed: () {
              deleteEmployee(
                id,
                name,
              );
            },
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Color(0xFFEF4444),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: primary.withValues(
                alpha: 0.10,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.people_outline_rounded,
              color: primaryLight,
              size: 34,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'No Employees Found',
            style: TextStyle(
              color: textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Add your first employee to get started.',
            style: TextStyle(
              color: textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: openAddEmployeeScreen,
            icon: const Icon(
              Icons.person_add_alt_1,
              size: 18,
            ),
            label: const Text(
              'Add Employee',
              style: TextStyle(
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SNACKBAR
  // ============================================================

  void showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              isError ? const Color(0xFF7F1D1D) : const Color(0xFF065F46),
          content: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
          ),
        ),
      );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: const Color(0xFF06142E),
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Employee Management',
              style: TextStyle(
                color: textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 3),
            Text(
              'Manage employees and access credentials',
              style: TextStyle(
                color: textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loadData,
            icon: const Icon(
              Icons.refresh_rounded,
              color: textSecondary,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: primary,
              ),
            )
          : employees.isEmpty
              ? emptyState()
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    22,
                    22,
                    22,
                    100,
                  ),
                  children: [
                    // ==============================================
                    // TOP BAR
                    // ==============================================

                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'All Employees',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withValues(
                              alpha: 0.10,
                            ),
                            borderRadius: BorderRadius.circular(
                              7,
                            ),
                          ),
                          child: Text(
                            '${employees.length} Employees',
                            style: const TextStyle(
                              color: primaryLight,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // ==============================================
                    // TABLE HEADER
                    // ==============================================

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFF101F37,
                        ),
                        borderRadius: BorderRadius.circular(
                          10,
                        ),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 62,
                          ),
                          const Expanded(
                            flex: 3,
                            child: Text(
                              'EMPLOYEE',
                              style: TextStyle(
                                color: textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Expanded(
                            flex: 2,
                            child: Text(
                              'DEPARTMENT',
                              style: TextStyle(
                                color: textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Expanded(
                            flex: 3,
                            child: Text(
                              'EMAIL',
                              style: TextStyle(
                                color: textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Expanded(
                            flex: 2,
                            child: Text(
                              'PHONE',
                              style: TextStyle(
                                color: textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(
                            width: 90,
                            child: Text(
                              'SALARY',
                              style: TextStyle(
                                color: textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(
                            width: 48,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ==============================================
                    // EMPLOYEES
                    // ==============================================

                    ...employees.map(
                      employeeCard,
                    ),
                  ],
                ),

      // ==========================================================
      // ADD BUTTON
      // ==========================================================

      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        onPressed: openAddEmployeeScreen,
        icon: const Icon(
          Icons.person_add_alt_1_rounded,
          size: 20,
        ),
        label: const Text(
          'Add Employee',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
