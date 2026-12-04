import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/alert_event.dart';
import '../models/app_event.dart';
import '../models/caregiver.dart';
import '../services/ble_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../utils/ble_protocol.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import 'settings_provider.dart';

enum EmergencyPhase { none, active, acknowledged, cancelled }

/// Owns the SOS emergency flow.
///
/// An SOS opens a local full-screen alert, saves the event, tries to acquire a
/// location and (if enabled) opens the phone's SMS composer addressed to the
/// primary caregiver. The app never claims an SMS was sent: Android gives no
/// reliable signal that the caregiver actually received it.
class AlertProvider extends ChangeNotifier {
  AlertProvider({
    required this.ble,
    required this.storage,
    required this.notifications,
    required LocationService location,
    required this.settings,
  }) : _locationService = location;

  final BleService ble;
  final StorageService storage;
  final NotificationService notifications;
  final LocationService _locationService;
  final SettingsProvider settings;

  StreamSubscription<AlertEvent>? _subscription;
  bool _initialized = false;

  EmergencyPhase _phase = EmergencyPhase.none;
  DateTime? _activeSince;
  String? _source;
  bool _smsOpened = false;
  LocationResult? _location;
  bool _locating = false;
  String? _error;
  DateTime? _lastFallAt;

  EmergencyPhase get phase => _phase;
  DateTime? get activeSince => _activeSince;
  String? get source => _source;
  bool get smsOpened => _smsOpened;
  LocationResult? get location => _location;
  bool get isLocating => _locating;
  String? get error => _error;
  DateTime? get lastFallAt => _lastFallAt;

  bool get isActive => _phase == EmergencyPhase.active;
  bool get isResolved =>
      _phase == EmergencyPhase.acknowledged ||
      _phase == EmergencyPhase.cancelled;
  bool get blocksInsights =>
      _phase == EmergencyPhase.active || _phase == EmergencyPhase.acknowledged;

  void init() {
    if (_initialized) return;
    _initialized = true;
    _subscription = ble.alertStream.listen(_onAlert);
  }

  void _onAlert(AlertEvent alert) {
    if (alert.isSos) {
      unawaited(_activate(source: alert.source, deviceTimestamp: alert.deviceTimestamp));
    } else if (alert.isFall) {
      unawaited(_handleFall(alert));
    } else {
      unawaited(_handleOther(alert));
    }
  }

  /// Manual SOS triggered from the app.
  Future<void> triggerAppSos() => _activate(source: 'app');

  Future<void> _activate({
    required String source,
    DateTime? deviceTimestamp,
  }) async {
    if (_phase == EmergencyPhase.active) return;

    _phase = EmergencyPhase.active;
    _activeSince = DateTime.now();
    _source = source;
    _smsOpened = false;
    _location = null;
    _error = null;
    notifyListeners();

    final bool fromApp = source == 'app';
    await _record(
      AppEvent(
        type: fromApp ? AppEventType.sosApp : AppEventType.sosHardware,
        source: source,
        description: fromApp
            ? 'SOS triggered from the app.'
            : 'SOS received from the physical SOS button.',
        timestamp: DateTime.now(),
      ),
    );

    await notifications.showEmergency(
      title: 'SOS alert',
      body: '${settings.displayName} triggered an SOS at '
          '${Formatters.clock(_activeSince!)}. Open Eldercare One to respond.',
    );

    unawaited(_acquireLocation());

    if (settings.autoOpenSms) {
      unawaited(_openSms());
    }
  }

  Future<void> _handleFall(AlertEvent alert) async {
    _lastFallAt = alert.receivedAt;
    await _record(
      AppEvent(
        type: AppEventType.possibleFall,
        source: alert.source,
        description:
            'The device reported a possible fall (impact with little '
            'movement afterwards). Not an SOS.',
        timestamp: alert.receivedAt,
      ),
    );
    await notifications.showDevice(
      title: 'Possible fall detected',
      body:
          'The Eldercare device detected a possible fall. Check in with '
          '${settings.displayName}. This is not an SOS unless they also '
          'pressed the button.',
    );
    notifyListeners();
  }

  Future<void> _handleOther(AlertEvent alert) async {
    await _record(
      AppEvent(
        type: AppEventType.otherAlert,
        source: alert.source,
        description: 'Device alert: ${alert.type}.',
        timestamp: alert.receivedAt,
      ),
    );
  }

  Future<void> acknowledge() async {
    if (_phase != EmergencyPhase.active) return;
    _phase = EmergencyPhase.acknowledged;
    notifyListeners();

    await notifications.cancel(1001);
    await _record(
      AppEvent(
        type: AppEventType.alertAcknowledged,
        source: 'app',
        description: 'The SOS alert was acknowledged by the user.',
        timestamp: DateTime.now(),
        acknowledged: true,
      ),
    );
    if (ble.isConnected) {
      try {
        await ble.sendCommand(BleCommands.ackAlert);
      } catch (error) {
        debugPrint('Failed to acknowledge on device: $error');
      }
    }
  }

  Future<void> cancelEmergency() async {
    if (_phase == EmergencyPhase.none) return;
    _phase = EmergencyPhase.cancelled;
    notifyListeners();

    await notifications.cancel(1001);
    await _record(
      AppEvent(
        type: AppEventType.alertCancelled,
        source: 'app',
        description: 'The SOS alert was cancelled.',
        timestamp: DateTime.now(),
        acknowledged: true,
      ),
    );
    if (ble.isConnected) {
      try {
        await ble.sendCommand(BleCommands.stopAlert);
      } catch (error) {
        debugPrint('Failed to stop device alert: $error');
      }
    }
  }

  void resetToIdle() {
    _phase = EmergencyPhase.none;
    _activeSince = null;
    _source = null;
    _smsOpened = false;
    _location = null;
    _error = null;
    notifyListeners();
  }

  Future<void> _acquireLocation() async {
    if (_locating) return;
    _locating = true;
    notifyListeners();
    try {
      final LocationResult result = await _locationService.getCurrentLocation();
      _location = result;
    } catch (error) {
      _error = 'Location could not be read.';
      debugPrint('Location error: $error');
    } finally {
      _locating = false;
      notifyListeners();
    }
  }

  Future<void> refreshLocation() => _acquireLocation();

  /// Opens the SMS composer with the current location, if available.
  Future<LocationResult> shareLocationViaSms() async {
    if (_location == null || !_location!.available) {
      await _acquireLocation();
    }
    final LocationResult result = _location ?? LocationResult.unavailable('');

    if (!result.available) {
      _error = result.message;
      notifyListeners();
      return result;
    }

    final String base =
        'SOS ALERT: ${settings.displayName} may need help.';
    final String locationLine = result.mapsUrl == null
        ? 'Location: ${result.latitude}, ${result.longitude}'
        : 'Location: ${result.mapsUrl}';
    await _launchSms(
      '${base}\n${locationLine}\n'
      '(Prepared by ElderCare One; not sent automatically.)',
      eventDescription: 'SMS composer opened with a location link.',
    );
    return result;
  }

  Future<void> _openSms() async {
    final List<Caregiver> caregivers = await storage.getCaregivers();
    if (caregivers.isEmpty) {
      await _record(
        AppEvent(
          type: AppEventType.caregiverNotification,
          source: 'app',
          description:
              'No caregiver is saved, so no SMS could be prepared for the SOS.',
          timestamp: DateTime.now(),
          notificationStatus: 'failed',
        ),
      );
      return;
    }

    final Caregiver target = caregivers.first;
    final String message =
        'SOS ALERT: ${settings.displayName} may need help.\n'
        'An SOS was detected at ${Formatters.clock(DateTime.now())}.\n'
        'Please try to contact or check on them.\n'
        '(Prepared by ElderCare One; not sent automatically.)';
    await _launchSms(
      message,
      eventDescription: 'SMS composer opened for ${target.name}.',
      caregiver: target,
    );
  }

  Future<void> _launchSms(
    String body, {
    required String eventDescription,
    Caregiver? caregiver,
  }) async {
    Caregiver? target = caregiver;
    if (target == null) {
      final List<Caregiver> caregivers = await storage.getCaregivers();
      if (caregivers.isEmpty) return;
      target = caregivers.first;
    }

    final Uri uri = Uri(
      scheme: 'sms',
      path: target.phone,
      queryParameters: <String, String>{'body': body},
    );

    try {
      final bool opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (opened) {
        _smsOpened = true;
        await _record(
          AppEvent(
            type: AppEventType.caregiverNotification,
            source: 'app',
            description: eventDescription,
            timestamp: DateTime.now(),
            notificationStatus: 'opened_sms_app',
          ),
        );
      } else {
        _error = 'The SMS app could not be opened.';
        await _record(
          AppEvent(
            type: AppEventType.caregiverNotification,
            source: 'app',
            description: 'The SMS app could not be opened for ${target.name}.',
            timestamp: DateTime.now(),
            notificationStatus: 'failed',
          ),
        );
      }
    } catch (error) {
      _error = 'The SMS app could not be opened.';
      await _record(
        AppEvent(
          type: AppEventType.caregiverNotification,
          source: 'app',
          description: 'Failed to open SMS for ${target.name}: $error',
          timestamp: DateTime.now(),
          notificationStatus: 'failed',
        ),
      );
    }
    notifyListeners();
  }

  Future<void> _record(AppEvent event) async {
    try {
      await storage.insertEvent(event);
    } catch (error) {
      debugPrint('Failed to record alert event: $error');
    }
  }

  /// Number of saved caregivers is exposed for the emergency screen.
  Future<int> caregiverCount() async {
    final List<Caregiver> list = await storage.getCaregivers();
    return list.length;
  }

  String get disclaimer => AppConstants.medicalDisclaimer;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
