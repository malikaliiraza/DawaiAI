import 'package:dawai_ai/models/medicine.dart';
import 'package:dawai_ai/services/course_summary.dart';
import 'package:dawai_ai/services/prescription_parser.dart';
import 'package:dawai_ai/services/schedule_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const summary = CourseSummary();
  const parser = PrescriptionParser();
  const times = DoseTimeConfig();
  final start = DateTime(2026, 12, 18);

  Medicine para() => parser.parseLine(
    'Tab Paracetamol 500mg 1-0-1 for 5 days after food',
    startDate: start,
    id: 'para',
  );

  test('summary lists schedule, dates, taken and remaining', () {
    final text = summary.build(
      medicines: [para()],
      taken: {'para|2026-12-18|morning', 'para|2026-12-18|evening'},
      doseTimes: times,
      today: DateTime(2026, 12, 20),
    );
    expect(text, contains('DawaiAI course summary'));
    expect(text, contains('Prepared on: 20 Dec 2026'));
    expect(text, contains('1. Tab Paracetamol 500mg'));
    expect(
      text,
      contains(
        'Prescription line: '
        '"Tab Paracetamol 500mg 1-0-1 for 5 days after food"',
      ),
    );
    expect(text, contains('Morning 8:00 AM (x 1)'));
    expect(text, contains('Evening 8:00 PM (x 1)'));
    expect(text, contains('Food timing: After food'));
    expect(text, contains('Started: 18 Dec 2026'));
    expect(text, contains('Ends: 22 Dec 2026 (5 days)'));
    // 18, 19, 20 Dec scheduled so far: 3 days x 2 slots.
    expect(text, contains('Doses taken so far: 2 / 6 (33%)'));
    expect(text, contains('Total doses: 10, remaining from today: 6'));
    expect(text, contains('Overall so far: 2 / 6 doses taken (33%).'));
    expect(text, contains('not medical advice'));
  });

  test('future and unknown ticks never inflate the taken count', () {
    final text = summary.build(
      medicines: [para()],
      taken: {
        'para|2026-12-18|morning',
        'para|2026-12-22|morning', // future dose
        'para|2026-12-18|afternoon', // slot that was never scheduled
        'other|2026-12-18|morning', // different medicine
      },
      doseTimes: times,
      today: DateTime(2026, 12, 18),
    );
    expect(text, contains('Doses taken so far: 1 / 2 (50%)'));
  });

  test('no written duration means no invented end date', () {
    final medicine = parser.parseLine(
      'Tab Cetirizine 10mg 0-0-1',
      startDate: start,
      id: 'cet',
    );
    final text = summary.build(
      medicines: [medicine],
      taken: const {},
      doseTimes: times,
      today: start,
    );
    expect(text, contains('No duration was written'));
    expect(text, isNot(contains('Ends:')));
    expect(text, isNot(contains('Total doses:')));
  });

  test('unrecognised line is kept exactly as written', () {
    final medicine = parser.parseLine(
      'Tab Something take as directed',
      startDate: start,
      id: 'unk',
    );
    final text = summary.build(
      medicines: [medicine],
      taken: const {},
      doseTimes: times,
      today: start,
    );
    expect(text, contains('"Tab Something take as directed"'));
    expect(text, contains('Schedule not recognised'));
    expect(text, contains('Overall so far: 0 / 0 doses taken.'));
  });

  test('empty list and Urdu summary stay honest', () {
    final empty = summary.build(
      medicines: const [],
      taken: const {},
      doseTimes: times,
      today: start,
    );
    expect(empty, contains('No medicines recorded yet.'));

    final urdu = summary.build(
      medicines: [para()],
      taken: const {},
      doseTimes: times,
      today: start,
      urdu: true,
    );
    expect(urdu, contains('کورس خلاصہ'));
    expect(urdu, contains('Tab Paracetamol 500mg'));
    expect(urdu, contains('صبح 8:00 AM'));
  });
}
