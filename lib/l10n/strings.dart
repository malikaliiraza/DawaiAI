/// English / Urdu strings for the main UI. Medicine names always stay
/// exactly as the user typed them, in either language.
library;

class AppStrings {
  const AppStrings(this.language);

  /// `'en'` or `'ur'`.
  final String language;

  bool get isUrdu => language == 'ur';

  String _pick(String en, String ur) => isUrdu ? ur : en;

  String get appName => 'DawaiAI';
  String get tagline => _pick(
    'Your prescription, organised into a daily timetable.',
    'آپ کی پرچی، روزانہ کے ٹائم ٹیبل کی صورت میں۔',
  );

  String get disclaimer => _pick(
    'DawaiAI only organises what you typed from your prescription. '
        'It does not read photos, diagnose, or recommend any medicine '
        'or dose. Always follow your doctor or pharmacist — if '
        'anything here looks different from your prescription, the '
        'prescription wins.',
    'DawaiAI صرف وہی ترتیب دیتا ہے جو آپ نے اپنی پرچی سے لکھا۔ '
        'یہ تصویر نہیں پڑھتا، بیماری کی تشخیص نہیں کرتا اور کوئی دوا '
        'یا خوراک تجویز نہیں کرتا۔ ہمیشہ اپنے ڈاکٹر یا فارماسسٹ کی '
        'ہدایت پر عمل کریں — اگر یہاں کچھ پرچی سے مختلف لگے تو پرچی '
        'ہی درست ہے۔',
  );

  String get today => _pick('Today', 'آج');
  String get medicines => _pick('Medicines', 'دوائیاں');
  String get add => _pick('Add', 'شامل کریں');
  String get todaysDoses => _pick("Today's doses", 'آج کی خوراکیں');
  String get taken => _pick('Taken', 'لے لی');
  String get adherenceToday => _pick('Taken today', 'آج لی گئی');
  String get adherenceOverall => _pick('Overall so far', 'اب تک مجموعی');
  String get noDosesToday => _pick(
    'No doses scheduled for today. Add your prescription lines in '
        'the Add tab and they will appear here as a timetable.',
    'آج کے لیے کوئی خوراک مقرر نہیں۔ شامل کریں والے خانے میں پرچی '
        'کی سطریں لکھیں، وہ یہاں ٹائم ٹیبل بن کر آ جائیں گی۔',
  );
  String get noMedicines =>
      _pick('No medicines yet.', 'ابھی کوئی دوا شامل نہیں۔');
  String get pasteTitle => _pick(
    'Type or paste prescription lines',
    'پرچی کی سطریں لکھیں یا چسپاں کریں',
  );
  String get pasteHint => _pick(
    'One medicine per line, exactly as the doctor wrote it. '
        'For example:\nTab Paracetamol 500mg 1-0-1 for 5 days\n'
        'Cap Amoxicillin 250mg 1-1-1 x 7 days after food',
    'ہر سطر میں ایک دوا، بالکل جیسے ڈاکٹر نے لکھی۔ مثال:\n'
        'Tab Paracetamol 500mg 1-0-1 for 5 days\n'
        'Cap Amoxicillin 250mg 1-1-1 x 7 days after food',
  );
  String get startDate => _pick('Course starts', 'دوا شروع ہونے کی تاریخ');
  String get preview => _pick('Check lines', 'سطریں جانچیں');
  String get saveAll =>
      _pick('Save to my medicines', 'میری دوائیوں میں محفوظ کریں');
  String get previewTitle =>
      _pick('What DawaiAI understood', 'DawaiAI نے یہ سمجھا');
  String get notRecognised => _pick(
    'Schedule not recognised — kept exactly as written, no timetable.',
    'اوقات سمجھ نہیں آئے — جیسا لکھا تھا ویسا ہی رکھا، ٹائم ٹیبل نہیں بنا۔',
  );
  String get manualTitle =>
      _pick('Add one medicine by hand', 'ایک دوا خود شامل کریں');
  String get medicineName =>
      _pick('Medicine name (as written)', 'دوا کا نام (جیسا لکھا ہے)');
  String get strength =>
      _pick('Strength, e.g. 500mg (optional)', 'طاقت، مثلاً 500mg (اختیاری)');
  String get schedule => _pick('Schedule', 'اوقات');
  String get durationDays => _pick('For how many days?', 'کتنے دن کے لیے؟');
  String get foodTiming => _pick('Food timing', 'کھانے سے تعلق');
  String get addMedicine => _pick('Add medicine', 'دوا شامل کریں');
  String get delete => _pick('Delete', 'حذف کریں');
  String get cancel => _pick('Cancel', 'منسوخ');
  String get deleteConfirm => _pick(
    'Delete this medicine and its timetable?',
    'یہ دوا اور اس کا ٹائم ٹیبل حذف کر دیں؟',
  );
  String get doseTimes => _pick('Dose times', 'خوراک کے اوقات');
  String get doseTimesHint => _pick(
    'The clock time shown for each part of the day. Change them to '
        'match your own routine.',
    'دن کے ہر حصے کے لیے دکھایا جانے والا وقت۔ اپنے معمول کے مطابق '
        'بدل لیں۔',
  );
  String get totalDoses => _pick('Total doses', 'کل خوراکیں');
  String get remaining => _pick('Remaining from today', 'آج سے باقی');
  String get endsOn => _pick('Ends', 'ختم ہوگی');
  String get startsOn => _pick('Starts', 'شروع');
  String get noEndDate => _pick(
    'No duration written — no end date',
    'مدت نہیں لکھی — اختتامی تاریخ نہیں',
  );
  String get saved => _pick('Saved.', 'محفوظ ہو گئی۔');
  String get enterNameFirst => _pick(
    'Write the medicine name first, exactly as on the prescription.',
    'پہلے دوا کا نام لکھیں، بالکل جیسا پرچی پر ہے۔',
  );
  String get pasteFirst => _pick(
    'Type or paste at least one prescription line first.',
    'پہلے کم از کم ایک سطر لکھیں یا چسپاں کریں۔',
  );
  String get courseSummary =>
      _pick('Course summary for doctor', 'ڈاکٹر کے لیے کورس خلاصہ');
  String get courseSummaryHint => _pick(
    'A plain text summary of every medicine, its dates and the doses '
        'ticked so far. Copy it and show or send it at your follow up '
        'visit.',
    'ہر دوا، اس کی تاریخوں اور اب تک نشان لگائی گئی خوراکوں کا سادہ '
        'خلاصہ۔ اسے کاپی کر کے اگلی ملاقات پر دکھائیں یا بھیجیں۔',
  );
  String get copySummary => _pick('Copy summary', 'خلاصہ کاپی کریں');
  String get summaryCopied => _pick(
    'Summary copied. Paste it wherever you need it.',
    'خلاصہ کاپی ہو گیا۔ جہاں چاہیں چسپاں کریں۔',
  );
  String get close => _pick('Close', 'بند کریں');
  String get myProfile => _pick('Me', 'میں');
  String get profiles => _pick('Family profiles', 'خاندان کے پروفائل');
  String get addProfile => _pick('Add profile', 'پروفائل شامل کریں');
  String get profileName =>
      _pick('Name, for example Ammi or Ali', 'نام، مثلاً امی یا علی');
  String get profileNameFirst => _pick(
    'Write a name for this profile first.',
    'پہلے اس پروفائل کا نام لکھیں۔',
  );
  String get profileExists => _pick(
    'A profile with this name already exists.',
    'اس نام کا پروفائل پہلے سے موجود ہے۔',
  );
  String get deleteProfile => _pick('Delete profile', 'پروفائل حذف کریں');
  String deleteProfileConfirm(String name) => _pick(
    'Delete the profile "$name" with all its medicines and ticks? '
        'This cannot be undone.',
    '"$name" پروفائل اس کی تمام دوائیوں اور نشانوں سمیت حذف کر دیں؟ '
        'یہ واپس نہیں ہو سکے گا۔',
  );
  String addingFor(String name) =>
      _pick('Adding for $name', '$name کے لیے شامل ہو رہی ہے');
  String get checkFirst => _pick(
    'Check the lines first so you can see what was understood.',
    'پہلے سطریں جانچیں تاکہ دیکھ سکیں کہ کیا سمجھ آیا۔',
  );
  String get lastSevenDays => _pick('Last 7 days', 'پچھلے 7 دن');
  String get historyHint => _pick(
    'This only shows the ticks you recorded. A dose with no tick '
        'does not prove it was not taken.',
    'یہ صرف آپ کے لگائے گئے نشان دکھاتا ہے۔ نشان نہ لگا ہونا یہ ثابت '
        'نہیں کرتا کہ خوراک نہیں لی گئی۔',
  );
  String get noDosesThatDay =>
      _pick('No doses scheduled that day.', 'اس دن کوئی خوراک مقرر نہیں تھی۔');
  String historyLine(int taken, int scheduled, int notTicked) => _pick(
    '$taken of $scheduled ticked, $notTicked not ticked',
    '$scheduled میں سے $taken پر نشان لگا، $notTicked پر نشان نہیں لگا',
  );
  String get stockTitle => _pick('Medicine stock', 'دوا کا ذخیرہ');
  String get stockEmptyHint => _pick(
    'Record how many you have to see about how many days they cover.',
    'لکھیں کہ آپ کے پاس کتنی ہیں، تاکہ پتا چلے کہ تقریباً کتنے دن چلیں گی۔',
  );
  String get recordStock => _pick('Record stock', 'ذخیرہ لکھیں');
  String get updateStock => _pick('Update stock', 'ذخیرہ تازہ کریں');
  String get removeStock =>
      _pick('Remove stock record', 'ذخیرہ کا ریکارڈ ہٹائیں');
  String get stockUnitsLabel => _pick(
    'How many do you have now? For example 20 or 10.5',
    'اب آپ کے پاس کتنی ہیں؟ مثلاً 20 یا 10.5',
  );
  String get stockInvalid => _pick(
    'Write a number like 20 or 10.5. It cannot be empty or below zero.',
    '20 یا 10.5 جیسا عدد لکھیں۔ یہ خالی یا صفر سے کم نہیں ہو سکتا۔',
  );
  String get saveStock => _pick('Save stock', 'ذخیرہ محفوظ کریں');
  String stockOnHand(String units) =>
      _pick('Recorded stock: $units', 'لکھا ہوا ذخیرہ: $units');
  String stockRecordedOn(String date) =>
      _pick('Recorded on $date', '$date کو لکھا گیا');
  String stockDaysLeft(int days, String date) => _pick(
    'About $days full days left at this schedule. '
        'Runs out around $date.',
    'اس شیڈول کے حساب سے تقریباً $days پورے دن باقی ہیں۔ '
        'تقریباً $date کو ختم ہو جائے گی۔',
  );
  String get stockUnknownDays => _pick(
    'Days left cannot be worked out from this schedule.',
    'اس شیڈول سے باقی دن نہیں نکالے جا سکتے۔',
  );
  String get stockLow => _pick(
    'Low stock. Consider buying more soon.',
    'ذخیرہ کم ہے۔ جلد مزید خریدنے پر غور کریں۔',
  );
  String get stockOut => _pick(
    'Out of stock according to your record.',
    'آپ کے ریکارڈ کے مطابق ذخیرہ ختم ہے۔',
  );
  String stockShortfall(String units) => _pick(
    'About $units more needed to finish this course at this schedule.',
    'اس شیڈول کے حساب سے کورس مکمل کرنے کے لیے تقریباً $units مزید چاہئیں۔',
  );
  String get stockHint => _pick(
    'Based only on the number you recorded and the schedule you '
        'entered. Update it when you buy more.',
    'یہ صرف آپ کے لکھے ہوئے عدد اور شیڈول پر مبنی ہے۔ '
        'مزید خریدیں تو اسے تازہ کریں۔',
  );
  String get asNeededTitle =>
      _pick('As needed (SOS / PRN) log', 'ضرورت پر (SOS / PRN) ریکارڈ');
  String get asNeededHint => _pick(
    'This only records when you say you took it. It does not say '
        'whether or how often to take it. Follow your doctor or '
        'pharmacist.',
    'یہ صرف یہ لکھتا ہے کہ آپ نے کب لی۔ یہ نہیں بتاتا کہ لینی چاہیے '
        'یا کتنی بار لینی چاہیے۔ اپنے ڈاکٹر یا فارماسسٹ کی ہدایت پر عمل کریں۔',
  );
  String get asNeededEmpty =>
      _pick('No doses recorded yet.', 'ابھی کوئی خوراک نہیں لکھی گئی۔');
  String get recordTakenNow => _pick('Record taken now', 'ابھی لی، لکھیں');
  String get asNeededNoteLabel => _pick(
    'Note (optional), for example why you took it',
    'نوٹ (اختیاری)، مثلاً کیوں لی',
  );
  String get saveRecord => _pick('Save record', 'ریکارڈ محفوظ کریں');
  String get deleteRecord => _pick('Delete this record', 'یہ ریکارڈ حذف کریں');
  String asNeededCounts(int today, int lastSevenDays) => _pick(
    'Recorded today: $today. Last 7 days: $lastSevenDays.',
    'آج لکھی گئی: $today۔ پچھلے 7 دن: $lastSevenDays۔',
  );
  String asNeededLast(String when) =>
      _pick('Last recorded: $when', 'آخری بار لکھی گئی: $when');
}
