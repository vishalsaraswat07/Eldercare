import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_event.dart';
import '../services/storage_service.dart';

/// Chronological event history, independent from the live sensor stream.
class HistoryProvider extends ChangeNotifier {
  HistoryProvider(this._storage) {
    _subscription = _storage.changes.listen((_) => _scheduleLoad());
  }

  final StorageService _storage;

  StreamSubscription<void>? _subscription;
  Timer? _debounce;
  List<AppEvent> _events = <AppEvent>[];
  AppEventType? _filter;
  bool _loading = false;

  List<AppEvent> get events => List<AppEvent>.unmodifiable(_events);
  AppEventType? get filter => _filter;
  bool get isLoading => _loading;
  bool get isEmpty => _events.isEmpty;

  void _scheduleLoad() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(load());
    });
  }

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      _events = await _storage.queryEvents(type: _filter);
    } catch (error) {
      debugPrint('Failed to load event history: $error');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> setFilter(AppEventType? type) async {
    _filter = type;
    await load();
  }

  Future<List<AppEvent>> range(DateTime from, DateTime to) {
    return _storage.queryEvents(from: from, to: to, limit: 1000);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
