/// DawaiAI v0.6.0 — a Pakistan-first, Urdu-friendly, offline prescription
/// organiser.
///
/// Honest scope: there is no OCR, no AI model, and no medical advice in
/// this app. The user types prescription lines exactly as the doctor
/// wrote them; a rule-based parser turns recognised schedule shorthand
/// (1-0-1, BD, TDS, ...) into a daily timetable, and anything it cannot
/// recognise is kept verbatim with a warning.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n/strings.dart';
import 'models/medicine.dart';
import 'models/profile.dart';
import 'services/as_needed_log.dart';
import 'services/course_summary.dart';
import 'services/dose_history.dart';
import 'services/medicine_repository.dart';
import 'services/prescription_parser.dart';
import 'services/schedule_generator.dart';
import 'services/stock_tracker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = await MedicineRepository.load();
  runApp(DawaiApp(repository: repository));
}

const _teal = Color(0xFF0B6E63);
const _deepTeal = Color(0xFF07473F);
const _cream = Color(0xFFFFFBF2);
const _amber = Color(0xFFE8A33D);

class DawaiApp extends StatefulWidget {
  const DawaiApp({super.key, required this.repository});
  final MedicineRepository repository;
  @override
  State<DawaiApp> createState() => _DawaiAppState();
}

class _DawaiAppState extends State<DawaiApp> {
  late String _language = widget.repository.loadLanguage();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(_language);
    return MaterialApp(
      title: 'DawaiAI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _teal, surface: _cream),
        scaffoldBackgroundColor: _cream,
        appBarTheme: const AppBarTheme(
          backgroundColor: _deepTeal,
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE3DCCB)),
          ),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: strings.isUrdu ? TextDirection.rtl : TextDirection.ltr,
        child: child!,
      ),
      home: HomeScreen(
        repository: widget.repository,
        strings: strings,
        onToggleLanguage: () async {
          final next = _language == 'ur' ? 'en' : 'ur';
          await widget.repository.saveLanguage(next);
          if (mounted) setState(() => _language = next);
        },
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.strings,
    required this.onToggleLanguage,
  });
  final MedicineRepository repository;
  final AppStrings strings;
  final VoidCallback onToggleLanguage;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _parser = PrescriptionParser();
  static const _schedule = ScheduleGenerator();
  static const _history = DoseHistory();
  static const _stockTracker = StockTracker();
  static const _asNeededLog = AsNeededLog();

  late List<Medicine> _medicines = widget.repository.loadMedicines();
  late List<FamilyProfile> _profiles = widget.repository.loadProfiles();
  late String _activeProfileId = _initialProfileId();

  String _initialProfileId() {
    final saved = widget.repository.loadActiveProfileId();
    return _profiles.any((profile) => profile.id == saved)
        ? saved
        : defaultProfileId;
  }

  FamilyProfile get _activeProfile => _profiles.firstWhere(
    (profile) => profile.id == _activeProfileId,
    orElse: () => _profiles.first,
  );

  String _profileLabel(FamilyProfile profile) =>
      profile.isDefault && profile.name.isEmpty ? s.myProfile : profile.name;

  /// Only the active profile's medicines. Today, adherence, the
  /// medicines list and the course summary all read this, so one
  /// person's doses never mix with another's.
  List<Medicine> get _profileMedicines =>
      _medicines.where((m) => m.profileId == _activeProfileId).toList();
  late final Set<String> _taken = widget.repository.loadTaken();
  late final Map<String, StockRecord> _stock = widget.repository.loadStock();
  late List<AsNeededEntry> _asNeeded = widget.repository.loadAsNeeded();
  late DoseTimeConfig _doseTimes = widget.repository.loadDoseTimes();
  int _tab = 0;

  AppStrings get s => widget.strings;
  DateTime get _today => dateOnly(DateTime.now());

  Future<void> _persistMedicines() =>
      widget.repository.saveMedicines(_medicines);

  Future<void> _toggleTaken(DoseInstance dose, bool taken) async {
    setState(() {
      if (taken) {
        _taken.add(dose.takenKey);
      } else {
        _taken.remove(dose.takenKey);
      }
    });
    await widget.repository.saveTaken(_taken);
  }

  Future<void> _deleteMedicine(Medicine medicine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(medicine.displayName),
        content: Text(s.deleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _medicines.removeWhere((m) => m.id == medicine.id);
      _taken.removeWhere((key) => key.startsWith('${medicine.id}|'));
      _stock.remove(medicine.id);
      _asNeeded.removeWhere((e) => e.medicineId == medicine.id);
    });
    await _persistMedicines();
    await widget.repository.saveTaken(_taken);
    await widget.repository.saveStock(_stock);
    await widget.repository.saveAsNeeded(_asNeeded);
  }

  Future<void> _switchProfile(FamilyProfile profile) async {
    setState(() => _activeProfileId = profile.id);
    await widget.repository.saveActiveProfileId(profile.id);
  }

  Future<void> _addProfile() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.addProfile),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: s.profileName),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(s.addProfile),
          ),
        ],
      ),
    );
    final trimmed = name?.trim() ?? '';
    if (!mounted || trimmed.isEmpty) {
      if (mounted && name != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.profileNameFirst)));
      }
      return;
    }
    final exists = _profiles.any(
      (profile) =>
          _profileLabel(profile).toLowerCase() == trimmed.toLowerCase(),
    );
    if (exists) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.profileExists)));
      return;
    }
    final profile = FamilyProfile(
      id: 'profile-${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
    );
    setState(() {
      _profiles = [..._profiles, profile];
      _activeProfileId = profile.id;
    });
    await widget.repository.saveProfiles(_profiles);
    await widget.repository.saveActiveProfileId(profile.id);
  }

  Future<void> _deleteProfile(FamilyProfile profile) async {
    if (profile.isDefault) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.deleteProfile),
        content: Text(s.deleteProfileConfirm(_profileLabel(profile))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final removedIds = _medicines
        .where((m) => m.profileId == profile.id)
        .map((m) => m.id)
        .toSet();
    setState(() {
      _profiles.removeWhere((p) => p.id == profile.id);
      _medicines.removeWhere((m) => m.profileId == profile.id);
      _taken.removeWhere((key) => removedIds.contains(key.split('|').first));
      _stock.removeWhere((id, _) => removedIds.contains(id));
      _asNeeded.removeWhere((e) => removedIds.contains(e.medicineId));
      if (_activeProfileId == profile.id) {
        _activeProfileId = defaultProfileId;
      }
    });
    await widget.repository.saveProfiles(_profiles);
    await widget.repository.saveActiveProfileId(_activeProfileId);
    await _persistMedicines();
    await widget.repository.saveTaken(_taken);
    await widget.repository.saveStock(_stock);
    await widget.repository.saveAsNeeded(_asNeeded);
  }

  Future<void> _recordStock(Medicine medicine) async {
    final existing = _stock[medicine.id];
    final controller = TextEditingController(
      text: existing == null ? '' : formatUnits(existing.unitsOnHand),
    );
    String? error;
    final units = await showDialog<num>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(s.stockTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(medicine.displayName),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: s.stockUnitsLabel,
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () {
                final parsed = num.tryParse(controller.text.trim());
                if (parsed == null || !parsed.isFinite || parsed < 0) {
                  setDialogState(() => error = s.stockInvalid);
                  return;
                }
                Navigator.pop(context, parsed);
              },
              child: Text(s.saveStock),
            ),
          ],
        ),
      ),
    );
    if (units == null || !mounted) return;
    setState(() {
      _stock[medicine.id] = StockRecord(
        medicineId: medicine.id,
        unitsOnHand: units,
        updatedOn: _today,
      );
    });
    await widget.repository.saveStock(_stock);
  }

  Future<void> _clearStock(Medicine medicine) async {
    setState(() => _stock.remove(medicine.id));
    await widget.repository.saveStock(_stock);
  }

  Widget _stockSection(Medicine medicine) {
    final record = _stock[medicine.id];
    final status = _stockTracker.status(
      medicine: medicine,
      record: record,
      today: _today,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F2EF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined, color: _teal, size: 18),
              const SizedBox(width: 8),
              Text(
                s.stockTitle,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: _deepTeal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (record == null) ...[
            Text(s.stockEmptyHint, style: const TextStyle(height: 1.45)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _recordStock(medicine),
              icon: const Icon(Icons.add_box_outlined),
              label: Text(s.recordStock),
            ),
          ] else ...[
            Text(
              '${s.stockOnHand(formatUnits(record.unitsOnHand))} · '
              '${s.stockRecordedOn(_formatDate(record.updatedOn))}',
              style: const TextStyle(height: 1.45),
            ),
            const SizedBox(height: 4),
            Text(
              status.daysLeft == null
                  ? s.stockUnknownDays
                  : s.stockDaysLeft(
                      status.daysLeft!,
                      _formatDate(status.runOutDate!),
                    ),
              style: const TextStyle(height: 1.45),
            ),
            if (status.shortfall != null && status.shortfall! > 0) ...[
              const SizedBox(height: 4),
              Text(
                s.stockShortfall(formatUnits(status.shortfall!)),
                style: const TextStyle(height: 1.45),
              ),
            ],
            if (status.level == StockLevel.low) ...[
              const SizedBox(height: 8),
              _warningBox(s.stockLow),
            ],
            if (status.level == StockLevel.outOfStock) ...[
              const SizedBox(height: 8),
              _warningBox(s.stockOut, danger: true),
            ],
            const SizedBox(height: 6),
            Text(
              s.stockHint,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black54,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _recordStock(medicine),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(s.updateStock),
                ),
                TextButton.icon(
                  onPressed: () => _clearStock(medicine),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(s.removeStock),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _recordAsNeeded(Medicine medicine) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.asNeededTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(medicine.displayName),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(labelText: s.asNeededNoteLabel),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(s.saveRecord),
          ),
        ],
      ),
    );
    if (note == null || !mounted) return;
    final now = DateTime.now();
    setState(() {
      _asNeeded = [
        ..._asNeeded,
        AsNeededEntry(
          id: 'asneeded-${now.microsecondsSinceEpoch}',
          medicineId: medicine.id,
          takenAt: now,
          note: note,
        ),
      ];
    });
    await widget.repository.saveAsNeeded(_asNeeded);
  }

  Future<void> _deleteAsNeeded(AsNeededEntry entry) async {
    setState(() => _asNeeded.removeWhere((e) => e.id == entry.id));
    await widget.repository.saveAsNeeded(_asNeeded);
  }

  String _formatDateTime(DateTime when) {
    final hour = when.hour % 12 == 0 ? 12 : when.hour % 12;
    final minute = when.minute.toString().padLeft(2, '0');
    final period = when.hour < 12 ? 'AM' : 'PM';
    return '${_formatDate(when)}, $hour:$minute $period';
  }

  Widget _asNeededSection(Medicine medicine) {
    final entries = _asNeededLog.entriesFor(_asNeeded, medicine.id);
    final last = entries.isEmpty ? null : entries.first;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3DC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_outlined, color: _teal, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.asNeededTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _deepTeal,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (entries.isEmpty)
            Text(s.asNeededEmpty, style: const TextStyle(height: 1.45))
          else ...[
            Text(
              s.asNeededCounts(
                _asNeededLog.countOn(_asNeeded, medicine.id, _today),
                _asNeededLog.countLastSevenDays(_asNeeded, medicine.id, _today),
              ),
              style: const TextStyle(height: 1.45),
            ),
            if (last != null) ...[
              const SizedBox(height: 4),
              Text(
                s.asNeededLast(_formatDateTime(last.takenAt)),
                style: const TextStyle(height: 1.45),
              ),
            ],
            for (final entry in entries.take(7))
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        entry.note.isEmpty
                            ? _formatDateTime(entry.takenAt)
                            : '${_formatDateTime(entry.takenAt)}: '
                                  '${entry.note}',
                        style: const TextStyle(height: 1.4),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: s.deleteRecord,
                    onPressed: () => _deleteAsNeeded(entry),
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 6),
          Text(
            s.asNeededHint,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _recordAsNeeded(medicine),
            icon: const Icon(Icons.add_circle_outline),
            label: Text(s.recordTakenNow),
          ),
        ],
      ),
    );
  }

  Future<void> _editDoseTimes() async {
    var config = _doseTimes;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.doseTimes, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(s.doseTimesHint),
              const SizedBox(height: 12),
              for (final slot in DoseSlot.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_slotIcon(slot), color: _teal),
                  title: Text(s.isUrdu ? slot.urduLabel : slot.label),
                  trailing: TextButton(
                    onPressed: () async {
                      final minutes = config.minutesFor(slot);
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(
                          hour: minutes ~/ 60,
                          minute: minutes % 60,
                        ),
                      );
                      if (picked == null) return;
                      config = config.copyWithSlot(
                        slot,
                        picked.hour * 60 + picked.minute,
                      );
                      setSheetState(() {});
                      await widget.repository.saveDoseTimes(config);
                      if (mounted) setState(() => _doseTimes = config);
                    },
                    child: Text(config.labelFor(slot)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCourseSummary() async {
    final summary = const CourseSummary().build(
      medicines: _profileMedicines,
      taken: _taken,
      doseTimes: _doseTimes,
      today: _today,
      urdu: s.isUrdu,
      profileName: _profileLabel(_activeProfile),
      asNeeded: _asNeeded,
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.courseSummary,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(s.courseSummaryHint),
              const SizedBox(height: 12),
              Flexible(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE3DCCB)),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      summary,
                      style: const TextStyle(height: 1.5, fontSize: 14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await Clipboard.setData(ClipboardData(text: summary));
                        if (!context.mounted) return;
                        Navigator.pop(context);
                        messenger.showSnackBar(
                          SnackBar(content: Text(s.summaryCopied)),
                        );
                      },
                      style: FilledButton.styleFrom(backgroundColor: _teal),
                      icon: const Icon(Icons.copy_outlined),
                      label: Text(s.copySummary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(s.close),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'DawaiAI',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
            ),
            Text(
              s.tagline,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: widget.onToggleLanguage,
            child: Text(
              s.isUrdu ? 'English' : 'اردو',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: s.doseTimes,
            onPressed: _editDoseTimes,
            icon: const Icon(Icons.schedule),
          ),
        ],
      ),
      body: Column(
        children: [
          _profileBar(),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _todayTab(),
                _medicinesTab(),
                _AddTab(
                  strings: s,
                  parser: _parser,
                  profileName: _profileLabel(_activeProfile),
                  onSave: (added) async {
                    final messenger = ScaffoldMessenger.of(context);
                    final scoped = [
                      for (final medicine in added)
                        medicine.copyWith(profileId: _activeProfileId),
                    ];
                    setState(() => _medicines = [..._medicines, ...scoped]);
                    await _persistMedicines();
                    if (!mounted) return;
                    setState(() => _tab = 0);
                    messenger.showSnackBar(SnackBar(content: Text(s.saved)));
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.today_outlined),
            selectedIcon: const Icon(Icons.today),
            label: s.today,
          ),
          NavigationDestination(
            icon: const Icon(Icons.medication_outlined),
            selectedIcon: const Icon(Icons.medication),
            label: s.medicines,
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_circle_outline),
            selectedIcon: const Icon(Icons.add_circle),
            label: s.add,
          ),
        ],
      ),
    );
  }

  Widget _profileBar() {
    return Material(
      color: const Color(0xFFE6F2EF),
      child: SizedBox(
        height: 56,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          children: [
            const Icon(Icons.family_restroom_outlined, color: _deepTeal),
            const SizedBox(width: 8),
            for (final profile in _profiles) ...[
              ChoiceChip(
                label: Text(_profileLabel(profile)),
                selected: profile.id == _activeProfileId,
                onSelected: (_) => _switchProfile(profile),
              ),
              if (!profile.isDefault && profile.id == _activeProfileId)
                IconButton(
                  tooltip: s.deleteProfile,
                  onPressed: () => _deleteProfile(profile),
                  icon: const Icon(Icons.delete_outline, size: 20),
                ),
              const SizedBox(width: 8),
            ],
            ActionChip(
              avatar: const Icon(Icons.person_add_alt_outlined, size: 18),
              label: Text(s.addProfile),
              onPressed: _addProfile,
            ),
          ],
        ),
      ),
    );
  }

  Widget _disclaimerCard() => Card(
    color: const Color(0xFFFFF3DC),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.health_and_safety_outlined, color: _amber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              s.disclaimer,
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _todayTab() {
    final doses = <DoseInstance>[
      for (final medicine in _profileMedicines)
        ..._schedule.dosesForDay(medicine, _today),
    ]..sort((a, b) => a.slot.index.compareTo(b.slot.index));
    final takenToday = doses.where((d) => _taken.contains(d.takenKey)).length;
    final todayAdherence = _schedule.adherence(
      scheduled: doses.length,
      taken: takenToday,
    );
    final scheduledSoFar = _schedule.scheduledUpTo(_profileMedicines, _today);
    final profileIds = _profileMedicines.map((m) => m.id).toSet();
    final takenSoFar = _taken.where((key) {
      final parts = key.split('|');
      if (parts.length != 3 || !profileIds.contains(parts[0])) return false;
      final date = DateTime.tryParse(parts[1]);
      return date != null && !dateOnly(date).isAfter(_today);
    }).length;
    final overallAdherence = _schedule.adherence(
      scheduled: scheduledSoFar,
      taken: takenSoFar,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _disclaimerCard(),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _adherenceRing(todayAdherence),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s.adherenceToday}: $takenToday / ${doses.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        overallAdherence == null
                            ? '${s.adherenceOverall}: —'
                            : '${s.adherenceOverall}: '
                                  '${(overallAdherence * 100).round()}% '
                                  '($takenSoFar / $scheduledSoFar)',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(_today),
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          s.todaysDoses,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (doses.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(s.noDosesToday, style: const TextStyle(height: 1.5)),
            ),
          ),
        for (final slot in DoseSlot.values)
          if (doses.any((d) => d.slot == slot)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: Row(
                children: [
                  Icon(_slotIcon(slot), color: _teal, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '${s.isUrdu ? slot.urduLabel : slot.label} · '
                    '${_doseTimes.labelFor(slot)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _deepTeal,
                    ),
                  ),
                ],
              ),
            ),
            for (final dose in doses.where((d) => d.slot == slot))
              Card(
                child: CheckboxListTile(
                  value: _taken.contains(dose.takenKey),
                  onChanged: (value) => _toggleTaken(dose, value ?? false),
                  title: Text(
                    dose.medicine.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [
                      dose.quantityLabel,
                      if (dose.medicine.foodTiming.label.isNotEmpty)
                        s.isUrdu
                            ? dose.medicine.foodTiming.urduLabel
                            : dose.medicine.foodTiming.label,
                    ].join(' · '),
                  ),
                  secondary: Text(
                    s.taken,
                    style: const TextStyle(color: Colors.black54),
                  ),
                ),
              ),
          ],
        const SizedBox(height: 24),
        Text(
          s.lastSevenDays,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        _historyCard(),
      ],
    );
  }

  Widget _historyCard() {
    final days = _history.lastDays(
      medicines: _profileMedicines,
      takenKeys: _taken,
      today: _today,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.historyHint, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 12),
            for (var i = 0; i < days.length; i++) ...[
              if (i > 0) const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatDate(days[i].date),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    days[i].scheduled == 0
                        ? s.noDosesThatDay
                        : s.historyLine(
                            days[i].taken,
                            days[i].scheduled,
                            days[i].notTicked,
                          ),
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
              if (days[i].scheduled > 0) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: days[i].fraction ?? 0,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                  backgroundColor: const Color(0xFFE3DCCB),
                  color: _teal,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _adherenceRing(double? fraction) {
    final percent = fraction == null ? '—' : '${(fraction * 100).round()}%';
    return SizedBox(
      width: 76,
      height: 76,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 76,
            height: 76,
            child: CircularProgressIndicator(
              value: fraction ?? 0,
              strokeWidth: 8,
              backgroundColor: const Color(0xFFE3DCCB),
              color: _teal,
            ),
          ),
          Text(
            percent,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: _deepTeal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _medicinesTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _disclaimerCard(),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _showCourseSummary,
          style: FilledButton.styleFrom(backgroundColor: _teal),
          icon: const Icon(Icons.summarize_outlined),
          label: Text(s.courseSummary),
        ),
        const SizedBox(height: 16),
        if (_profileMedicines.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(s.noMedicines),
            ),
          ),
        for (final medicine in _profileMedicines)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.medication, color: _teal),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          medicine.displayName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: s.delete,
                        onPressed: () => _deleteMedicine(medicine),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  if (medicine.originalLine.isNotEmpty)
                    Text(
                      '"${medicine.originalLine}"',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  const SizedBox(height: 8),
                  if (!medicine.parsed)
                    _warningBox(s.notRecognised)
                  else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _chip(Icons.schedule, medicine.frequencyLabel),
                        for (final slot in medicine.slots)
                          _chip(
                            _slotIcon(slot),
                            '${s.isUrdu ? slot.urduLabel : slot.label} '
                            '${_doseTimes.labelFor(slot)}',
                          ),
                        if (medicine.foodTiming.label.isNotEmpty)
                          _chip(
                            Icons.restaurant_outlined,
                            s.isUrdu
                                ? medicine.foodTiming.urduLabel
                                : medicine.foodTiming.label,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      [
                        '${s.startsOn}: ${_formatDate(medicine.startDate)}',
                        if (_schedule.endDate(medicine) != null)
                          '${s.endsOn}: '
                              '${_formatDate(_schedule.endDate(medicine)!)}'
                        else
                          s.noEndDate,
                        if (_schedule.totalDoses(medicine) != null)
                          '${s.totalDoses}: ${_schedule.totalDoses(medicine)}',
                        if (_schedule.remainingDoses(medicine, _today) != null)
                          '${s.remaining}: '
                              '${_schedule.remainingDoses(medicine, _today)}',
                      ].join('\n'),
                      style: const TextStyle(height: 1.5),
                    ),
                  ],
                  if (medicine.parsed) ...[
                    const SizedBox(height: 12),
                    _stockSection(medicine),
                  ],
                  if (_asNeededLog.isAsNeeded(medicine)) ...[
                    const SizedBox(height: 12),
                    _asNeededSection(medicine),
                  ],
                  for (final warning in medicine.warnings)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _warningBox(warning),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _chip(IconData icon, String label) => Chip(
    avatar: Icon(icon, size: 16, color: _deepTeal),
    label: Text(label),
    backgroundColor: const Color(0xFFE6F2EF),
    side: BorderSide.none,
  );

  Widget _warningBox(String text, {bool danger = false}) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: danger ? const Color(0xFFFDECEA) : const Color(0xFFFFF3DC),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          danger ? Icons.error_outline : Icons.warning_amber_outlined,
          color: danger ? const Color(0xFFB3261E) : _amber,
          size: 18,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );
}

IconData _slotIcon(DoseSlot slot) => switch (slot) {
  DoseSlot.morning => Icons.wb_sunny_outlined,
  DoseSlot.afternoon => Icons.light_mode_outlined,
  DoseSlot.evening => Icons.wb_twilight_outlined,
  DoseSlot.night => Icons.nightlight_outlined,
};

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

class _AddTab extends StatefulWidget {
  const _AddTab({
    required this.strings,
    required this.parser,
    required this.onSave,
    required this.profileName,
  });
  final AppStrings strings;
  final String profileName;
  final PrescriptionParser parser;
  final Future<void> Function(List<Medicine> added) onSave;
  @override
  State<_AddTab> createState() => _AddTabState();
}

class _AddTabState extends State<_AddTab> {
  final _pasteController = TextEditingController();
  final _nameController = TextEditingController();
  final _strengthController = TextEditingController();
  final _durationController = TextEditingController(text: '7');

  DateTime _startDate = dateOnly(DateTime.now());
  List<Medicine>? _preview;
  String _manualSchedule = '1-0-1';
  FoodTiming _manualFood = FoodTiming.unspecified;

  AppStrings get s => widget.strings;

  @override
  void dispose() {
    _pasteController.dispose();
    _nameController.dispose();
    _strengthController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _startDate = dateOnly(picked);
        _preview = null;
      });
    }
  }

  void _checkLines() {
    if (_pasteController.text.trim().isEmpty) {
      _showMessage(s.pasteFirst);
      return;
    }
    setState(() {
      _preview = widget.parser.parseBlock(
        _pasteController.text,
        startDate: _startDate,
      );
    });
  }

  Future<void> _savePreview() async {
    final preview = _preview;
    if (preview == null) {
      _showMessage(s.checkFirst);
      return;
    }
    await widget.onSave(preview);
    _pasteController.clear();
    if (mounted) setState(() => _preview = null);
  }

  Future<void> _saveManual() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showMessage(s.enterNameFirst);
      return;
    }
    final days = int.tryParse(_durationController.text.trim());
    final strength = _strengthController.text.trim();
    final line = [
      name,
      if (strength.isNotEmpty) strength,
      _manualSchedule,
      if (days != null && days > 0) 'for $days days',
      if (_manualFood == FoodTiming.beforeFood) 'before food',
      if (_manualFood == FoodTiming.afterFood) 'after food',
      if (_manualFood == FoodTiming.withFood) 'with food',
    ].join(' ');
    final medicine = widget.parser.parseLine(line, startDate: _startDate);
    await widget.onSave([medicine]);
    _nameController.clear();
    _strengthController.clear();
  }

  InputDecoration _fieldDecoration(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
  );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Chip(
          avatar: const Icon(Icons.person_outline, size: 18),
          label: Text(s.addingFor(widget.profileName)),
        ),
        const SizedBox(height: 12),
        Text(
          s.pasteTitle,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _pasteController,
          minLines: 4,
          maxLines: 8,
          onChanged: (_) => setState(() => _preview = null),
          decoration: InputDecoration(
            hintText: s.pasteHint,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pickStartDate,
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text('${s.startDate}: ${_formatDate(_startDate)}'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _checkLines,
                child: Text(s.preview),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _savePreview,
                style: FilledButton.styleFrom(backgroundColor: _teal),
                child: Text(s.saveAll),
              ),
            ),
          ],
        ),
        if (_preview != null) ...[
          const SizedBox(height: 16),
          Text(
            s.previewTitle,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          for (final medicine in _preview!)
            Card(
              child: ListTile(
                leading: Icon(
                  medicine.parsed
                      ? Icons.check_circle_outline
                      : Icons.warning_amber_outlined,
                  color: medicine.parsed ? _teal : _amber,
                ),
                title: Text(medicine.displayName),
                subtitle: Text(
                  medicine.parsed
                      ? [
                          medicine.frequencyLabel,
                          if (medicine.durationDays != null)
                            '${medicine.durationDays} days',
                          if (medicine.foodTiming.label.isNotEmpty)
                            medicine.foodTiming.label,
                          ...medicine.warnings,
                        ].join(' · ')
                      : s.notRecognised,
                ),
              ),
            ),
        ],
        const SizedBox(height: 28),
        const Divider(),
        const SizedBox(height: 16),
        Text(
          s.manualTitle,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nameController,
          decoration: _fieldDecoration(s.medicineName),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _strengthController,
          decoration: _fieldDecoration(s.strength),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _manualSchedule,
          decoration: _fieldDecoration(s.schedule),
          items: const [
            DropdownMenuItem(value: 'OD', child: Text('OD — once daily')),
            DropdownMenuItem(
              value: '1-0-1',
              child: Text('1-0-1 — morning & evening'),
            ),
            DropdownMenuItem(value: 'BD', child: Text('BD — twice daily')),
            DropdownMenuItem(
              value: '1-1-1',
              child: Text('1-1-1 — three times daily'),
            ),
            DropdownMenuItem(
              value: 'TDS',
              child: Text('TDS — three times daily'),
            ),
            DropdownMenuItem(
              value: 'QDS',
              child: Text('QDS — four times daily'),
            ),
            DropdownMenuItem(
              value: '0-0-1',
              child: Text('0-0-1 — evening only'),
            ),
            DropdownMenuItem(value: 'HS', child: Text('HS — at bedtime')),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _manualSchedule = value);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _durationController,
                keyboardType: TextInputType.number,
                decoration: _fieldDecoration(s.durationDays),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<FoodTiming>(
                initialValue: _manualFood,
                decoration: _fieldDecoration(s.foodTiming),
                items: [
                  const DropdownMenuItem(
                    value: FoodTiming.unspecified,
                    child: Text('—'),
                  ),
                  for (final timing in [
                    FoodTiming.beforeFood,
                    FoodTiming.afterFood,
                    FoodTiming.withFood,
                  ])
                    DropdownMenuItem(
                      value: timing,
                      child: Text(s.isUrdu ? timing.urduLabel : timing.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _manualFood = value);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saveManual,
          style: FilledButton.styleFrom(backgroundColor: _teal),
          icon: const Icon(Icons.add),
          label: Text(s.addMedicine),
        ),
      ],
    );
  }
}
