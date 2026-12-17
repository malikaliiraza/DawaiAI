import 'package:dawai_ai/models/medicine.dart';
import 'package:dawai_ai/services/prescription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = PrescriptionParser();
  final start = DateTime(2026, 12, 17);

  group('numeric patterns', () {
    test('1-0-1 maps to morning and evening with duration', () {
      final m = parser.parseLine(
        'Tab Paracetamol 500mg 1-0-1 for 5 days',
        startDate: start,
      );
      expect(m.parsed, isTrue);
      expect(m.form, 'Tab');
      expect(m.name, 'Paracetamol');
      expect(m.strength, '500mg');
      expect(m.slots, [DoseSlot.morning, DoseSlot.evening]);
      expect(m.durationDays, 5);
      expect(m.frequencyLabel, '1-0-1');
      expect(m.warnings, isEmpty);
    });

    test('1-1-1 with x N days and spaced strength', () {
      final m = parser.parseLine(
        'Cap Amoxicillin 250 mg 1-1-1 x 7 days',
        startDate: start,
      );
      expect(m.parsed, isTrue);
      expect(m.form, 'Cap');
      expect(m.name, 'Amoxicillin');
      expect(m.strength, '250mg');
      expect(m.slots, [DoseSlot.morning, DoseSlot.afternoon, DoseSlot.evening]);
      expect(m.durationDays, 7);
    });

    test('0-0-1 is evening only', () {
      final m = parser.parseLine(
        'Tab Cetirizine 10mg 0-0-1 for 10 days',
        startDate: start,
      );
      expect(m.slots, [DoseSlot.evening]);
    });

    test('four-part pattern adds the night slot', () {
      final m = parser.parseLine(
        'Tab Example 5mg 1-1-1-1 for 3 days',
        startDate: start,
      );
      expect(m.slots, DoseSlot.values);
      expect(m.frequencyLabel, '1-1-1-1');
    });

    test('half quantities are kept, not rounded', () {
      final m = parser.parseLine(
        'Tab Example 5mg 0.5-0-0.5 for 4 days',
        startDate: start,
      );
      expect(m.quantities[DoseSlot.morning], 0.5);
      expect(m.quantities[DoseSlot.evening], 0.5);
    });
  });

  group('frequency codes and words', () {
    test('BD with spoon dose', () {
      final m = parser.parseLine(
        'Syp Cough Relief 2 tsp BD for 5 days',
        startDate: start,
      );
      expect(m.parsed, isTrue);
      expect(m.form, 'Syp');
      expect(m.doseAmount, '2 tsp');
      expect(m.slots, [DoseSlot.morning, DoseSlot.evening]);
      expect(m.frequencyLabel, contains('BD'));
    });

    test('TDS is three times daily', () {
      final m = parser.parseLine(
        'Tab Ibuprofen 400mg TDS for 3 days',
        startDate: start,
      );
      expect(m.slots, [DoseSlot.morning, DoseSlot.afternoon, DoseSlot.evening]);
    });

    test('OD, QDS and HS', () {
      expect(parser.parseLine('Tab A 5mg OD', startDate: start).slots, [
        DoseSlot.morning,
      ]);
      expect(
        parser.parseLine('Tab A 5mg QDS', startDate: start).slots,
        DoseSlot.values,
      );
      expect(parser.parseLine('Tab A 5mg HS', startDate: start).slots, [
        DoseSlot.night,
      ]);
    });

    test('plain words: twice daily and at bedtime', () {
      expect(
        parser
            .parseLine('Tab A 5mg twice daily for 7 days', startDate: start)
            .slots,
        [DoseSlot.morning, DoseSlot.evening],
      );
      expect(
        parser
            .parseLine('Tab A 5mg at bedtime for 7 days', startDate: start)
            .slots,
        [DoseSlot.night],
      );
    });
  });

  group('duration and food timing', () {
    test('weeks convert to days', () {
      final m = parser.parseLine('Tab A 5mg OD for 2 weeks', startDate: start);
      expect(m.durationDays, 14);
    });

    test('after food and before food are captured', () {
      expect(
        parser
            .parseLine(
              'Tab A 5mg 1-0-1 for 5 days after food',
              startDate: start,
            )
            .foodTiming,
        FoodTiming.afterFood,
      );
      expect(
        parser
            .parseLine(
              'Cap B 20mg OD before food for 14 days',
              startDate: start,
            )
            .foodTiming,
        FoodTiming.beforeFood,
      );
    });

    test('missing duration stays null with a warning, never guessed', () {
      final m = parser.parseLine(
        'Tab Paracetamol 500mg 1-0-1',
        startDate: start,
      );
      expect(m.parsed, isTrue);
      expect(m.durationDays, isNull);
      expect(m.warnings.join(), contains('No duration'));
    });
  });

  group('unknown lines are kept verbatim, never guessed', () {
    test('unrecognised schedule keeps the exact line and no slots', () {
      const line = 'Tab Something take as directed by doctor';
      final m = parser.parseLine(line, startDate: start);
      expect(m.parsed, isFalse);
      expect(m.name, line);
      expect(m.originalLine, line);
      expect(m.slots, isEmpty);
      expect(m.warnings, isNotEmpty);
    });

    test('SOS is as-needed: no fixed timetable', () {
      final m = parser.parseLine('Tab Paracetamol 500mg SOS', startDate: start);
      expect(m.parsed, isFalse);
      expect(m.slots, isEmpty);
      expect(m.warnings.join(), contains('as needed'));
    });

    test('all-zero pattern is not a schedule', () {
      final m = parser.parseLine(
        'Tab A 5mg 0-0-0 for 5 days',
        startDate: start,
      );
      expect(m.parsed, isFalse);
      expect(m.slots, isEmpty);
    });
  });

  test('parseBlock handles a pasted multi-line prescription', () {
    final medicines = parser.parseBlock(
      '1. Tab Paracetamol 500mg 1-0-1 for 5 days\n'
      '\n'
      'Cap Amoxicillin 250mg 1-1-1 x 7 days after food\n'
      'Syp Cough Relief 2 tsp BD for 5 days',
      startDate: start,
    );
    expect(medicines, hasLength(3));
    expect(medicines.every((m) => m.parsed), isTrue);
    expect(medicines[1].foodTiming, FoodTiming.afterFood);
    expect(medicines[2].doseAmount, '2 tsp');
  });
}
