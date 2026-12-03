import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('HR app loads correctly', (WidgetTester tester) async {
    // Load app
    await tester.pumpWidget(const HRManagementApp());

    // Check if HR Login screen appears
    expect(find.text('HR Login'), findsOneWidget);

    // Check login button exists
    expect(find.text('Login'), findsOneWidget);

    // Check email field exists
    expect(find.byType(TextField), findsNWidgets(2));
  });
}
