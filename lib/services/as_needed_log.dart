/// Log for medicines written as needed (SOS / PRN).
///
/// Those lines get no fixed timetable, so there is nothing to tick.
/// This log only records when the user says a dose was taken, with an
/// optional note in their own words. It never says whether a dose
/// should be taken, how often, or how much: that stays with the
/// doctor or pharmacist who wrote the prescription.
library;

import '../models/medicine.dart';

/// One recorded as-needed dose.
class AsNeededEntry {
  const AsNeededEntry({
    required this.id,
    required this.medicineId,
    required this.takenAt,
    this.note = '',
  });

  final String id;
  final String medicineId;

  /// When the user recorded the dose (date and time).
  final DateTime takenAt;

  /// Optional note in the user's own words, for example why it was
  /// taken. Never interpreted by the app.
  final String note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'medicineId': medicineId,
    'takenAt': takenAt.toIso8601String(),
    'note': note,
  };

  /// Throws [FormatException] on anything invalid, so the repository
  /// can skip bad entries instead of inventing a record.
  factory AsNeededEntry.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final medicineId = json['medicineId'];
    final takenAt = json['takenAt'];
    final note = json['note'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('as-needed entry without an id');
    }
    if (medicineId is! String || medicineId.isEmpty) {
      throw const FormatException('as-needed entry without a medicine id');
    }
    final parsedTime = takenAt is String ? DateTime.tryParse(takenAt) : null;
    if (parsedTime == null) {
      throw const FormatException('as-needed entry without a valid time');
    }
    return AsNeededEntry(
      id: id,
      medicineId: medicineId,
      takenAt: parsedTime,
      note: note is String ? note : '',
    );
  }
}

class AsNeededLog {
  const AsNeededLog();

  /// True when the prescription line was written SOS or PRN. The
  /// parser keeps such lines unparsed with an "as needed" schedule
  /// label, and no timetable is made for them.
  bool isAsNeeded(Medicine medicine) =>
      medicine.frequencyLabel.toLowerCase().contains('(as needed)');

  /// Entries for one medicine, newest first.
  List<AsNeededEntry> entriesFor(
    List<AsNeededEntry> entries,
    String medicineId,
  ) {
    final mine = entries.where((e) => e.medicineId == medicineId).toList()
      ..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    return mine;
  }

  /// How many doses were recorded on [day] itself.
  int countOn(List<AsNeededEntry> entries, String medicineId, DateTime day) {
    final target = dateOnly(day);
    return entries
        .where(
          (e) => e.medicineId == medicineId && dateOnly(e.takenAt) == target,
        )
        .length;
  }

  /// How many doses were recorded in the last seven days including
  /// [today]. Future-dated entries never count.
  int countLastSevenDays(
    List<AsNeededEntry> entries,
    String medicineId,
    DateTime today,
  ) {
    final end = dateOnly(today);
    final start = end.subtract(const Duration(days: 6));
    return entries.where((e) {
      if (e.medicineId != medicineId) return false;
      final day = dateOnly(e.takenAt);
      return !day.isBefore(start) && !day.isAfter(end);
    }).length;
  }

  /// The most recent recorded dose, or null when none is recorded.
  AsNeededEntry? lastEntry(List<AsNeededEntry> entries, String medicineId) {
    final mine = entriesFor(entries, medicineId);
    return mine.isEmpty ? null : mine.first;
  }
}
