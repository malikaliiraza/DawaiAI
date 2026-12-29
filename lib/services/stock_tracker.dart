/// Medicine stock and refill tracking, based only on what the user
/// recorded.
///
/// The user writes down how many units (tablets, capsules, spoonfuls)
/// they have on hand. Everything here is arithmetic on that number and
/// the schedule the user entered: how many units a day uses, about how
/// many whole days the recorded stock covers, and whether it is enough
/// to finish a course with a known duration. It never guesses a stock
/// level, never decrements stock on its own, and is not medical advice.
library;

import '../models/medicine.dart';
import 'schedule_generator.dart';

/// Stock the user recorded for one medicine.
class StockRecord {
  StockRecord({
    required this.medicineId,
    required this.unitsOnHand,
    required DateTime updatedOn,
  }) : updatedOn = dateOnly(updatedOn);

  final String medicineId;

  /// Units on hand exactly as recorded. May be fractional, for example
  /// 10.5 when half tablets are involved. Zero means out of stock.
  final num unitsOnHand;

  /// Day the user recorded this number (date only).
  final DateTime updatedOn;

  Map<String, dynamic> toJson() => {
    'medicineId': medicineId,
    'unitsOnHand': unitsOnHand,
    'updatedOn': dateOnly(updatedOn).toIso8601String(),
  };

  /// Throws [FormatException] on anything invalid, so the repository
  /// can skip bad entries instead of inventing a stock level.
  factory StockRecord.fromJson(Map<String, dynamic> json) {
    final medicineId = json['medicineId'];
    final units = json['unitsOnHand'];
    final updatedOn = json['updatedOn'];
    if (medicineId is! String || medicineId.isEmpty) {
      throw const FormatException('stock record without a medicine id');
    }
    if (units is! num || !units.isFinite || units < 0) {
      throw const FormatException('stock record with invalid units');
    }
    final parsedDate = updatedOn is String
        ? DateTime.tryParse(updatedOn)
        : null;
    if (parsedDate == null) {
      throw const FormatException('stock record without a valid date');
    }
    return StockRecord(
      medicineId: medicineId,
      unitsOnHand: units,
      updatedOn: parsedDate,
    );
  }
}

enum StockLevel { unknown, outOfStock, low, ok }

/// What the recorded stock means for one medicine. Fields that cannot
/// be worked out honestly stay null.
class StockStatus {
  const StockStatus({
    required this.level,
    this.dailyUnits,
    this.daysLeft,
    this.runOutDate,
    this.unitsNeededForCourse,
    this.shortfall,
  });

  final StockLevel level;

  /// Units one day of the entered schedule uses, or null when the
  /// schedule gives no usable quantity.
  final num? dailyUnits;

  /// Whole days the recorded stock fully covers, starting today.
  final int? daysLeft;

  /// First day the recorded stock no longer covers a full day:
  /// today plus [daysLeft]. Stock recorded today covering exactly N
  /// whole days runs out after N days, on this date. Any leftover
  /// fraction may cover part of this day, so the UI says "around".
  final DateTime? runOutDate;

  /// Units the rest of the course needs from today to its end date,
  /// or null when no duration was written.
  final num? unitsNeededForCourse;

  /// How many more units than recorded are needed to finish the
  /// course: positive when short, zero when the recorded stock is
  /// enough, null when no duration was written.
  final num? shortfall;
}

class StockTracker {
  const StockTracker([this._schedule = const ScheduleGenerator()]);

  final ScheduleGenerator _schedule;

  /// Stock covering this many whole days or fewer counts as low.
  static const lowStockDays = 3;

  /// Units one day uses: the sum of the quantities across slots, so
  /// `1-0-1` is 2 a day and `0.5-0-0.5` is 1 a day. This is not
  /// [Medicine.dosesPerDay], which counts slots, not units. Unparsed
  /// medicines and medicines without quantities return 0.
  num dailyUnits(Medicine medicine) {
    if (!medicine.parsed) return 0;
    return medicine.quantities.values.fold<num>(
      0,
      (sum, q) => sum + (q > 0 ? q : 0),
    );
  }

  /// Units needed from [today] (or the course start, if later) to the
  /// course end date, both days included, at the entered schedule.
  /// Null when no duration was written, so no need is invented. This
  /// counts today's full schedule; it does not subtract doses already
  /// ticked today, because the recorded stock is whatever the user
  /// counted when they recorded it.
  num? unitsNeededForCourse(Medicine medicine, DateTime today) {
    final perDay = dailyUnits(medicine);
    final end = _schedule.endDate(medicine);
    if (perDay <= 0 || end == null) return null;
    final start = dateOnly(medicine.startDate);
    final from = dateOnly(today).isBefore(start) ? start : dateOnly(today);
    if (from.isAfter(end)) return 0;
    return perDay * (end.difference(from).inDays + 1);
  }

  StockStatus status({
    required Medicine medicine,
    required StockRecord? record,
    required DateTime today,
  }) {
    final perDay = dailyUnits(medicine);
    if (record == null || perDay <= 0) {
      return const StockStatus(level: StockLevel.unknown);
    }
    final onHand = record.unitsOnHand;
    final daysLeft = onHand <= 0 ? 0 : (onHand / perDay).floor();
    final needed = unitsNeededForCourse(medicine, today);
    return StockStatus(
      level: onHand <= 0
          ? StockLevel.outOfStock
          : daysLeft <= lowStockDays
          ? StockLevel.low
          : StockLevel.ok,
      dailyUnits: perDay,
      daysLeft: daysLeft,
      runOutDate: dateOnly(today).add(Duration(days: daysLeft)),
      unitsNeededForCourse: needed,
      shortfall: needed == null
          ? null
          : (needed - onHand > 0 ? needed - onHand : 0),
    );
  }
}

/// `10` for whole numbers, `10.5` for fractions, no trailing zeros.
String formatUnits(num units) {
  if (units == units.roundToDouble()) return units.toInt().toString();
  var text = units.toStringAsFixed(2);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  return text;
}
