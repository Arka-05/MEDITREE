import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/core/provider_models.dart';
import 'package:emergency_app/screens/admin_verification_screen.dart';
import 'package:emergency_app/services/admin_service.dart';

final _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

ProviderApplication _application({
  String uid = 'uid-1',
  String status = 'pending',
  String providerType = 'doctor',
  String businessName = 'Test Clinic',
  List<ProviderApplicationDocument> documents = const [],
}) {
  return ProviderApplication(
    id: uid,
    uid: uid,
    providerType: providerType,
    status: status,
    contactName: 'Dr Test Person',
    businessName: businessName,
    email: 'provider@example.com',
    phone: '+91 9876543210',
    address: '12 Test Street, Kolkata',
    registrationNumber: 'REG-12345',
    notes: 'Provider application notes',
    submittedAt: '2026-12-29T10:00:00+00:00',
    documents: documents,
  );
}

class FakeAdminService implements AdminService {
  FakeAdminService({
    this.role = 'admin',
    List<ProviderApplication>? applications,
    AdminDocument? document,
  }) : applications = applications ?? [],
       document =
           document ??
           AdminDocument(bytes: Uint8List(0), contentType: 'image/png');

  String role;
  List<ProviderApplication> applications;
  AdminDocument document;

  int listCalls = 0;
  String? lastStatus;
  final approveCalls = <String>[];
  final rejectCalls = <(String, String)>[];
  final suspendCalls = <(String, String)>[];
  final downloadCalls = <(String, String)>[];

  void _replace(ProviderApplication updated) {
    final index = applications.indexWhere((item) => item.uid == updated.uid);
    if (index != -1) applications[index] = updated;
  }

  @override
  Future<ProviderAccount> getAccount() async {
    return ProviderAccount(
      uid: 'admin-1',
      email: 'admin@example.com',
      role: role,
      providerStatus: 'none',
    );
  }

  @override
  Future<List<ProviderApplication>> listApplications({String? status}) async {
    listCalls += 1;
    lastStatus = status;
    return applications
        .where((item) => status == null || item.status == status)
        .toList();
  }

  @override
  Future<ProviderApplication> approve(String uid) async {
    approveCalls.add(uid);
    final updated = applications
        .firstWhere((item) => item.uid == uid)
        .copyWith(status: 'approved');
    _replace(updated);
    return updated;
  }

  @override
  Future<ProviderApplication> reject(String uid, String reason) async {
    rejectCalls.add((uid, reason));
    final updated = applications
        .firstWhere((item) => item.uid == uid)
        .copyWith(status: 'rejected', rejectionReason: reason);
    _replace(updated);
    return updated;
  }

  @override
  Future<void> suspendUser(String uid, String reason) async {
    suspendCalls.add((uid, reason));
  }

  @override
  Future<AdminDocument> downloadDocument(String uid, String documentId) async {
    downloadCalls.add((uid, documentId));
    return document;
  }
}

void main() {
  const phoneLarge = Size(390, 844);

  Future<void> pumpScreen(WidgetTester tester, FakeAdminService service) async {
    tester.view.physicalSize = phoneLarge;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminVerificationScreen(service: service),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('non-admin accounts see access denied and no applications', (
    tester,
  ) async {
    final service = FakeAdminService(role: 'patient');
    await pumpScreen(tester, service);

    expect(find.byKey(const Key('admin-access-denied')), findsOneWidget);
    expect(find.text('Administrator access required'), findsOneWidget);
    expect(service.listCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin lists pending applications and switches status filters', (
    tester,
  ) async {
    final service = FakeAdminService(
      applications: [
        _application(uid: 'pending-1', businessName: 'Pending Clinic'),
        _application(
          uid: 'approved-1',
          status: 'approved',
          businessName: 'Approved Hospital',
          providerType: 'hospital',
        ),
      ],
    );
    await pumpScreen(tester, service);

    expect(service.listCalls, 1);
    expect(service.lastStatus, 'pending');
    expect(
      find.byKey(const Key('admin-application-pending-1')),
      findsOneWidget,
    );
    expect(find.text('Pending Clinic'), findsOneWidget);
    expect(find.byKey(const Key('admin-application-approved-1')), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('admin-filter-approved')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-filter-approved')));
    await tester.pumpAndSettle();

    expect(service.lastStatus, 'approved');
    expect(find.text('Approved Hospital'), findsOneWidget);
    expect(find.text('Pending Clinic'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('admin-filter-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-filter-all')));
    await tester.pumpAndSettle();

    expect(service.lastStatus, isNull);
    expect(find.text('Approved Hospital'), findsOneWidget);
    expect(find.text('Pending Clinic'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin approves a pending application after confirmation', (
    tester,
  ) async {
    final service = FakeAdminService(
      applications: [_application(uid: 'pending-1')],
    );
    await pumpScreen(tester, service);

    await tester.tap(find.byKey(const Key('admin-application-pending-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('admin-detail-sheet')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('admin-approve')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-approve')));
    await tester.pumpAndSettle();

    expect(find.text('Approve provider?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('admin-confirm-approve')));
    await tester.pumpAndSettle();

    expect(service.approveCalls, ['pending-1']);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Provider approved and notified.'), findsOneWidget);
    await tester.tap(find.byTooltip('Close').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin rejects with a validated reason and suspends accounts', (
    tester,
  ) async {
    final service = FakeAdminService(
      applications: [_application(uid: 'pending-1')],
    );
    await pumpScreen(tester, service);

    await tester.tap(find.byKey(const Key('admin-application-pending-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('admin-reject')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-reject')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('admin-reject-reason')), 'no');
    await tester.tap(find.byKey(const Key('admin-reject-reason-confirm')));
    await tester.pumpAndSettle();

    expect(service.rejectCalls, isEmpty);
    expect(find.text('Please enter at least 5 characters.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('admin-reject-reason')),
      'Document image is unreadable.',
    );
    await tester.tap(find.byKey(const Key('admin-reject-reason-confirm')));
    await tester.pumpAndSettle();

    expect(service.rejectCalls, hasLength(1));
    expect(service.rejectCalls.single.$1, 'pending-1');
    expect(service.rejectCalls.single.$2, 'Document image is unreadable.');
    expect(find.text('Needs changes'), findsOneWidget);
    expect(
      find.text('Application rejected and applicant notified.'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Close').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('admin-filter-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-filter-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-application-pending-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('admin-suspend')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-suspend')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('admin-suspend-reason')),
      'Fraudulent activity reported.',
    );
    await tester.tap(find.byKey(const Key('admin-suspend-reason-confirm')));
    await tester.pumpAndSettle();

    expect(service.suspendCalls, hasLength(1));
    expect(service.suspendCalls.single.$1, 'pending-1');
    expect(service.suspendCalls.single.$2, 'Fraudulent activity reported.');
    expect(find.text('Suspended'), findsWidgets);
    expect(
      find.text('Account suspended and sessions revoked.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin previews a private image document', (tester) async {
    final service = FakeAdminService(
      applications: [
        _application(
          uid: 'pending-1',
          documents: [
            ProviderApplicationDocument(
              id: 'doc-1',
              documentType: 'licence',
              originalName: 'licence.png',
              size: _onePixelPng.length,
              contentType: 'image/png',
            ),
          ],
        ),
      ],
      document: AdminDocument(
        bytes: Uint8List.fromList(_onePixelPng),
        contentType: 'image/png',
      ),
    );
    await pumpScreen(tester, service);

    await tester.tap(find.byKey(const Key('admin-application-pending-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('admin-document-doc-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-document-doc-1')));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, [('pending-1', 'doc-1')]);
    expect(find.text('licence.png'), findsWidgets);
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.byKey(const Key('admin-document-close')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
