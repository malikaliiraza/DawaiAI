import 'package:dawai_ai/models/medicine.dart';
import 'package:dawai_ai/services/dose_history.dart';
import 'package:flutter_test/flutter_test.dart';

Medicine medicine({
  String id = 'para',
  DateTime? startDate,
  int? durationDays = 10,
  Map<DoseSlot, num> quantities = const {
    DoseSlot.morning: 1,
    DoseSlot.evening: 1,
  },
  bool parsed = true,
}) {
  return Medicine(
    id: id,
    name: 'Paracetamol',
    quantities: quantities,
    durationDays: durationDays,
    startDate: startDate ?? DateTime(2026, 12, 20),
    parsed: parsed,
  );
}

void main() {
  const history = DoseHistory();
  final today = DateTime(2026, 12, 26);

  test('returns seven days ending today, newest first', () {
    final days = history.lastDays(
      medicines: [medicine()],
      takenKeys: const {},
      today: today,
    );

    expect(days, hasLength(7));
    expect(days.first.date, DateTime(2026, 12, 26));
    expect(days.last.date, DateTime(2026, 12, 20));
    expect(days.first.scheduled, 2);
    expect(days.first.taken, 0);
    expect(days.first.notTicked, 2);
  });

  test('counts only ticks that match a scheduled dose that day', () {
    final days = history.lastDays(
      medicines: [medicine()],
      takenKeys: const {
        'para|2026-12-26|morning',
        'para|2026-12-25|morning',
        'para|2026-12-25|evening',
        // Afternoon is not in this timetable, so it never counts.
        'para|2026-12-26|afternoon',
        // Another medicine and a future date never count either.
        'other|2026-12-26|evening',
        'para|2026-12-27|morning',
      },
      today: today,
    );

    expect(days[0].taken, 1);
    expect(days[0].notTicked, 1);
    expect(days[0].fraction, 0.5);
    expect(days[1].taken, 2);
    expect(days[1].notTicked, 0);
    expect(days[1].fraction, 1.0);
  });

  test('days outside the course show zero scheduled doses', () {
    final days = history.lastDays(
      medicines: [medicine(startDate: DateTime(2026, 12, 24), durationDays: 2)],
      takenKeys: const {'para|2026-12-20|morning'},
      today: today,
    );

    // Course runs 24 and 25 Dec only.
    expect(days.map((d) => d.scheduled), [0, 2, 2, 0, 0, 0, 0]);
    expect(days.last.taken, 0);
    expect(days.last.fraction, isNull);
  });

  test('unparsed and open ended medicines are handled honestly', () {
    final days = history.lastDays(
      medicines: [
        medicine(id: 'unknown', parsed: false, quantities: const {}),
        medicine(
          id: 'open',
          durationDays: null,
          quantities: const {DoseSlot.night: 1},
        ),
      ],
      takenKeys: const {'open|2026-12-26|night'},
      today: today,
      days: 3,
    );

    expect(days.map((d) => d.scheduled), [1, 1, 1]);
    expect(days.first.taken, 1);
  });

  test('totals add up across the week', () {
    final days = history.lastDays(
      medicines: [medicine()],
      takenKeys: const {
        'para|2026-12-26|morning',
        'para|2026-12-26|evening',
        'para|2026-12-24|morning',
      },
      today: today,
    );
    final totals = history.totals(days);

    expect(totals.scheduled, 14);
    expect(totals.taken, 3);
    expect(totals.notTicked, 11);
  });

  test('zero or negative day counts return no history', () {
    expect(
      history.lastDays(
        medicines: [medicine()],
        takenKeys: const {},
        today: today,
        days: 0,
      ),
      isEmpty,
    );
    expect(
      history.lastDays(
        medicines: [medicine()],
        takenKeys: const {},
        today: today,
        days: -3,
      ),
      isEmpty,
    );
  });
}
