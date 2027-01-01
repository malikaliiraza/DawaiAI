import 'package:dawai_ai/main.dart';
import 'package:dawai_ai/models/profile.dart';
import 'package:dawai_ai/services/medicine_repository.dart';
import 'package:dawai_ai/services/prescription_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows disclaimer, today tab and empty state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('DawaiAI'), findsOneWidget);
    expect(
      find.textContaining('only organises what you typed'),
      findsOneWidget,
    );
    expect(find.textContaining('No doses scheduled'), findsOneWidget);
    expect(find.text('Today'), findsWidgets);
    expect(find.text('Medicines'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
  });

  testWidgets("today's doses appear and can be ticked taken", (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    const parser = PrescriptionParser();
    final medicine = parser.parseLine(
      'Tab Paracetamol 500mg 1-0-1 for 5 days after food',
      startDate: DateTime.now(),
      id: 'para',
    );
    await repository.saveMedicines([medicine]);
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Tab Paracetamol 500mg'), findsNWidgets(2));
    expect(find.text('Taken today: 0 / 2'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('Taken today: 1 / 2'), findsOneWidget);
    expect(repository.loadTaken(), hasLength(1));
  });

  testWidgets('Urdu toggle switches the UI to RTL Urdu', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('اردو'));
    await tester.pumpAndSettle();

    expect(find.text('آج'), findsWidgets);
    expect(find.textContaining('صرف وہی ترتیب دیتا ہے'), findsOneWidget);
    final directions = tester
        .widgetList<Directionality>(find.byType(Directionality))
        .map((d) => d.textDirection);
    expect(directions, contains(TextDirection.rtl));
  });

  testWidgets('paste import previews then saves a timetable', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).first,
      'Tab Paracetamol 500mg 1-0-1 for 5 days',
    );
    await tester.tap(find.text('Check lines'));
    await tester.pumpAndSettle();
    expect(find.text('What DawaiAI understood'), findsOneWidget);
    expect(find.textContaining('1-0-1'), findsWidgets);

    await tester.tap(find.text('Save to my medicines'));
    await tester.pumpAndSettle();
    expect(repository.loadMedicines(), hasLength(1));
    expect(find.text('Tab Paracetamol 500mg'), findsWidgets);
  });

  testWidgets('course summary opens from the Medicines tab', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    const parser = PrescriptionParser();
    final medicine = parser.parseLine(
      'Tab Paracetamol 500mg 1-0-1 for 5 days after food',
      startDate: DateTime.now(),
      id: 'para',
    );
    await repository.saveMedicines([medicine]);
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Medicines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Course summary for doctor'));
    await tester.pumpAndSettle();

    expect(find.textContaining('DawaiAI course summary'), findsOneWidget);
    expect(
      find.textContaining('Doses taken so far: 0 / 2 (0%)'),
      findsOneWidget,
    );
    expect(find.text('Copy summary'), findsOneWidget);
  });

  testWidgets('family profiles keep medicines separate', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    const parser = PrescriptionParser();
    final mine = parser.parseLine(
      'Tab Paracetamol 500mg 1-0-1 for 5 days',
      startDate: DateTime.now(),
      id: 'para',
    );
    final ammis = parser
        .parseLine(
          'Tab Cetirizine 10mg 0-0-1 for 10 days',
          startDate: DateTime.now(),
          id: 'cet',
        )
        .copyWith(profileId: 'ammi');
    await repository.saveProfiles(const [
      FamilyProfile(id: defaultProfileId, name: ''),
      FamilyProfile(id: 'ammi', name: 'Ammi'),
    ]);
    await repository.saveMedicines([mine, ammis]);
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Me'), findsOneWidget);
    expect(find.text('Tab Paracetamol 500mg'), findsWidgets);
    expect(find.text('Tab Cetirizine 10mg'), findsNothing);
    expect(find.text('Taken today: 0 / 2'), findsOneWidget);

    await tester.tap(find.text('Ammi'));
    await tester.pumpAndSettle();

    expect(find.text('Tab Cetirizine 10mg'), findsOneWidget);
    expect(find.text('Tab Paracetamol 500mg'), findsNothing);
    expect(find.text('Taken today: 0 / 1'), findsOneWidget);
    expect(repository.loadActiveProfileId(), 'ammi');
  });

  testWidgets('adding a profile switches to it for new medicines', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Ali');
    await tester.tap(find.text('Add profile').last);
    await tester.pumpAndSettle();

    expect(find.text('Ali'), findsOneWidget);
    expect(repository.loadProfiles().map((p) => p.name), contains('Ali'));

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Adding for Ali'), findsOneWidget);
  });

  testWidgets('last 7 days history shows ticked and not ticked counts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    const parser = PrescriptionParser();
    final medicine = parser.parseLine(
      'Tab Paracetamol 500mg 1-0-1 for 10 days',
      startDate: DateTime.now().subtract(const Duration(days: 3)),
      id: 'para',
    );
    await repository.saveMedicines([medicine]);
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Last 7 days'), findsOneWidget);
    expect(
      find.textContaining('does not prove it was not taken'),
      findsOneWidget,
    );
    expect(find.text('0 of 2 ticked, 2 not ticked'), findsWidgets);
    expect(find.text('No doses scheduled that day.'), findsWidgets);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 ticked, 1 not ticked'), findsOneWidget);
  });

  testWidgets('recording stock shows days left, low warning and shortfall', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    const parser = PrescriptionParser();
    final medicine = parser.parseLine(
      'Tab Paracetamol 500mg 1-0-1 for 5 days',
      startDate: DateTime.now(),
      id: 'para',
    );
    await repository.saveMedicines([medicine]);
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Medicines'));
    await tester.pumpAndSettle();
    expect(find.text('Record stock'), findsOneWidget);

    await tester.tap(find.text('Record stock'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '6',
    );
    await tester.tap(find.text('Save stock'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Recorded stock: 6'), findsOneWidget);
    expect(
      find.textContaining('About 3 full days left at this schedule'),
      findsOneWidget,
    );
    expect(find.textContaining('Low stock'), findsOneWidget);
    expect(
      find.textContaining('About 4 more needed to finish this course'),
      findsOneWidget,
    );
    expect(find.text('Update stock'), findsOneWidget);
    expect(repository.loadStock()['para']!.unitsOnHand, 6);
  });

  testWidgets('as-needed medicine can record a dose with a note', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repository = await MedicineRepository.load();
    const parser = PrescriptionParser();
    final medicine = parser.parseLine(
      'Tab Paracetamol 500mg SOS',
      startDate: DateTime.now(),
      id: 'sos',
    );
    await repository.saveMedicines([medicine]);
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(DawaiApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Medicines'));
    await tester.pumpAndSettle();
    expect(find.text('As needed (SOS / PRN) log'), findsOneWidget);
    expect(find.text('No doses recorded yet.'), findsOneWidget);
    expect(
      find.textContaining('does not say whether or how often'),
      findsOneWidget,
    );

    await tester.tap(find.text('Record taken now'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'pain',
    );
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();

    expect(find.text('Recorded today: 1. Last 7 days: 1.'), findsOneWidget);
    expect(find.textContaining('Last recorded:'), findsOneWidget);
    expect(find.textContaining(': pain'), findsOneWidget);
    expect(repository.loadAsNeeded(), hasLength(1));
    expect(repository.loadAsNeeded().single.note, 'pain');

    await tester.tap(find.byTooltip('Delete this record'));
    await tester.pumpAndSettle();
    expect(find.text('No doses recorded yet.'), findsOneWidget);
    expect(repository.loadAsNeeded(), isEmpty);
  });
}
