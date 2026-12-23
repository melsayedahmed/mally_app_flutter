import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/dashboard/dashboard_models.dart';
import '../../data/dashboard/dashboard_repository.dart';

/// The dashboard's state: loading (first time), loaded (possibly refreshing), or failed.
sealed class DashboardState {
  const DashboardState();
}

class DashboardLoading extends DashboardState {
  const DashboardLoading();
}

class DashboardLoaded extends DashboardState {
  const DashboardLoaded(this.data, {this.switching = false, this.refreshing = false});

  final DashboardData data;

  /// Another month is loading; [data] is still the previous one.
  final bool switching;

  /// [data] is the copy saved on the phone from the last visit; the current figures are on their way.
  final bool refreshing;
}

class DashboardFailed extends DashboardState {
  const DashboardFailed(this.message);

  /// Arabic key for `context.t`.
  final String message;
}

/// Loads the selected month's dashboard, refreshes it, and shows another
/// month when the app's period changes. A refresh or a month change keeps the
/// figures on screen and only replaces them when the new ones arrive — no
/// flash back to a skeleton. Answers that arrive after a newer request are dropped.
class DashboardController extends ValueNotifier<DashboardState> {
  DashboardController(this._repository, {required this._year, required this._month}) : super(const DashboardLoading());

  final DashboardRepository _repository;
  int _year;
  int _month;
  int _request = 0;
  bool _disposed = false;

  /// A month change failed: the figures on screen are still of this month (the screen goes back to it).
  void Function(int year, int month)? onMonthFailed;

  int get year => _year;
  int get month => _month;

  Future<void> load() async {
    final request = ++_request;
    final current = value;
    if (current is! DashboardLoaded) {
      value = const DashboardLoading();
    } else if (current.data.year != _year || current.data.month != _month) {
      value = DashboardLoaded(current.data, switching: true);
    }
    final fresh = _repository.fetchOverview(year: _year, month: _month);
    // Listened to at once: a failure while the saved copy is read is handled below, never reported as uncaught.
    unawaited(fresh.then((_) {}, onError: (Object _) {}));
    if (current is! DashboardLoaded) {
      // Opening: this month's figures as last loaded on the phone, at once, until the fresh ones arrive.
      final saved = await _repository.savedOverview(year: _year, month: _month).catchError((Object _) => null);
      if (saved != null && !_disposed && request == _request && value is DashboardLoading) value = DashboardLoaded(saved, refreshing: true);
    }
    try {
      final data = await fresh;
      if (!_disposed && request == _request) value = DashboardLoaded(data);
    } catch (error) {
      if (_disposed || request != _request) return;
      final shown = value;
      if (shown is DashboardLoaded) {
        // Keep what is on screen, and its month.
        final failedSwitch = shown.data.year != _year || shown.data.month != _month;
        _year = shown.data.year;
        _month = shown.data.month;
        value = DashboardLoaded(shown.data);
        if (failedSwitch) onMonthFailed?.call(_year, _month);
      } else {
        value = DashboardFailed(error is DashboardLoadFailure ? error.message : 'حدث خطأ غير متوقع');
      }
    }
  }

  /// Pull-to-refresh: the current figures stay while the new ones load.
  Future<void> refresh() => load();

  /// Another month (from the app's period).
  void showMonth(int year, int month) {
    if (year == _year && month == _month) return;
    _year = year;
    _month = month;
    load();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
