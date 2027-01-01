# DawaiAI

**Your prescription, organised into a daily timetable — Pakistan-first, Urdu-friendly, and fully offline.**

In Pakistan, a prescription often comes home as a slip full of shorthand: `1-0-1`, `BD`, `TDS`, "after food". Families then have to remember which tablet belongs to which part of the day, for how many days, and whether today's dose was taken. DawaiAI turns those exact lines into a clear morning / afternoon / evening / night timetable you can tick off, in English or Urdu (full right-to-left layout).

## Honest scope — read this first

DawaiAI is a **rule-based organiser**, not a medical product:

- **No OCR.** It does not read photos or scans of prescriptions. You type or paste each line exactly as your doctor wrote it.
- **No AI model.** Parsing is plain, testable rules for well-known schedule shorthand.
- **No medical advice.** It never diagnoses, never recommends a medicine, and never suggests or changes a dose. It only organises what you entered.
- **It never guesses.** If a line's schedule is not recognised, the line is kept exactly as written, flagged with a warning, and given no timetable. If no duration is written, no end date is invented.
- Always follow your doctor or pharmacist. If anything in the app looks different from your prescription, the prescription wins.

This disclaimer is shown prominently inside the app, in English and Urdu.

## What it does (v0.6.0)

- **Prescription line parser** — recognises patterns (`1-0-1`, `1-1-1`, `0-0-1`, four-part `1-1-1-1`, half quantities), frequency codes (OD, BD, TDS, QDS, HS) and plain words ("twice daily", "at bedtime"), durations (`for 5 days`, `x 7 days`, `for 2 weeks`), food timing (before / after / with food), dosage forms (Tab, Cap, Syp, …), strengths (`500mg`, `250 mg`) and spoon doses (`2 tsp BD`). `SOS` / `PRN` lines are treated as as-needed and get no fixed timetable.
- **Paste import with preview** — paste a whole prescription, one medicine per line, check what was understood (including warnings), then save.
- **Manual add** — name, strength, schedule, duration and food timing through a simple form.
- **Schedule generator** — from the course start date it builds dated dose slots, total doses, end date and remaining doses. Three-part patterns map to morning / afternoon / evening; four-part patterns add night.
- **Today screen** — today's doses grouped by part of day, tick each dose taken, with an adherence ring for today and an overall percentage so far (future doses never count against you).
- **Configurable dose times** — defaults are 8:00 AM, 2:00 PM, 8:00 PM and 10:00 PM; change them to match your routine.
- **English / Urdu toggle** — main UI strings in both languages, Urdu in full RTL. Medicine names always stay exactly as you typed them.
- **Course summary for the doctor (v0.2.0)** — from the Medicines tab, one tap builds a plain text summary of every medicine: the original prescription line, schedule with clock times, food timing, start and end dates, doses ticked so far with a percentage, and doses remaining. Copy it and show or send it at a follow up visit. Future or unknown ticks never inflate the count, a medicine with no written duration shows no end date, and an unrecognised line is kept exactly as written. Available in English and Urdu, following the app language.
- **Family profiles (v0.3.0)**: one phone can keep a parent's and a child's medicines separate. Add a named profile from the bar at the top, switch between profiles with one tap, and the today doses, adherence, medicines list and course summary all show only that person's medicines. New medicines are saved to the profile you are viewing, and the Add tab says who you are adding for. Medicines saved before profiles existed stay in the default "Me" profile, so nothing is lost on upgrade. A profile you added can be deleted with its medicines and ticks after a confirmation; the default profile cannot be deleted.
- **Last 7 days history (v0.4.0)**: the Today tab shows each of the last seven days with how many scheduled doses were ticked and how many were not ticked, with a small progress bar per day, for the profile you are viewing. It only reports your ticks: a dose with no tick is never called missed, because the app cannot know whether it was taken without being ticked. Days before a course starts or after it ends show no scheduled doses.
- **Medicine stock and refill tracking (v0.5.0)**: on the Medicines tab, record how many units of a medicine you have on hand (halves like 10.5 are accepted). From that number and the schedule you entered, the card shows about how many whole days the stock covers, around which date it runs out, a low stock warning at three days or less, an out of stock warning at zero, and, when the course duration is known, about how many more units are needed to finish the course. It is based only on the number you recorded: the app never counts your tablets for you, so update the number when you buy more. Removing the record, deleting the medicine, or deleting its profile also removes the stock record.
- **As needed (SOS / PRN) log (v0.6.0)**: a medicine written SOS or PRN has no fixed timetable, so its card lets you record when you took it, with an optional note in your own words. The card shows how many doses you recorded today and in the last 7 days, when the last one was recorded, and your recent records, each deletable. The course summary reports the same counts and last recorded dose for your doctor. It only records what you enter: it never says whether or how often to take it. Deleting the medicine or its profile also removes its records.
- **Offline and private** — medicines, family profiles, the taken-dose log, recorded medicine stock, as-needed records, dose times and language are stored only on your device with SharedPreferences. No account, no cloud, no tracking.

## How a line becomes a timetable

| You type | DawaiAI understands |
|---|---|
| `Tab Paracetamol 500mg 1-0-1 for 5 days` | Morning + evening, 5 days, 10 doses |
| `Cap Amoxicillin 250 mg 1-1-1 x 7 days after food` | Morning + afternoon + evening, after food, 7 days |
| `Syp Cough Relief 2 tsp BD for 5 days` | 2 tsp, morning + evening, 5 days |
| `Tab Cetirizine 10mg 0-0-1 for 10 days` | Evening only, 10 days |
| `Tab Something take as directed` | Not recognised — kept verbatim with a warning, no timetable |

(Examples above illustrate the shorthand only; they are not medical guidance.)

## Run it

```bash
flutter pub get
flutter run            # Android or a connected device
flutter run -d chrome  # Web
```

Verify:

```bash
flutter analyze
flutter test
flutter build web
```

## Project structure

```
lib/
  main.dart                          UI: Today, Medicines, Add
  models/medicine.dart               Medicine, DoseSlot, FoodTiming
  models/profile.dart                FamilyProfile, default profile id
  services/prescription_parser.dart  Rule-based line parser (pure Dart)
  services/schedule_generator.dart   Dated doses, totals, adherence
  services/course_summary.dart       Plain text summary for follow up visits
  services/dose_history.dart         Last 7 days ticked / not ticked counts
  services/stock_tracker.dart        Recorded stock, days left, shortfall
  services/as_needed_log.dart        SOS / PRN recorded doses and counts
  services/medicine_repository.dart  SharedPreferences persistence
  l10n/strings.dart                  English / Urdu strings
test/
  prescription_parser_test.dart
  schedule_generator_test.dart
  course_summary_test.dart
  dose_history_test.dart
  stock_tracker_test.dart
  as_needed_log_test.dart
  family_profiles_test.dart
  medicine_repository_test.dart
  widget_test.dart
```

## Roadmap (not in v0.6.0)

- Prescription photo OCR, so lines do not have to be typed — only once it can be done without silently misreading a dose.
- Dose reminder notifications.

## Version

v0.6.0: as needed (SOS / PRN) log. Record when an as-needed dose was taken with an optional note, see today and last 7 days counts and recent records on the medicine card, and the same counts in the course summary. It only records what you enter and never advises whether or how often to take it.

v0.5.0: medicine stock and refill tracking. Record how many units you have on hand for a medicine and the Medicines tab shows about how many whole days they cover at the entered schedule, around which date they run out, low and out of stock warnings, and how many more units a known course still needs. Based only on the number you recorded; update it when you buy more.

v0.4.0: last 7 days history. The Today tab shows ticked and not ticked counts for each of the last seven days for the active profile, honestly reporting ticks only and never calling an unticked dose missed.

v0.3.0: family profiles. Named profiles keep each person's medicines, today ticks, adherence and course summary separate on one phone, existing medicines stay in the default profile, and the summary names the profile it belongs to.

v0.2.0 — exportable course summary for doctor follow up visits: plain text, copyable, English/Urdu, with honest taken and remaining counts.

v0.1.0 — first release: parser, timetable, today tracking with adherence, English/Urdu, offline storage, custom launcher icon.

Built with Flutter by Malik Ali Raza.
