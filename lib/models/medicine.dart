/// Core data model for DawaiAI.
///
/// A [Medicine] is exactly what the user typed from their prescription,
/// organised into a timetable. DawaiAI never invents a medicine, a dose,
/// or a schedule: anything it could not recognise is kept verbatim with
/// [Medicine.parsed] set to false and a warning attached.
library;

import 'profile.dart';

/// The four dose slots a day is divided into.
///
/// A three-part pattern such as `1-0-1` maps to morning / afternoon /
/// evening. A four-part pattern such as `1-1-1-1` adds the night slot.
enum DoseSlot { morning, afternoon, evening, night }

extension DoseSlotName on DoseSlot {
  String get label => switch (this) {
    DoseSlot.morning => 'Morning',
    DoseSlot.afternoon => 'Afternoon',
    DoseSlot.evening => 'Evening',
    DoseSlot.night => 'Night',
  };

  String get urduLabel => switch (this) {
    DoseSlot.morning => 'صبح',
    DoseSlot.afternoon => 'دوپہر',
    DoseSlot.evening => 'شام',
    DoseSlot.night => 'رات',
  };
}

/// Food instruction exactly as written on the prescription, if present.
enum FoodTiming { unspecified, beforeFood, afterFood, withFood }

extension FoodTimingName on FoodTiming {
  String get label => switch (this) {
    FoodTiming.unspecified => '',
    FoodTiming.beforeFood => 'Before food',
    FoodTiming.afterFood => 'After food',
    FoodTiming.withFood => 'With food',
  };

  String get urduLabel => switch (this) {
    FoodTiming.unspecified => '',
    FoodTiming.beforeFood => 'کھانے سے پہلے',
    FoodTiming.afterFood => 'کھانے کے بعد',
    FoodTiming.withFood => 'کھانے کے ساتھ',
  };
}

/// One medicine entry, as entered by the user.
class Medicine {
  Medicine({
    required this.id,
    required this.name,
    this.profileId = defaultProfileId,
    this.form = '',
    this.strength = '',
    this.doseAmount = '',
    Map<DoseSlot, num>? quantities,
    this.frequencyLabel = '',
    this.durationDays,
    required this.startDate,
    this.foodTiming = FoodTiming.unspecified,
    this.originalLine = '',
    this.parsed = true,
    List<String>? warnings,
  }) : quantities = quantities ?? const {},
       warnings = warnings ?? const [];

  final String id;

  /// Which family profile this medicine belongs to. Medicines saved
  /// before profiles existed load into the default profile.
  final String profileId;

  /// Medicine name as typed by the user (never corrected or guessed).
  final String name;

  /// Dosage form as typed, normalised for display: Tab, Cap, Syp, ...
  final String form;

  /// Strength as typed, e.g. `500mg`. Empty when not written.
  final String strength;

  /// Amount per dose as typed, e.g. `2 tsp`. Empty when the pattern
  /// quantity already says it (for example `1-0-1`).
  final String doseAmount;

  /// Quantity per slot. Only slots with a quantity above zero are present.
  final Map<DoseSlot, num> quantities;

  /// Human-readable schedule label, e.g. `1-0-1` or `BD (twice daily)`.
  final String frequencyLabel;

  /// Course length in days, or null when the prescription line did not
  /// state one. Null is never replaced with a guessed number.
  final int? durationDays;

  /// First day of the course (date only).
  final DateTime startDate;

  final FoodTiming foodTiming;

  /// The exact line the user typed, kept for reference.
  final String originalLine;

  /// False when the schedule could not be recognised. Unparsed entries
  /// are shown verbatim and produce no timetable.
  final bool parsed;

  /// Honest warnings, e.g. "duration not found".
  final List<String> warnings;

  List<DoseSlot> get slots =>
      DoseSlot.values.where((s) => (quantities[s] ?? 0) > 0).toList();

  num get dosesPerDay =>
      quantities.values.fold<num>(0, (sum, q) => sum + (q > 0 ? 1 : 0));

  String get displayName {
    final parts = [
      if (form.isNotEmpty) form,
      name,
      if (strength.isNotEmpty) strength,
    ];
    return parts.join(' ');
  }

  Medicine copyWith({DateTime? startDate, String? profileId}) {
    return Medicine(
      id: id,
      name: name,
      profileId: profileId ?? this.profileId,
      form: form,
      strength: strength,
      doseAmount: doseAmount,
      quantities: quantities,
      frequencyLabel: frequencyLabel,
      durationDays: durationDays,
      startDate: startDate ?? this.startDate,
      foodTiming: foodTiming,
      originalLine: originalLine,
      parsed: parsed,
      warnings: warnings,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'profileId': profileId,
    'form': form,
    'strength': strength,
    'doseAmount': doseAmount,
    'quantities': {for (final e in quantities.entries) e.key.name: e.value},
    'frequencyLabel': frequencyLabel,
    'durationDays': durationDays,
    'startDate': _dateOnly(startDate).toIso8601String(),
    'foodTiming': foodTiming.name,
    'originalLine': originalLine,
    'parsed': parsed,
    'warnings': warnings,
  };

  factory Medicine.fromJson(Map<String, dynamic> json) {
    final rawQuantities =
        (json['quantities'] as Map<String, dynamic>? ?? const {});
    return Medicine(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      profileId: json['profileId'] as String? ?? defaultProfileId,
      form: json['form'] as String? ?? '',
      strength: json['strength'] as String? ?? '',
      doseAmount: json['doseAmount'] as String? ?? '',
      quantities: {
        for (final e in rawQuantities.entries)
          DoseSlot.values.byName(e.key): (e.value as num),
      },
      frequencyLabel: json['frequencyLabel'] as String? ?? '',
      durationDays: (json['durationDays'] as num?)?.toInt(),
      startDate: DateTime.parse(json['startDate'] as String),
      foodTiming: FoodTiming.values.byName(
        json['foodTiming'] as String? ?? 'unspecified',
      ),
      originalLine: json['originalLine'] as String? ?? '',
      parsed: json['parsed'] as bool? ?? true,
      warnings: (json['warnings'] as List<dynamic>? ?? const [])
          .map((w) => w.toString())
          .toList(),
    );
  }
}

/// Strips the time part so dates compare cleanly.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _dateOnly(DateTime d) => dateOnly(d);

/// Stable `yyyy-mm-dd` key used in the taken-dose log.
String dateKey(DateTime d) {
  final day = dateOnly(d);
  final m = day.month.toString().padLeft(2, '0');
  final dd = day.day.toString().padLeft(2, '0');
  return '${day.year}-$m-$dd';
}
