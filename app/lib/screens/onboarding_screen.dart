import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../theme.dart';
import '../utils/constants.dart';
import '../utils/validators.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _age = TextEditingController();
  final TextEditingController _conditions = TextEditingController();
  bool _accepted = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _conditions.dispose();
    super.dispose();
  }

  List<String> _split(String raw) {
    return raw
        .split(RegExp(r'[,;]'))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();
  }

  Future<void> _submit() async {
    if (!_accepted) {
      setState(() {
        _error = 'Please confirm that you understand this is not a medical device.';
      });
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    final SettingsProvider settings = context.read<SettingsProvider>();
    await settings.setName(_name.text);
    final String ageText = _age.text.trim();
    await settings.setAge(ageText.isEmpty ? null : int.tryParse(ageText));
    await settings.setConditions(_split(_conditions.text));
    await settings.completeOnboarding();
  }

  Future<void> _skip() async {
    if (_saving) return;
    setState(() => _saving = true);
    await context.read<SettingsProvider>().completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            children: <Widget>[
              Center(
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.health_and_safety_outlined,
                    size: 46,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Welcome to ElderCare One',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                AppConstants.tagline,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 26),
              const Text(
                'A few details help the app interpret readings for the right '
                'person. You can change everything later in Settings.',
                style: TextStyle(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _name,
                textInputAction: TextInputAction.next,
                style: const TextStyle(fontSize: 18),
                decoration: const InputDecoration(
                  labelText: 'Name (or a nickname)',
                  hintText: 'e.g. Margaret',
                ),
                validator: Validators.name,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _age,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                textInputAction: TextInputAction.next,
                style: const TextStyle(fontSize: 18),
                decoration: const InputDecoration(
                  labelText: 'Age (optional, recommended)',
                  hintText: 'e.g. 72',
                  helperText: 'Used for age-aware, educational ranges only.',
                ),
                validator: (String? value) {
                  final String text = (value ?? '').trim();
                  if (text.isEmpty) return null;
                  return Validators.age(text);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _conditions,
                style: const TextStyle(fontSize: 17),
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Known conditions (optional)',
                  hintText: 'e.g. high blood pressure, diabetes',
                  helperText: 'Separate with commas. Stored only on this phone.',
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  AppConstants.medicalDisclaimer,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: _accepted,
                onChanged: (bool? value) {
                  setState(() {
                    _accepted = value ?? false;
                    if (_accepted) _error = null;
                  });
                },
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.primary,
                title: const Text(
                  'I understand this app is not a medical device and does not '
                  'replace professional care.',
                  style: TextStyle(fontSize: 15),
                ),
              ),
              if (_error != null) ...<Widget>[
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Get started'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _saving ? null : _skip,
                child: const Text('Continue without a profile'),
              ),
              const SizedBox(height: 8),
              const Text(
                'You can add emergency contacts after setup. BLE, location and '
                'notification permissions are requested only when you use those '
                'features.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
