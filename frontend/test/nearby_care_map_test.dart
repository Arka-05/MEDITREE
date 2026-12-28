import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';

import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/widgets/nearby_care_map.dart';

const _launcherChannel = MethodChannel('plugins.flutter.io/url_launcher');
const _geolocatorChannel = MethodChannel('flutter.baseflow.com/geolocator');

class _LocationMock {
  bool serviceEnabled = true;
  int checkPermissionResult = 2;
  int requestPermissionResult = 2;
  double latitude = 22.5726;
  double longitude = 88.3639;
  Completer<Map<String, double>>? positionCompleter;
  int checkPermissionCalls = 0;
  int requestPermissionCalls = 0;
  int getCurrentPositionCalls = 0;

  Map<String, double> _positionMap() => {
    'latitude': latitude,
    'longitude': longitude,
  };

  Future<dynamic> handle(MethodCall call) async {
    switch (call.method) {
      case 'isLocationServiceEnabled':
        return serviceEnabled;
      case 'checkPermission':
        checkPermissionCalls++;
        return checkPermissionResult;
      case 'requestPermission':
        requestPermissionCalls++;
        return requestPermissionResult;
      case 'getCurrentPosition':
        getCurrentPositionCalls++;
        if (positionCompleter != null) {
          return positionCompleter!.future;
        }
        return _positionMap();
      case 'openAppSettings':
      case 'openLocationSettings':
        return true;
      default:
        return null;
    }
  }
}

class _FakeGeocodingPlatform extends GeocodingPlatform {
  List<Placemark> placemarks = const [
    Placemark(
      street: 'DC Block',
      subLocality: 'Sector 1',
      locality: 'Kolkata',
      administrativeArea: 'West Bengal',
    ),
  ];
  Object? error;
  int callCount = 0;

  @override
  Future<List<Placemark>> placemarkFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    callCount++;
    if (error != null) throw error!;
    return placemarks;
  }
}

late _LocationMock _locationMock;
late _FakeGeocodingPlatform _geocodingFake;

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
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_launcherChannel, (call) async {
        if (call.method == 'launch') {
          launchedUrls.add(call.arguments['url'] as String);
          return launchResult;
        }
        return null;
      });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_launcherChannel, null),
  );
  return launchedUrls;
}

void main() {
  setUp(() {
    _locationMock = _LocationMock();
    _geocodingFake = _FakeGeocodingPlatform();
    GeocodingPlatform.instance = _geocodingFake;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_geolocatorChannel, _locationMock.handle);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_geolocatorChannel, null),
    );
  });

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
      find.text('DC Block, Sector 1, Kolkata, West Bengal'),
      findsOneWidget,
    );
    expect(
      find.text('Meditree Healthcare Center, Salt Lake, Kolkata'),
      findsNothing,
    );
    expect(
      find.byKey(const Key('refresh-live-location-button')),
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
    for (final (key, _) in queries) {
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

  testWidgets('live location button opens Google Maps at detected coordinates', (
    tester,
  ) async {
    final launchedUrls = _mockLauncher();
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-live-location-maps-button')));
    await tester.pumpAndSettle();

    expect(launchedUrls, [
      'https://www.google.com/maps/search/?api=1&query=22.5726,88.3639',
    ]);
  });

  testWidgets('shows loading text while detecting live location', (tester) async {
    final completer = Completer<Map<String, double>>();
    _locationMock.positionCompleter = completer;

    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(find.text('Detecting live location...'), findsOneWidget);

    completer.complete(const {'latitude': 22.5726, 'longitude': 88.3639});
    await tester.pumpAndSettle();

    expect(
      find.text('DC Block, Sector 1, Kolkata, West Bengal'),
      findsOneWidget,
    );
  });

  testWidgets('refresh button triggers a fresh location fetch', (tester) async {
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();
    expect(_locationMock.getCurrentPositionCalls, 1);

    _locationMock.latitude = 19.076;
    _locationMock.longitude = 72.8777;
    _geocodingFake.placemarks = const [
      Placemark(locality: 'Mumbai', administrativeArea: 'Maharashtra'),
    ];

    await tester.tap(find.byKey(const Key('refresh-live-location-button')));
    await tester.pumpAndSettle();

    expect(_locationMock.getCurrentPositionCalls, 2);
    expect(find.text('Mumbai, Maharashtra'), findsOneWidget);
  });

  testWidgets('falls back to coordinates when reverse geocoding fails', (
    tester,
  ) async {
    _geocodingFake.error = Exception('geocoder unavailable');
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    expect(find.text('22.5726, 88.3639'), findsOneWidget);

    final launchedUrls = _mockLauncher();
    await tester.tap(find.byKey(const Key('open-live-location-maps-button')));
    await tester.pumpAndSettle();
    expect(launchedUrls, [
      'https://www.google.com/maps/search/?api=1&query=22.5726,88.3639',
    ]);
  });

  testWidgets('falls back to coordinates when placemarks are empty', (
    tester,
  ) async {
    _geocodingFake.placemarks = const [];
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    expect(find.text('22.5726, 88.3639'), findsOneWidget);
  });

  testWidgets('shows GPS off message with Retry and recovers on tap', (
    tester,
  ) async {
    _locationMock.serviceEnabled = false;
    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Location services are turned off'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('retry-live-location-button')),
      findsOneWidget,
    );
    expect(_locationMock.getCurrentPositionCalls, 0);

    _locationMock.serviceEnabled = true;
    await tester.tap(find.byKey(const Key('retry-live-location-button')));
    await tester.pumpAndSettle();

    expect(_locationMock.getCurrentPositionCalls, 1);
    expect(
      find.text('DC Block, Sector 1, Kolkata, West Bengal'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('retry-live-location-button')),
      findsNothing,
    );
  });

  testWidgets('requests location permission when initially denied', (
    tester,
  ) async {
    _locationMock.checkPermissionResult = 0;
    _locationMock.requestPermissionResult = 3;

    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    expect(_locationMock.checkPermissionCalls, 1);
    expect(_locationMock.requestPermissionCalls, 1);
    expect(_locationMock.getCurrentPositionCalls, 1);
    expect(
      find.text('DC Block, Sector 1, Kolkata, West Bengal'),
      findsOneWidget,
    );
  });

  testWidgets('shows error and retry when permission is denied', (tester) async {
    _locationMock.checkPermissionResult = 0;
    _locationMock.requestPermissionResult = 0;

    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    expect(_locationMock.requestPermissionCalls, 1);
    expect(_locationMock.getCurrentPositionCalls, 0);
    expect(
      find.textContaining('Location permission was denied'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('retry-live-location-button')),
      findsOneWidget,
    );

    _locationMock.checkPermissionResult = 1;
    await tester.tap(find.byKey(const Key('retry-live-location-button')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Location permission is permanently denied'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('open-location-settings-button')),
      findsOneWidget,
    );
  });

  testWidgets('Maps button before location loads triggers fetch and SnackBar', (
    tester,
  ) async {
    final launchedUrls = _mockLauncher();
    _locationMock.serviceEnabled = false;

    await tester.pumpWidget(_wrap(const NearbyCareMapSection()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-live-location-maps-button')));
    await tester.pumpAndSettle();

    expect(launchedUrls, isEmpty);
    expect(find.text('Detecting live location...'), findsWidgets);

    _locationMock.serviceEnabled = true;
    await tester.tap(find.byKey(const Key('open-live-location-maps-button')));
    await tester.pumpAndSettle();

    expect(launchedUrls, [
      'https://www.google.com/maps/search/?api=1&query=22.5726,88.3639',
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
