import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/settings/application/data_transfer_service.dart';

void main() {
  group('DataTransferService backup and restore', () {
    test('export -> wipe -> restore preserves tasks, projects, subtasks, overrides',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final svc = DataTransferService(db);

      await db.into(db.projects).insert(
            ProjectsCompanion.insert(id: 'p1', name: 'Work'),
          );
      await db.tasksDao.insertTask(
        TasksCompanion.insert(
          id: 't1',
          title: 'Call Raj',
          projectId: const Value('p1'),
          priority: const Value(3),
          urgentOverride: const Value(true),
          importantOverride: const Value(false),
          focusSessions: const Value(2),
        ),
      );
      await db.tasksDao.upsertSubtask(
        SubtasksCompanion.insert(
          id: 's1',
          taskId: 't1',
          title: 'Confirm agenda',
        ),
      );

      final json = await svc.exportToJson();
      final count = await svc.importFromJson(json, overwrite: true);
      expect(count, 1);

      final tasks = await db.select(db.tasks).get();
      expect(tasks, hasLength(1));
      expect(tasks.first.title, 'Call Raj');
      expect(tasks.first.urgentOverride, isTrue);
      expect(tasks.first.importantOverride, isFalse);
      expect(tasks.first.focusSessions, 2);

      final subtasks = await db.select(db.subtasks).get();
      expect(subtasks, hasLength(1));
      expect(subtasks.first.title, 'Confirm agenda');

      final csv = await svc.exportToCsv();
      expect(csv, contains('Call Raj'));
    });

    test('rejects invalid backup schema', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final svc = DataTransferService(db);

      expect(
        () => svc.importFromJson('{"version": 99}'),
        throwsFormatException,
      );
    });
  });
}
