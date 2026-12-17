import 'package:dawai_ai/models/medicine.dart';
import 'package:dawai_ai/services/prescription_parser.dart';
import 'package:dawai_ai/services/schedule_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = PrescriptionParser();
  const schedule = ScheduleGenerator();
  final start = DateTime(2026, 12, 17);

  Medicine paracetamol() => parser.parseLine(
    'Tab Paracetamol 500mg 1-0-1 for 5 days',
    startDate: start,
    id: 'para',
  );

  test('end date is start + duration - 1', () {
    expect(schedule.endDate(paracetamol()), DateTime(2026, 12, 21));
  });

  test('total doses = slots per day x days', () {
    expect(schedule.totalDoses(paracetamol()), 10);
    expect(schedule.allDoses(paracetamol()), hasLength(10));
  });

  test('doses for a day inside the course, none outside it', () {
    expect(schedule.dosesForDay(paracetamol(), start), hasLength(2));
    expect(
      schedule.dosesForDay(paracetamol(), DateTime(2026, 12, 21)),
      hasLength(2),
    );
    expect(
      schedule.dosesForDay(paracetamol(), DateTime(2026, 12, 22)),
      isEmpty,
    );
    expect(
      schedule.dosesForDay(paracetamol(), DateTime(2026, 12, 16)),
      isEmpty,
    );
  });

  test('remaining doses count from today, today included', () {
    expect(schedule.remainingDoses(paracetamol(), start), 10);
    expect(schedule.remainingDoses(paracetamol(), DateTime(2026, 12, 20)), 4);
    expect(schedule.remainingDoses(paracetamol(), DateTime(2026, 12, 25)), 0);
  });

  test('unknown duration: no invented end date or total', () {
    final m = parser.parseLine('Tab A 5mg BD', startDate: start, id: 'a');
    expect(schedule.endDate(m), isNull);
    expect(schedule.totalDoses(m), isNull);
    expect(schedule.remainingDoses(m, start), isNull);
    // But today's doses still show.
    expect(schedule.dosesForDay(m, start), hasLength(2));
  });

  test('unparsed medicine produces no doses', () {
    final m = parser.parseLine('take as directed', startDate: start, id: 'x');
    expect(schedule.dosesForDay(m, start), isEmpty);
    expect(schedule.totalDoses(m), isNull);
  });

  test('scheduledUpTo never counts future doses', () {
    final medicines = [paracetamol()];
    expect(schedule.scheduledUpTo(medicines, DateTime(2026, 12, 16)), 0);
    expect(schedule.scheduledUpTo(medicines, start), 2);
    expect(schedule.scheduledUpTo(medicines, DateTime(2026, 12, 19)), 6);
    // After the course ends the count stops growing.
    expect(schedule.scheduledUpTo(medicines, DateTime(2027, 1, 10)), 10);
  });

  test('adherence fraction and empty schedule', () {
    expect(schedule.adherence(scheduled: 4, taken: 3), 0.75);
    expect(schedule.adherence(scheduled: 0, taken: 0), isNull);
    expect(schedule.adherence(scheduled: 2, taken: 5), 1.0);
  });

  test('default dose times and formatting', () {
    const config = DoseTimeConfig();
    expect(config.labelFor(DoseSlot.morning), '8:00 AM');
    expect(config.labelFor(DoseSlot.afternoon), '2:00 PM');
    expect(config.labelFor(DoseSlot.evening), '8:00 PM');
    expect(config.labelFor(DoseSlot.night), '10:00 PM');
    final changed = config.copyWithSlot(DoseSlot.morning, 7 * 60 + 30);
    expect(changed.labelFor(DoseSlot.morning), '7:30 AM');
    expect(changed.labelFor(DoseSlot.evening), '8:00 PM');
  });

  test('dose instance taken key is stable', () {
    final dose = schedule.dosesForDay(paracetamol(), start).first;
    expect(dose.takenKey, 'para|2026-12-17|morning');
    expect(dose.quantityLabel, '× 1');
  });
}
