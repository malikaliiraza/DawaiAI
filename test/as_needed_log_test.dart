import 'package:dawai_ai/models/medicine.dart';
import 'package:dawai_ai/services/as_needed_log.dart';
import 'package:dawai_ai/services/course_summary.dart';
import 'package:dawai_ai/services/medicine_repository.dart';
import 'package:dawai_ai/services/prescription_parser.dart';
import 'package:dawai_ai/services/schedule_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const log = AsNeededLog();
  const parser = PrescriptionParser();
  final today = DateTime(2027, 1, 1, 12);

  AsNeededEntry entry(
    String id,
    String medicineId,
    DateTime when, [
    String note = '',
  ]) =>
      AsNeededEntry(id: id, medicineId: medicineId, takenAt: when, note: note);

  test('SOS and PRN lines are as needed, scheduled lines are not', () {
    final sos = parser.parseLine(
      'Tab Paracetamol 500mg SOS',
      startDate: today,
      id: 'sos',
    );
    final prn = parser.parseLine(
      'Tab Cetirizine 10mg PRN',
      startDate: today,
      id: 'prn',
    );
    final scheduled = parser.parseLine(
      'Tab Paracetamol 500mg 1-0-1 for 5 days',
      startDate: today,
      id: 'sched',
    );
    final unknown = parser.parseLine(
      'Tab Something take as directed',
      startDate: today,
      id: 'unknown',
    );
    expect(log.isAsNeeded(sos), isTrue);
    expect(log.isAsNeeded(prn), isTrue);
    expect(log.isAsNeeded(scheduled), isFalse);
    expect(log.isAsNeeded(unknown), isFalse);
  });

  test('entries are newest first and only for that medicine', () {
    final entries = [
      entry('a', 'sos', DateTime(2026, 12, 30, 9)),
      entry('b', 'other', DateTime(2027, 1, 1, 9)),
      entry('c', 'sos', DateTime(2027, 1, 1, 8)),
    ];
    expect(log.entriesFor(entries, 'sos').map((e) => e.id), ['c', 'a']);
    expect(log.lastEntry(entries, 'sos')!.id, 'c');
    expect(log.lastEntry(entries, 'missing'), isNull);
  });

  test('today and last seven days counts exclude future and old entries', () {
    final entries = [
      entry('today1', 'sos', DateTime(2027, 1, 1, 8)),
      entry('today2', 'sos', DateTime(2027, 1, 1, 20)),
      entry('sixDaysAgo', 'sos', DateTime(2026, 12, 26, 8)),
      entry('sevenDaysAgo', 'sos', DateTime(2026, 12, 25, 8)),
      entry('future', 'sos', DateTime(2027, 1, 2, 8)),
      entry('other', 'other', DateTime(2027, 1, 1, 8)),
    ];
    expect(log.countOn(entries, 'sos', today), 2);
    expect(log.countLastSevenDays(entries, 'sos', today), 3);
  });

  test('entry json round trips with note', () {
    final original = entry('a', 'sos', DateTime(2027, 1, 1, 8, 30), 'pain');
    final restored = AsNeededEntry.fromJson(original.toJson());
    expect(restored.id, 'a');
    expect(restored.medicineId, 'sos');
    expect(restored.takenAt, DateTime(2027, 1, 1, 8, 30));
    expect(restored.note, 'pain');
  });

  test('invalid entry json throws instead of inventing a record', () {
    expect(
      () => AsNeededEntry.fromJson({
        'id': '',
        'medicineId': 'sos',
        'takenAt': '2027-01-01',
      }),
      throwsFormatException,
    );
    expect(
      () => AsNeededEntry.fromJson({
        'id': 'a',
        'medicineId': 'sos',
        'takenAt': 'not a date',
      }),
      throwsFormatException,
    );
  });

  test('repository saves, loads and skips corrupt entries', () async {
    SharedPreferences.setMockInitialValues({
      'dawai_as_needed_v1':
          '[{"id":"a","medicineId":"sos","takenAt":"2027-01-01T08:00:00","note":""},'
          '{"id":"","medicineId":"sos","takenAt":"2027-01-01T09:00:00"}]',
    });
    final repository = await MedicineRepository.load();
    expect(repository.loadAsNeeded(), hasLength(1));
    await repository.saveAsNeeded([
      entry('b', 'sos', DateTime(2027, 1, 1, 10), 'headache'),
    ]);
    final loaded = repository.loadAsNeeded();
    expect(loaded, hasLength(1));
    expect(loaded.single.note, 'headache');
  });

  test('corrupt storage loads empty', () async {
    SharedPreferences.setMockInitialValues({'dawai_as_needed_v1': 'not json'});
    final repository = await MedicineRepository.load();
    expect(repository.loadAsNeeded(), isEmpty);
  });

  test('course summary reports recorded as-needed doses honestly', () {
    final sos = parser.parseLine(
      'Tab Paracetamol 500mg SOS',
      startDate: today,
      id: 'sos',
    );
    final summary = const CourseSummary().build(
      medicines: [sos],
      taken: const {},
      doseTimes: const DoseTimeConfig(),
      today: today,
      asNeeded: [
        entry('a', 'sos', DateTime(2027, 1, 1, 8), 'pain'),
        entry('b', 'sos', DateTime(2026, 12, 31, 8)),
        entry('c', 'other', DateTime(2027, 1, 1, 9)),
      ],
    );
    expect(summary, contains('Written as needed (SOS / PRN)'));
    expect(summary, contains('Recorded doses: 1 today, 2 in the last 7 days.'));
    expect(summary, contains('Last recorded: 1 Jan 2027, note: pain'));
    expect(summary, isNot(contains('Schedule not recognised')));
  });

  test('medicine model dateOnly sanity for counts', () {
    expect(dateOnly(DateTime(2027, 1, 1, 23)), DateTime(2027, 1, 1));
  });
}
