import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AddEmployeeScreen extends StatefulWidget {
  final List<String> departments;

  const AddEmployeeScreen({
    super.key,
    required this.departments,
  });

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  final SupabaseClient supabase = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();

  final employeeCodeController = TextEditingController();
  final fullNameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final designationController = TextEditingController();
  final salaryController = TextEditingController();
  final latitudeController = TextEditingController();
  final longitudeController = TextEditingController();
  final newDepartmentController = TextEditingController();

  String? selectedDepartment;
  String? selectedStatus = 'Active';
  DateTime joiningDate = DateTime.now();
  List<Map<String, dynamic>> hrUsers = [];
  Map<String, dynamic>? selectedHr;

  bool isLoadingHrUsers = true;
  bool isSaving = false;
  String? hrUsersError;

  static const Color background = Color(0xFF020817);
  static const Color card = Color(0xFF0B1628);
  static const Color input = Color(0xFF0D1B30);
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryLight = Color(0xFF60A5FA);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    loadHrUsers();
  }

  @override
  void dispose() {
    employeeCodeController.dispose();
    fullNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    designationController.dispose();
    salaryController.dispose();
    latitudeController.dispose();
    longitudeController.dispose();
    newDepartmentController.dispose();
    super.dispose();
  }

  Future<void> loadHrUsers() async {
    try {
      final response = await supabase
          .from('hr_admins')
          .select('id, full_name, email')
          .order('full_name');

      if (!mounted) return;

      setState(() {
        hrUsers = List<Map<String, dynamic>>.from(response);
        hrUsersError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        hrUsersError = 'Unable to load HR users: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoadingHrUsers = false;
        });
      }
    }
  }

  double? parseNumber(String input, {bool allowCurrency = false}) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.replaceAll(',', '');
    final value = allowCurrency
        ? normalized.replaceAll(RegExp(r'[^0-9.\-]'), '')
        : normalized;
    if (value.isEmpty) return null;
    return double.tryParse(value);
  }

  String formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String displayDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year.toString().padLeft(4, '0')}';
  }

  String? validateRequired(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  String generateTemporaryPassword() {
    const characters =
        'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#\$%';
    final random = Random.secure();
    return List.generate(
      16,
      (_) => characters[random.nextInt(characters.length)],
    ).join();
  }

  Future<void> selectJoiningDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: joiningDate,
      firstDate: DateTime(1950),
      lastDate: DateTime(2200),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: primary,
            surface: card,
          ),
        ),
        child: child!,
      ),
    );

    if (date != null && mounted) {
      setState(() {
        joiningDate = date;
      });
    }
  }

  Future<void> addEmployee() async {
    if (isSaving || !_formKey.currentState!.validate()) return;

    final department = (selectedDepartment ??
            (widget.departments.isEmpty ? newDepartmentController.text : ''))
        .trim();
    if (department.isEmpty) {
      showMessage('Select a department', isError: true);
      return;
    }

    final hrId = selectedHr?['id'];
    if (hrId == null) {
      showMessage('Select the HR user responsible for this employee',
          isError: true);
      return;
    }

    final salary = parseNumber(
      salaryController.text,
      allowCurrency: true,
    );
    final latitude = parseNumber(latitudeController.text);
    final longitude = parseNumber(longitudeController.text);

    if (salary == null || salary < 0) {
      showMessage('Enter a valid non-negative salary', isError: true);
      return;
    }
    if (latitude == null || latitude < -90 || latitude > 90) {
      showMessage('Enter a valid latitude between -90 and 90', isError: true);
      return;
    }
    if (longitude == null || longitude < -180 || longitude > 180) {
      showMessage('Enter a valid longitude between -180 and 180',
          isError: true);
      return;
    }
    if (selectedStatus == null) {
      showMessage('Select an employment status', isError: true);
      return;
    }

    setState(() {
      isSaving = true;
    });

    final employeeCode = employeeCodeController.text.trim();
    final fullName = fullNameController.text.trim();
    final email = emailController.text.trim().toLowerCase();
    final phone = phoneController.text.trim();
    final designation = designationController.text.trim();
    final temporaryPassword = generateTemporaryPassword();
    int? employeeId;
    var loginCreated = false;

    try {
      final existingCode = await supabase
          .from('employees')
          .select('id')
          .eq('employee_code', employeeCode)
          .maybeSingle();

      if (existingCode != null) {
        throw Exception('Employee code already exists.');
      }

      final existingEmail = await supabase
          .from('employees')
          .select('id')
          .eq('email', email)
          .maybeSingle();

      if (existingEmail != null) {
        throw Exception('An employee with this email already exists.');
      }

      final existingLogin = await supabase
          .from('registered_users')
          .select('username')
          .eq('username', email)
          .maybeSingle();

      if (existingLogin != null) {
        throw Exception('A login account already exists for this email.');
      }

      final employeeResponse = await supabase
          .from('employees')
          .insert({
            'employee_code': employeeCode,
            'full_name': fullName,
            'email': email,
            'phone': phone,
            'department': department,
            'designation': designation,
            'salary': salary,
            'joining_date': formatDate(joiningDate),
            'status': selectedStatus,
            'hr_id': hrId,
            'latitude': latitude,
            'longitude': longitude,
          })
          .select('id')
          .single();

      final returnedId = employeeResponse['id'];
      if (returnedId is! int) {
        throw const FormatException(
          'Supabase returned an invalid employee ID.',
        );
      }
      employeeId = returnedId;

      await supabase.from('registered_users').insert({
        'employee_id': employeeId,
        'username': email,
        'email': email,
        'password': temporaryPassword,
        'role': 'employee',
        'is_active': true,
      });
      loginCreated = true;

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: card,
          title: const Text(
            'Employee added',
            style: TextStyle(color: textPrimary),
          ),
          content: SelectableText(
            'Login ID: $email\nTemporary password: $temporaryPassword\n\n'
            'Share this temporary password securely with the employee.',
            style: const TextStyle(color: textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      );

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (employeeId != null && !loginCreated) {
        try {
          await supabase.from('employees').delete().eq('id', employeeId);
        } catch (rollbackError) {
          if (mounted) {
            showMessage(
              'Login account creation failed ($error); employee cleanup '
              'also failed ($rollbackError). Please check the records in '
              'Supabase.',
              isError: true,
            );
          }
          return;
        }
      }
      if (mounted) {
        showMessage(
          error.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.red.shade700 : null,
        ),
      );
  }

  Widget buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !isSaving,
      keyboardType: keyboardType,
      style: const TextStyle(color: textPrimary, fontSize: 14),
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: textSecondary),
        hintStyle: const TextStyle(color: textMuted, fontSize: 13),
        filled: true,
        fillColor: input,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: primary, width: 1.2),
        ),
      ),
    );
  }

  Widget buildSection({
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: textMuted, fontSize: 12),
          ),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }

  Widget buildDepartmentDropdown() {
    final departments = widget.departments.toSet().toList()..sort();
    if (departments.isEmpty) {
      return TextFormField(
        controller: newDepartmentController,
        enabled: !isSaving,
        style: const TextStyle(color: textPrimary, fontSize: 14),
        validator: (value) => validateRequired(value, 'Department'),
        decoration: InputDecoration(
          labelText: 'Department *',
          hintText: 'Enter department name',
          labelStyle: const TextStyle(color: textSecondary),
          hintStyle: const TextStyle(color: textMuted, fontSize: 13),
          filled: true,
          fillColor: input,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      );
    }
    return DropdownButtonFormField<String>(
      initialValue: selectedDepartment,
      dropdownColor: card,
      style: const TextStyle(color: textPrimary, fontSize: 14),
      decoration: InputDecoration(
        labelText: 'Department',
        labelStyle: const TextStyle(color: textSecondary),
        filled: true,
        fillColor: input,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
      hint: const Text(
        'Select department',
        style: TextStyle(color: textMuted, fontSize: 13),
      ),
      items: departments
          .map(
            (department) => DropdownMenuItem<String>(
              value: department,
              child: Text(department),
            ),
          )
          .toList(),
      onChanged: isSaving
          ? null
          : (value) => setState(() => selectedDepartment = value),
    );
  }

  Widget buildHrDropdown() {
    if (isLoadingHrUsers) {
      return const LinearProgressIndicator(color: primary);
    }
    if (hrUsersError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(hrUsersError!, style: const TextStyle(color: Colors.redAccent)),
          TextButton(
            onPressed: isSaving ? null : loadHrUsers,
            child: const Text('Retry'),
          ),
        ],
      );
    }
    if (hrUsers.isEmpty) {
      return const Text(
        'No HR users were found. Add an HR user before creating an employee.',
        style: TextStyle(color: Colors.orangeAccent),
      );
    }

    return DropdownButtonFormField<Map<String, dynamic>>(
      initialValue: selectedHr,
      dropdownColor: card,
      style: const TextStyle(color: textPrimary, fontSize: 14),
      decoration: InputDecoration(
        labelText: 'Assigned HR',
        labelStyle: const TextStyle(color: textSecondary),
        filled: true,
        fillColor: input,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
      hint: const Text(
        'Select responsible HR user',
        style: TextStyle(color: textMuted, fontSize: 13),
      ),
      items: hrUsers
          .map(
            (hr) => DropdownMenuItem<Map<String, dynamic>>(
              value: hr,
              child: Text(
                '${hr['full_name'] ?? hr['email'] ?? 'HR user'}'
                '${hr['email'] == null ? '' : ' (${hr['email']})'}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged:
          isSaving ? null : (value) => setState(() => selectedHr = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: const Color(0xFF06142E),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: textPrimary),
          onPressed: isSaving ? null : () => Navigator.pop(context),
        ),
        title: const Text(
          'Add Employee',
          style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Employee Information',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Enter the employee details to create their profile and login.',
                      style: TextStyle(color: textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    buildSection(
                      title: 'Basic Information',
                      subtitle: 'Employee identity and contact details',
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final narrow = constraints.maxWidth < 600;
                            final fields = [
                              buildTextField(
                                label: 'Employee Code *',
                                hint: 'EMP051',
                                controller: employeeCodeController,
                                validator: (value) =>
                                    validateRequired(value, 'Employee code'),
                              ),
                              buildTextField(
                                label: 'Full Name *',
                                hint: 'Enter full name',
                                controller: fullNameController,
                                validator: (value) =>
                                    validateRequired(value, 'Full name'),
                              ),
                              buildTextField(
                                label: 'Email *',
                                hint: 'employee@company.com',
                                controller: emailController,
                                keyboardType: TextInputType.emailAddress,
                                validator: (value) {
                                  final required =
                                      validateRequired(value, 'Email');
                                  if (required != null) return required;
                                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(value!.trim())) {
                                    return 'Enter a valid email address';
                                  }
                                  return null;
                                },
                              ),
                              buildTextField(
                                label: 'Phone *',
                                hint: 'Enter phone number',
                                controller: phoneController,
                                keyboardType: TextInputType.phone,
                                validator: (value) =>
                                    validateRequired(value, 'Phone number'),
                              ),
                            ];
                            if (narrow) {
                              return Column(
                                children: [
                                  for (var i = 0; i < fields.length; i++) ...[
                                    fields[i],
                                    if (i < fields.length - 1)
                                      const SizedBox(height: 16),
                                  ],
                                ],
                              );
                            }
                            return Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: fields[0]),
                                    const SizedBox(width: 16),
                                    Expanded(child: fields[1]),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(child: fields[2]),
                                    const SizedBox(width: 16),
                                    Expanded(child: fields[3]),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    buildSection(
                      title: 'Employment Information',
                      subtitle: 'Department, role, salary and assignment',
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final narrow = constraints.maxWidth < 600;
                            final departmentAndDesignation = [
                              buildDepartmentDropdown(),
                              buildTextField(
                                label: 'Designation *',
                                hint: 'Software Engineer',
                                controller: designationController,
                                validator: (value) =>
                                    validateRequired(value, 'Designation'),
                              ),
                            ];
                            final deptRow = narrow
                                ? Column(
                                    children: [
                                      departmentAndDesignation[0],
                                      const SizedBox(height: 16),
                                      departmentAndDesignation[1],
                                    ],
                                  )
                                : Row(
                                    children: [
                                      Expanded(
                                        child: departmentAndDesignation[0],
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: departmentAndDesignation[1],
                                      ),
                                    ],
                                  );

                            return Column(
                              children: [
                                deptRow,
                                const SizedBox(height: 16),
                                if (narrow) ...[
                                  buildTextField(
                                    label: 'Salary *',
                                    hint: '50000',
                                    controller: salaryController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Salary is required';
                                      }
                                      final parsed = parseNumber(
                                        value,
                                        allowCurrency: true,
                                      );
                                      if (parsed == null) {
                                        return 'Enter a valid salary';
                                      }
                                      if (parsed < 0) {
                                        return 'Salary cannot be negative';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  _buildJoiningDateField(),
                                  const SizedBox(height: 16),
                                  _buildStatusDropdown(),
                                ] else ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: buildTextField(
                                          label: 'Salary *',
                                          hint: '50000',
                                          controller: salaryController,
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          validator: (value) {
                                            if (value == null ||
                                                value.trim().isEmpty) {
                                              return 'Salary is required';
                                            }
                                            final parsed = parseNumber(
                                              value,
                                              allowCurrency: true,
                                            );
                                            if (parsed == null) {
                                              return 'Enter a valid salary';
                                            }
                                            if (parsed < 0) {
                                              return 'Salary cannot be negative';
                                            }
                                            return null;
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(child: _buildJoiningDateField()),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  _buildStatusDropdown(),
                                ],
                                const SizedBox(height: 16),
                                buildHrDropdown(),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    buildSection(
                      title: 'Office Location',
                      subtitle:
                          'Enter office coordinates used for geofence attendance.',
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final latitude = buildTextField(
                              label: 'Office Latitude *',
                              hint: '13.0827',
                              controller: latitudeController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                                signed: true,
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Latitude is required';
                                }
                                final number = parseNumber(value);
                                if (number == null ||
                                    number < -90 ||
                                    number > 90) {
                                  return 'Enter a latitude from -90 to 90';
                                }
                                return null;
                              },
                            );
                            final longitude = buildTextField(
                              label: 'Office Longitude *',
                              hint: '80.2707',
                              controller: longitudeController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                                signed: true,
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Longitude is required';
                                }
                                final number = parseNumber(value);
                                if (number == null ||
                                    number < -180 ||
                                    number > 180) {
                                  return 'Enter a longitude from -180 to 180';
                                }
                                return null;
                              },
                            );
                            if (constraints.maxWidth < 600) {
                              return Column(
                                children: [
                                  latitude,
                                  const SizedBox(height: 16),
                                  longitude,
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: latitude),
                                const SizedBox(width: 16),
                                Expanded(child: longitude),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: primary.withValues(alpha: 0.20),
                        ),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            color: primaryLight,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'The employee email will be their login ID. '
                              'A temporary password will be generated when '
                              'the account is created.',
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(
                        spacing: 12,
                        children: [
                          TextButton(
                            onPressed:
                                isSaving ? null : () => Navigator.pop(context),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(color: textSecondary),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: isSaving || isLoadingHrUsers
                                ? null
                                : addEmployee,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 15,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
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
                                : const Icon(Icons.person_add_alt_1_rounded),
                            label:
                                Text(isSaving ? 'Adding...' : 'Add Employee'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildJoiningDateField() {
    return InkWell(
      onTap: isSaving ? null : selectJoiningDate,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Joining Date *',
          labelStyle: const TextStyle(color: textSecondary),
          filled: true,
          fillColor: input,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                displayDate(joiningDate),
                style: const TextStyle(color: textPrimary, fontSize: 14),
              ),
            ),
            const Icon(Icons.calendar_month, color: primaryLight, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: selectedStatus,
      dropdownColor: card,
      style: const TextStyle(color: textPrimary, fontSize: 14),
      decoration: InputDecoration(
        labelText: 'Employment Status *',
        labelStyle: const TextStyle(color: textSecondary),
        filled: true,
        fillColor: input,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
      items: const [
        DropdownMenuItem(value: 'Active', child: Text('Active')),
        DropdownMenuItem(value: 'Inactive', child: Text('Inactive')),
      ],
      onChanged:
          isSaving ? null : (value) => setState(() => selectedStatus = value),
    );
  }
}
