/// Day by day tick history for the last few days.
///
/// This only counts what the timetable scheduled and what the user
/// ticked. A dose with no tick is reported as not ticked, never as
/// missed, because the app cannot know whether it was taken without
/// being ticked.
library;

import '../models/medicine.dart';
import 'schedule_generator.dart';

/// Scheduled and ticked dose counts for one calendar day.
class DayHistory {
  const DayHistory({
    required this.date,
    required this.scheduled,
    required this.taken,
  });

  final DateTime date;
  final int scheduled;
  final int taken;

  /// Doses scheduled that day with no tick recorded.
  int get notTicked => scheduled - taken;

  /// Ticked fraction of the day, or null when nothing was scheduled.
  double? get fraction =>
      scheduled <= 0 ? null : (taken / scheduled).clamp(0.0, 1.0);
}

class DoseHistory {
  const DoseHistory({this._schedule = const ScheduleGenerator()});

  final ScheduleGenerator _schedule;

  /// History for [days] calendar days ending on [today], newest first.
  ///
  /// Only doses generated from [medicines] are counted, and a tick only
  /// counts when it matches a generated dose exactly, so stray, future
  /// or other profile ticks never inflate a day. Days before a course
  /// starts or after it ends simply show zero scheduled doses.
  List<DayHistory> lastDays({
    required List<Medicine> medicines,
    required Set<String> takenKeys,
    required DateTime today,
    int days = 7,
  }) {
    if (days <= 0) return const [];
    final end = dateOnly(today);
    return [
      for (var i = 0; i < days; i++)
        _forDay(medicines, takenKeys, end.subtract(Duration(days: i))),
    ];
  }

  DayHistory _forDay(
    List<Medicine> medicines,
    Set<String> takenKeys,
    DateTime day,
  ) {
    var scheduled = 0;
    var taken = 0;
    for (final medicine in medicines) {
      for (final dose in _schedule.dosesForDay(medicine, day)) {
        scheduled++;
        if (takenKeys.contains(dose.takenKey)) taken++;
      }
    }
    return DayHistory(date: day, scheduled: scheduled, taken: taken);
  }

  /// Totals across a history list, for a one line summary.
  ({int scheduled, int taken, int notTicked}) totals(List<DayHistory> history) {
    var scheduled = 0;
    var taken = 0;
    for (final day in history) {
      scheduled += day.scheduled;
      taken += day.taken;
    }
    return (scheduled: scheduled, taken: taken, notTicked: scheduled - taken);
  }
}
