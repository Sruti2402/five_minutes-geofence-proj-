import 'package:supabase_flutter/supabase_flutter.dart';

class DashboardService {
  final supabase = Supabase.instance.client;

  Future<Map<String, dynamic>> getDashboardData() async {
    final response = await supabase
        .from('dashboard')
        .select()
        .single();

    return response;
  }
}