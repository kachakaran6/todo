import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

void main() {
  group('AppDatabase v4 migration', () {
    test('creates v4 tables and composite indexes on fresh install', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final indexes = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type='index' AND name LIKE 'idx_tasks_%'",
          )
          .get();
      final names = indexes.map((r) => r.read<String>('name')).toSet();

      expect(names, contains('idx_tasks_status_due'));
      expect(names, contains('idx_tasks_project_status_order'));
      expect(names, contains('idx_tasks_status_completed'));

      // Verify focus_sessions table exists and accepts inserts
      await db.into(db.focusSessions).insert(
            FocusSessionsCompanion.insert(
              id: 'fs-1',
              kind: 'focus',
              startedAt: DateTime(2026, 1, 1, 9, 0),
              endedAt: DateTime(2026, 1, 1, 9, 25),
              plannedSeconds: 1500,
            ),
          );
      final rows = await db.select(db.focusSessions).get();
      expect(rows, hasLength(1));
    });

    test('migrates v3 database to v4 without losing existing tasks', () async {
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
          is_archived INTEGER NOT NULL DEFAULT 0,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL DEFAULT 0,
          updated_at INTEGER NOT NULL DEFAULT 0
        );
        INSERT INTO projects (id, name) VALUES ('p1', 'Work');
        INSERT INTO tasks (id, title, project_id, priority) VALUES ('t1', 'Existing task', 'p1', 3);
        PRAGMA user_version = 3;
      ''');

      final db = AppDatabase(NativeDatabase.opened(raw));
      addTearDown(db.close);

      final migratedTasks = await db.select(db.tasks).get();
      expect(migratedTasks, hasLength(1));
      expect(migratedTasks.first.id, 't1');
      expect(migratedTasks.first.title, 'Existing task');
      expect(migratedTasks.first.projectId, 'p1');
      expect(migratedTasks.first.focusSessions, 0);
      expect(migratedTasks.first.urgentOverride, isNull);
      expect(migratedTasks.first.importantOverride, isNull);
      expect(migratedTasks.first.remindAt, isNull);

      final indexes = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type='index' AND name LIKE 'idx_tasks_%'",
          )
          .get();
      expect(indexes, hasLength(3));
    });
  });
}
