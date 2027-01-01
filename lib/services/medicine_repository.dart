/// On-device persistence for medicines, the taken-dose log, dose times,
/// and the language choice. Everything stays in SharedPreferences on the
/// user's own device: no account, no cloud, works offline.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/medicine.dart';
import '../models/profile.dart';
import 'as_needed_log.dart';
import 'schedule_generator.dart';
import 'stock_tracker.dart';

class MedicineRepository {
  MedicineRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _medicinesKey = 'dawai_medicines_v1';
  static const _takenKey = 'dawai_taken_v1';
  static const _timesKey = 'dawai_dose_times_v1';
  static const _languageKey = 'dawai_language_v1';
  static const _profilesKey = 'dawai_profiles_v1';
  static const _activeProfileKey = 'dawai_active_profile_v1';
  static const _stockKey = 'dawai_stock_v1';
  static const _asNeededKey = 'dawai_as_needed_v1';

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

  /// Family profiles, always including the default profile first so
  /// medicines saved before profiles existed keep their home.
  List<FamilyProfile> loadProfiles() {
    const fallback = [FamilyProfile(id: defaultProfileId, name: '')];
    final raw = _prefs.getString(_profilesKey);
    if (raw == null || raw.isEmpty) return fallback;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final profiles = decoded
          .map((e) => FamilyProfile.fromJson(e as Map<String, dynamic>))
          .where((p) => p.id.isNotEmpty)
          .toList();
      if (!profiles.any((p) => p.isDefault)) {
        profiles.insert(0, fallback.first);
      }
      return profiles;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> saveProfiles(List<FamilyProfile> profiles) async {
    await _prefs.setString(
      _profilesKey,
      jsonEncode(profiles.map((p) => p.toJson()).toList()),
    );
  }

  String loadActiveProfileId() =>
      _prefs.getString(_activeProfileKey) ?? defaultProfileId;

  Future<void> saveActiveProfileId(String profileId) async {
    await _prefs.setString(_activeProfileKey, profileId);
  }

  /// Recorded stock by medicine id. Corrupt storage loads empty and
  /// invalid entries are skipped, never repaired into a guessed level.
  Map<String, StockRecord> loadStock() {
    final raw = _prefs.getString(_stockKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final stock = <String, StockRecord>{};
      for (final entry in decoded.entries) {
        try {
          final record = StockRecord.fromJson(
            entry.value as Map<String, dynamic>,
          );
          stock[record.medicineId] = record;
        } catch (_) {
          // Skip this entry, keep the valid ones.
        }
      }
      return stock;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveStock(Map<String, StockRecord> stock) async {
    await _prefs.setString(
      _stockKey,
      jsonEncode({
        for (final entry in stock.entries) entry.key: entry.value.toJson(),
      }),
    );
  }

  /// Recorded as-needed (SOS / PRN) doses. Corrupt storage loads
  /// empty and invalid entries are skipped, never repaired.
  List<AsNeededEntry> loadAsNeeded() {
    final raw = _prefs.getString(_asNeededKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final entries = <AsNeededEntry>[];
      for (final item in decoded) {
        try {
          entries.add(AsNeededEntry.fromJson(item as Map<String, dynamic>));
        } catch (_) {
          // Skip this entry, keep the valid ones.
        }
      }
      return entries;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAsNeeded(List<AsNeededEntry> entries) async {
    await _prefs.setString(
      _asNeededKey,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  /// `'en'` or `'ur'`.
  String loadLanguage() => _prefs.getString(_languageKey) ?? 'en';

  Future<void> saveLanguage(String language) async {
    await _prefs.setString(_languageKey, language);
  }
}
