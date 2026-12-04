import 'package:flutter/foundation.dart';

import '../models/caregiver.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';

class CaregiverProvider extends ChangeNotifier {
  CaregiverProvider(this._storage);

  final StorageService _storage;

  List<Caregiver> _caregivers = <Caregiver>[];
  bool _loaded = false;

  List<Caregiver> get caregivers => List<Caregiver>.unmodifiable(_caregivers);
  bool get isLoaded => _loaded;
  bool get canAdd => _caregivers.length < AppConstants.maxCaregivers;
  Caregiver? get primary {
    for (final Caregiver c in _caregivers) {
      if (c.isPrimary) return c;
    }
    return _caregivers.isEmpty ? null : _caregivers.first;
  }

  Future<void> load() async {
    _caregivers = await _storage.getCaregivers();
    _loaded = true;
    notifyListeners();
  }

  Future<String?> add(Caregiver caregiver) async {
    if (!canAdd) {
      return 'You can save up to ${AppConstants.maxCaregivers} caregivers.';
    }
    final String phone = caregiver.phone.replaceAll(RegExp(r'\s'), '');
    if (_caregivers.any((Caregiver c) => c.phone == phone)) {
      return 'A caregiver with this phone number already exists.';
    }
    final Caregiver prepared = caregiver.copyWith(
      phone: phone,
      isPrimary: caregiver.isPrimary || _caregivers.isEmpty,
    );
    await _storage.addCaregiver(prepared);
    await load();
    return null;
  }

  Future<String?> update(Caregiver caregiver) async {
    final int? id = caregiver.id;
    if (id == null) return add(caregiver);
    final String phone = caregiver.phone.replaceAll(RegExp(r'\s'), '');
    final bool duplicate = _caregivers.any(
      (Caregiver c) => c.id != id && c.phone == phone,
    );
    if (duplicate) {
      return 'A caregiver with this phone number already exists.';
    }
    await _storage.updateCaregiver(caregiver.copyWith(phone: phone));
    await load();
    return null;
  }

  Future<void> remove(int id) async {
    await _storage.deleteCaregiver(id);
    await load();
  }

  Future<void> setPrimary(int id) async {
    await _storage.setPrimaryCaregiver(id);
    await load();
  }
}
