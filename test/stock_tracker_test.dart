import 'dart:convert';

import 'package:dawai_ai/models/medicine.dart';
import 'package:dawai_ai/services/medicine_repository.dart';
import 'package:dawai_ai/services/stock_tracker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const tracker = StockTracker();
  final today = DateTime(2026, 12, 29);

  Medicine medicine({
    Map<DoseSlot, num> quantities = const {
      DoseSlot.morning: 1,
      DoseSlot.evening: 1,
    },
    int? durationDays = 5,
    bool parsed = true,
    DateTime? startDate,
  }) {
    return Medicine(
      id: 'med',
      name: 'Paracetamol',
      quantities: quantities,
      durationDays: durationDays,
      startDate: startDate ?? today,
      parsed: parsed,
    );
  }

  StockRecord record(num units) =>
      StockRecord(medicineId: 'med', unitsOnHand: units, updatedOn: today);

  test('daily units sum quantities, not slots', () {
    expect(tracker.dailyUnits(medicine()), 2);
    final twoPlusOne = medicine(
      quantities: const {DoseSlot.morning: 2, DoseSlot.evening: 1},
    );
    expect(twoPlusOne.dosesPerDay, 2);
    expect(tracker.dailyUnits(twoPlusOne), 3);
  });

  test('daily units handle half tablets', () {
    final halves = medicine(
      quantities: const {DoseSlot.morning: 0.5, DoseSlot.evening: 0.5},
    );
    expect(tracker.dailyUnits(halves), 1);
    final status = tracker.status(
      medicine: halves,
      record: record(10.5),
      today: today,
    );
    expect(status.daysLeft, 10);
    expect(status.runOutDate, DateTime(2027, 1, 8));
  });

  test('days left floors to whole days and run out is today plus days', () {
    final status = tracker.status(
      medicine: medicine(),
      record: record(5),
      today: today,
    );
    expect(status.daysLeft, 2);
    expect(status.runOutDate, DateTime(2026, 12, 31));
    expect(status.level, StockLevel.low);
  });

  test('low stock boundary is three whole days', () {
    final threeDays = tracker.status(
      medicine: medicine(),
      record: record(6),
      today: today,
    );
    expect(threeDays.daysLeft, 3);
    expect(threeDays.level, StockLevel.low);
    expect(threeDays.runOutDate, DateTime(2027, 1, 1));

    final fourDays = tracker.status(
      medicine: medicine(),
      record: record(8),
      today: today,
    );
    expect(fourDays.daysLeft, 4);
    expect(fourDays.level, StockLevel.ok);
  });

  test('zero recorded stock is out of stock', () {
    final status = tracker.status(
      medicine: medicine(),
      record: record(0),
      today: today,
    );
    expect(status.level, StockLevel.outOfStock);
    expect(status.daysLeft, 0);
    expect(status.runOutDate, today);
  });

  test('unparsed or quantity free medicines stay unknown', () {
    final unparsed = tracker.status(
      medicine: medicine(parsed: false),
      record: record(20),
      today: today,
    );
    expect(unparsed.level, StockLevel.unknown);
    expect(unparsed.daysLeft, isNull);
    expect(unparsed.runOutDate, isNull);

    final noQuantities = tracker.status(
      medicine: medicine(quantities: const {}),
      record: record(20),
      today: today,
    );
    expect(noQuantities.level, StockLevel.unknown);
    expect(noQuantities.daysLeft, isNull);

    final noRecord = tracker.status(
      medicine: medicine(),
      record: null,
      today: today,
    );
    expect(noRecord.level, StockLevel.unknown);
  });

  test('course shortfall compares recorded stock with remaining need', () {
    // 1-0-1 for 5 days from today needs 10 units in total.
    final short = tracker.status(
      medicine: medicine(),
      record: record(6),
      today: today,
    );
    expect(short.unitsNeededForCourse, 10);
    expect(short.shortfall, 4);

    final enough = tracker.status(
      medicine: medicine(),
      record: record(10),
      today: today,
    );
    expect(enough.shortfall, 0);

    // Two days into the course, only the remaining three days count.
    final midCourse = tracker.status(
      medicine: medicine(startDate: DateTime(2026, 12, 27)),
      record: record(4),
      today: today,
    );
    expect(midCourse.unitsNeededForCourse, 6);
    expect(midCourse.shortfall, 2);
  });

  test('no duration means no course need or shortfall is invented', () {
    final status = tracker.status(
      medicine: medicine(durationDays: null),
      record: record(6),
      today: today,
    );
    expect(status.daysLeft, 3);
    expect(status.unitsNeededForCourse, isNull);
    expect(status.shortfall, isNull);
  });

  test('stock survives a save and load round trip', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    await repository.saveStock({'med': record(10.5)});

    final reloaded = (await MedicineRepository.load()).loadStock();
    expect(reloaded.keys, ['med']);
    expect(reloaded['med']!.unitsOnHand, 10.5);
    expect(reloaded['med']!.updatedOn, today);
  });

  test(
    'corrupt stock storage loads empty and bad entries are skipped',
    () async {
      SharedPreferences.setMockInitialValues({'dawai_stock_v1': 'not json'});
      var repository = await MedicineRepository.load();
      expect(repository.loadStock(), isEmpty);

      SharedPreferences.setMockInitialValues({
        'dawai_stock_v1': jsonEncode({
          'med': record(7).toJson(),
          'negative': {
            'medicineId': 'negative',
            'unitsOnHand': -3,
            'updatedOn': '2026-12-29',
          },
          'broken': {'unitsOnHand': 'many'},
        }),
      });
      repository = await MedicineRepository.load();
      final stock = repository.loadStock();
      expect(stock.keys, ['med']);
      expect(stock['med']!.unitsOnHand, 7);
    },
  );

  test('formatUnits trims trailing zeros', () {
    expect(formatUnits(10), '10');
    expect(formatUnits(10.5), '10.5');
    expect(formatUnits(0), '0');
  });
}
