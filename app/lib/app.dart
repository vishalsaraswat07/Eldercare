import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/alert_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/emergency_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'theme.dart';
import 'widgets/phone_frame.dart';

class ElderCareApp extends StatelessWidget {
  const ElderCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (BuildContext context, SettingsProvider settings, _) {
        return MaterialApp(
          title: 'ElderCare One',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: settings.onboarded
              ? const MainShell()
              : const OnboardingScreen(),
          builder: (BuildContext context, Widget? child) {
            final AlertProvider alerts = context.watch<AlertProvider>();
            return PhoneFrame(
              child: Stack(
                children: <Widget>[
                  if (child != null) child,
                  if (alerts.isActive)
                    const Positioned.fill(
                      child: EmergencyScreen(overlay: true),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
