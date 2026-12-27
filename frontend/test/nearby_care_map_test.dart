import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/widgets/nearby_care_map.dart';

const _launcherChannel = MethodChannel('plugins.flutter.io/url_launcher');

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

List<String> _mockLauncher({bool launchResult = true}) {
  final launchedUrls = <String>[];
  _launcherChannel.setMockMethodCallHandler((call) async {
    if (call.method == 'launch') {
      launchedUrls.add(call.arguments['url'] as String);
      return launchResult;
    }
    return null;
  });
  addTearDown(() => _launcherChannel.setMockMethodCallHandler(null));
  return launchedUrls;
}

void main() {
  testWidgets('renders Find Nearby Care categories and live location card', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('nearby-care-title')), findsOneWidget);
    expect(find.text('Nearby Care'), findsOneWidget);
    expect(find.byKey(const Key('find-nearby-care-heading')), findsOneWidget);
    expect(find.text('Find Nearby Care'), findsOneWidget);

    const categories = <(String, String)>[
      ('hospitals', 'Hospitals'),
      ('clinics', 'Clinics'),
      ('pharmacies', 'Pharmacies'),
      ('diagnostics', 'Diagnostics'),
    ];
    for (final (key, label) in categories) {
      expect(find.byKey(Key('nearby-care-card-$key')), findsOneWidget);
      expect(find.text(label), findsOneWidget);
    }

    expect(find.byKey(const Key('our-location-heading')), findsOneWidget);
    expect(find.text('Our Location'), findsOneWidget);
    expect(find.byKey(const Key('live-location-card')), findsOneWidget);
    expect(find.text('Live Location'), findsOneWidget);
    expect(
      find.byKey(const Key('live-location-text')),
      findsOneWidget,
    );
    expect(
      find.text('Meditree Healthcare Center, Salt Lake, Kolkata'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('open-live-location-maps-button')),
      findsOneWidget,
    );
    expect(find.text('Open in Google Maps'), findsOneWidget);
  });

  testWidgets('category cards launch encoded Google Maps searches', (
    tester,
  ) async {
    final launchedUrls = _mockLauncher();
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    const queries = <(String, String)>[
      ('hospitals', 'hospitals near me'),
      ('clinics', 'clinics near me'),
      ('pharmacies', 'pharmacies near me'),
      ('diagnostics', 'diagnostic centers near me'),
    ];
    for (final (key, query) in queries) {
      await tester.tap(find.byKey(Key('nearby-care-card-$key')));
      await tester.pumpAndSettle();
    }

    expect(
      launchedUrls,
      [
        for (final (_, query) in queries)
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
      ],
    );
  });

  testWidgets('live location button launches the exact address', (
    tester,
  ) async {
    final launchedUrls = _mockLauncher();
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-live-location-maps-button')));
    await tester.pumpAndSettle();

    expect(launchedUrls, [
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('Meditree Healthcare Center, Salt Lake, Kolkata')}',
    ]);
  });

  testWidgets('shows a SnackBar when the launch fails', (tester) async {
    _mockLauncher(launchResult: false);
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nearby-care-card-hospitals')));
    await tester.pumpAndSettle();

    expect(find.text('Could not open Google Maps.'), findsOneWidget);
  });

  testWidgets('shows View All action when onViewAll is provided', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      _wrap(NearbyCareMapSection(onViewAll: () => tapped = true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('View All'), findsOneWidget);
    await tester.tap(find.text('View All'));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });
}
