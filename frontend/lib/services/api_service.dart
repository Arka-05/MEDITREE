import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../core/provider_models.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://meditree-lceo.onrender.com',
  );
  static const Duration timeout = Duration(seconds: 20);
  static const int _maxAttempts = 2;
  static const Duration _retryDelay = Duration(milliseconds: 1500);

  static Future<Map<String, String>> _authHeaders() async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'You are not logged in. Please sign in again.',
        statusCode: 401,
      );
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = await _authHeaders();
    late http.Response response;

    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }
      try {
        final streamed = await request.send().timeout(timeout);
        response = await http.Response.fromStream(streamed).timeout(timeout);
      } on TimeoutException {
        throw const ApiException('The server took too long to respond.');
      } catch (_) {
        if (attempt + 1 >= _maxAttempts) {
          throw const ApiException(
            'Cannot reach the server. Check your connection and try again.',
          );
        }
        await Future<void>.delayed(_retryDelay);
        continue;
      }

      final transient =
          response.statusCode >= 502 && response.statusCode <= 504;
      if (!transient || attempt + 1 >= _maxAttempts) break;
      await Future<void>.delayed(_retryDelay);
    }

    dynamic data;
    try {
      data = response.body.isNotEmpty ? jsonDecode(response.body) : null;
    } catch (_) {
      data = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    String message = 'Request failed (${response.statusCode})';
    if (response.statusCode >= 502 && response.statusCode <= 504) {
      message = 'The server is waking up. Please try again in a moment.';
    }
    if (data is Map<String, dynamic>) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) {
        message = detail;
      } else if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map && first['msg'] is String) {
          message = 'Invalid request: ${first['msg']}';
        }
      }
    }
    throw ApiException(message, statusCode: response.statusCode);
  }

  static Future<Map<String, dynamic>> _getMap(String path) async {
    final data = await _send('GET', path);
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('Unexpected response from server.');
  }

  static Future<List<Map<String, dynamic>>> _getList(String path) async {
    final data = await _send('GET', path);
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    throw const ApiException('Unexpected response from server.');
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final data = await _send('POST', path, body: body);
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('Unexpected response from server.');
  }

  static Future<Map<String, dynamic>> _put(
    String path,
    Map<String, dynamic> body,
  ) async {
    final data = await _send('PUT', path, body: body);
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('Unexpected response from server.');
  }

  static Future<Map<String, dynamic>> _patch(String path) async {
    final data = await _send('PATCH', path);
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('Unexpected response from server.');
  }

  static Future<Map<String, dynamic>> getProfile() => _getMap('/profile');

  static Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> body,
  ) => _put('/profile', body);

  static Future<Map<String, dynamic>> getAccount() => _getMap('/account/me');

  static Future<List<Map<String, dynamic>>> getDoctors({
    String? query,
    String? specialization,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (specialization != null && specialization.trim().isNotEmpty) {
      params['specialization'] = specialization.trim();
    }
    final queryString = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final data = await _getMap('/doctors$queryString');
    final raw = data['doctors'];
    if (raw is! List) {
      throw const ApiException('Unexpected response from server.');
    }
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<Map<String, dynamic>> getDoctor(String uid) =>
      _getMap('/doctors/${Uri.encodeComponent(uid)}');

  static Future<Map<String, dynamic>> getMyDoctorProfile() =>
      _getMap('/provider/doctor/profile');

  static Future<Map<String, dynamic>> updateMyDoctorProfile(
    Map<String, dynamic> body,
  ) => _put('/provider/doctor/profile', body);

  static Future<List<Map<String, dynamic>>> getDoctorAppointments() =>
      _getList('/provider/doctor/appointments');

  static Future<Map<String, dynamic>> updateDoctorAppointmentStatus(
    String id,
    String status,
  ) async {
    final data = await _send(
      'PATCH',
      '/provider/doctor/appointments/${Uri.encodeComponent(id)}/status',
      body: {'status': status},
    );
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('Unexpected response from server.');
  }

  static Future<List<Map<String, dynamic>>> getHospitals({
    String? query,
    String? hospitalType,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (hospitalType != null && hospitalType.trim().isNotEmpty) {
      params['hospitalType'] = hospitalType.trim();
    }
    final queryString = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final data = await _getMap('/hospitals$queryString');
    final raw = data['hospitals'];
    if (raw is! List) {
      throw const ApiException('Unexpected response from server.');
    }
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<Map<String, dynamic>> getHospital(String uid) =>
      _getMap('/hospitals/${Uri.encodeComponent(uid)}');

  static Future<Map<String, dynamic>> getMyHospitalProfile() =>
      _getMap('/provider/hospital/profile');

  static Future<Map<String, dynamic>> updateMyHospitalProfile(
    Map<String, dynamic> body,
  ) => _put('/provider/hospital/profile', body);

  static Future<List<Map<String, dynamic>>> getHospitalAppointments() =>
      _getList('/provider/hospital/appointments');

  static Future<Map<String, dynamic>> updateHospitalAppointmentStatus(
    String id,
    String status,
  ) async {
    final data = await _send(
      'PATCH',
      '/provider/hospital/appointments/${Uri.encodeComponent(id)}/status',
      body: {'status': status},
    );
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('Unexpected response from server.');
  }

  static Future<List<Map<String, dynamic>>> getNurses({
    String? query,
    String? service,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (service != null && service.trim().isNotEmpty) {
      params['service'] = service.trim();
    }
    final queryString = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final data = await _getMap('/nurses$queryString');
    final raw = data['nurses'];
    if (raw is! List) {
      throw const ApiException('Unexpected response from server.');
    }
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<Map<String, dynamic>> getNurse(String uid) =>
      _getMap('/nurses/${Uri.encodeComponent(uid)}');

  static Future<Map<String, dynamic>> getMyNurseProfile() =>
      _getMap('/provider/nurse/profile');

  static Future<Map<String, dynamic>> updateMyNurseProfile(
    Map<String, dynamic> body,
  ) => _put('/provider/nurse/profile', body);

  static Future<List<Map<String, dynamic>>> getNurseAppointments() =>
      _getList('/provider/nurse/appointments');

  static Future<Map<String, dynamic>> updateNurseAppointmentStatus(
    String id,
    String status,
  ) async {
    final data = await _send(
      'PATCH',
      '/provider/nurse/appointments/${Uri.encodeComponent(id)}/status',
      body: {'status': status},
    );
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('Unexpected response from server.');
  }

  static Future<List<Map<String, dynamic>>> getPharmacies({
    String? query,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    final queryString = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final data = await _getMap('/pharmacies$queryString');
    final raw = data['pharmacies'];
    if (raw is! List) {
      throw const ApiException('Unexpected response from server.');
    }
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<Map<String, dynamic>> getPharmacy(String uid) =>
      _getMap('/pharmacies/${Uri.encodeComponent(uid)}');

  static Future<Map<String, dynamic>> getMyPharmacyProfile() =>
      _getMap('/provider/pharmacy/profile');

  static Future<Map<String, dynamic>> updateMyPharmacyProfile(
    Map<String, dynamic> body,
  ) => _put('/provider/pharmacy/profile', body);

  static Future<List<Map<String, dynamic>>> getMyPharmacyMedicines() =>
      _getList('/provider/pharmacy/medicines');

  static Future<Map<String, dynamic>> createMyPharmacyMedicine(
    Map<String, dynamic> body,
  ) => _post('/provider/pharmacy/medicines', body);

  static Future<Map<String, dynamic>> updateMyPharmacyMedicine(
    String id,
    Map<String, dynamic> body,
  ) => _put('/provider/pharmacy/medicines/${Uri.encodeComponent(id)}', body);

  static Future<void> deleteMyPharmacyMedicine(String id) async {
    await _send(
      'DELETE',
      '/provider/pharmacy/medicines/${Uri.encodeComponent(id)}',
    );
  }

  static Future<List<Map<String, dynamic>>> getMyPharmacyOrders({
    String? status,
  }) {
    final query = status == null || status.trim().isEmpty
        ? ''
        : '?status=${Uri.encodeQueryComponent(status.trim())}';
    return _getList('/provider/pharmacy/orders$query');
  }

  static Future<Map<String, dynamic>> updateMyPharmacyOrderStatus(
    String id,
    String status,
  ) async {
    final data = await _send(
      'PATCH',
      '/provider/pharmacy/orders/${Uri.encodeComponent(id)}/status',
      body: {'status': status},
    );
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('Unexpected response from server.');
  }

  static Future<List<Map<String, dynamic>>> getAdminProviderApplications({
    String? status,
  }) {
    final query = status == null || status.isEmpty
        ? ''
        : '?status=${Uri.encodeQueryComponent(status)}';
    return _getList('/admin/provider-applications$query');
  }

  static Future<Map<String, dynamic>> approveProviderApplication(String uid) =>
      _post(
        '/admin/provider-applications/${Uri.encodeComponent(uid)}/approve',
        const {},
      );

  static Future<Map<String, dynamic>> rejectProviderApplication(
    String uid,
    String reason,
  ) => _post(
    '/admin/provider-applications/${Uri.encodeComponent(uid)}/reject',
    {'reason': reason},
  );

  static Future<Map<String, dynamic>> suspendUser(String uid, String reason) =>
      _post('/admin/users/${Uri.encodeComponent(uid)}/suspend', {
        'reason': reason,
      });

  static Future<AdminDocument> downloadAdminDocument(
    String uid,
    String documentId,
  ) async {
    final uri = Uri.parse(
      '$baseUrl/admin/provider-applications/${Uri.encodeComponent(uid)}'
      '/documents/${Uri.encodeComponent(documentId)}',
    );
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'You are not logged in. Please sign in again.',
        statusCode: 401,
      );
    }
    try {
      final response = await http
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return AdminDocument(
          bytes: response.bodyBytes,
          contentType:
              response.headers['content-type'] ?? 'application/octet-stream',
        );
      }
      String message = 'Request failed (${response.statusCode})';
      try {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is Map<String, dynamic>) {
          final detail = data['detail'];
          if (detail is String && detail.isNotEmpty) {
            message = detail;
          }
        }
      } catch (_) {
        // Keep the generic status message when the error body is not JSON.
      }
      throw ApiException(message, statusCode: response.statusCode);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        'Cannot reach the server. Check your connection and try again.',
      );
    }
  }

  static Future<Map<String, dynamic>> getProviderOverview() =>
      _getMap('/provider/applications/me');

  static Future<Map<String, dynamic>> submitProviderApplication({
    required ProviderApplicationDraft draft,
    required List<ProviderDocumentUpload> documents,
  }) async {
    final uri = Uri.parse('$baseUrl/provider/applications');
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'You are not logged in. Please sign in again.',
        statusCode: 401,
      );
    }

    final request = http.MultipartRequest('POST', uri);
    request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll({
      'provider_type': draft.providerType,
      'contact_name': draft.contactName,
      'business_name': draft.businessName,
      'email': draft.email,
      'phone': draft.phone,
      'address': draft.address,
      'registration_number': draft.registrationNumber,
      'notes': draft.notes,
      'document_types': documents
          .map((document) => document.documentType)
          .join(','),
    });
    for (final document in documents) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'files',
          document.bytes,
          filename: document.name,
        ),
      );
    }

    try {
      final streamed = await request.send().timeout(timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(timeout);

      dynamic data;
      try {
        data = response.body.isNotEmpty ? jsonDecode(response.body) : null;
      } catch (_) {
        data = null;
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (data is Map<String, dynamic>) return data;
        throw const ApiException('Unexpected response from server.');
      }

      String message = 'Request failed (${response.statusCode})';
      if (data is Map<String, dynamic>) {
        final detail = data['detail'];
        if (detail is String && detail.isNotEmpty) {
          message = detail;
        } else if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first['msg'] is String) {
            message = 'Invalid request: ${first['msg']}';
          }
        }
      }
      throw ApiException(message, statusCode: response.statusCode);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        'Cannot reach the server. Check your connection and try again.',
      );
    }
  }

  static Future<Map<String, dynamic>> placeAppointment(
    Map<String, dynamic> body,
  ) => _post('/appointments', body);

  static Future<List<Map<String, dynamic>>> getAppointments() =>
      _getList('/appointments');

  static Future<Map<String, dynamic>> cancelAppointment(String id) =>
      _patch('/appointments/$id/cancel');

  static Future<Map<String, dynamic>> placeAmbulanceRequest(
    Map<String, dynamic> body,
  ) => _post('/ambulance-requests', body);

  static Future<List<Map<String, dynamic>>> getAmbulanceRequests() =>
      _getList('/ambulance-requests');

  static Future<Map<String, dynamic>> cancelAmbulanceRequest(String id) =>
      _patch('/ambulance-requests/$id/cancel');

  static Future<Map<String, dynamic>> placeMedicineOrder(
    Map<String, dynamic> body,
  ) => _post('/medicine-orders', body);

  static Future<List<Map<String, dynamic>>> getMedicineOrders() =>
      _getList('/medicine-orders');

  static Future<Map<String, dynamic>> cancelMedicineOrder(String id) =>
      _patch('/medicine-orders/$id/cancel');

  static Future<List<Map<String, dynamic>>> getReports() =>
      _getList('/reports');

  static Future<List<Map<String, dynamic>>> getNotifications() =>
      _getList('/notifications');

  static Future<Map<String, dynamic>> markNotificationRead(String id) =>
      _patch('/notifications/$id/read');

  static Future<void> markAllNotificationsRead(
    List<Map<String, dynamic>> notifications,
  ) async {
    for (final notification in notifications) {
      if (notification['read'] == true) continue;
      final id = notification['id'];
      if (id == null) continue;
      await markNotificationRead(id.toString());
    }
  }

  static Future<String> sendEmergencyChat(String message) async {
    final data = await _post('/chat', {'message': message});
    return (data['reply'] ?? 'No response received.').toString();
  }

  static Future<Map<String, dynamic>> analyzePrescription(
    String filePath,
    String medicineName,
  ) async {
    final uri = Uri.parse('$baseUrl/analyze-prescription');

    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      try {
        final user = FirebaseAuth.instance.currentUser;
        final token = await user?.getIdToken();
        if (token == null || token.isEmpty) {
          throw const ApiException(
            'You are not logged in. Please sign in again.',
            statusCode: 401,
          );
        }

        final request = http.MultipartRequest('POST', uri);
        request.headers['Authorization'] = 'Bearer $token';
        request.fields['medicine_name'] = medicineName;
        request.files.add(await http.MultipartFile.fromPath('file', filePath));

        final streamed = await request.send().timeout(timeout);
        final response = await http.Response.fromStream(streamed)
            .timeout(timeout);

        final transient =
            response.statusCode >= 502 && response.statusCode <= 504;
        if (transient && attempt + 1 < _maxAttempts) {
          await Future<void>.delayed(_retryDelay);
          continue;
        }

        dynamic data;
        try {
          data = response.body.isNotEmpty ? jsonDecode(response.body) : null;
        } catch (_) {
          data = null;
        }

        if (response.statusCode >= 200 && response.statusCode < 300) {
          if (data is Map<String, dynamic>) return data;
          throw const ApiException('Unexpected response from server.');
        }

        String message = 'Request failed (${response.statusCode})';
        if (response.statusCode >= 502 && response.statusCode <= 504) {
          message = 'The server is waking up. Please try again in a moment.';
        }
        if (data is Map<String, dynamic>) {
          final detail = data['detail'];
          if (detail is String && detail.isNotEmpty) {
            message = detail;
          } else if (detail is List && detail.isNotEmpty) {
            final first = detail.first;
            if (first is Map && first['msg'] is String) {
              message = 'Invalid request: ${first['msg']}';
            }
          }
        }
        throw ApiException(message, statusCode: response.statusCode);
      } on TimeoutException {
        if (attempt + 1 >= _maxAttempts) {
          throw const ApiException('The server took too long to respond.');
        }
        await Future<void>.delayed(_retryDelay);
      } on ApiException {
        rethrow;
      } catch (_) {
        if (attempt + 1 >= _maxAttempts) {
          throw const ApiException(
            'Cannot reach the server. Check your connection and try again.',
          );
        }
        await Future<void>.delayed(_retryDelay);
      }
    }

    throw const ApiException(
      'Could not analyze prescription. Please try again.',
    );
  }
}
