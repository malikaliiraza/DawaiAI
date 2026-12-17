import 'package:dawai_ai/models/medicine.dart';
import 'package:dawai_ai/services/medicine_repository.dart';
import 'package:dawai_ai/services/prescription_parser.dart';
import 'package:dawai_ai/services/schedule_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const parser = PrescriptionParser();
  const schedule = ScheduleGenerator();
  final start = DateTime(2026, 12, 17);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('medicines survive a save/load round trip', () async {
    final repository = await MedicineRepository.load();
    final medicines = parser.parseBlock(
      'Tab Paracetamol 500mg 1-0-1 for 5 days after food\n'
      'something unrecognised',
      startDate: start,
    );
    await repository.saveMedicines(medicines);

    final reloaded = (await MedicineRepository.load()).loadMedicines();
    expect(reloaded, hasLength(2));
    expect(reloaded.first.name, 'Paracetamol');
    expect(reloaded.first.slots, [DoseSlot.morning, DoseSlot.evening]);
    expect(reloaded.first.foodTiming, FoodTiming.afterFood);
    expect(reloaded.first.durationDays, 5);
    expect(reloaded.last.parsed, isFalse);
    expect(reloaded.last.name, 'something unrecognised');
  });

  test('taken log persists and drives adherence', () async {
    final repository = await MedicineRepository.load();
    final medicine = parser.parseLine(
      'Tab Paracetamol 500mg 1-0-1 for 5 days',
      startDate: start,
      id: 'para',
    );
    final doses = schedule.dosesForDay(medicine, start);
    await repository.saveTaken({doses.first.takenKey});

    final taken = (await MedicineRepository.load()).loadTaken();
    expect(taken, {'para|2026-12-17|morning'});

    final scheduled = schedule.scheduledUpTo([medicine], start);
    expect(scheduled, 2);
    expect(schedule.adherence(scheduled: scheduled, taken: taken.length), 0.5);
  });

  test('dose times and language persist', () async {
    final repository = await MedicineRepository.load();
    expect(repository.loadLanguage(), 'en');
    expect(repository.loadDoseTimes().labelFor(DoseSlot.morning), '8:00 AM');

    await repository.saveLanguage('ur');
    await repository.saveDoseTimes(
      const DoseTimeConfig().copyWithSlot(DoseSlot.night, 21 * 60 + 30),
    );

    final reloaded = await MedicineRepository.load();
    expect(reloaded.loadLanguage(), 'ur');
    expect(reloaded.loadDoseTimes().labelFor(DoseSlot.night), '9:30 PM');
    expect(reloaded.loadDoseTimes().labelFor(DoseSlot.morning), '8:00 AM');
  });

  test('empty storage loads as empty, not an error', () async {
    final repository = await MedicineRepository.load();
    expect(repository.loadMedicines(), isEmpty);
    expect(repository.loadTaken(), isEmpty);
  });
}
