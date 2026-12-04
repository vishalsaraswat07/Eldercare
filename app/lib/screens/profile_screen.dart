import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../theme.dart';
import '../utils/constants.dart';
import '../utils/validators.dart';
import '../widgets/soft_card.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _age;
  late final TextEditingController _conditions;
  late final TextEditingController _medications;
  late final TextEditingController _symptoms;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final SettingsProvider settings = context.read<SettingsProvider>();
    _name = TextEditingController(text: settings.userName);
    _age = TextEditingController(
      text: settings.age == null ? '' : settings.age.toString(),
    );
    _conditions = TextEditingController(text: settings.conditions.join(', '));
    _medications = TextEditingController(text: settings.medications.join(', '));
    _symptoms = TextEditingController(text: settings.currentSymptoms);
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _conditions.dispose();
    _medications.dispose();
    _symptoms.dispose();
    super.dispose();
  }

  List<String> _split(String value) {
    return value
        .split(RegExp(r'[,;]'))
        .map((String part) => part.trim())
        .where((String part) => part.isNotEmpty)
        .toList();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    final SettingsProvider settings = context.read<SettingsProvider>();
    await settings.setName(_name.text);
    await settings.setAge(
      _age.text.trim().isEmpty ? null : int.tryParse(_age.text.trim()),
    );
    await settings.setConditions(_split(_conditions.text));
    await settings.setMedications(_split(_medications.text));
    await settings.setCurrentSymptoms(_symptoms.text);

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile saved on this phone.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personal profile')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            SoftCard(
              color: AppColors.primarySoft,
              borderColor: AppColors.primarySoft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const <Widget>[
                  Text(
                    'Why this is asked',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Age is used to choose age-aware heart rate ranges. '
                    'Conditions, medicines and current symptoms are used by the '
                    'local insight rules for context. Nothing here is sent to a '
                    'server, and the app does not diagnose anything.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _name,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Name used on the home screen',
              ),
              validator: Validators.name,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _age,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Age (optional)',
                hintText: 'For age-aware heart rate ranges',
              ),
              validator: (String? value) {
                final String text = value?.trim() ?? '';
                if (text.isEmpty) return null;
                return Validators.age(text);
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _conditions,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Known conditions (optional)',
                hintText: 'For example: hypertension, diabetes',
                helperText: 'Separate with commas',
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _medications,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Current medications (optional)',
                hintText: 'Separate with commas',
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _symptoms,
              minLines: 2,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              decoration: const InputDecoration(
                labelText: 'Current symptoms (optional)',
                hintText: 'For example: mild headache since morning',
                helperText: 'Used only to add context to the local insight',
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
              ),
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving…' : 'Save profile'),
            ),
            const SizedBox(height: 16),
            const Text(
              AppConstants.medicalDisclaimer,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
