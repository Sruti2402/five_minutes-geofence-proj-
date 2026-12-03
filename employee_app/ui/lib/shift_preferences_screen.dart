
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ShiftPreferencesScreen extends StatefulWidget {
  const ShiftPreferencesScreen({super.key});

  @override
  State<ShiftPreferencesScreen> createState() =>
      _ShiftPreferencesScreenState();
}

class _ShiftPreferencesScreenState extends State<ShiftPreferencesScreen> {
  final supabase = Supabase.instance.client;
  final notesController = TextEditingController();

  int? employeeId;
  int maxHours = 40;
  int maxConsecutiveDays = 6;

  bool canWorkNight = true;
  bool isLoading = true;
  bool isSaving = false;
  bool isSubmitted = false;

  String? shiftLoadError;

  DateTime selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month + 1,
    1,
  );

  List<Map<String, dynamic>> shifts = [];
  List<int?> rankedShiftIds = [null, null, null];

  // 0 = Sunday, 1 = Monday ... 6 = Saturday
  final Map<int, String> weeklyAvailability = {
    for (int i = 0; i < 7; i++) i: 'Available',
  };

  final Map<DateTime, String> unavailableDates = {};

  final List<String> weekdays = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  int? preferenceId;

  @override
  void initState() {
    super.initState();
    loadPreferences();
  }

  @override
  void dispose() {
    notesController.dispose();
    super.dispose();
  }

  String dateString(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  String monthString(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-01';
  }

  Future<void> loadShifts() async {
    try {
      final response = await supabase
          .from('shifts')
          .select(
            'id, shift_code, shift_name, start_time, end_time, is_active, sort_order',
          )
          .eq('is_active', true)
          .order('sort_order');

      debugPrint('SHIFTS RESPONSE: $response');
      debugPrint('SHIFTS COUNT: ${response.length}');

      if (!mounted) return;

      setState(() {
        shifts = List<Map<String, dynamic>>.from(response);
        shiftLoadError = shifts.isEmpty
            ? 'Supabase returned no active shifts.'
            : null;
      });
    } catch (e, stackTrace) {
      debugPrint('SHIFT LOADING ERROR: $e');
      debugPrint('$stackTrace');

      if (mounted) {
        setState(() {
          shifts = [];
          shiftLoadError = e.toString();
        });
      }
    }
  }

  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedId = prefs.getInt('employee_id');

      if (savedId == null) {
        throw Exception(
          'Employee ID not found. Please log out and log in again.',
        );
      }

      employeeId = savedId;

      await loadShifts();
      await loadMonthData();

      if (mounted) {
        setState(() => isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        showMessage('Could not load preferences: $e');
      }
    }
  }

  Future<void> loadMonthData() async {
    final id = employeeId;
    if (id == null) return;

    final row = await supabase
        .from('employee_shift_preferences')
        .select()
        .eq('employee_id', id)
        .eq('month_start', monthString(selectedMonth))
        .maybeSingle();

    preferenceId = null;
    isSubmitted = false;
    maxHours = 40;
    maxConsecutiveDays = 6;
    canWorkNight = true;
    rankedShiftIds = [null, null, null];
    notesController.clear();
    unavailableDates.clear();

    for (int i = 0; i < 7; i++) {
      weeklyAvailability[i] = 'Available';
    }

    if (row == null) {
      if (mounted) setState(() {});
      return;
    }

    preferenceId = (row['id'] as num).toInt();

    isSubmitted = row['submission_status'] == 'Submitted';
    canWorkNight = row['can_work_night'] ?? true;

    maxHours =
        (row['max_hours_per_week'] as num?)?.toInt() ?? 40;

    maxConsecutiveDays =
        (row['max_consecutive_work_days'] as num?)?.toInt() ?? 6;

    // Correct database column name.
    notesController.text =
        row['additional_notes']?.toString() ?? '';

    final preferredRows = await supabase
        .from('employee_shift_preferred_shifts')
        .select('shift_id, preference_rank')
        .eq('preference_id', preferenceId!);

    for (final item in preferredRows) {
      final rank = (item['preference_rank'] as num).toInt();

      if (rank >= 1 && rank <= 3) {
        rankedShiftIds[rank - 1] =
            (item['shift_id'] as num).toInt();
      }
    }

    final availabilityRows = await supabase
        .from('employee_shift_weekly_availability')
        .select('weekday, availability_status')
        .eq('preference_id', preferenceId!);

    for (final item in availabilityRows) {
      final day = (item['weekday'] as num).toInt();

      if (day >= 0 && day <= 6) {
        weeklyAvailability[day] =
            item['availability_status'].toString();
      }
    }

    final unavailableRows = await supabase
        .from('employee_shift_unavailable_dates')
        .select('unavailable_date, reason')
        .eq('preference_id', preferenceId!);

    for (final item in unavailableRows) {
      final parsed = DateTime.parse(item['unavailable_date']);

      unavailableDates[
          DateTime(parsed.year, parsed.month, parsed.day)] =
          item['reason']?.toString() ?? '';
    }

    if (mounted) setState(() {});
  }

  Future<void> chooseMonth() async {
    if (isSaving) return;

    final picked = await showDatePicker(
      context: context,
      initialDate: selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Select any date in the roster month',
    );

    if (picked == null) return;

    setState(() {
      selectedMonth = DateTime(picked.year, picked.month, 1);
      isLoading = true;
    });

    try {
      await loadMonthData();
    } catch (e) {
      showMessage('Could not load this month: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> addUnavailableDate() async {
    if (isSubmitted) return;

    final firstDay =
        DateTime(selectedMonth.year, selectedMonth.month, 1);

    final lastDay =
        DateTime(selectedMonth.year, selectedMonth.month + 1, 0);

    final picked = await showDatePicker(
      context: context,
      initialDate: firstDay,
      firstDate: firstDay,
      lastDate: lastDay,
      helpText: 'Select an unavailable date',
    );

    if (picked == null) return;

    setState(() {
      unavailableDates[
          DateTime(picked.year, picked.month, picked.day)] = '';
    });
  }

  Future<void> savePreferences({required bool submit}) async {
    if (employeeId == null) {
      showMessage('Employee ID is missing. Please log in again.');
      return;
    }

    final selectedIds = rankedShiftIds.whereType<int>().toList();

    if (selectedIds.toSet().length != selectedIds.length) {
      showMessage(
        'Please select a different shift for each preference.',
      );
      return;
    }

    if (isSubmitted) {
      showMessage(
        'These preferences have already been submitted.',
      );
      return;
    }

    setState(() => isSaving = true);

    try {
      // Save the parent preference record.
      // IMPORTANT: Database column is additional_notes.
      final preference = await supabase
          .from('employee_shift_preferences')
          .upsert({
            'employee_id': employeeId,
            'month_start': monthString(selectedMonth),
            'can_work_night': canWorkNight,
            'max_hours_per_week': maxHours,
            'max_consecutive_work_days': maxConsecutiveDays,
            'additional_notes': notesController.text.trim(),
            'submission_status': 'Draft',
            'submitted_at': null,
          }, onConflict: 'employee_id,month_start')
          .select('id')
          .single();

      final id = (preference['id'] as num).toInt();
      preferenceId = id;

      // Remove existing child records before replacing them.
      await supabase
          .from('employee_shift_preferred_shifts')
          .delete()
          .eq('preference_id', id);

      await supabase
          .from('employee_shift_weekly_availability')
          .delete()
          .eq('preference_id', id);

      await supabase
          .from('employee_shift_unavailable_dates')
          .delete()
          .eq('preference_id', id);

      // Save ranked shift preferences.
      final preferredInserts = <Map<String, dynamic>>[];

      for (int i = 0; i < rankedShiftIds.length; i++) {
        final shiftId = rankedShiftIds[i];

        if (shiftId != null) {
          preferredInserts.add({
            'preference_id': id,
            'shift_id': shiftId,
            'preference_rank': i + 1,
          });
        }
      }

      if (preferredInserts.isNotEmpty) {
        await supabase
            .from('employee_shift_preferred_shifts')
            .insert(preferredInserts);
      }

      // Save all seven weekdays.
      final availabilityInserts = List.generate(7, (day) {
        return {
          'preference_id': id,
          'weekday': day,
          'availability_status': weeklyAvailability[day],
        };
      });

      await supabase
          .from('employee_shift_weekly_availability')
          .insert(availabilityInserts);

      // Save specific unavailable dates.
      if (unavailableDates.isNotEmpty) {
        final dateInserts = unavailableDates.entries.map((entry) {
          return {
            'preference_id': id,
            'unavailable_date': dateString(entry.key),
            'reason': entry.value,
          };
        }).toList();

        await supabase
            .from('employee_shift_unavailable_dates')
            .insert(dateInserts);
      }

      // Mark as submitted only after all preference records save.
      if (submit) {
        await supabase
            .from('employee_shift_preferences')
            .update({
              'submission_status': 'Submitted',
              'submitted_at':
                  DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', id);
      }

      if (!mounted) return;

      setState(() {
        isSubmitted = submit;
      });

      showMessage(
        submit
            ? 'Your monthly preferences have been submitted.'
            : 'Your preferences have been saved as a draft.',
      );
    } catch (e, stackTrace) {
      debugPrint('PREFERENCE SAVE ERROR: $e');
      debugPrint('$stackTrace');

      if (mounted) {
        showMessage('Could not save preferences: $e');
      }
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String monthLabel() {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return '${months[selectedMonth.month - 1]} ${selectedMonth.year}';
  }

  Widget sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101D32),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: child,
    );
  }

  Widget buildShiftRanking() {
    return panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (shiftLoadError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Could not load shifts: $shiftLoadError',
                style: const TextStyle(
                  color: Colors.orangeAccent,
                ),
              ),
            ),

          if (shifts.isEmpty && shiftLoadError == null)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'No active shifts were returned from Supabase.',
                style: TextStyle(color: Colors.orangeAccent),
              ),
            ),

          ...List.generate(3, (index) {
            final labels = [
              'First preference',
              'Second preference',
              'Third preference',
            ];

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<int?>(
                initialValue: rankedShiftIds[index],
                isExpanded: true,
                dropdownColor: const Color(0xFF101D32),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: labels[index],
                  labelStyle: const TextStyle(color: Colors.white70),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('No preference'),
                  ),

                  ...shifts.map((shift) {
                    final id = (shift['id'] as num).toInt();

                    final start =
                        shift['start_time'].toString().substring(0, 5);

                    final end =
                        shift['end_time'].toString().substring(0, 5);

                    return DropdownMenuItem<int?>(
                      value: id,
                      enabled: !rankedShiftIds.asMap().entries.any(
                        (entry) =>
                            entry.key != index && entry.value == id,
                      ),
                      child: Text(
                        '${shift['shift_name']} ($start–$end)',
                      ),
                    );
                  }),
                ],
                onChanged: isSubmitted || shifts.isEmpty
                    ? null
                    : (value) {
                        setState(() {
                          rankedShiftIds[index] = value;
                        });
                      },
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget buildWeeklyAvailability() {
    return panel(
      child: Column(
        children: List.generate(7, (day) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    weekdays[day],
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: weeklyAvailability[day],
                  dropdownColor: const Color(0xFF101D32),
                  style: const TextStyle(color: Colors.white),
                  items: const [
                    DropdownMenuItem(
                      value: 'Available',
                      child: Text('Available'),
                    ),
                    DropdownMenuItem(
                      value: 'Unavailable',
                      child: Text('Unavailable'),
                    ),
                    DropdownMenuItem(
                      value: 'Preferred Off',
                      child: Text('Preferred off'),
                    ),
                  ],
                  onChanged: isSubmitted
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() {
                              weeklyAvailability[day] = value;
                            });
                          }
                        },
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget buildUnavailableDates() {
    final dates = unavailableDates.keys.toList()..sort();

    return panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (dates.isEmpty)
            const Text(
              'No specific unavailable dates added.',
              style: TextStyle(color: Colors.white60),
            ),

          ...dates.map((date) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                dateString(date),
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Unavailable',
                style: TextStyle(color: Colors.white60),
              ),
              trailing: isSubmitted
                  ? null
                  : IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.redAccent,
                      ),
                      onPressed: () {
                        setState(() {
                          unavailableDates.remove(date);
                        });
                      },
                    ),
            );
          }),

          if (!isSubmitted)
            TextButton.icon(
              onPressed: addUnavailableDate,
              icon: const Icon(Icons.add),
              label: const Text('Add unavailable date'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF050B18),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Shift Preferences',
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Submit your availability and preferred shifts for the monthly roster.',
              style: TextStyle(color: Colors.white60),
            ),

            const SizedBox(height: 20),

            panel(
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month,
                    color: Colors.cyanAccent,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      monthLabel(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: chooseMonth,
                    child: const Text('Change'),
                  ),
                ],
              ),
            ),

            if (isSubmitted) ...[
              const SizedBox(height: 12),
              const Text(
                'Submitted — editing is currently locked. Contact HR if changes are required.',
                style: TextStyle(color: Colors.greenAccent),
              ),
            ],

            sectionTitle(
              '1. Preferred shifts',
              'Rank the shifts in order of preference. You may leave a rank blank.',
            ),

            buildShiftRanking(),

            sectionTitle(
              '2. Weekly availability',
              'Choose your usual availability for each day of the week.',
            ),

            buildWeeklyAvailability(),

            sectionTitle(
              '3. Specific unavailable dates',
              'Mark dates in this month when you cannot work.',
            ),

            buildUnavailableDates(),

            sectionTitle(
              '4. Work restrictions',
              'Tell HR about your working limits.',
            ),

            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'I can work night shifts',
                      style: TextStyle(color: Colors.white),
                    ),
                    value: canWorkNight,
                    activeThumbColor: Colors.cyanAccent,
                    onChanged: isSubmitted
                        ? null
                        : (value) {
                            setState(() => canWorkNight = value);
                          },
                  ),

                  const Divider(color: Colors.white12),

                  Text(
                    'Maximum hours per week: $maxHours',
                    style: const TextStyle(color: Colors.white),
                  ),

                  Slider(
                    value: maxHours.toDouble(),
                    min: 8,
                    max: 60,
                    divisions: 13,
                    label: '$maxHours hours',
                    onChanged: isSubmitted
                        ? null
                        : (value) {
                            setState(() {
                              maxHours = value.round();
                            });
                          },
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Maximum consecutive working days: $maxConsecutiveDays',
                    style: const TextStyle(color: Colors.white),
                  ),

                  Slider(
                    value: maxConsecutiveDays.toDouble(),
                    min: 1,
                    max: 14,
                    divisions: 13,
                    label: '$maxConsecutiveDays days',
                    onChanged: isSubmitted
                        ? null
                        : (value) {
                            setState(() {
                              maxConsecutiveDays = value.round();
                            });
                          },
                  ),
                ],
              ),
            ),

            sectionTitle(
              '5. Additional notes',
              'Add any other information HR should consider.',
            ),

            TextField(
              controller: notesController,
              enabled: !isSubmitted,
              maxLines: 4,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Enter additional notes...',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF101D32),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),

            const SizedBox(height: 24),

            if (!isSubmitted) ...[
              OutlinedButton(
                onPressed: isSaving
                    ? null
                    : () => savePreferences(submit: false),
                child: const Text('Save draft'),
              ),

              const SizedBox(height: 10),

              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () => savePreferences(submit: true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Submit monthly preferences'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
