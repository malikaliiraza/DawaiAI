/// Builds a plain text course summary the user can copy and show or
/// send at a doctor follow up visit.
///
/// The summary only repeats what the user typed and ticked in the app.
/// It adds no diagnosis, no recommendation and no guessed dates: a
/// medicine with no written duration is reported with no end date, and
/// a line whose schedule was not recognised is kept exactly as written.
library;

import '../models/medicine.dart';
import 'as_needed_log.dart';
import 'schedule_generator.dart';

class CourseSummary {
  const CourseSummary();

  static const _schedule = ScheduleGenerator();

  /// [taken] holds keys in the `medicineId|yyyy-mm-dd|slot` format.
  /// [urdu] follows the app language; medicine names and original
  /// prescription lines always stay exactly as the user typed them.
  String build({
    required List<Medicine> medicines,
    required Set<String> taken,
    required DoseTimeConfig doseTimes,
    required DateTime today,
    bool urdu = false,
    String profileName = '',
    List<AsNeededEntry> asNeeded = const [],
  }) {
    final day = dateOnly(today);
    final lines = <String>[
      urdu ? 'DawaiAI کورس خلاصہ' : 'DawaiAI course summary',
      urdu
          ? 'تیار کیا گیا: ${_formatDate(day)}'
          : 'Prepared on: ${_formatDate(day)}',
      if (profileName.isNotEmpty)
        urdu ? 'پروفائل: $profileName' : 'Profile: $profileName',
      '',
    ];

    if (medicines.isEmpty) {
      lines.add(
        urdu ? 'ابھی کوئی دوا شامل نہیں۔' : 'No medicines recorded yet.',
      );
    }

    var totalScheduled = 0;
    var totalTaken = 0;

    for (var i = 0; i < medicines.length; i++) {
      final medicine = medicines[i];
      lines.add('${i + 1}. ${medicine.displayName}');
      if (medicine.originalLine.isNotEmpty) {
        lines.add(
          urdu
              ? '   پرچی کی سطر: "${medicine.originalLine}"'
              : '   Prescription line: "${medicine.originalLine}"',
        );
      }

      if (!medicine.parsed || medicine.slots.isEmpty) {
        const log = AsNeededLog();
        if (log.isAsNeeded(medicine)) {
          final todayCount = log.countOn(asNeeded, medicine.id, day);
          final weekCount = log.countLastSevenDays(asNeeded, medicine.id, day);
          final last = log.lastEntry(asNeeded, medicine.id);
          lines.add(
            urdu
                ? '   ضرورت پر (SOS / PRN) لکھی گئی ہے، اس لیے کوئی '
                      'ٹائم ٹیبل نہیں بنا۔'
                : '   Written as needed (SOS / PRN), so no fixed '
                      'timetable was made.',
          );
          lines.add(
            urdu
                ? '   ریکارڈ کی گئی خوراکیں: آج $todayCount، '
                      'پچھلے 7 دن $weekCount۔'
                : '   Recorded doses: $todayCount today, '
                      '$weekCount in the last 7 days.',
          );
          if (last != null) {
            lines.add(
              urdu
                  ? '   آخری بار ریکارڈ: ${_formatDate(last.takenAt)}'
                        '${last.note.isEmpty ? '' : '، نوٹ: ${last.note}'}'
                  : '   Last recorded: ${_formatDate(last.takenAt)}'
                        '${last.note.isEmpty ? '' : ', note: ${last.note}'}',
            );
          }
        } else {
          lines.add(
            urdu
                ? '   اوقات سمجھ نہیں آئے، اس لیے کوئی ٹائم ٹیبل نہیں بنا۔'
                : '   Schedule not recognised, so no timetable was made.',
          );
        }
        lines.add('');
        continue;
      }

      final slotText = medicine.slots
          .map((slot) {
            final label = urdu ? slot.urduLabel : slot.label;
            final quantity = medicine.quantities[slot]!;
            final amount = medicine.doseAmount.isNotEmpty
                ? medicine.doseAmount
                : 'x ${_quantity(quantity)}';
            return '$label ${doseTimes.labelFor(slot)} ($amount)';
          })
          .join(', ');
      lines.add(
        urdu
            ? '   اوقات: ${medicine.frequencyLabel}، $slotText'
            : '   Schedule: ${medicine.frequencyLabel}, $slotText',
      );
      if (medicine.foodTiming.label.isNotEmpty) {
        lines.add(
          urdu
              ? '   کھانے سے تعلق: ${medicine.foodTiming.urduLabel}'
              : '   Food timing: ${medicine.foodTiming.label}',
        );
      }

      final end = _schedule.endDate(medicine);
      lines.add(
        urdu
            ? '   شروع: ${_formatDate(medicine.startDate)}'
            : '   Started: ${_formatDate(medicine.startDate)}',
      );
      if (end != null) {
        lines.add(
          urdu
              ? '   ختم: ${_formatDate(end)} (${medicine.durationDays} دن)'
              : '   Ends: ${_formatDate(end)} '
                    '(${medicine.durationDays} days)',
        );
      } else {
        lines.add(
          urdu
              ? '   مدت پرچی پر نہیں لکھی، اس لیے اختتامی تاریخ نہیں۔'
              : '   No duration was written, so there is no end date.',
        );
      }

      final scheduled = _schedule.scheduledUpTo([medicine], day);
      final takenCount = _takenCount(medicine, taken, day);
      totalScheduled += scheduled;
      totalTaken += takenCount;
      final percent = scheduled == 0
          ? null
          : (takenCount / scheduled * 100).round();
      lines.add(
        urdu
            ? '   آج تک لی گئی خوراکیں: $takenCount / $scheduled'
                  '${percent == null ? '' : ' ($percent%)'}'
            : '   Doses taken so far: $takenCount / $scheduled'
                  '${percent == null ? '' : ' ($percent%)'}',
      );

      final total = _schedule.totalDoses(medicine);
      final remaining = _schedule.remainingDoses(medicine, day);
      if (total != null && remaining != null) {
        lines.add(
          urdu
              ? '   کل خوراکیں: $total، آج سے باقی: $remaining'
              : '   Total doses: $total, remaining from today: $remaining',
        );
      }
      for (final warning in medicine.warnings) {
        lines.add(urdu ? '   نوٹ: $warning' : '   Note: $warning');
      }
      lines.add('');
    }

    if (medicines.isNotEmpty) {
      final percent = totalScheduled == 0
          ? null
          : (totalTaken / totalScheduled * 100).round();
      lines.add(
        urdu
            ? 'مجموعی طور پر آج تک: $totalTaken / $totalScheduled خوراکیں لی گئیں'
                  '${percent == null ? '' : ' ($percent%)'}۔'
            : 'Overall so far: $totalTaken / $totalScheduled doses taken'
                  '${percent == null ? '' : ' ($percent%)'}.',
      );
      lines.add('');
    }

    lines.add(
      urdu
          ? 'یہ خلاصہ صرف وہی دکھاتا ہے جو مریض نے DawaiAI میں لکھا اور '
                'نشان لگایا۔ یہ طبی مشورہ نہیں ہے۔ اصل پرچی ہی درست ہے۔'
          : 'This summary only shows what was typed and ticked in '
                'DawaiAI. It is not medical advice. The original '
                'prescription is the record that counts.',
    );
    return lines.join('\n');
  }

  /// Counts only ticked doses that were actually scheduled for this
  /// medicine on or before [today], so a stale or future tick can
  /// never inflate the number shown to the doctor.
  int _takenCount(Medicine medicine, Set<String> taken, DateTime today) {
    var count = 0;
    final start = dateOnly(medicine.startDate);
    final end = _schedule.endDate(medicine);
    var last = dateOnly(today);
    if (end != null && last.isAfter(end)) last = end;
    if (last.isBefore(start)) return 0;
    for (
      var day = start;
      !day.isAfter(last);
      day = day.add(const Duration(days: 1))
    ) {
      for (final slot in medicine.slots) {
        if (taken.contains('${medicine.id}|${dateKey(day)}|${slot.name}')) {
          count++;
        }
      }
    }
    return count;
  }

  String _quantity(num quantity) => quantity == quantity.roundToDouble()
      ? quantity.toInt().toString()
      : quantity.toString();

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}
