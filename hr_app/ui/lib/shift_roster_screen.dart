
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

class ShiftRosterScreen extends StatefulWidget {
  const ShiftRosterScreen({super.key});

  @override
  State<ShiftRosterScreen> createState() => _ShiftRosterScreenState();
}

class _ShiftRosterScreenState extends State<ShiftRosterScreen> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> preferences = [];

  bool isLoading = true;

  DateTime selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month + 1,
    1,
  );

  final List<String> weekdays = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  @override
  void initState() {
    super.initState();
    fetchPreferences();
  }

  String monthString(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-01';
  }

  String monthLabel() {
    const months = [
      'January', 'February', 'March', 'April',
      'May', 'June', 'July', 'August',
      'September', 'October', 'November', 'December'
    ];

    return '${months[selectedMonth.month - 1]} ${selectedMonth.year}';
  }

  String formatTime(dynamic value) {
    if (value == null) return '--:--';

    final time = value.toString();
    return time.length >= 5 ? time.substring(0, 5) : time;
  }

  String formatDate(dynamic value) {
    if (value == null) return '';

    final date = DateTime.parse(value.toString());
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Future<void> chooseMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Select roster month',
    );

    if (picked == null) return;

    setState(() {
      selectedMonth = DateTime(picked.year, picked.month, 1);
    });

    await fetchPreferences();
  }

  Future<void> fetchPreferences() async {
    setState(() => isLoading = true);

    try {
      // 1. Fetch employee preference submissions.
      final preferenceResponse = await supabase
          .from('employee_shift_preferences')
          .select()
          .eq('month_start', monthString(selectedMonth))
          .order('created_at', ascending: false);

      final preferenceRows =
          List<Map<String, dynamic>>.from(preferenceResponse);

      if (preferenceRows.isEmpty) {
        if (!mounted) return;

        setState(() {
          preferences = [];
          isLoading = false;
        });
        return;
      }

      // Convert database IDs safely.
      final employeeIds = preferenceRows
          .map((row) => (row['employee_id'] as num).toInt())
          .toSet()
          .toList();

      final preferenceIds = preferenceRows
          .map((row) => (row['id'] as num).toInt())
          .toList();

      // 2. Fetch employee information separately.
      // No embedded relationship is assumed.
      final employeeResponse = await supabase
          .from('employees')
          .select('id, full_name, email')
          .inFilter('id', employeeIds);

      final employeeRows =
          List<Map<String, dynamic>>.from(employeeResponse);

      final employeeMap = <int, Map<String, dynamic>>{};

      for (final employee in employeeRows) {
        employeeMap[(employee['id'] as num).toInt()] = employee;
      }

      // 3. Fetch available shift templates.
      final shiftResponse = await supabase
          .from('shifts')
          .select('id, shift_name, start_time, end_time');

      final shiftRows =
          List<Map<String, dynamic>>.from(shiftResponse);

      final shiftMap = <int, Map<String, dynamic>>{};

      for (final shift in shiftRows) {
        shiftMap[(shift['id'] as num).toInt()] = shift;
      }

      // 4. Fetch ranked shift preferences.
      final preferredResponse = await supabase
          .from('employee_shift_preferred_shifts')
          .select('preference_id, shift_id, preference_rank')
          .inFilter('preference_id', preferenceIds);

      final preferredRows =
          List<Map<String, dynamic>>.from(preferredResponse);

      final preferredMap = <int, List<Map<String, dynamic>>>{};

      for (final item in preferredRows) {
        final id = (item['preference_id'] as num).toInt();
        final shiftId = (item['shift_id'] as num).toInt();

        final shift = shiftMap[shiftId];

        if (shift == null) continue;

        preferredMap.putIfAbsent(id, () => []);

        preferredMap[id]!.add({
          ...shift,
          'preference_rank': item['preference_rank'],
        });
      }

      for (final list in preferredMap.values) {
        list.sort(
          (a, b) => (a['preference_rank'] as num)
              .compareTo(b['preference_rank'] as num),
        );
      }

      // 5. Fetch weekly availability.
      final availabilityResponse = await supabase
          .from('employee_shift_weekly_availability')
          .select('preference_id, weekday, availability_status')
          .inFilter('preference_id', preferenceIds);

      final availabilityRows =
          List<Map<String, dynamic>>.from(availabilityResponse);

      final availabilityMap =
          <int, List<Map<String, dynamic>>>{};

      for (final item in availabilityRows) {
        final id = (item['preference_id'] as num).toInt();

        availabilityMap.putIfAbsent(id, () => []);
        availabilityMap[id]!.add(item);
      }

      // 6. Fetch specific unavailable dates.
      final unavailableResponse = await supabase
          .from('employee_shift_unavailable_dates')
          .select('preference_id, unavailable_date, reason')
          .inFilter('preference_id', preferenceIds);

      final unavailableRows =
          List<Map<String, dynamic>>.from(unavailableResponse);

      final unavailableMap =
          <int, List<Map<String, dynamic>>>{};

      for (final item in unavailableRows) {
        final id = (item['preference_id'] as num).toInt();

        unavailableMap.putIfAbsent(id, () => []);
        unavailableMap[id]!.add(item);
      }

      // 7. Combine all records for the HR interface.
      final result = <Map<String, dynamic>>[];

      for (final preference in preferenceRows) {
        final preferenceId = (preference['id'] as num).toInt();
        final employeeId = (preference['employee_id'] as num).toInt();

        result.add({
          ...preference,
          'employee': employeeMap[employeeId] ?? {},
          'preferred_shifts': preferredMap[preferenceId] ?? [],
          'weekly_availability':
              availabilityMap[preferenceId] ?? [],
          'unavailable_dates':
              unavailableMap[preferenceId] ?? [],
        });
      }

      if (!mounted) return;

      setState(() {
        preferences = result;
        isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('HR PREFERENCE LOADING ERROR: $e');
      debugPrint('$stackTrace');

      if (!mounted) return;

      setState(() => isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load preferences: $e')),
      );
    }
  }

  Color getShiftColor(String shift) {
    switch (shift.toLowerCase()) {
      case 'morning':
        return Colors.blue;
      case 'evening':
        return Colors.orange;
      case 'night':
        return Colors.purple;
      default:
        return Colors.green;
    }
  }

  Color getAvailabilityColor(String status) {
    switch (status) {
      case 'Available':
        return Colors.green;
      case 'Unavailable':
        return Colors.redAccent;
      case 'Preferred Off':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  Widget detailHeading(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.cyanAccent),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget infoTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF101D32),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildPreferenceDetails(Map<String, dynamic> item) {
    final preferred =
        List<Map<String, dynamic>>.from(item['preferred_shifts']);

    final availability =
        List<Map<String, dynamic>>.from(item['weekly_availability']);

    final unavailable =
        List<Map<String, dynamic>>.from(item['unavailable_dates']);

    final canWorkNight = item['can_work_night'] == true;

    final notes = (item['notes'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          detailHeading('Ranked shift preferences', Icons.schedule),

          if (preferred.isEmpty)
            const Text(
              'No shift preferences selected.',
              style: TextStyle(color: Colors.white60),
            )
          else
            ...preferred.map((shift) {
              final rank =
                  (shift['preference_rank'] as num).toInt();

              final name = shift['shift_name'].toString();

              final color = getShiftColor(name);

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF101D32),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: color.withValues(alpha: 0.2),
                      child: Text(
                        '$rank',
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    Text(
                      '${formatTime(shift['start_time'])} - '
                      '${formatTime(shift['end_time'])}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              );
            }),

          detailHeading('Weekly availability', Icons.calendar_view_week),

          if (availability.isEmpty)
            const Text(
              'No weekly availability records.',
              style: TextStyle(color: Colors.white60),
            )
          else
            ...availability.map((day) {
              final weekday =
                  (day['weekday'] as num).toInt();

              final status =
                  day['availability_status'].toString();

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        weekday >= 0 && weekday <= 6
                            ? weekdays[weekday]
                            : 'Unknown day',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: getAvailabilityColor(status)
                            .withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          color: getAvailabilityColor(status),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),

          detailHeading('Specific unavailable dates', Icons.event_busy),

          if (unavailable.isEmpty)
            const Text(
              'No specific unavailable dates.',
              style: TextStyle(color: Colors.white60),
            )
          else
            ...unavailable.map((date) {
              final reason = (date['reason'] ?? '').toString();

              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.event_busy,
                  color: Colors.redAccent,
                ),
                title: Text(
                  formatDate(date['unavailable_date']),
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: reason.isEmpty
                    ? null
                    : Text(
                        reason,
                        style: const TextStyle(color: Colors.white60),
                      ),
              );
            }),

          detailHeading('Work restrictions', Icons.rule),

          Row(
            children: [
              Expanded(
                child: infoTile(
                  'Night shifts',
                  canWorkNight ? 'Can work' : 'Cannot work',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: infoTile(
                  'Maximum weekly hours',
                  '${item['max_hours_per_week']} hours',
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          infoTile(
            'Maximum consecutive working days',
            '${item['max_consecutive_work_days']} days',
          ),

          detailHeading('Additional notes', Icons.notes),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF101D32),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              notes.isEmpty ? 'No additional notes.' : notes,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildEmployeeCard(Map<String, dynamic> item) {
    final employee =
        item['employee'] as Map<String, dynamic>;

    final name = employee['full_name'] ?? 'Unknown Employee';
    final email = employee['email'] ?? 'No email';

    final status =
        (item['submission_status'] ?? 'Draft').toString();

    final isSubmitted = status == 'Submitted';

    final preferred =
        List<Map<String, dynamic>>.from(item['preferred_shifts']);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: AppTheme.glassCard,
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.all(16),
          childrenPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: Colors.cyan.withValues(alpha: 0.15),
            child: const Icon(
              Icons.person,
              color: Colors.cyanAccent,
            ),
          ),
          title: Text(
            name.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email.toString(),
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isSubmitted
                            ? Colors.green.withValues(alpha: 0.15)
                            : Colors.orange.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          color: isSubmitted
                              ? Colors.greenAccent
                              : Colors.orangeAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '${preferred.length} shift preferences',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          children: [
            const Divider(color: Colors.white12, height: 1),
            buildPreferenceDetails(item),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final submittedCount = preferences
        .where((item) => item['submission_status'] == 'Submitted')
        .length;

    final pendingCount = preferences.length - submittedCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly Shift Preferences'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: fetchPreferences,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              decoration: AppTheme.glassCard,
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
          ),

          if (!isLoading && preferences.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: infoTile(
                      'Total submissions',
                      '${preferences.length}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: infoTile(
                      'Submitted',
                      '$submittedCount',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: infoTile(
                      'Draft',
                      '$pendingCount',
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 8),

          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : preferences.isEmpty
                    ? RefreshIndicator(
                        onRefresh: fetchPreferences,
                        child: ListView(
                          physics:
                              const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: 300,
                              child: Center(
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.event_note,
                                      size: 55,
                                      color: Colors.white38,
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'No employee preferences found',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'No records for ${monthLabel()}',
                                      style: const TextStyle(
                                        color: Colors.white38,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    TextButton.icon(
                                      onPressed: fetchPreferences,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Refresh'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: fetchPreferences,
                        child: ListView.builder(
                          physics:
                              const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            16, 8, 16, 24,
                          ),
                          itemCount: preferences.length,
                          itemBuilder: (context, index) {
                            return buildEmployeeCard(
                              preferences[index],
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}