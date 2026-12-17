/// Rule-based prescription line parser.
///
/// This is deliberately NOT OCR and NOT an AI model. The user types or
/// pastes each prescription line exactly as the doctor wrote it, and this
/// parser only recognises well-known schedule shorthand:
///
/// * patterns: `1-0-1`, `1-1-1`, `0-0-1`, `1-1-1-1` (also with `+`)
/// * frequencies: OD, BD, TDS, QDS, HS, and plain words such as
///   "twice daily" or "at bedtime"
/// * duration: `for 5 days`, `x 7 days`, `for 2 weeks`
/// * food timing: before/after/with food or meal, empty stomach
/// * form and strength: Tab, Cap, Syp, `500mg`, `250 mg`, ...
///
/// Anything it cannot recognise is kept exactly as written, flagged with
/// a warning, and given no timetable. It never guesses a dose.
library;

import '../models/medicine.dart';

class PrescriptionParser {
  const PrescriptionParser();

  static final _leadingNumber = RegExp(r'^\s*(?:\d+\s*[.)]\s*|[-•*]\s*)');
  static final _pattern = RegExp(
    r'\b(\d+(?:\.\d+)?)\s*[-+]\s*(\d+(?:\.\d+)?)\s*[-+]\s*(\d+(?:\.\d+)?)'
    r'(?:\s*[-+]\s*(\d+(?:\.\d+)?))?\b',
  );
  static final _frequencyCode = RegExp(
    r'\b(OD|BD|TDS|QDS|HS|SOS|PRN)\b',
    caseSensitive: false,
  );
  static final _duration = RegExp(
    r'\b(?:for|x|×|\*)\s*(\d+)\s*(days?|weeks?)\b|\b(\d+)\s*(days?|weeks?)\b',
    caseSensitive: false,
  );
  static final _strength = RegExp(
    r'\b\d+(?:\.\d+)?\s*(?:mg|mcg|g|iu)\b'
    r'(?:\s*/\s*\d+(?:\.\d+)?\s*(?:mg|mcg|g|iu|ml)\b)?',
    caseSensitive: false,
  );
  static final _spoonDose = RegExp(
    r'\b(\d+(?:\.\d+)?)\s*(tsp|tbsp|teaspoons?|tablespoons?)\b',
    caseSensitive: false,
  );
  static final _form = RegExp(
    r'^\s*(tab|tablet|cap|capsule|syp|syrup|inj|injection|drops?|cream|'
    r'oint|ointment|inhaler|sachet|patch|gel)\b\.?\s*',
    caseSensitive: false,
  );

  static const _formLabels = {
    'tab': 'Tab',
    'tablet': 'Tab',
    'cap': 'Cap',
    'capsule': 'Cap',
    'syp': 'Syp',
    'syrup': 'Syp',
    'inj': 'Inj',
    'injection': 'Inj',
    'drop': 'Drops',
    'drops': 'Drops',
    'cream': 'Cream',
    'oint': 'Oint',
    'ointment': 'Oint',
    'inhaler': 'Inhaler',
    'sachet': 'Sachet',
    'patch': 'Patch',
    'gel': 'Gel',
  };

  static const _frequencySlots = <String, Map<DoseSlot, num>>{
    'OD': {DoseSlot.morning: 1},
    'BD': {DoseSlot.morning: 1, DoseSlot.evening: 1},
    'TDS': {DoseSlot.morning: 1, DoseSlot.afternoon: 1, DoseSlot.evening: 1},
    'QDS': {
      DoseSlot.morning: 1,
      DoseSlot.afternoon: 1,
      DoseSlot.evening: 1,
      DoseSlot.night: 1,
    },
    'HS': {DoseSlot.night: 1},
  };

  static const _frequencyLabels = {
    'OD': 'OD (once daily)',
    'BD': 'BD (twice daily)',
    'TDS': 'TDS (three times daily)',
    'QDS': 'QDS (four times daily)',
    'HS': 'HS (at bedtime)',
  };

  /// Parses every non-empty line of [text].
  List<Medicine> parseBlock(String text, {required DateTime startDate}) {
    return text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => parseLine(l, startDate: startDate))
        .toList();
  }

  /// Parses one prescription line. [id] is generated when not supplied.
  Medicine parseLine(
    String rawLine, {
    required DateTime startDate,
    String? id,
  }) {
    final original = rawLine.trim();
    var work = original.replaceFirst(_leadingNumber, '');
    final warnings = <String>[];

    // Food timing.
    var foodTiming = FoodTiming.unspecified;
    final lower = work.toLowerCase();
    if (lower.contains('before food') ||
        lower.contains('before meal') ||
        lower.contains('empty stomach') ||
        lower.contains('khane se pehle')) {
      foodTiming = FoodTiming.beforeFood;
    } else if (lower.contains('after food') ||
        lower.contains('after meal') ||
        lower.contains('khane ke baad')) {
      foodTiming = FoodTiming.afterFood;
    } else if (lower.contains('with food') || lower.contains('with meal')) {
      foodTiming = FoodTiming.withFood;
    }
    work = work.replaceAll(
      RegExp(
        r'\b(before|after|with)\s+(food|meals?)\b|\bon an empty stomach\b|'
        r'\bempty stomach\b|\bkhane se pehle\b|\bkhane ke baad\b',
        caseSensitive: false,
      ),
      ' ',
    );

    // Duration.
    int? durationDays;
    final durationMatch = _duration.firstMatch(work);
    if (durationMatch != null) {
      final amount = int.parse(
        durationMatch.group(1) ?? durationMatch.group(3)!,
      );
      final unit = (durationMatch.group(2) ?? durationMatch.group(4)!)
          .toLowerCase();
      durationDays = unit.startsWith('week') ? amount * 7 : amount;
      work = work.replaceRange(durationMatch.start, durationMatch.end, ' ');
    }

    // Schedule: numeric pattern first, then frequency code / words.
    var quantities = <DoseSlot, num>{};
    var frequencyLabel = '';
    var asNeeded = false;
    final patternMatch = _pattern.firstMatch(work);
    if (patternMatch != null) {
      final parts = [
        for (var i = 1; i <= 4; i++)
          if (patternMatch.group(i) != null) num.parse(patternMatch.group(i)!),
      ];
      final slots = parts.length == 4
          ? DoseSlot.values
          : const [DoseSlot.morning, DoseSlot.afternoon, DoseSlot.evening];
      for (var i = 0; i < parts.length; i++) {
        if (parts[i] > 0) quantities[slots[i]] = parts[i];
      }
      frequencyLabel = parts.map(_formatQuantity).join('-');
      work = work.replaceRange(patternMatch.start, patternMatch.end, ' ');
    } else {
      final codeMatch = _frequencyCode.firstMatch(work);
      if (codeMatch != null) {
        final code = codeMatch.group(1)!.toUpperCase();
        if (code == 'SOS' || code == 'PRN') {
          asNeeded = true;
          frequencyLabel = '$code (as needed)';
        } else {
          quantities = Map.of(_frequencySlots[code]!);
          frequencyLabel = _frequencyLabels[code]!;
        }
        work = work.replaceRange(codeMatch.start, codeMatch.end, ' ');
      } else {
        final wordSchedule = _wordSchedule(work);
        if (wordSchedule != null) {
          quantities = wordSchedule.$1;
          frequencyLabel = wordSchedule.$2;
          work = work.replaceAll(wordSchedule.$3, ' ');
        }
      }
    }

    // Spoon dose, e.g. "2 tsp".
    var doseAmount = '';
    final spoonMatch = _spoonDose.firstMatch(work);
    if (spoonMatch != null) {
      doseAmount =
          '${_formatQuantity(num.parse(spoonMatch.group(1)!))} ${spoonMatch.group(2)!.toLowerCase()}';
      work = work.replaceRange(spoonMatch.start, spoonMatch.end, ' ');
    }

    // Form prefix.
    var form = '';
    final formMatch = _form.firstMatch(work.trimLeft());
    if (formMatch != null) {
      form = _formLabels[formMatch.group(1)!.toLowerCase()] ?? '';
      work = work.trimLeft().replaceRange(formMatch.start, formMatch.end, '');
    }

    // Strength.
    var strength = '';
    final strengthMatch = _strength.firstMatch(work);
    if (strengthMatch != null) {
      strength = strengthMatch.group(0)!.replaceAll(RegExp(r'\s+'), '');
      work = work.replaceRange(strengthMatch.start, strengthMatch.end, ' ');
    }

    // Whatever remains is the name, exactly as typed.
    final name = work
        .replaceAll(RegExp(r'[,;:()\[\]]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r'[-+]+$'), '')
        .trim();

    final recognised = quantities.isNotEmpty && name.isNotEmpty;
    if (!recognised) {
      warnings.add(
        asNeeded
            ? 'Written as needed (SOS/PRN), so no fixed timetable was made. '
                  'Take it only as your doctor told you.'
            : 'Schedule not recognised. Kept exactly as written — check it '
                  'with your doctor or pharmacist instead of guessing.',
      );
      return Medicine(
        id: id ?? _newId(),
        name: original,
        startDate: dateOnly(startDate),
        originalLine: original,
        parsed: false,
        frequencyLabel: frequencyLabel,
        durationDays: durationDays,
        foodTiming: foodTiming,
        warnings: warnings,
      );
    }

    if (durationDays == null) {
      warnings.add(
        'No duration written on this line, so no end date is shown.',
      );
    }

    return Medicine(
      id: id ?? _newId(),
      name: name,
      form: form,
      strength: strength,
      doseAmount: doseAmount,
      quantities: quantities,
      frequencyLabel: frequencyLabel,
      durationDays: durationDays,
      startDate: dateOnly(startDate),
      foodTiming: foodTiming,
      originalLine: original,
      parsed: true,
      warnings: warnings,
    );
  }

  /// Plain-word schedules: "twice daily", "at bedtime", and friends.
  (Map<DoseSlot, num>, String, RegExp)? _wordSchedule(String work) {
    final options = <(RegExp, Map<DoseSlot, num>, String)>[
      (
        RegExp(
          r'\b(four times (a day|daily)|4 times (a day|daily))\b',
          caseSensitive: false,
        ),
        Map.of(_frequencySlots['QDS']!),
        'Four times daily',
      ),
      (
        RegExp(
          r'\b(three times (a day|daily)|3 times (a day|daily))\b',
          caseSensitive: false,
        ),
        Map.of(_frequencySlots['TDS']!),
        'Three times daily',
      ),
      (
        RegExp(
          r'\b(twice (a day|daily)|2 times (a day|daily))\b',
          caseSensitive: false,
        ),
        Map.of(_frequencySlots['BD']!),
        'Twice daily',
      ),
      (
        RegExp(
          r'\b(once (a day|daily)|1 time (a day|daily))\b',
          caseSensitive: false,
        ),
        Map.of(_frequencySlots['OD']!),
        'Once daily',
      ),
      (
        RegExp(r'\b(at bedtime|at night|raat ko)\b', caseSensitive: false),
        Map.of(_frequencySlots['HS']!),
        'At bedtime',
      ),
      (
        RegExp(r'\b(in the morning|subah)\b', caseSensitive: false),
        Map.of(_frequencySlots['OD']!),
        'In the morning',
      ),
    ];
    for (final (regex, slots, label) in options) {
      if (regex.hasMatch(work)) return (slots, label, regex);
    }
    return null;
  }

  static String _formatQuantity(num q) =>
      q == q.roundToDouble() ? q.toInt().toString() : q.toString();

  static int _counter = 0;
  static String _newId() =>
      'med-${DateTime.now().microsecondsSinceEpoch}-${_counter++}';
}
