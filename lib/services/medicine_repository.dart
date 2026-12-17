/// On-device persistence for medicines, the taken-dose log, dose times,
/// and the language choice. Everything stays in SharedPreferences on the
/// user's own device: no account, no cloud, works offline.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/medicine.dart';
import 'schedule_generator.dart';

class MedicineRepository {
  MedicineRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _medicinesKey = 'dawai_medicines_v1';
  static const _takenKey = 'dawai_taken_v1';
  static const _timesKey = 'dawai_dose_times_v1';
  static const _languageKey = 'dawai_language_v1';

  static Future<MedicineRepository> load() async {
    return MedicineRepository(await SharedPreferences.getInstance());
  }

  List<Medicine> loadMedicines() {
    final raw = _prefs.getString(_medicinesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => Medicine.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Corrupt storage must never crash the app or invent data.
      return [];
    }
  }

  Future<void> saveMedicines(List<Medicine> medicines) async {
    await _prefs.setString(
      _medicinesKey,
      jsonEncode(medicines.map((m) => m.toJson()).toList()),
    );
  }

  /// Keys of doses the user marked taken: `medicineId|yyyy-mm-dd|slot`.
  Set<String> loadTaken() {
    return (_prefs.getStringList(_takenKey) ?? const []).toSet();
  }

  Future<void> saveTaken(Set<String> taken) async {
    await _prefs.setStringList(_takenKey, taken.toList()..sort());
  }

  DoseTimeConfig loadDoseTimes() {
    final raw = _prefs.getString(_timesKey);
    if (raw == null || raw.isEmpty) return const DoseTimeConfig();
    try {
      return DoseTimeConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const DoseTimeConfig();
    }
  }

  Future<void> saveDoseTimes(DoseTimeConfig config) async {
    await _prefs.setString(_timesKey, jsonEncode(config.toJson()));
  }

  /// `'en'` or `'ur'`.
  String loadLanguage() => _prefs.getString(_languageKey) ?? 'en';

  Future<void> saveLanguage(String language) async {
    await _prefs.setString(_languageKey, language);
  }
}
