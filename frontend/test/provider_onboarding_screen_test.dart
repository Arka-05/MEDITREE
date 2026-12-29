import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/core/provider_models.dart';
import 'package:emergency_app/screens/provider_onboarding_screen.dart';

Map<String, dynamic> _overviewJson({
  String role = 'patient',
  String providerStatus = 'none',
  String? providerType,
  Map<String, dynamic>? application,
}) {
  return {
    'account': {
      'uid': 'user-1',
      'email': 'provider@example.com',
      'role': role,
      'providerType': providerType,
      'providerStatus': providerStatus,
      'disabled': false,
    },
    'application': application,
  };
}

Map<String, dynamic> _applicationJson({
  String providerType = 'doctor',
  String status = 'pending',
  String? rejectionReason,
}) {
  return {
    'id': 'user-1',
    'uid': 'user-1',
    'providerType': providerType,
    'contactName': 'Dr Test Person',
    'businessName': 'Test Clinic',
    'email': 'provider@example.com',
    'phone': '+91 9876543210',
    'address': '12 Test Street, Kolkata',
    'registrationNumber': 'REG-12345',
    'notes': 'Existing notes',
    'status': status,
    'submittedAt': '2026-12-29T10:00:00+00:00',
    'reviewedAt': null,
    'reviewedBy': null,
    'rejectionReason': rejectionReason,
    'documents': [
      {
        'id': 'doc-1',
        'documentType': 'licence',
        'originalName': 'licence.jpg',
        'contentType': 'image/jpeg',
        'size': 1234,
        'uploadedAt': '2026-12-29T10:00:00+00:00',
      },
    ],
  };
}

void main() {
  const phoneLarge = Size(390, 844);

  Future<void> configureSurface(WidgetTester tester) async {
    tester.view.physicalSize = phoneLarge;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpScreen(
    WidgetTester tester, {
    required ProviderOverviewLoader loadOverview,
    ProviderApplicationSubmitter? submitApplication,
    ProviderDocumentPicker? pickDocuments,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProviderOnboardingScreen(
          loadOverview: loadOverview,
          submitApplication: submitApplication,
          pickDocuments: pickDocuments,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows pending application status without the form', (
    tester,
  ) async {
    await configureSurface(tester);

    await pumpScreen(
      tester,
      loadOverview: () async => ProviderOverview.fromJson(
        _overviewJson(
          providerStatus: 'pending',
          providerType: 'doctor',
          application: _applicationJson(),
        ),
      ),
    );

    expect(find.byKey(const Key('provider-status-pending')), findsOneWidget);
    expect(find.text('Application under review'), findsOneWidget);
    expect(find.text('Application summary'), findsOneWidget);
    expect(find.text('1 attached'), findsOneWidget);
    expect(find.byKey(const Key('provider-submit')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows verified provider status', (tester) async {
    await configureSurface(tester);

    await pumpScreen(
      tester,
      loadOverview: () async => ProviderOverview.fromJson(
        _overviewJson(
          role: 'hospital',
          providerStatus: 'approved',
          providerType: 'hospital',
          application: _applicationJson(
            providerType: 'hospital',
            status: 'approved',
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('provider-status-approved')), findsOneWidget);
    expect(find.text('Your provider account is verified'), findsOneWidget);
    expect(find.byKey(const Key('provider-submit')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('validates and submits a provider application with documents', (
    tester,
  ) async {
    await configureSurface(tester);

    ProviderApplicationDraft? capturedDraft;
    List<ProviderDocumentUpload>? capturedDocuments;
    final uploadedBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);

    await pumpScreen(
      tester,
      loadOverview: () async => ProviderOverview.fromJson(_overviewJson()),
      pickDocuments: () async => [
        ProviderDocumentUpload(name: 'licence.jpg', bytes: uploadedBytes),
      ],
      submitApplication: (draft, documents) async {
        capturedDraft = draft;
        capturedDocuments = documents;
        return ProviderOverview.fromJson(
          _overviewJson(
            providerStatus: 'pending',
            providerType: draft.providerType,
            application: {
              ..._applicationJson(providerType: draft.providerType),
              'contactName': draft.contactName,
              'businessName': draft.businessName,
              'address': draft.address,
              'registrationNumber': draft.registrationNumber,
              'notes': draft.notes,
              'documents': [
                for (var i = 0; i < documents.length; i++)
                  {
                    'id': 'doc-$i',
                    'documentType': documents[i].documentType,
                    'originalName': documents[i].name,
                    'size': documents[i].bytes.length,
                  },
              ],
            },
          ),
        );
      },
    );

    expect(find.byKey(const Key('provider-submit')), findsOneWidget);
    expect(find.text('provider@example.com'), findsWidgets);

    await tester.ensureVisible(find.byKey(const Key('provider-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('provider-submit')));
    await tester.pumpAndSettle();

    expect(capturedDraft, isNull);
    expect(find.text('Contact name is required'), findsOneWidget);
    expect(find.text('Business name is required'), findsOneWidget);
    expect(
      find.text('Attach at least one verification document.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('provider-contact-name')),
      'Dr Test Person',
    );
    await tester.enterText(
      find.byKey(const Key('provider-business-name')),
      'Test Clinic',
    );
    await tester.enterText(
      find.byKey(const Key('provider-phone')),
      '+91 9876543210',
    );
    await tester.enterText(
      find.byKey(const Key('provider-address')),
      '12 Test Street, Kolkata',
    );
    await tester.enterText(
      find.byKey(const Key('provider-registration-number')),
      'REG-12345',
    );
    await tester.enterText(
      find.byKey(const Key('provider-notes')),
      'Foundation test application',
    );

    await tester.ensureVisible(
      find.byKey(const Key('provider-pick-documents')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('provider-pick-documents')));
    await tester.pumpAndSettle();

    expect(find.text('licence.jpg'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('provider-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('provider-submit')));
    await tester.pumpAndSettle();

    expect(capturedDraft, isNotNull);
    expect(capturedDraft!.providerType, 'doctor');
    expect(capturedDraft!.contactName, 'Dr Test Person');
    expect(capturedDraft!.businessName, 'Test Clinic');
    expect(capturedDraft!.email, 'provider@example.com');
    expect(capturedDraft!.phone, '+91 9876543210');
    expect(capturedDraft!.address, '12 Test Street, Kolkata');
    expect(capturedDraft!.registrationNumber, 'REG-12345');
    expect(capturedDraft!.notes, 'Foundation test application');
    expect(capturedDocuments, hasLength(1));
    expect(capturedDocuments!.first.name, 'licence.jpg');
    expect(capturedDocuments!.first.documentType, 'registration_certificate');
    expect(capturedDocuments!.first.bytes, uploadedBytes);

    expect(find.byKey(const Key('provider-status-pending')), findsOneWidget);
    expect(
      find.text('Provider application submitted for review.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('rejected application shows reason and prefilled form', (
    tester,
  ) async {
    await configureSurface(tester);

    await pumpScreen(
      tester,
      loadOverview: () async => ProviderOverview.fromJson(
        _overviewJson(
          providerStatus: 'rejected',
          providerType: 'pharmacy',
          application: _applicationJson(
            providerType: 'pharmacy',
            status: 'rejected',
            rejectionReason: 'Document image is unreadable.',
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('provider-status-rejected')), findsOneWidget);
    expect(find.text('Document image is unreadable.'), findsOneWidget);
    expect(find.text('Resubmit application'), findsOneWidget);
    expect(find.text('Test Clinic'), findsOneWidget);
    expect(find.text('Submit updated application'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a retry state when loading fails', (tester) async {
    await configureSurface(tester);

    var attempts = 0;
    await pumpScreen(
      tester,
      loadOverview: () async {
        attempts += 1;
        if (attempts == 1) {
          throw Exception('offline');
        }
        return ProviderOverview.fromJson(_overviewJson());
      },
    );

    expect(find.text('Could not load registration status'), findsOneWidget);

    await tester.tap(find.byKey(const Key('provider-retry')));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.byKey(const Key('provider-submit')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
