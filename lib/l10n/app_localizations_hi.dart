// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'TaskMitra';

  @override
  String get navInbox => 'इनबॉक्स';

  @override
  String get navPriorities => 'प्राथमिकताएं';

  @override
  String get navFocus => 'फ़ोकस';

  @override
  String get navProjects => 'प्रोजेक्ट्स';

  @override
  String get navAddTask => 'कार्य जोड़ें';

  @override
  String get inboxEmptyTitle => 'इनबॉक्स खाली है। बहुत बढ़िया।';

  @override
  String get inboxSortButton => 'इनबॉक्स व्यवस्थित करें';

  @override
  String get prioritiesTitle => 'प्राथमिकताएं';

  @override
  String get quadrantDoFirst => 'पहले करें';

  @override
  String get quadrantSchedule => 'शेड्यूल करें';

  @override
  String get quadrantDelegate => 'सौंपें';

  @override
  String get quadrantSomeday => 'कभी-न-कभी';

  @override
  String get focusTitle => 'फ़ोकस';

  @override
  String get focusStart => 'शुरू करें';

  @override
  String get focusPause => 'रोकें';

  @override
  String get projectsTitle => 'प्रोजेक्ट्स';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get actionUndo => 'पूर्ववत करें';

  @override
  String get msgDone => 'पूर्ण';

  @override
  String get msgDeleted => 'कार्य हटाया गया';

  @override
  String get msgSaveError => 'सहेजा नहीं जा सका। पुनः प्रयास करें।';
}
