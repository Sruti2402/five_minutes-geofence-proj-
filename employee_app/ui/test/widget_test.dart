import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:geo_att/login_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('Login page loads correctly', (WidgetTester tester) async {
    // Initialize Supabase for widget test
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpkeWlxZWl0bGl3eWpybm1hb3lkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzk5NDc0NzQsImV4cCI6MjA5NTUyMzQ3NH0.-FMH9E-5izcIZC92qAZT0OKt9wgGgdE2M1S5M7NiRRk',
    );

    // Load LoginPage inside MaterialApp
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));

    // Wait for UI to settle
    await tester.pumpAndSettle();

    // Check UI elements
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.text('Email Address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });
}