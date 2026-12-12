import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/core/theme/app_theme.dart';
import 'package:orbit_todo/core/theme/app_tokens.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/inbox/presentation/screens/inbox_screen.dart';
import 'package:orbit_todo/features/matrix/domain/matrix_classifier.dart';
import 'package:orbit_todo/features/pomodoro/application/focus_controller.dart';
import 'package:orbit_todo/features/projects/data/project_repository.dart';
import 'package:orbit_todo/features/settings/application/preferences_provider.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';
import 'package:orbit_todo/features/tasks/data/task_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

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

  Widget wrap(Widget child, {AppAccent accent = AppAccent.pink}) {
    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: MaterialApp(
        theme: buildTheme(dark: false, accent: accent),
        home: child,
      ),
    );
  }

  testWidgets('1. Inbox empty state does not show duplicate Add task button',
      (tester) async {
    await tester.pumpWidget(wrap(const InboxScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Inbox zero. Nice work.'), findsOneWidget);
    expect(find.text('Tap + below to add a task.'), findsOneWidget);
    expect(find.text('Add task'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  test('2. Task assignee persists, updates, and clears cleanly', () async {
    final repo = TaskRepository(db);
    final id = await repo.createTask(
      title: 'Review PR',
      assignee: 'Alex',
    );

    var task = await repo.getTask(id);
    expect(task, isNotNull);
    expect(task!.assignee, 'Alex');
    expect(task.hasAssignee, isTrue);

    await repo.updateTask(id: id, assignee: 'Priya');
    task = await repo.getTask(id);
    expect(task!.assignee, 'Priya');

    await repo.updateTask(id: id, clearAssignee: true);
    task = await repo.getTask(id);
    expect(task!.assignee, isNull);
    expect(task.hasAssignee, isFalse);
  });

  test('2b. AppDatabase migrates v5 to v6 adding assignee column', () async {
    final raw = sql.sqlite3.openInMemory();
    raw.execute('''
      CREATE TABLE projects (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        color_hex TEXT NOT NULL DEFAULT '#4F46E5',
        icon TEXT NOT NULL DEFAULT 'list',
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_archived INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0
      );
      CREATE TABLE tasks (
        id TEXT NOT NULL PRIMARY KEY,
        title TEXT NOT NULL,
        notes TEXT,
        is_completed INTEGER NOT NULL DEFAULT 0,
        completed_at INTEGER,
        due_date INTEGER,
        due_time TEXT,
        start_date INTEGER,
        priority INTEGER NOT NULL DEFAULT 0,
        project_id TEXT REFERENCES projects(id),
        estimated_minutes INTEGER,
        recurrence_rule TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        urgent_override INTEGER,
        important_override INTEGER,
        focus_sessions INTEGER NOT NULL DEFAULT 0,
        remind_at INTEGER,
        is_archived INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0
      );
      INSERT INTO tasks (id, title) VALUES ('t1', 'Legacy v5 task');
      PRAGMA user_version = 5;
    ''');

    final migratedDb = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(migratedDb.close);

    final tasks = await migratedDb.select(migratedDb.tasks).get();
    expect(tasks, hasLength(1));
    expect(tasks.first.title, 'Legacy v5 task');
    expect(tasks.first.assignee, isNull);
  });

  test('3. Moving a task to Do First keeps it incomplete, in project, and movable',
      () async {
    final projectRepo = ProjectRepository(db);
    final taskRepo = TaskRepository(db);
    final projectId = await projectRepo.createProject(name: 'Launch');
    final taskId = await taskRepo.createTask(
      title: 'Prepare release',
      projectId: projectId,
    );

    // Move to Do First
    await taskRepo.updateTask(
      id: taskId,
      urgentOverride: true,
      importantOverride: true,
    );

    var task = await taskRepo.getTask(taskId);
    expect(task!.isCompleted, isFalse);
    expect(task.projectId, projectId);
    expect(classifyTask(task), MatrixBucket.doFirst);

    final projectTasks = await taskRepo.watchProjectTasks(projectId).first;
    expect(projectTasks.map((t) => t.id), contains(taskId));

    // Move back to Schedule, Delegate, Someday
    await taskRepo.updateTask(
      id: taskId,
      urgentOverride: false,
      importantOverride: true,
    );
    task = await taskRepo.getTask(taskId);
    expect(classifyTask(task!), MatrixBucket.schedule);

    await taskRepo.updateTask(
      id: taskId,
      urgentOverride: true,
      importantOverride: false,
    );
    task = await taskRepo.getTask(taskId);
    expect(classifyTask(task!), MatrixBucket.delegate);

    await taskRepo.updateTask(
      id: taskId,
      urgentOverride: false,
      importantOverride: false,
    );
    task = await taskRepo.getTask(taskId);
    expect(classifyTask(task!), MatrixBucket.someday);
  });

  test('4. ProjectEntity resolves default/theme color to active yellow theme',
      () async {
    final projectRepo = ProjectRepository(db);
    final defaultId = await projectRepo.createProject(name: 'Default');
    final themeId =
        await projectRepo.createProject(name: 'Themed', colorHex: 'theme');
    final customId =
        await projectRepo.createProject(name: 'Custom', colorHex: '#CA2148');

    final projects = await projectRepo.watchProjects().first;
    const yellowPrimary = Color(0xFFB8780A);

    final defaultProj = projects.firstWhere((p) => p.id == defaultId);
    final themeProj = projects.firstWhere((p) => p.id == themeId);
    final customProj = projects.firstWhere((p) => p.id == customId);

    expect(defaultProj.resolveColor(yellowPrimary), yellowPrimary);
    expect(themeProj.resolveColor(yellowPrimary), yellowPrimary);
    expect(customProj.resolveColor(yellowPrimary), const Color(0xFFCA2148));
  });

  test('5. Scheduling task for tomorrow with project updates project and matrix streams immediately',
      () async {
    final projectRepo = ProjectRepository(db);
    final taskRepo = TaskRepository(db);
    final projectId = await projectRepo.createProject(name: 'Work');
    final tomorrow = DateTime.now().add(const Duration(days: 1));

    final taskId = await taskRepo.createTask(
      title: 'Tomorrow task',
      dueDate: tomorrow,
      projectId: projectId,
    );

    final projectTasks = await taskRepo.watchProjectTasks(projectId).first;
    final allActive = await taskRepo.watchAllActiveTasks().first;
    expect(projectTasks.any((t) => t.id == taskId), isTrue);
    expect(allActive.any((t) => t.id == taskId), isTrue);
  });

  test('6. FocusController preserves background sound selection across timer completion',
      () async {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(focusControllerProvider.notifier);
    controller.setSound('Rain');
    expect(container.read(focusControllerProvider).selectedSound, 'Rain');

    controller.startOrResume();
    controller.skip();
    expect(container.read(focusControllerProvider).selectedSound, 'Rain');
  });
}
