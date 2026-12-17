import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/local/database.dart';
import '../../../features/tasks/application/tasks_provider.dart';

/// Handles versioned JSON backup/restore and CSV export.
class DataTransferService {
  DataTransferService(this._db);

  final AppDatabase _db;

  /// Export all user data to a versioned JSON string (v2).
  Future<String> exportToJson() async {
    final tasks = await _db.select(_db.tasks).get();
    final subtasks = await _db.select(_db.subtasks).get();
    final projects = await _db.select(_db.projects).get();
    final tags = await _db.select(_db.tags).get();
    final smartLists = await _db.select(_db.smartLists).get();
    final customFields = await _db.select(_db.customFieldDefinitions).get();
    final sessions = await _db.select(_db.focusSessions).get();
    final meetings = await _db.select(_db.meetings).get();
    final meetingNotes = await _db.select(_db.meetingNotes).get();
    final meetingActionItems = await _db.select(_db.meetingActionItems).get();
    final meetingSegments =
        await _db.select(_db.meetingTranscriptSegments).get();

    final Map<String, dynamic> exportData = {
      'version': 3,
      'exportedAt': DateTime.now().toIso8601String(),
      'projects': projects
          .map((p) => {
                'id': p.id,
                'name': p.name,
                'colorHex': p.colorHex,
                'icon': p.icon,
                'sortOrder': p.sortOrder,
                'isArchived': p.isArchived,
              })
          .toList(),
      'tags': tags
          .map((t) => {
                'id': t.id,
                'name': t.name,
                'colorHex': t.colorHex,
              })
          .toList(),
      'tasks': tasks
          .map((t) => {
                'id': t.id,
                'title': t.title,
                'notes': t.notes,
                'isCompleted': t.isCompleted,
                'completedAt': t.completedAt?.toIso8601String(),
                'dueDate': t.dueDate?.toIso8601String(),
                'dueTime': t.dueTime,
                'priority': t.priority,
                'projectId': t.projectId,
                'recurrenceRule': t.recurrenceRule,
                'sortOrder': t.sortOrder,
                'urgentOverride': t.urgentOverride,
                'importantOverride': t.importantOverride,
                'focusSessions': t.focusSessions,
                'remindAt': t.remindAt?.toIso8601String(),
                'assignee': t.assignee,
              })
          .toList(),
      'subtasks': subtasks
          .map((s) => {
                'id': s.id,
                'taskId': s.taskId,
                'title': s.title,
                'isCompleted': s.isCompleted,
                'sortOrder': s.sortOrder,
              })
          .toList(),
      'focusSessions': sessions
          .map((s) => {
                'id': s.id,
                'taskId': s.taskId,
                'kind': s.kind,
                'startedAt': s.startedAt.toIso8601String(),
                'endedAt': s.endedAt.toIso8601String(),
                'plannedSeconds': s.plannedSeconds,
                'completed': s.completed,
              })
          .toList(),
      'smartLists': smartLists
          .map((s) => {
                'id': s.id,
                'name': s.name,
                'icon': s.icon,
                'filterJson': s.filterJson,
              })
          .toList(),
      'customFields': customFields
          .map((cf) => {
                'id': cf.id,
                'name': cf.name,
                'type': cf.type,
                'projectId': cf.projectId,
              })
          .toList(),
      'meetings': meetings
          .map((m) => {
                'id': m.id,
                'projectId': m.projectId,
                'title': m.title,
                'preferredNotesLanguage': m.preferredNotesLanguage,
                'detectedLanguagesJson': m.detectedLanguagesJson,
                'status': m.status,
                'startedAt': m.startedAt.toIso8601String(),
                'endedAt': m.endedAt?.toIso8601String(),
                'durationSeconds': m.durationSeconds,
                'executiveSummary': m.executiveSummary,
                'speakerMapJson': m.speakerMapJson,
                'consentConfirmed': m.consentConfirmed,
                'attendees': m.attendees,
                'agenda': m.agenda,
                'notesBody': m.notesBody,
                'decisionsBody': m.decisionsBody,
                'isDeleted': m.isDeleted,
              })
          .toList(),
      'meetingNotes': meetingNotes
          .map((n) => {
                'id': n.id,
                'meetingId': n.meetingId,
                'category': n.category,
                'content': n.content,
                'importance': n.importance,
                'sourceSegmentIdsJson': n.sourceSegmentIdsJson,
                'historyJson': n.historyJson,
                'isEdited': n.isEdited,
              })
          .toList(),
      'meetingActionItems': meetingActionItems
          .map((a) => {
                'id': a.id,
                'meetingId': a.meetingId,
                'taskId': a.taskId,
                'title': a.title,
                'description': a.description,
                'assignee': a.assignee,
                'dueDate': a.dueDate?.toIso8601String(),
                'dueDateText': a.dueDateText,
                'status': a.status,
                'sourceSegmentIdsJson': a.sourceSegmentIdsJson,
              })
          .toList(),
      'meetingTranscriptSegments': meetingSegments
          .map((s) => {
                'id': s.id,
                'meetingId': s.meetingId,
                'sequenceNumber': s.sequenceNumber,
                'speakerId': s.speakerId,
                'startTimeSeconds': s.startTimeSeconds,
                'endTimeSeconds': s.endTimeSeconds,
                'originalText': s.originalText,
                'detectedLanguage': s.detectedLanguage,
              })
          .toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(exportData);
  }

  /// Import user data from a validated JSON backup string.
  Future<int> importFromJson(String rawJson, {bool overwrite = false}) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }
    final version = decoded['version'];
    if (version is! int || version < 1 || version > 3) {
      throw const FormatException('Unsupported backup version.');
    }
    if (decoded['tasks'] is! List) {
      throw const FormatException('Backup missing tasks list.');
    }

    int importedCount = 0;

    await _db.transaction(() async {
      if (overwrite) {
        await _db.delete(_db.meetingActionItems).go();
        await _db.delete(_db.meetingNotes).go();
        await _db.delete(_db.meetingTranscriptSegments).go();
        await _db.delete(_db.meetingChunks).go();
        await _db.delete(_db.meetings).go();
        await _db.delete(_db.focusSessions).go();
        await _db.delete(_db.subtasks).go();
        await _db.delete(_db.tasks).go();
        await _db.delete(_db.projects).go();
        await _db.delete(_db.tags).go();
      }

      final List projects = (decoded['projects'] as List?) ?? const [];
      for (final item in projects) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.projects).insertOnConflictUpdate(
              ProjectsCompanion.insert(
                id: item['id'] as String,
                name: item['name'] as String,
                colorHex: Value((item['colorHex'] as String?) ?? '#CA2148'),
                icon: Value((item['icon'] as String?) ?? 'list'),
                sortOrder: Value((item['sortOrder'] as int?) ?? 0),
                isArchived: Value((item['isArchived'] as bool?) ?? false),
              ),
            );
      }

      final List tags = (decoded['tags'] as List?) ?? const [];
      for (final item in tags) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.tags).insertOnConflictUpdate(
              TagsCompanion.insert(
                id: item['id'] as String,
                name: item['name'] as String,
                colorHex: Value((item['colorHex'] as String?) ?? '#5F554E'),
              ),
            );
      }

      final List tasks = decoded['tasks'] as List;
      for (final item in tasks) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.tasks).insertOnConflictUpdate(
              TasksCompanion.insert(
                id: item['id'] as String,
                title: item['title'] as String,
                notes: Value(item['notes'] as String?),
                isCompleted: Value((item['isCompleted'] as bool?) ?? false),
                completedAt: Value(item['completedAt'] != null
                    ? DateTime.parse(item['completedAt'] as String)
                    : null),
                dueDate: Value(item['dueDate'] != null
                    ? DateTime.parse(item['dueDate'] as String)
                    : null),
                dueTime: Value(item['dueTime'] as String?),
                priority: Value((item['priority'] as int?) ?? 0),
                projectId: Value(item['projectId'] as String?),
                recurrenceRule: Value(item['recurrenceRule'] as String?),
                sortOrder: Value((item['sortOrder'] as int?) ?? 0),
                urgentOverride: Value(item['urgentOverride'] as bool?),
                importantOverride: Value(item['importantOverride'] as bool?),
                focusSessions: Value((item['focusSessions'] as int?) ?? 0),
                remindAt: Value(item['remindAt'] != null
                    ? DateTime.parse(item['remindAt'] as String)
                    : null),
                assignee: Value(item['assignee'] as String?),
              ),
            );
        importedCount++;
      }

      final List subtasks = (decoded['subtasks'] as List?) ?? const [];
      for (final item in subtasks) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.subtasks).insertOnConflictUpdate(
              SubtasksCompanion.insert(
                id: item['id'] as String,
                taskId: item['taskId'] as String,
                title: item['title'] as String,
                isCompleted: Value((item['isCompleted'] as bool?) ?? false),
                sortOrder: Value((item['sortOrder'] as int?) ?? 0),
              ),
            );
      }

      final List sessions = (decoded['focusSessions'] as List?) ?? const [];
      for (final item in sessions) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.focusSessions).insertOnConflictUpdate(
              FocusSessionsCompanion.insert(
                id: item['id'] as String,
                taskId: Value(item['taskId'] as String?),
                kind: item['kind'] as String,
                startedAt: DateTime.parse(item['startedAt'] as String),
                endedAt: DateTime.parse(item['endedAt'] as String),
                plannedSeconds: item['plannedSeconds'] as int,
                completed: Value((item['completed'] as bool?) ?? true),
              ),
            );
      }

      final List meetings = (decoded['meetings'] as List?) ?? const [];
      for (final item in meetings) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.meetings).insertOnConflictUpdate(
              MeetingsCompanion.insert(
                id: item['id'] as String,
                projectId: Value(item['projectId'] as String?),
                title: item['title'] as String,
                preferredNotesLanguage: Value(
                    (item['preferredNotesLanguage'] as String?) ?? 'en'),
                detectedLanguagesJson: Value(
                    (item['detectedLanguagesJson'] as String?) ?? '[]'),
                status: Value((item['status'] as String?) ?? 'completed'),
                startedAt: DateTime.parse(item['startedAt'] as String),
                endedAt: Value(item['endedAt'] != null
                    ? DateTime.parse(item['endedAt'] as String)
                    : null),
                durationSeconds:
                    Value((item['durationSeconds'] as int?) ?? 0),
                executiveSummary: Value(item['executiveSummary'] as String?),
                speakerMapJson:
                    Value((item['speakerMapJson'] as String?) ?? '{}'),
                consentConfirmed:
                    Value((item['consentConfirmed'] as bool?) ?? false),
                attendees: Value(item['attendees'] as String?),
                agenda: Value(item['agenda'] as String?),
                notesBody: Value(item['notesBody'] as String?),
                decisionsBody: Value(item['decisionsBody'] as String?),
                isDeleted: Value((item['isDeleted'] as bool?) ?? false),
              ),
            );
      }

      final List meetingNotes = (decoded['meetingNotes'] as List?) ?? const [];
      for (final item in meetingNotes) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.meetingNotes).insertOnConflictUpdate(
              MeetingNotesCompanion.insert(
                id: item['id'] as String,
                meetingId: item['meetingId'] as String,
                category: item['category'] as String,
                content: item['content'] as String,
                importance: Value((item['importance'] as String?) ?? 'normal'),
                sourceSegmentIdsJson: Value(
                    (item['sourceSegmentIdsJson'] as String?) ?? '[]'),
                historyJson: Value((item['historyJson'] as String?) ?? '[]'),
                isEdited: Value((item['isEdited'] as bool?) ?? false),
              ),
            );
      }

      final List meetingActions =
          (decoded['meetingActionItems'] as List?) ?? const [];
      for (final item in meetingActions) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.meetingActionItems).insertOnConflictUpdate(
              MeetingActionItemsCompanion.insert(
                id: item['id'] as String,
                meetingId: item['meetingId'] as String,
                taskId: Value(item['taskId'] as String?),
                title: item['title'] as String,
                description: Value(item['description'] as String?),
                assignee: Value(item['assignee'] as String?),
                dueDate: Value(item['dueDate'] != null
                    ? DateTime.parse(item['dueDate'] as String)
                    : null),
                dueDateText: Value(item['dueDateText'] as String?),
                status: Value(
                    (item['status'] as String?) ?? 'pending_confirmation'),
                sourceSegmentIdsJson: Value(
                    (item['sourceSegmentIdsJson'] as String?) ?? '[]'),
              ),
            );
      }

      final List meetingSegments =
          (decoded['meetingTranscriptSegments'] as List?) ?? const [];
      for (final item in meetingSegments) {
        if (item is! Map<String, dynamic>) continue;
        await _db.into(_db.meetingTranscriptSegments).insertOnConflictUpdate(
              MeetingTranscriptSegmentsCompanion.insert(
                id: item['id'] as String,
                meetingId: item['meetingId'] as String,
                sequenceNumber: item['sequenceNumber'] as int,
                speakerId: Value((item['speakerId'] as String?) ?? 'Speaker 1'),
                startTimeSeconds:
                    Value((item['startTimeSeconds'] as int?) ?? 0),
                endTimeSeconds: Value((item['endTimeSeconds'] as int?) ?? 0),
                originalText: item['originalText'] as String,
                detectedLanguage:
                    Value((item['detectedLanguage'] as String?) ?? 'en'),
              ),
            );
      }
    });

    return importedCount;
  }

  /// Export active and completed tasks as RFC-4180 CSV.
  Future<String> exportToCsv() async {
    final tasks = await _db.select(_db.tasks).get();
    final buf = StringBuffer('id,title,completed,priority,dueDate,projectId\n');
    String esc(String v) => '"${v.replaceAll('"', '""')}"';
    for (final t in tasks.where((t) => !t.isDeleted)) {
      buf.writeln(
        '${esc(t.id)},${esc(t.title)},${t.isCompleted},${t.priority},'
        '${t.dueDate?.toIso8601String() ?? ''},${esc(t.projectId ?? '')}',
      );
    }
    return buf.toString();
  }
}

final dataTransferServiceProvider = Provider<DataTransferService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DataTransferService(db);
});
