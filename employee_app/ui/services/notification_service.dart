import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  final supabase = Supabase.instance.client;

  Future<List<dynamic>> getNotifications() async {
    return await supabase
        .from('notifications')
        .select()
        .order('id');
  }
}