// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'TaskMitra';

  @override
  String get navInbox => 'Inbox';

  @override
  String get navPriorities => 'Priorities';

  @override
  String get navFocus => 'Focus';

  @override
  String get navProjects => 'Projects';

  @override
  String get navAddTask => 'Add task';

  @override
  String get inboxEmptyTitle => 'Inbox zero. Nice work.';

  @override
  String get inboxSortButton => 'Sort inbox';

  @override
  String get prioritiesTitle => 'Priorities';

  @override
  String get quadrantDoFirst => 'Do first';

  @override
  String get quadrantSchedule => 'Schedule';

  @override
  String get quadrantDelegate => 'Delegate';

  @override
  String get quadrantSomeday => 'Someday';

  @override
  String get focusTitle => 'Focus';

  @override
  String get focusStart => 'Start';

  @override
  String get focusPause => 'Pause';

  @override
  String get projectsTitle => 'Projects';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get actionUndo => 'Undo';

  @override
  String get msgDone => 'Done';

  @override
  String get msgDeleted => 'Task deleted';

  @override
  String get msgSaveError => 'Couldn\'t save. Try again.';
}
