import 'package:material_ui/material_ui.dart';

/// A calendar month — the period every money screen shows (web usePeriod).
@immutable
class MonthPeriod {
  const MonthPeriod(this.year, this.month);

  factory MonthPeriod.of(DateTime d) => MonthPeriod(d.year, d.month);

  final int year;
  final int month;

  MonthPeriod shift(int months) {
    final d = DateTime(year, month + months);
    return MonthPeriod(d.year, d.month);
  }

  bool isBefore(MonthPeriod other) => year < other.year || (year == other.year && month < other.month);

  @override
  bool operator ==(Object other) => other is MonthPeriod && other.year == year && other.month == month;

  @override
  int get hashCode => year * 100 + month;

  @override
  String toString() => '$year-${month.toString().padLeft(2, '0')}';
}

/// The month selected across the app's tabs: changing it on the dashboard
/// shows the same month in «العمليات», as on the web. Months after the
/// current one have nothing to show.
class SelectedPeriod extends ValueNotifier<MonthPeriod> {
  SelectedPeriod({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(MonthPeriod.of((clock ?? DateTime.now)()));

  final DateTime Function() _clock;

  bool get canGoNext => value.isBefore(MonthPeriod.of(_clock()));

  /// One month back (−1) or forward (+1); false when there is no such month to show.
  bool shift(int delta) {
    if (delta > 0 && !canGoNext) return false;
    value = value.shift(delta);
    return true;
  }
}
