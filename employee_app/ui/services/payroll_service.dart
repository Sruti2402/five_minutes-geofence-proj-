import 'package:supabase_flutter/supabase_flutter.dart';

class PayrollService {
  final supabase = Supabase.instance.client;

  Future<List<dynamic>> getPayroll() async {
    return await supabase
        .from('payroll')
        .select()
        .order('id');
  }
}