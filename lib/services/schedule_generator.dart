/// Turns a [Medicine] into dated dose slots and adherence numbers.
///
/// Everything here is arithmetic on what the user entered. When the
/// prescription line stated no duration, totals and end dates stay null
/// instead of being invented.
library;

import '../models/medicine.dart';

/// Clock times for the four daily slots. Configurable in the app and
/// persisted; these are the defaults.
class DoseTimeConfig {
  const DoseTimeConfig({
    this.morningMinutes = 8 * 60,
    this.afternoonMinutes = 14 * 60,
    this.eveningMinutes = 20 * 60,
    this.nightMinutes = 22 * 60,
  });

  final int morningMinutes;
  final int afternoonMinutes;
  final int eveningMinutes;
  final int nightMinutes;

  int minutesFor(DoseSlot slot) => switch (slot) {
    DoseSlot.morning => morningMinutes,
    DoseSlot.afternoon => afternoonMinutes,
    DoseSlot.evening => eveningMinutes,
    DoseSlot.night => nightMinutes,
  };

  String labelFor(DoseSlot slot) => formatMinutes(minutesFor(slot));

  static String formatMinutes(int minutes) {
    final hour24 = (minutes ~/ 60) % 24;
    final minute = minutes % 60;
    final suffix = hour24 >= 12 ? 'PM' : 'AM';
    var hour = hour24 % 12;
    if (hour == 0) hour = 12;
    return '$hour:${minute.toString().padLeft(2, '0')} $suffix';
  }

  DoseTimeConfig copyWithSlot(DoseSlot slot, int minutes) {
    return DoseTimeConfig(
      morningMinutes: slot == DoseSlot.morning ? minutes : morningMinutes,
      afternoonMinutes: slot == DoseSlot.afternoon ? minutes : afternoonMinutes,
      eveningMinutes: slot == DoseSlot.evening ? minutes : eveningMinutes,
      nightMinutes: slot == DoseSlot.night ? minutes : nightMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
    'morning': morningMinutes,
    'afternoon': afternoonMinutes,
    'evening': eveningMinutes,
    'night': nightMinutes,
  };

  factory DoseTimeConfig.fromJson(Map<String, dynamic> json) {
    const fallback = DoseTimeConfig();
    return DoseTimeConfig(
      morningMinutes:
          (json['morning'] as num?)?.toInt() ?? fallback.morningMinutes,
      afternoonMinutes:
          (json['afternoon'] as num?)?.toInt() ?? fallback.afternoonMinutes,
      eveningMinutes:
          (json['evening'] as num?)?.toInt() ?? fallback.eveningMinutes,
      nightMinutes: (json['night'] as num?)?.toInt() ?? fallback.nightMinutes,
    );
  }
}

/// One scheduled dose on one day.
class DoseInstance {
  const DoseInstance({
    required this.medicine,
    required this.date,
    required this.slot,
    required this.quantity,
  });

  final Medicine medicine;
  final DateTime date;
  final DoseSlot slot;
  final num quantity;

  /// Key stored in the taken-dose log.
  String get takenKey => '${medicine.id}|${dateKey(date)}|${slot.name}';

  String get quantityLabel {
    if (medicine.doseAmount.isNotEmpty) return medicine.doseAmount;
    final q = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toString();
    return '× $q';
  }
}

class ScheduleGenerator {
  const ScheduleGenerator();

  /// Last day of the course, or null when no duration was written.
  DateTime? endDate(Medicine medicine) {
    final days = medicine.durationDays;
    if (days == null || days <= 0) return null;
    return dateOnly(medicine.startDate).add(Duration(days: days - 1));
  }

  bool isActiveOn(Medicine medicine, DateTime day) {
    if (!medicine.parsed || medicine.slots.isEmpty) return false;
    final date = dateOnly(day);
    if (date.isBefore(dateOnly(medicine.startDate))) return false;
    final end = endDate(medicine);
    if (end != null && date.isAfter(end)) return false;
    return true;
  }

  /// Doses scheduled for [day], ordered by slot.
  List<DoseInstance> dosesForDay(Medicine medicine, DateTime day) {
    if (!isActiveOn(medicine, day)) return const [];
    return [
      for (final slot in medicine.slots)
        DoseInstance(
          medicine: medicine,
          date: dateOnly(day),
          slot: slot,
          quantity: medicine.quantities[slot]!,
        ),
    ];
  }

  /// Every dose in the whole course. Empty when duration is unknown,
  /// because an open-ended course has no finite list.
  List<DoseInstance> allDoses(Medicine medicine) {
    final days = medicine.durationDays;
    if (days == null || days <= 0) return const [];
    return [
      for (var i = 0; i < days; i++)
        ...dosesForDay(
          medicine,
          dateOnly(medicine.startDate).add(Duration(days: i)),
        ),
    ];
  }

  /// Total doses in the course, or null when duration is unknown.
  int? totalDoses(Medicine medicine) {
    final days = medicine.durationDays;
    if (days == null || days <= 0 || !medicine.parsed) return null;
    return medicine.slots.length * days;
  }

  /// Doses still ahead from [today] onwards (today included), or null
  /// when duration is unknown.
  int? remainingDoses(Medicine medicine, DateTime today) {
    final end = endDate(medicine);
    if (end == null || !medicine.parsed) return null;
    final from = dateOnly(today).isBefore(dateOnly(medicine.startDate))
        ? dateOnly(medicine.startDate)
        : dateOnly(today);
    if (from.isAfter(end)) return 0;
    final daysLeft = end.difference(from).inDays + 1;
    return medicine.slots.length * daysLeft;
  }

  /// Doses scheduled from the start of each course up to and including
  /// [today] (future doses never count against adherence).
  int scheduledUpTo(List<Medicine> medicines, DateTime today) {
    var total = 0;
    for (final medicine in medicines) {
      if (!medicine.parsed) continue;
      final start = dateOnly(medicine.startDate);
      final end = endDate(medicine);
      var last = dateOnly(today);
      if (end != null && last.isAfter(end)) last = end;
      if (last.isBefore(start)) continue;
      total += medicine.slots.length * (last.difference(start).inDays + 1);
    }
    return total;
  }

  /// Adherence as a 0..1 fraction, or null when nothing was scheduled.
  double? adherence({required int scheduled, required int taken}) {
    if (scheduled <= 0) return null;
    return (taken / scheduled).clamp(0.0, 1.0);
  }
}
