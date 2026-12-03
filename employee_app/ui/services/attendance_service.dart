import 'package:supabase_flutter/supabase_flutter.dart';

class AttendanceService {
  final supabase = Supabase.instance.client;

  Future<List<dynamic>> getAttendance() async {
    return await supabase
        .from('attendance')
        .select()
        .order('id');
  }
}