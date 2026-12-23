import 'package:drift/drift.dart';
import 'connection/connection.dart';

import 'tables.dart';
import 'daos/tasks_dao.dart';
import 'daos/projects_dao.dart';
import 'daos/tags_dao.dart';

part 'database.g.dart';

/// Orbit Todo — Drift SQLite Database
///
/// Single source of truth for all local task data.
/// Add new migrations in [_migrationStrategy].
@DriftDatabase(
  tables: [
    Tasks,
    Projects,
    Tags,
    TaskTags,
    Subtasks,
    TaskLinks,
    UserPreferences,
    SmartLists,
    CustomFieldDefinitions,
    CustomFieldValues,
    TaskTemplates,
    Reminders,
    Habits,
    HabitLogs,
    FocusSessions,
    Meetings,
    MeetingChunks,
    MeetingTranscriptSegments,
    MeetingNotes,
    MeetingActionItems,
  ],
  daos: [
    TasksDao,
    ProjectsDao,
    TagsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _createIndexes();
          await _createMitraIndexes();
          // Seed default smart lists
          await _seedDefaultSmartLists();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.createTable(customFieldDefinitions);
            await m.createTable(customFieldValues);
            await m.createTable(taskTemplates);
            await m.createTable(reminders);
          }
          if (from < 3) {
            await m.createTable(habits);
            await m.createTable(habitLogs);
          }
          if (from < 4) {
            await m.addColumn(tasks, tasks.urgentOverride);
            await m.addColumn(tasks, tasks.importantOverride);
            await m.addColumn(tasks, tasks.focusSessions);
            await m.addColumn(tasks, tasks.remindAt);
            await m.createTable(focusSessions);
            await _createIndexes();
          }
          if (from < 5) {
            await m.createTable(meetings);
            await m.createTable(meetingChunks);
            await m.createTable(meetingTranscriptSegments);
            await m.createTable(meetingNotes);
            await m.createTable(meetingActionItems);
            await _createMitraIndexes();
          }
          if (from < 6) {
            await m.addColumn(tasks, tasks.assignee);
          }
          if (from < 7) {
            final tables = await customSelect(
              "SELECT name FROM sqlite_master WHERE type='table' AND name='meetings'",
            ).get();
            if (tables.isEmpty) {
              await m.createTable(meetings);
              await m.createTable(meetingChunks);
              await m.createTable(meetingTranscriptSegments);
              await m.createTable(meetingNotes);
              await m.createTable(meetingActionItems);
              await _createMitraIndexes();
            } else {
              final cols = await customSelect('PRAGMA table_info(meetings)').get();
              final colNames =
                  cols.map((r) => r.read<String>('name')).toSet();
              if (!colNames.contains('attendees')) {
                await m.addColumn(meetings, meetings.attendees);
              }
              if (!colNames.contains('agenda')) {
                await m.addColumn(meetings, meetings.agenda);
              }
              if (!colNames.contains('notes_body')) {
                await m.addColumn(meetings, meetings.notesBody);
              }
              if (!colNames.contains('decisions_body')) {
                await m.addColumn(meetings, meetings.decisionsBody);
              }
              if (!colNames.contains('is_deleted')) {
                await m.addColumn(meetings, meetings.isDeleted);
              }
            }
          }
        },
        beforeOpen: (details) async {
          // Wait up to 5s on concurrent locks (e.g. Android home-screen widgets)
          await customStatement('PRAGMA busy_timeout = 5000');
          // Enable foreign key support
          await customStatement('PRAGMA foreign_keys = ON');
          // Enable WAL mode for better concurrency
          await customStatement('PRAGMA journal_mode = WAL');
          // Optimize for reads
          await customStatement('PRAGMA synchronous = NORMAL');
        },
      );

  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tasks_status_due ON tasks (is_deleted, is_completed, due_date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tasks_project_status_order ON tasks (project_id, is_deleted, is_completed, sort_order)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tasks_status_completed ON tasks (is_deleted, is_completed, completed_at)',
    );
  }

  Future<void> _createMitraIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_meetings_started ON meetings (started_at DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_meeting_chunks_meeting_seq ON meeting_chunks (meeting_id, sequence_number)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_meeting_segments_meeting_seq ON meeting_transcript_segments (meeting_id, sequence_number)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_meeting_notes_meeting_cat ON meeting_notes (meeting_id, category)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_meeting_actions_meeting_status ON meeting_action_items (meeting_id, status)',
    );
  }

  /// Seed built-in smart lists that ship by default.
  Future<void> _seedDefaultSmartLists() async {
    final defaults = [
      SmartListsCompanion.insert(
        id: 'smart_high_priority',
        name: 'High Priority',
        icon: const Value('flag'),
        filterJson: '{"priority": {"gte": 3}}',
        isDefault: const Value(true),
        sortOrder: const Value(0),
      ),
      SmartListsCompanion.insert(
        id: 'smart_overdue',
        name: 'Overdue',
        icon: const Value('schedule'),
        filterJson: '{"overdue": true}',
        isDefault: const Value(true),
        sortOrder: const Value(1),
      ),
      SmartListsCompanion.insert(
        id: 'smart_no_due_date',
        name: 'No Due Date',
        icon: const Value('calendar_today'),
        filterJson: '{"dueDate": null}',
        isDefault: const Value(true),
        sortOrder: const Value(2),
      ),
    ];
    for (final sl in defaults) {
      await into(smartLists).insertOnConflictUpdate(sl);
    }
  }
}

/// Opens the platform-appropriate database (Native SQLite on Desktop/Mobile, WebDatabase on Web).
QueryExecutor _openConnection() {
  return openConnection();
}
