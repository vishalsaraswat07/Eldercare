import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'providers/alert_provider.dart';
import 'providers/caregiver_provider.dart';
import 'providers/device_provider.dart';
import 'providers/history_provider.dart';
import 'providers/insight_provider.dart';
import 'providers/sensor_provider.dart';
import 'providers/settings_provider.dart';
import 'services/ble_service.dart';
import 'services/demo_seed.dart';
import 'services/location_service.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';
import 'utils/constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final SharedPreferences prefs = await SharedPreferences.getInstance();

  final StorageService storage = StorageService();
  await storage.init();

  final NotificationService notifications = NotificationService();
  try {
    await notifications.initialize();
  } catch (_) {
    // Notifications are best-effort: the app stays usable without them.
  }

  final BleService ble = BleService();
  final SettingsProvider settings = SettingsProvider(prefs);

  if (AppConstants.demoMode) {
    await settings.setName('Margaret');
    await settings.setAge(78);
    await settings.setConditions(<String>['Hypertension']);
    await settings.completeOnboarding();
    await DemoSeed.populate(storage);
  }

  final SensorProvider sensor = SensorProvider(ble: ble, storage: storage);

  final CaregiverProvider caregivers = CaregiverProvider(storage);
  await caregivers.load();

  final AlertProvider alerts = AlertProvider(
    ble: ble,
    storage: storage,
    notifications: notifications,
    location: const LocationService(),
    settings: settings,
  );
  alerts.init();

  final HistoryProvider history = HistoryProvider(storage);
  await history.load();

  final DeviceProvider device = DeviceProvider(
    ble: ble,
    storage: storage,
    notifications: notifications,
    settings: settings,
  );

  final InsightProvider insight = InsightProvider(
    ble: ble,
    sensor: sensor,
    settings: settings,
    storage: storage,
    notifications: notifications,
    alerts: alerts,
  );

  if (AppConstants.demoMode) {
    await device.connectDemo();
  }

  runApp(
    MultiProvider(
      providers: [
        Provider<StorageService>.value(value: storage),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ChangeNotifierProvider<SensorProvider>.value(value: sensor),
        ChangeNotifierProvider<CaregiverProvider>.value(value: caregivers),
        ChangeNotifierProvider<AlertProvider>.value(value: alerts),
        ChangeNotifierProvider<HistoryProvider>.value(value: history),
        ChangeNotifierProvider<DeviceProvider>.value(value: device),
        ChangeNotifierProvider<InsightProvider>.value(value: insight),
      ],
      child: const ElderCareApp(),
    ),
  );
}
