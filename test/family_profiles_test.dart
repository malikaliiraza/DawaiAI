import 'dart:convert';

import 'package:dawai_ai/models/medicine.dart';
import 'package:dawai_ai/models/profile.dart';
import 'package:dawai_ai/services/course_summary.dart';
import 'package:dawai_ai/services/medicine_repository.dart';
import 'package:dawai_ai/services/prescription_parser.dart';
import 'package:dawai_ai/services/schedule_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const parser = PrescriptionParser();
  final start = DateTime(2026, 12, 23);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('old medicines without a profile load into the default profile', () {
    final medicine = parser.parseLine(
      'Tab Paracetamol 500mg 1-0-1 for 5 days',
      startDate: start,
      id: 'para',
    );
    final oldJson = medicine.toJson()..remove('profileId');
    final reloaded = Medicine.fromJson(oldJson);
    expect(reloaded.profileId, defaultProfileId);
  });

  test('profiles and the active profile persist', () async {
    final repository = await MedicineRepository.load();
    expect(repository.loadProfiles(), hasLength(1));
    expect(repository.loadProfiles().single.isDefault, isTrue);
    expect(repository.loadActiveProfileId(), defaultProfileId);

    await repository.saveProfiles(const [
      FamilyProfile(id: defaultProfileId, name: ''),
      FamilyProfile(id: 'ammi', name: 'Ammi'),
    ]);
    await repository.saveActiveProfileId('ammi');

    final reloaded = await MedicineRepository.load();
    expect(reloaded.loadProfiles().map((p) => p.name), ['', 'Ammi']);
    expect(reloaded.loadActiveProfileId(), 'ammi');
  });

  test('a medicine keeps its profile through storage', () async {
    final repository = await MedicineRepository.load();
    final medicine = parser
        .parseLine(
          'Cap Amoxicillin 250mg 1-1-1 for 7 days',
          startDate: start,
          id: 'amox',
        )
        .copyWith(profileId: 'ammi');
    await repository.saveMedicines([medicine]);

    final reloaded = (await MedicineRepository.load()).loadMedicines();
    expect(reloaded.single.profileId, 'ammi');
    expect(reloaded.where((m) => m.profileId == defaultProfileId), isEmpty);
  });

  test('corrupt profile storage falls back to the default profile', () async {
    SharedPreferences.setMockInitialValues({'dawai_profiles_v1': 'not json'});
    final repository = await MedicineRepository.load();
    expect(repository.loadProfiles().single.id, defaultProfileId);
  });

  test('course summary names the profile it belongs to', () {
    final medicine = parser
        .parseLine(
          'Tab Paracetamol 500mg 1-0-1 for 5 days',
          startDate: start,
          id: 'para',
        )
        .copyWith(profileId: 'ammi');
    final summary = const CourseSummary().build(
      medicines: [medicine],
      taken: const {},
      doseTimes: const DoseTimeConfig(),
      today: start,
      profileName: 'Ammi',
    );
    expect(summary, contains('Profile: Ammi'));
    expect(jsonEncode(medicine.toJson()), contains('"profileId":"ammi"'));
  });
}
