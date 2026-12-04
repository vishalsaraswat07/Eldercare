import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/caregiver.dart';
import '../providers/caregiver_provider.dart';
import '../theme.dart';
import '../utils/constants.dart';
import '../utils/validators.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';

class CaregiversScreen extends StatelessWidget {
  const CaregiversScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final CaregiverProvider provider = context.watch<CaregiverProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Caregivers'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Add caregiver',
            icon: const Icon(Icons.person_add_alt_1),
            onPressed: provider.canAdd
                ? () => _openEditor(context, provider, null)
                : null,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          SoftCard(
            color: AppColors.primarySoft,
            borderColor: AppColors.primarySoft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${provider.caregivers.length} of '
                  '${AppConstants.maxCaregivers} caregivers saved',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'The primary caregiver is first in line for an SOS: the app '
                  'prepares an SMS with their number when an alert starts. You '
                  'always press Send in your own SMS app — the app cannot send '
                  'messages by itself.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (provider.caregivers.isEmpty)
            SoftCard(
              child: Column(
                children: <Widget>[
                  const Icon(
                    Icons.people_outline,
                    size: 44,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'No caregiver saved yet',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Add a family member or friend so an SOS can prepare a '
                    'message for them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => _openEditor(context, provider, null),
                    icon: const Icon(Icons.add),
                    label: const Text('Add caregiver'),
                  ),
                ],
              ),
            )
          else
            for (final Caregiver caregiver in provider.caregivers)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _CaregiverTile(
                  caregiver: caregiver,
                  onSetPrimary: caregiver.isPrimary || caregiver.id == null
                      ? null
                      : () => provider.setPrimary(caregiver.id!),
                  onEdit: () => _openEditor(context, provider, caregiver),
                  onDelete: () => _delete(context, provider, caregiver),
                ),
              ),
          const SizedBox(height: 10),
          if (!provider.canAdd)
            Text(
              'The maximum of ${AppConstants.maxCaregivers} caregivers has been '
              'reached. Delete one to add another.',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.muted,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    CaregiverProvider provider,
    Caregiver? existing,
  ) async {
    final Caregiver? result = await showDialog<Caregiver>(
      context: context,
      builder: (BuildContext context) => _CaregiverDialog(existing: existing),
    );
    if (result == null || !context.mounted) return;

    final String? error = existing == null
        ? await provider.add(result)
        : await provider.update(result);
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    CaregiverProvider provider,
    Caregiver caregiver,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Delete caregiver?'),
        content: Text(
          '${caregiver.name} will be removed from the emergency contacts.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && caregiver.id != null) {
      await provider.remove(caregiver.id!);
    }
  }
}

class _CaregiverTile extends StatelessWidget {
  const _CaregiverTile({
    required this.caregiver,
    required this.onSetPrimary,
    required this.onEdit,
    required this.onDelete,
  });

  final Caregiver caregiver;
  final VoidCallback? onSetPrimary;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final Color accent =
        caregiver.isPrimary ? AppColors.primary : AppColors.textSecondary;

    return SoftCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CircleAvatar(
            radius: 22,
            backgroundColor: accent.withOpacity(0.12),
            child: Text(
              caregiver.name.isEmpty ? '?' : caregiver.name[0].toUpperCase(),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        caregiver.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (caregiver.isPrimary) ...<Widget>[
                      const SizedBox(width: 8),
                      const StatusPill(
                        label: 'Primary',
                        color: AppColors.primary,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  caregiver.relationship.isEmpty
                      ? 'Caregiver'
                      : caregiver.relationship,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  caregiver.phone,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Caregiver actions',
            onSelected: (String value) {
              switch (value) {
                case 'primary':
                  onSetPrimary?.call();
                  break;
                case 'edit':
                  onEdit();
                  break;
                case 'delete':
                  onDelete();
                  break;
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              if (onSetPrimary != null)
                const PopupMenuItem<String>(
                  value: 'primary',
                  child: Text('Set as primary'),
                ),
              const PopupMenuItem<String>(
                value: 'edit',
                child: Text('Edit'),
              ),
              const PopupMenuItem<String>(
                value: 'delete',
                child: Text('Delete'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CaregiverDialog extends StatefulWidget {
  const _CaregiverDialog({this.existing});

  final Caregiver? existing;

  @override
  State<_CaregiverDialog> createState() => _CaregiverDialogState();
}

class _CaregiverDialogState extends State<_CaregiverDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _relationship;
  late bool _primary;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.name ?? '');
    _phone = TextEditingController(text: widget.existing?.phone ?? '');
    _relationship =
        TextEditingController(text: widget.existing?.relationship ?? '');
    _primary = widget.existing?.isPrimary ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _relationship.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      Caregiver(
        id: widget.existing?.id,
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        relationship: _relationship.text.trim(),
        isPrimary: _primary,
        priority: widget.existing?.priority ?? 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Add caregiver' : 'Edit caregiver',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: Validators.name,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  hintText: '+91 98765 43210',
                ),
                validator: Validators.phone,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _relationship,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Relationship (optional)',
                  hintText: 'Daughter, neighbour, doctor…',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Primary caregiver'),
                subtitle: const Text('First contact for an SOS'),
                value: _primary,
                onChanged: (bool value) => setState(() => _primary = value),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.existing == null ? 'Add' : 'Save'),
        ),
      ],
    );
  }
}
