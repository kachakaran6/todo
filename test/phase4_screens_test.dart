import 'package:drift/drift.dart' show Value;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/core/theme/app_theme.dart';
import 'package:orbit_todo/core/theme/app_tokens.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/inbox/presentation/screens/inbox_screen.dart';
import 'package:orbit_todo/features/settings/application/preferences_provider.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';
import 'package:orbit_todo/features/tasks/domain/task_priority.dart';
import 'package:orbit_todo/features/tasks/presentation/screens/task_detail_screen.dart';
import 'package:orbit_todo/features/tasks/presentation/widgets/task_quick_add.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase db;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: MaterialApp(
        theme: buildTheme(dark: false, accent: AppAccent.pink),
        home: child,
      ),
    );
  }

  testWidgets('InboxScreen shows empty state then task row', (tester) async {
    await tester.pumpWidget(wrap(const InboxScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Inbox'), findsWidgets);
    expect(find.text('Inbox zero. Nice work.'), findsOneWidget);

    await tester.runAsync(() async {
      await db.tasksDao.insertTask(
        TasksCompanion.insert(
          id: 't1',
          title: 'Indus Application',
          priority: const Value(3),
        ),
      );
    });
    await tester.pumpAndSettle();

    expect(find.text('1 to sort'), findsWidgets);
    expect(find.text('Indus Application'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('TaskQuickAddSheet parses NL input and creates task',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        const Scaffold(
          body: TaskQuickAddSheet(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).first,
      'Call Raj tomorrow 5pm !high',
    );
    await tester.pump();

    expect(find.textContaining('Due tomorrow, 5:00 pm'), findsOneWidget);

    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();

    final tasks = await tester.runAsync(() => db.select(db.tasks).get());
    expect(tasks, hasLength(1));
    expect(tasks!.first.title, 'Call Raj');
    expect(tasks.first.dueTime, '17:00');
    expect(tasks.first.priority, TaskPriority.high.value);

    // Flush Drift StreamQueryStore.markAsClosed 0ms timer
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('TaskDetailScreen autosaves title edits after 400ms',
      (tester) async {
    await tester.runAsync(() async {
      await db.tasksDao.insertTask(
        TasksCompanion.insert(
          id: 't-detail',
          title: 'Initial title',
        ),
      );
    });

    await tester.pumpWidget(
      wrap(const TaskDetailScreen(taskId: 't-detail')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Initial title'), findsOneWidget);
    expect(find.text('Start focus'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Updated title');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    final saved = await tester.runAsync(
      () => db.tasksDao.getTask('t-detail'),
    );
    expect(saved?.title, 'Updated title');

    // Flush Drift StreamQueryStore.markAsClosed 0ms timer
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
