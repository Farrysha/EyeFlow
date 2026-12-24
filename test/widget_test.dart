import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:eyeflow/main.dart';
import 'package:eyeflow/models/models.dart';
import 'package:eyeflow/providers/auth_provider.dart';

Future<void> pumpApp(WidgetTester tester, AuthProvider auth) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: const EyeFlowApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-publishable-key',
    );
  });

  testWidgets('Logged-out app shows the sign-in page', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, AuthProvider());

    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('Home dashboard shows management module buttons', (
    WidgetTester tester,
  ) async {
    final auth = AuthProvider()
      ..user = AppUser(
        'test-user',
        'Test Manager',
        'manager@example.com',
        UserRole.management,
      );

    await pumpApp(tester, auth);

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText() == 'EYE FLOW',
      ),
      findsOneWidget,
    );
    expect(find.text('Modules'), findsOneWidget);
    expect(find.text('Inventory Management'), findsOneWidget);
    expect(find.text('Production Tracking'), findsOneWidget);
    expect(find.text('Production Verification'), findsOneWidget);
    expect(find.text('BILLS OF MATERIALS'), findsOneWidget);
    expect(find.text('Reports, Costing & AI'), findsOneWidget);
  });

  testWidgets('Inventory module opens and the back button returns home', (
    WidgetTester tester,
  ) async {
    final auth = AuthProvider()
      ..user = AppUser(
        'test-user',
        'Test Manager',
        'manager@example.com',
        UserRole.management,
      );

    await pumpApp(tester, auth);
    await tester.tap(find.text('Inventory Management'));
    await tester.pumpAndSettle();

    expect(
      find.text('Manage and monitor your ingredient stock.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Back'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Inventory Management'), findsOneWidget);
  });
}
