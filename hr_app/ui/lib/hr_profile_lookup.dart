import 'package:supabase_flutter/supabase_flutter.dart';

Future<Map<String, dynamic>?> fetchHrProfileByEmail(
  SupabaseClient supabase,
  String email,
) async {
  final normalizedEmail = email.trim().toLowerCase();
  if (normalizedEmail.isEmpty) {
    throw const FormatException('The signed-in HR account has no email.');
  }

  final response = await supabase
      .from('hr_admins')
      .select('id, full_name, email')
      .ilike('email', normalizedEmail);

  final matches = List<Map<String, dynamic>>.from(response).where((profile) {
    return profile['email']?.toString().trim().toLowerCase() == normalizedEmail;
  }).toList();

  if (matches.length > 1) {
    throw const FormatException(
      'Multiple HR profiles use this email. Ask an administrator to resolve '
      'the duplicate records.',
    );
  }

  return matches.isEmpty ? null : matches.single;
}
