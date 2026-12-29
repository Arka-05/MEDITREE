import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_data.dart';
import '../../core/app_models.dart';
import '../../core/app_state.dart';
import '../../core/app_theme.dart';
import '../../widgets/app_chip.dart';
import '../../widgets/gradient_button.dart';
import 'ambulance_request_screen.dart';
import 'ambulance_requests_screen.dart';

enum AmbulanceBookingStage {
  idle,
  requested,
  accepted,
  onTheWay,
  arrived,
  cancelled,
}

extension AmbulanceBookingStageInfo on AmbulanceBookingStage {
  String get label {
    switch (this) {
      case AmbulanceBookingStage.idle:
        return 'Ready';
      case AmbulanceBookingStage.requested:
        return 'Finding Ambulance';
      case AmbulanceBookingStage.accepted:
        return 'Request Accepted';
      case AmbulanceBookingStage.onTheWay:
        return 'On the Way';
      case AmbulanceBookingStage.arrived:
        return 'Arrived';
      case AmbulanceBookingStage.cancelled:
        return 'Cancelled';
    }
  }

  String get statusPill {
    switch (this) {
      case AmbulanceBookingStage.idle:
        return 'READY';
      case AmbulanceBookingStage.requested:
        return 'FINDING AMBULANCE';
      case AmbulanceBookingStage.accepted:
        return 'REQUEST ACCEPTED';
      case AmbulanceBookingStage.onTheWay:
        return 'ON THE WAY';
      case AmbulanceBookingStage.arrived:
        return 'ARRIVED';
      case AmbulanceBookingStage.cancelled:
        return 'CANCELLED';
    }
  }
}

class _DriverInfo {
  const _DriverInfo({
    required this.name,
    required this.rating,
    required this.registration,
    required this.vehicle,
    required this.ambulanceType,
    required this.phone,
    this.latitude = 22.5769,
    this.longitude = 88.4331,
  });

  final String name;
  final double rating;
  final String registration;
  final String vehicle;
  final String ambulanceType;
  final String phone;
  final double latitude;
  final double longitude;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'D';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }
}

class AmbulanceScreen extends StatefulWidget {
  const AmbulanceScreen({super.key});

  @override
  State<AmbulanceScreen> createState() => _AmbulanceScreenState();
}

class _AmbulanceScreenState extends State<AmbulanceScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  Timer? _progressTimer;
  Timer? _resetTimer;

  AmbulanceBookingStage _stage = AmbulanceBookingStage.idle;
  _DriverInfo? _driver;
  String? _activeRequestId;
  double? _userLat;
  double? _userLng;
  int _etaMinutes = 6;
  double _distanceKm = 1.8;
  bool _locating = false;
  bool _showCancelledBanner = false;

  static const _demoDriver = _DriverInfo(
    name: 'Rohit Das',
    rating: 4.8,
    registration: 'WB 20H 7623',
    vehicle: 'Tata Winger',
    ambulanceType: 'ALS',
    phone: '+919876543210',
  );

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _resetTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await AppScope.of(context).loadAmbulanceRequests();
      if (!mounted) return;
      _syncFromLatestRequest();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not refresh ambulance requests.')),
      );
    }
  }

  void _syncFromLatestRequest() {
    // Only hydrate from backend when we aren't in an active local simulation.
    if (_stage != AmbulanceBookingStage.idle &&
        _stage != AmbulanceBookingStage.cancelled) {
      return;
    }
    final requests = AppScope.of(context).ambulanceRequests;
    if (requests.isEmpty) return;
    final latest = requests.first;
    final mapped = _mapBackendStatus(latest.status);
    if (mapped == null) return;
    setState(() {
      _stage = mapped;
      _activeRequestId = latest.id;
      _driver = mapped == AmbulanceBookingStage.idle ? null : _demoDriver;
      if (mapped == AmbulanceBookingStage.arrived) {
        _etaMinutes = 0;
        _distanceKm = 0.0;
      } else if (mapped == AmbulanceBookingStage.onTheWay) {
        _etaMinutes = 4;
        _distanceKm = 1.1;
      } else if (mapped == AmbulanceBookingStage.accepted) {
        _etaMinutes = 6;
        _distanceKm = 1.8;
      }
    });
  }

  AmbulanceBookingStage? _mapBackendStatus(AmbulanceRequestStatus status) {
    switch (status) {
      case AmbulanceRequestStatus.requested:
      case AmbulanceRequestStatus.assigned:
        return AmbulanceBookingStage.accepted;
      case AmbulanceRequestStatus.enRoute:
        return AmbulanceBookingStage.onTheWay;
      case AmbulanceRequestStatus.arrived:
      case AmbulanceRequestStatus.completed:
        return AmbulanceBookingStage.arrived;
      case AmbulanceRequestStatus.cancelled:
        return null; // treat as idle; we show our own cancelled confirmation
    }
  }

  Future<void> _ensureUserLocation() async {
    if (_userLat != null && _userLng != null || _locating) return;
    _locating = true;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      ).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() {
        _userLat = position.latitude;
        _userLng = position.longitude;
      });
    } catch (_) {
      // best-effort only; View Route falls back gracefully
    } finally {
      _locating = false;
    }
  }

  void _startSimulatedProgression() {
    _progressTimer?.cancel();
    _progressTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted || _stage != AmbulanceBookingStage.requested) return;
      setState(() {
        _stage = AmbulanceBookingStage.accepted;
        _driver = _demoDriver;
        _etaMinutes = 6;
        _distanceKm = 1.8;
      });
      _progressTimer = Timer(const Duration(seconds: 5), () {
        if (!mounted || _stage != AmbulanceBookingStage.accepted) return;
        setState(() {
          _stage = AmbulanceBookingStage.onTheWay;
          _etaMinutes = 4;
          _distanceKm = 1.1;
        });
        _progressTimer = Timer(const Duration(seconds: 5), () {
          if (!mounted || _stage != AmbulanceBookingStage.onTheWay) return;
          setState(() {
            _stage = AmbulanceBookingStage.arrived;
            _etaMinutes = 0;
            _distanceKm = 0.0;
          });
        });
      });
    });
  }

  Future<void> _requestAmbulance() async {
    _resetTimer?.cancel();
    setState(() {
      _stage = AmbulanceBookingStage.requested;
      _driver = null;
      _activeRequestId = null;
      _showCancelledBanner = false;
      _etaMinutes = 6;
      _distanceKm = 1.8;
    });
    _ensureUserLocation();
    _startSimulatedProgression();

    // Real backend hook (best-effort, keeps demo flow working if it fails).
    try {
      final state = AppScope.of(context);
      final user = state.user;
      final now = DateTime.now();
      final request = AmbulanceRequest(
        id: '',
        pickupAddress:
            user.address.trim().isEmpty ? 'Current location' : user.address,
        destinationAddress: 'Nearest emergency hospital',
        patientName: user.name.trim().isEmpty ? 'Patient' : user.name,
        phone: user.phone.trim().isEmpty ? '0000000000' : user.phone,
        createdAt: now,
        notes: 'Quick request from ambulance screen',
        latitude: _userLat,
        longitude: _userLng,
        locationUrl: (_userLat != null && _userLng != null)
            ? 'https://www.openstreetmap.org/?mlat=${_userLat!.toStringAsFixed(7)}&mlon=${_userLng!.toStringAsFixed(7)}#map=18/${_userLat!.toStringAsFixed(7)}/${_userLng!.toStringAsFixed(7)}'
            : null,
      );
      final created = await state.requestAmbulance(request);
      if (!mounted) return;
      setState(() => _activeRequestId = created.id);
    } catch (_) {
      // Keep simulated flow; user can still use the detailed form.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Showing live demo status. Use "Advanced request" to submit full details.',
          ),
        ),
      );
    }
  }

  Future<void> _cancelAmbulance() async {
    final requestId = _activeRequestId;
    _progressTimer?.cancel();
    setState(() {
      _stage = AmbulanceBookingStage.cancelled;
      _showCancelledBanner = true;
      _driver = null;
    });
    if (requestId != null) {
      try {
        await AppScope.of(context).cancelAmbulanceRequest(requestId);
      } catch (_) {
        // Local cancellation still shown; backend may already be cancelled/unavailable.
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Booking cancelled')),
    );
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _stage = AmbulanceBookingStage.idle;
        _showCancelledBanner = false;
        _activeRequestId = null;
        _etaMinutes = 6;
        _distanceKm = 1.8;
      });
    });
  }

  void _resetToIdle() {
    _progressTimer?.cancel();
    _resetTimer?.cancel();
    setState(() {
      _stage = AmbulanceBookingStage.idle;
      _driver = null;
      _activeRequestId = null;
      _showCancelledBanner = false;
      _etaMinutes = 6;
      _distanceKm = 1.8;
    });
  }

  void _advanceSimulation() {
    _progressTimer?.cancel();
    setState(() {
      switch (_stage) {
        case AmbulanceBookingStage.idle:
          _stage = AmbulanceBookingStage.requested;
          break;
        case AmbulanceBookingStage.requested:
          _stage = AmbulanceBookingStage.accepted;
          _driver = _demoDriver;
          _etaMinutes = 6;
          _distanceKm = 1.8;
          break;
        case AmbulanceBookingStage.accepted:
          _stage = AmbulanceBookingStage.onTheWay;
          _driver = _demoDriver;
          _etaMinutes = 4;
          _distanceKm = 1.1;
          break;
        case AmbulanceBookingStage.onTheWay:
          _stage = AmbulanceBookingStage.arrived;
          _driver = _demoDriver;
          _etaMinutes = 0;
          _distanceKm = 0.0;
          break;
        case AmbulanceBookingStage.arrived:
        case AmbulanceBookingStage.cancelled:
          _resetToIdle();
          break;
      }
    });
    // Continue auto progression after manual advance for mid states.
    if (_stage == AmbulanceBookingStage.requested) _startSimulatedProgression();
    if (_stage == AmbulanceBookingStage.accepted ||
        _stage == AmbulanceBookingStage.onTheWay) {
      _startSimulatedProgressionFromCurrent();
    }
  }

  void _startSimulatedProgressionFromCurrent() {
    _progressTimer?.cancel();
    if (_stage == AmbulanceBookingStage.accepted) {
      _progressTimer = Timer(const Duration(seconds: 5), () {
        if (!mounted || _stage != AmbulanceBookingStage.accepted) return;
        setState(() {
          _stage = AmbulanceBookingStage.onTheWay;
          _etaMinutes = 4;
          _distanceKm = 1.1;
        });
        _progressTimer = Timer(const Duration(seconds: 5), () {
          if (!mounted || _stage != AmbulanceBookingStage.onTheWay) return;
          setState(() {
            _stage = AmbulanceBookingStage.arrived;
            _etaMinutes = 0;
            _distanceKm = 0.0;
          });
        });
      });
    } else if (_stage == AmbulanceBookingStage.onTheWay) {
      _progressTimer = Timer(const Duration(seconds: 5), () {
        if (!mounted || _stage != AmbulanceBookingStage.onTheWay) return;
        setState(() {
          _stage = AmbulanceBookingStage.arrived;
          _etaMinutes = 0;
          _distanceKm = 0.0;
        });
      });
    }
  }

  void _openAdvancedRequest() {
    Navigator.of(context).push(premiumRoute(const AmbulanceRequestScreen()));
  }

  void _openRequestStatus() {
    Navigator.of(context).push(premiumRoute(const AmbulanceRequestsScreen()));
  }
  Future<void> _callNumber(String number) async {
    final uri = Uri(scheme: 'tel', path: number.replaceAll(' ', ''));
    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start call to $number.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Calling not supported. Number: $number')),
      );
    }
  }

  Future<void> _openChat(_DriverInfo driver) async {
    final controller = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.softBlue,
                    child: Text(
                      driver.initials,
                      style: const TextStyle(
                        color: AppColors.royal,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chat with ${driver.name.split(' ').first}',
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          'Quick messages to your driver',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Driver: I am on the way. Please keep your phone reachable.',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final msg in const [
                    'I am at the entrance',
                    'Please hurry',
                    'Call me on arrival',
                  ])
                    ActionChip(
                      label: Text(msg),
                      onPressed: () {
                        controller.text = msg;
                      },
                      backgroundColor: AppColors.softBlue,
                      side: BorderSide.none,
                      labelStyle: const TextStyle(
                        color: AppColors.royal,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      decoration: InputDecoration(
                        hintText: 'Type a message...',
                        filled: true,
                        fillColor: AppColors.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: () {
                        final text = controller.text.trim();
                        Navigator.of(sheetContext).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              text.isEmpty
                                  ? 'Chat opened. You can message ${driver.name.split(' ').first} here.'
                                  : 'Message sent to ${driver.name.split(' ').first}: "$text"',
                            ),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.royal,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Icon(Icons.send_rounded, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final smsUri = Uri(
                      scheme: 'sms',
                      path: driver.phone.replaceAll(' ', ''),
                    );
                    try {
                      final launched = await launchUrl(smsUri);
                      if (!launched && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('SMS is not available on this device.'),
                          ),
                        );
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('SMS is not available on this device.'),
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.sms_outlined, size: 16),
                  label: const Text('Open SMS instead'),
                ),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
  }

  Future<void> _openRoute(_DriverInfo driver) async {
    final origin = (_userLat != null && _userLng != null)
        ? '${_userLat!.toStringAsFixed(6)},${_userLng!.toStringAsFixed(6)}'
        : null;
    final destination =
        '${driver.latitude.toStringAsFixed(6)},${driver.longitude.toStringAsFixed(6)}';
    final queryParams = <String, String>{
      'api': '1',
      'destination': destination,
      'travelmode': 'driving',
      if (origin != null) 'origin': origin,
    };
    final uri = Uri.https('www.google.com', '/maps/dir/', queryParams);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        final fallback = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(destination)}',
        );
        await launchUrl(fallback, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open route in Maps.')),
      );
    }
  }

  void _showEmergencyNumbers() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Emergency contacts',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Direct lines for urgent medical help.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),
              _ContactRow(
                label: 'National ambulance',
                number: '108',
                color: AppColors.danger,
                onTap: () => _callNumber('108'),
              ),
              const SizedBox(height: 10),
              _ContactRow(
                label: 'MediTree emergency desk',
                number: '1800 200 911',
                color: AppColors.royal,
                onTap: () => _callNumber('1800 200 911'),
              ),
              const SizedBox(height: 10),
              _ContactRow(
                label: 'Police',
                number: '100',
                color: AppColors.purple,
                onTap: () => _callNumber('100'),
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: 'Close',
                height: 48,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final requests = AppScope.of(context).ambulanceRequests;
    final latestRequest = requests.isEmpty ? null : requests.first;
    final showDriverCard = _stage == AmbulanceBookingStage.accepted ||
        _stage == AmbulanceBookingStage.onTheWay ||
        _stage == AmbulanceBookingStage.arrived;
    final isActiveRequest = _stage == AmbulanceBookingStage.requested ||
        _stage == AmbulanceBookingStage.accepted ||
        _stage == AmbulanceBookingStage.onTheWay;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 34),
          children: [
            _AmbulanceHeader(onBack: () => Navigator.of(context).pop()),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LiveMapCard(
                    pulse: _pulseController,
                    latestRequest: latestRequest,
                    stage: _stage,
                  ),
                  const SizedBox(height: 14),
                  if (_stage == AmbulanceBookingStage.requested)
                    const _FindingAmbulanceBanner(),
                  if (_showCancelledBanner &&
                      _stage == AmbulanceBookingStage.cancelled)
                    const _CancelledBanner(),
                  if (showDriverCard && _driver != null) ...[
                    _DriverDetailsCard(
                      driver: _driver!,
                      stage: _stage,
                      etaMinutes: _etaMinutes,
                      distanceKm: _distanceKm,
                      onCall: () => _callNumber(_driver!.phone),
                      onChat: () => _openChat(_driver!),
                      onViewRoute: () => _openRoute(_driver!),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _advanceSimulation,
                        icon: const Icon(Icons.bug_report_outlined, size: 16),
                        label: const Text('Simulate next status'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.muted,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                      ),
                    ),
                  ],
                  if (_stage == AmbulanceBookingStage.requested)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _advanceSimulation,
                        icon: const Icon(Icons.bug_report_outlined, size: 16),
                        label: const Text('Simulate next status'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.muted,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  if (_stage == AmbulanceBookingStage.arrived) ...[
                    GradientButton(
                      label: 'Done / Request Again',
                      icon: Icons.check_circle_outline_rounded,
                      colors: const [Color(0xFF059669), Color(0xFF10B981)],
                      onPressed: _resetToIdle,
                    ),
                  ] else if (isActiveRequest) ...[
                    GradientButton(
                      label: 'Cancel ambulance',
                      icon: Icons.close_rounded,
                      colors: const [Color(0xFFDC2626), Color(0xFFEF4444)],
                      onPressed: _cancelAmbulance,
                    ),
                  ] else ...[
                    GradientButton(
                      label: _stage == AmbulanceBookingStage.cancelled
                          ? 'Request ambulance now'
                          : 'Request ambulance now',
                      icon: Icons.emergency_rounded,
                      colors: const [Color(0xFFDC2626), Color(0xFFEF4444)],
                      onPressed: _requestAmbulance,
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: latestRequest == null && _stage == AmbulanceBookingStage.idle
                          ? null
                          : _openRequestStatus,
                      icon: const Icon(Icons.local_shipping_outlined, size: 18),
                      label: Text(
                        latestRequest == null && _stage == AmbulanceBookingStage.idle
                            ? 'No active ambulance request'
                            : 'Track request • ${_stage == AmbulanceBookingStage.idle ? (latestRequest?.status.label ?? 'Requested') : _stage.label}',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.royal,
                        side: const BorderSide(color: AppColors.royal),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _showEmergencyNumbers,
                            icon: const Icon(Icons.call_rounded, size: 18),
                            label: const Text('Emergency contact'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.ink,
                              side: const BorderSide(color: AppColors.border),
                              backgroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _openAdvancedRequest,
                            icon: const Icon(Icons.edit_location_alt_outlined,
                                size: 18),
                            label: const Text('Advanced request'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.ink,
                              side: const BorderSide(color: AppColors.border),
                              backgroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Emergency knowledge',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Simple steps that can save a life before help arrives.',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...emergencyTips.entries.map(
                    (tip) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _TipCard(title: tip.key, description: tip.value),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FindingAmbulanceBanner extends StatelessWidget {
  const _FindingAmbulanceBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD97706)),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Finding nearby ambulance...',
                  style: TextStyle(
                    color: Color(0xFF92400E),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Connecting you to the nearest available driver.',
                  style: TextStyle(
                    color: Color(0xFFB45309),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CancelledBanner extends StatelessWidget {
  const _CancelledBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.danger, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Booking cancelled. You can request a new ambulance anytime.',
              style: TextStyle(
                color: Color(0xFF991B1B),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverDetailsCard extends StatelessWidget {
  const _DriverDetailsCard({
    required this.driver,
    required this.stage,
    required this.etaMinutes,
    required this.distanceKm,
    required this.onCall,
    required this.onChat,
    required this.onViewRoute,
  });

  final _DriverInfo driver;
  final AmbulanceBookingStage stage;
  final int etaMinutes;
  final double distanceKm;
  final VoidCallback onCall;
  final VoidCallback onChat;
  final VoidCallback onViewRoute;

  @override
  Widget build(BuildContext context) {
    final etaText = stage == AmbulanceBookingStage.arrived
        ? 'Driver has arrived'
        : 'Arriving in ~ $etaMinutes min';
    final distanceText = stage == AmbulanceBookingStage.arrived
        ? 'At your location'
        : '${distanceKm.toStringAsFixed(1)} km away';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: const Color(0xFFE2E8F0),
                    child: Text(
                      driver.initials,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFF59E0B),
                            size: 12,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            driver.rating.toStringAsFixed(1),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      driver.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        driver.registration,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${driver.vehicle} • ${driver.ambulanceType}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CircleAction(
                    icon: Icons.call_rounded,
                    label: 'Call',
                    color: const Color(0xFF16A34A),
                    bg: const Color(0xFFECFDF5),
                    onTap: onCall,
                  ),
                  const SizedBox(width: 10),
                  _CircleAction(
                    icon: Icons.chat_bubble_rounded,
                    label: 'Chat',
                    color: AppColors.royal,
                    bg: AppColors.softBlue,
                    onTap: onChat,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFDBEAFE)),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.airport_shuttle_rounded,
                    color: AppColors.royal,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        etaText,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        distanceText,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onViewRoute,
                  icon: const Icon(Icons.near_me_outlined, size: 15),
                  label: const Text('View Route'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.royal,
                    side: const BorderSide(color: AppColors.royal),
                    backgroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    minimumSize: const Size(0, 38),
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _BookingStepper(stage: stage),
        ],
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.bg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: Border.all(color: color.withValues(alpha: 0.18)),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingStepper extends StatelessWidget {
  const _BookingStepper({required this.stage});

  final AmbulanceBookingStage stage;

  int get _activeIndex {
    switch (stage) {
      case AmbulanceBookingStage.idle:
      case AmbulanceBookingStage.requested:
      case AmbulanceBookingStage.cancelled:
        return -1;
      case AmbulanceBookingStage.accepted:
        return 0;
      case AmbulanceBookingStage.onTheWay:
        return 1;
      case AmbulanceBookingStage.arrived:
        return 2;
    }
  }

  bool _isCompleted(int index) {
    if (stage == AmbulanceBookingStage.arrived) return true;
    if (stage == AmbulanceBookingStage.onTheWay) return index == 0;
    return false;
  }

  bool _isActive(int index) {
    if (stage == AmbulanceBookingStage.arrived) return false;
    return index == _activeIndex;
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Request\nAccepted', 'On the\nWay', 'Arrived'];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(labels.length * 2 - 1, (i) {
        if (i.isOdd) {
          final leftIndex = i ~/ 2;
          final fill = _isCompleted(leftIndex) || _isCompleted(leftIndex + 1) || _activeIndex > leftIndex;
          final color = fill ? const Color(0xFF22C55E) : const Color(0xFFE2E8F0);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 13),
              child: Container(height: 3, color: color),
            ),
          );
        }
        final index = i ~/ 2;
        final completed = _isCompleted(index);
        final active = _isActive(index);
        final color = completed
            ? const Color(0xFF22C55E)
            : active
                ? AppColors.royal
                : const Color(0xFFCBD5E1);
        final bg = completed
            ? const Color(0xFF22C55E)
            : active
                ? AppColors.royal
                : Colors.white;
        return SizedBox(
          width: 74,
          child: Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: bg,
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 2),
                ),
                child: Icon(
                  completed ? Icons.check_rounded : Icons.circle,
                  size: completed ? 16 : 8,
                  color: completed || active ? Colors.white : const Color(0xFFCBD5E1),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                labels[index],
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: completed
                      ? const Color(0xFF16A34A)
                      : active
                          ? AppColors.royal
                          : AppColors.subtle,
                  fontSize: 9.5,
                  fontWeight: active || completed ? FontWeight.w700 : FontWeight.w500,
                  height: 1.25,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _AmbulanceHeader extends StatelessWidget {
  const _AmbulanceHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B2A6B), Color(0xFF1D4ED8), Color(0xFFEF4444)],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.royal.withValues(alpha: 0.3),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -40,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Material(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: onBack,
                      borderRadius: BorderRadius.circular(12),
                      child: const SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      children: [
                        _LiveDot(),
                        SizedBox(width: 5),
                        Text(
                          'LIVE 24x7',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Emergency\nambulance',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  height: 1.08,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Advanced life-support ambulances, dispatched in minutes.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _HeaderStat(icon: Icons.timer_rounded, label: 'Avg. 8 min'),
                  _HeaderStat(
                    icon: Icons.airport_shuttle_rounded,
                    label: '3 nearby',
                  ),
                  _HeaderStat(
                    icon: Icons.medical_services_rounded,
                    label: 'ALS equipped',
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(
        color: Color(0xFF4ADE80),
        shape: BoxShape.circle,
      ),
    );
  }
}

class _LiveMapCard extends StatelessWidget {
  const _LiveMapCard({
    required this.pulse,
    required this.latestRequest,
    required this.stage,
  });

  final AnimationController pulse;
  final AmbulanceRequest? latestRequest;
  final AmbulanceBookingStage stage;

  @override
  Widget build(BuildContext context) {
    final request = latestRequest;
    final statusLabel = stage == AmbulanceBookingStage.idle
        ? (request?.status.label ?? 'No active request')
        : stage.label;
    final statusPill = stage == AmbulanceBookingStage.idle
        ? (request == null ? 'READY' : request.status.label.toUpperCase())
        : stage.statusPill;
    final statusColor = switch (stage) {
      AmbulanceBookingStage.requested => const Color(0xFFF59E0B),
      AmbulanceBookingStage.accepted => AppColors.royal,
      AmbulanceBookingStage.onTheWay => AppColors.royal,
      AmbulanceBookingStage.arrived => AppColors.emerald,
      AmbulanceBookingStage.cancelled => AppColors.muted,
      AmbulanceBookingStage.idle =>
        request == null ? AppColors.royal : AppColors.danger,
    };
    final subtitle = switch (stage) {
      AmbulanceBookingStage.requested => 'Searching for the nearest available ambulance.',
      AmbulanceBookingStage.accepted =>
        '${request?.pickupAddress ?? 'Pickup confirmed'} • Driver assigned',
      AmbulanceBookingStage.onTheWay =>
        '${request?.pickupAddress ?? 'Driver en route'} • Live tracking active',
      AmbulanceBookingStage.arrived =>
        'Driver has reached your location. Please be ready.',
      AmbulanceBookingStage.cancelled => 'Booking was cancelled.',
      AmbulanceBookingStage.idle => request == null
          ? 'Request an ambulance to see live status here.'
          : '${request.status.label} • ${request.pickupAddress}',
    };

    return Container(
      height: 196,
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FB),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppShadows.card,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _MapPainter())),
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  children: [
                    _LiveDot(),
                    SizedBox(width: 5),
                    Text(
                      'LIVE STATUS',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 7.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: AppChip(
                label: statusPill,
                color: statusColor,
                icon: Icons.airport_shuttle_rounded,
                dense: true,
              ),
            ),
            Align(
              alignment: const Alignment(0.18, -0.12),
              child: AnimatedBuilder(
                animation: pulse,
                builder: (context, child) {
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 42 + (pulse.value * 46),
                        height: 42 + (pulse.value * 46),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(
                            alpha: 0.18 * (1 - pulse.value),
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                      child!,
                    ],
                  );
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [statusColor, statusColor.withValues(alpha: 0.75)],
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.airport_shuttle_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_hospital_rounded,
                      color: AppColors.royal,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppChip(
                      label: statusPill,
                      color: statusColor,
                      dense: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.label,
    required this.number,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String number;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.call_rounded, color: color, size: 18),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                number,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppShadows.card,
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          iconColor: AppColors.royal,
          collapsedIconColor: AppColors.subtle,
          leading: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.softBlue,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.health_and_safety_rounded,
              color: AppColors.royal,
              size: 17,
            ),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                description,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 10.5,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  const _MapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEAF4FF), Color(0xFFF4F9FF)],
      ).createShader(rect);
    canvas.drawRect(rect, background);

    final blockPaint = Paint()..color = const Color(0xFFDCE9F8);
    final parkPaint = Paint()..color = const Color(0xFFD7F0E2);
    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    final roadEdge = Paint()
      ..color = const Color(0xFFD8E5F4)
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.06,
          size.height * 0.1,
          size.width * 0.24,
          size.height * 0.2,
        ),
        const Radius.circular(10),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.62,
          size.height * 0.16,
          size.width * 0.3,
          size.height * 0.26,
        ),
        const Radius.circular(10),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.08,
          size.height * 0.62,
          size.width * 0.22,
          size.height * 0.22,
        ),
        const Radius.circular(10),
      ),
      blockPaint,
    );

    final road1 = Path()
      ..moveTo(-10, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.56,
        size.width * 0.58,
        size.height * 0.42,
      )
      ..lineTo(size.width + 10, size.height * 0.28);
    final road2 = Path()
      ..moveTo(size.width * 0.28, -10)
      ..lineTo(size.width * 0.36, size.height + 10);
    final road3 = Path()
      ..moveTo(-10, size.height * 0.28)
      ..lineTo(size.width + 10, size.height * 0.52);

    for (final path in [road1, road2, road3]) {
      canvas.drawPath(path, roadEdge);
      canvas.drawPath(path, roadPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
