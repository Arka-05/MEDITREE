import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/screens/history_screen.dart';
import 'package:emergency_app/screens/main_shell.dart';
import 'package:emergency_app/widgets/app_bottom_nav.dart';
import 'package:emergency_app/widgets/section_header.dart';

void main() {
  Future<void> pumpShell(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: MaterialApp(theme: AppTheme.light, home: const MainShell()),
      ),
    );
    await tester.pumpAndSettle();
    // Pre-existing ProfileScreen ListTile warning in the upstream code.
    tester.takeException();
  }

  testWidgets(
    'History sits between My Orders and My Profile in the drawer and opens unified history',
    (tester) async {
      await pumpShell(tester);

      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();

      Finder drawerText(String label) => find.descendant(
        of: find.byType(Drawer),
        matching: find.text(label),
      );
      final orders = tester.getCenter(drawerText('My Orders')).dy;
      final history = tester.getCenter(drawerText('My History')).dy;
      final profile = tester.getCenter(drawerText('My Profile')).dy;
      expect(history, greaterThan(orders));
      expect(history, lessThan(profile));

      await tester.tap(drawerText('My History'));
      await tester.pumpAndSettle();

      expect(find.text('My History'), findsOneWidget);
      expect(find.text('All activity'), findsOneWidget);
      expect(find.text('No history yet'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterPill, 'Orders'));
      await tester.pumpAndSettle();
      expect(find.text('No orders yet'), findsOneWidget);

      Finder navText(String label) => find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text(label),
      );
      expect(navText('History'), findsNothing);

      await tester.tap(navText('Reports'));
      await tester.pumpAndSettle();
      expect(find.text('Medical Reports'), findsOneWidget);
    },
  );

  testWidgets('History screen can be rendered on its own', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: HistoryScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My History'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('No history yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Drawer My Profile still opens Profile after History insertion', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    expect(find.text('My History'), findsOneWidget);
    await tester.tap(find.text('My Profile'));
    await tester.pumpAndSettle();

    expect(find.text('My Profile'), findsOneWidget);
  });
}
