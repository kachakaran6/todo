import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/database.dart';
import '../domain/mitra_models.dart';

/// Offline-first Drift repository for Mitra Intelligence meetings, chunks,
/// transcripts, smart notes, and action items.
class MitraRepository {
  MitraRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  // ── Mappers ─────────────────────────────────────────────────────────────

  MeetingEntity _mapMeeting(Meeting row) => MeetingEntity(
        id: row.id,
        projectId: row.projectId,
        title: row.title,
        preferredNotesLanguage:
            NotesLanguage.fromCode(row.preferredNotesLanguage),
        detectedLanguages:
            MeetingEntity.decodeLanguages(row.detectedLanguagesJson),
        status: MeetingStatus.fromString(row.status),
        startedAt: row.startedAt,
        endedAt: row.endedAt,
        durationSeconds: row.durationSeconds,
        executiveSummary: row.executiveSummary,
        audioDirectoryPath: row.audioDirectoryPath,
        speakerMap: MeetingEntity.decodeSpeakerMap(row.speakerMapJson),
        consentConfirmed: row.consentConfirmed,
        retentionDays: row.retentionDays,
        attendees: row.attendees,
        agenda: row.agenda,
        notesBody: row.notesBody,
        decisionsBody: row.decisionsBody,
        isDeleted: row.isDeleted,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  MeetingChunkEntity _mapChunk(MeetingChunk row) => MeetingChunkEntity(
        id: row.id,
        meetingId: row.meetingId,
        sequenceNumber: row.sequenceNumber,
        filePath: row.filePath,
        startOffsetSeconds: row.startOffsetSeconds,
        endOffsetSeconds: row.endOffsetSeconds,
        durationSeconds: row.durationSeconds,
        processingStatus: ChunkStatus.fromCode(row.processingStatus),
        retryCount: row.retryCount,
        errorMessage: row.errorMessage,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  MeetingTranscriptSegmentEntity _mapSegment(MeetingTranscriptSegment row) =>
      MeetingTranscriptSegmentEntity(
        id: row.id,
        meetingId: row.meetingId,
        chunkId: row.chunkId,
        sequenceNumber: row.sequenceNumber,
        speakerId: row.speakerId,
        startTimeSeconds: row.startTimeSeconds,
        endTimeSeconds: row.endTimeSeconds,
        originalText: row.originalText,
        detectedLanguage: DetectedLanguage.fromCode(row.detectedLanguage),
        processingStatus: row.processingStatus,
        createdAt: row.createdAt,
      );

  MeetingNoteEntity _mapNote(MeetingNote row) => MeetingNoteEntity(
        id: row.id,
        meetingId: row.meetingId,
        category: NoteCategory.fromCode(row.category),
        content: row.content,
        importance: row.importance,
        sourceSegmentIds:
            MeetingNoteEntity.decodeStringList(row.sourceSegmentIdsJson),
        history: MeetingNoteEntity.decodeStringList(row.historyJson),
        isEdited: row.isEdited,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  MeetingActionItemEntity _mapAction(MeetingActionItem row) =>
      MeetingActionItemEntity(
        id: row.id,
        meetingId: row.meetingId,
        taskId: row.taskId,
        title: row.title,
        description: row.description,
        assignee: row.assignee,
        dueDate: row.dueDate,
        dueDateText: row.dueDateText,
        status: ActionItemStatus.fromCode(row.status),
        sourceSegmentIds:
            MeetingNoteEntity.decodeStringList(row.sourceSegmentIdsJson),
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  // ── Streams ─────────────────────────────────────────────────────────────

  Stream<List<MeetingEntity>> watchAllMeetings({bool sortNewestFirst = true}) {
    return (_db.select(_db.meetings)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([
            (t) => sortNewestFirst
                ? OrderingTerm.desc(t.startedAt)
                : OrderingTerm.asc(t.startedAt),
          ]))
        .watch()
        .map((rows) => rows.map(_mapMeeting).toList());
  }

  Stream<List<MeetingEntity>> watchMeetingsForProject(String projectId) {
    return (_db.select(_db.meetings)
          ..where((t) =>
              t.projectId.equals(projectId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .watch()
        .map((rows) => rows.map(_mapMeeting).toList());
  }

  Stream<MeetingEntity?> watchMeeting(String meetingId) {
    return (_db.select(_db.meetings)..where((t) => t.id.equals(meetingId)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : _mapMeeting(row));
  }

  Stream<List<MeetingTranscriptSegmentEntity>> watchSegments(String meetingId) {
    return (_db.select(_db.meetingTranscriptSegments)
          ..where((t) => t.meetingId.equals(meetingId))
          ..orderBy([(t) => OrderingTerm.asc(t.sequenceNumber)]))
        .watch()
        .map((rows) => rows.map(_mapSegment).toList());
  }

  Stream<List<MeetingNoteEntity>> watchNotes(String meetingId) {
    return (_db.select(_db.meetingNotes)
          ..where((t) => t.meetingId.equals(meetingId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch()
        .map((rows) => rows.map(_mapNote).toList());
  }

  Stream<List<MeetingActionItemEntity>> watchActionItems(String meetingId) {
    return (_db.select(_db.meetingActionItems)
          ..where((t) => t.meetingId.equals(meetingId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch()
        .map((rows) => rows.map(_mapAction).toList());
  }

  Stream<int> watchPendingActionItemCount() {
    return (_db.select(_db.meetingActionItems)
          ..where((t) => t.status.equals('pending_confirmation')))
        .watch()
        .map((rows) => rows.length);
  }

  Stream<List<MeetingChunkEntity>> watchChunks(String meetingId) {
    return (_db.select(_db.meetingChunks)
          ..where((t) => t.meetingId.equals(meetingId))
          ..orderBy([(t) => OrderingTerm.asc(t.sequenceNumber)]))
        .watch()
        .map((rows) => rows.map(_mapChunk).toList());
  }

  // ── Queries ─────────────────────────────────────────────────────────────

  Future<MeetingEntity?> getMeeting(String meetingId) async {
    final row = await (_db.select(_db.meetings)
          ..where((t) => t.id.equals(meetingId)))
        .getSingleOrNull();
    return row == null ? null : _mapMeeting(row);
  }

  Future<List<MeetingEntity>> getIncompleteMeetings() async {
    final rows = await (_db.select(_db.meetings)
          ..where((t) =>
              t.isDeleted.equals(false) &
              t.status.isIn(
                  ['recording', 'paused', 'processing', 'interrupted']))
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .get();
    return rows.map(_mapMeeting).toList();
  }

  Future<MeetingChunkEntity?> getChunkById(String chunkId) async {
    final row = await (_db.select(_db.meetingChunks)
          ..where((t) => t.id.equals(chunkId)))
        .getSingleOrNull();
    return row == null ? null : _mapChunk(row);
  }

  Future<List<MeetingChunkEntity>> getPendingChunks(String meetingId) async {
    final rows = await (_db.select(_db.meetingChunks)
          ..where((t) =>
              t.meetingId.equals(meetingId) &
              t.processingStatus.isIn(['pending', 'failed']))
          ..orderBy([(t) => OrderingTerm.asc(t.sequenceNumber)]))
        .get();
    return rows.map(_mapChunk).toList();
  }

  Future<List<MeetingTranscriptSegmentEntity>> getSegments(
      String meetingId) async {
    final rows = await (_db.select(_db.meetingTranscriptSegments)
          ..where((t) => t.meetingId.equals(meetingId))
          ..orderBy([(t) => OrderingTerm.asc(t.sequenceNumber)]))
        .get();
    return rows.map(_mapSegment).toList();
  }

  Future<List<MeetingNoteEntity>> getNotes(String meetingId) async {
    final rows = await (_db.select(_db.meetingNotes)
          ..where((t) => t.meetingId.equals(meetingId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    return rows.map(_mapNote).toList();
  }

  Future<List<MeetingActionItemEntity>> getActionItems(String meetingId) async {
    final rows = await (_db.select(_db.meetingActionItems)
          ..where((t) => t.meetingId.equals(meetingId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    return rows.map(_mapAction).toList();
  }

  Future<MeetingReport?> getFullReport(String meetingId) async {
    final meeting = await getMeeting(meetingId);
    if (meeting == null) return null;
    final segments = await getSegments(meetingId);
    final notes = await getNotes(meetingId);
    final actions = await getActionItems(meetingId);
    return MeetingReport(
      meeting: meeting,
      segments: segments,
      notes: notes,
      actionItems: actions,
    );
  }

  /// Searches meeting titles, summaries, transcripts, notes, and action items.
  Future<List<MeetingEntity>> searchMeetings({
    String query = '',
    String? projectId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    var all = await (_db.select(_db.meetings)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .get()
        .then((rows) => rows.map(_mapMeeting).toList());

    if (projectId != null) {
      all = all.where((m) => m.projectId == projectId).toList();
    }
    if (dateFrom != null) {
      all = all.where((m) => !m.startedAt.isBefore(dateFrom)).toList();
    }
    if (dateTo != null) {
      all = all.where((m) => !m.startedAt.isAfter(dateTo)).toList();
    }

    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;

    final matchedIds = <String>{};
    for (final m in all) {
      if (m.title.toLowerCase().contains(q) ||
          (m.executiveSummary?.toLowerCase().contains(q) ?? false) ||
          (m.attendees?.toLowerCase().contains(q) ?? false) ||
          (m.agenda?.toLowerCase().contains(q) ?? false) ||
          (m.notesBody?.toLowerCase().contains(q) ?? false) ||
          (m.decisionsBody?.toLowerCase().contains(q) ?? false)) {
        matchedIds.add(m.id);
      }
    }

    final segRows = await (_db.select(_db.meetingTranscriptSegments)
          ..where((t) => t.originalText.lower().like('%$q%')))
        .get();
    for (final s in segRows) {
      matchedIds.add(s.meetingId);
    }

    final noteRows = await (_db.select(_db.meetingNotes)
          ..where((t) => t.content.lower().like('%$q%')))
        .get();
    for (final n in noteRows) {
      matchedIds.add(n.meetingId);
    }

    final actionRows = await (_db.select(_db.meetingActionItems)
          ..where((t) =>
              t.title.lower().like('%$q%') |
              t.assignee.lower().like('%$q%')))
        .get();
    for (final a in actionRows) {
      matchedIds.add(a.meetingId);
    }

    return all.where((m) => matchedIds.contains(m.id)).toList();
  }

  // ── Mutations ───────────────────────────────────────────────────────────

  Future<MeetingEntity> createMeeting({
    String? id,
    required String title,
    String? projectId,
    NotesLanguage preferredNotesLanguage = NotesLanguage.en,
    String? audioDirectoryPath,
    bool consentConfirmed = true,
    int? retentionDays,
  }) async {
    final now = DateTime.now();
    final meetingId = id ?? _uuid.v4();
    await _db.into(_db.meetings).insert(
          MeetingsCompanion.insert(
            id: meetingId,
            projectId: Value(projectId),
            title: title,
            preferredNotesLanguage: Value(preferredNotesLanguage.code),
            status: const Value('recording'),
            startedAt: now,
            audioDirectoryPath: Value(audioDirectoryPath),
            consentConfirmed: Value(consentConfirmed),
            retentionDays: Value(retentionDays),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return (await getMeeting(meetingId))!;
  }

  /// Creates a standalone meeting note without starting audio recording.
  Future<MeetingEntity> createManualMeetingNote({
    String? id,
    required String title,
    DateTime? startedAt,
    String? projectId,
    String? attendees,
    String? agenda,
    String? notesBody,
    String? decisionsBody,
  }) async {
    final now = DateTime.now();
    final meetingId = id ?? _uuid.v4();
    await _db.into(_db.meetings).insert(
          MeetingsCompanion.insert(
            id: meetingId,
            projectId: Value(projectId),
            title: title.trim().isEmpty ? 'Untitled Meeting' : title.trim(),
            preferredNotesLanguage: const Value('en'),
            status: const Value('completed'),
            startedAt: startedAt ?? now,
            endedAt: Value(startedAt ?? now),
            consentConfirmed: const Value(false),
            attendees: Value(attendees),
            agenda: Value(agenda),
            notesBody: Value(notesBody),
            decisionsBody: Value(decisionsBody),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return (await getMeeting(meetingId))!;
  }

  Future<void> updateMeeting({
    required String meetingId,
    String? title,
    String? projectId,
    bool clearProject = false,
    NotesLanguage? preferredNotesLanguage,
    List<DetectedLanguage>? detectedLanguages,
    MeetingStatus? status,
    DateTime? startedAt,
    DateTime? endedAt,
    int? durationSeconds,
    String? executiveSummary,
    Map<String, String>? speakerMap,
    String? attendees,
    String? agenda,
    String? notesBody,
    String? decisionsBody,
    bool? isDeleted,
  }) async {
    await (_db.update(_db.meetings)..where((t) => t.id.equals(meetingId)))
        .write(
      MeetingsCompanion(
        title: title != null ? Value(title) : const Value.absent(),
        projectId: clearProject
            ? const Value(null)
            : (projectId != null ? Value(projectId) : const Value.absent()),
        preferredNotesLanguage: preferredNotesLanguage != null
            ? Value(preferredNotesLanguage.code)
            : const Value.absent(),
        detectedLanguagesJson: detectedLanguages != null
            ? Value(jsonEncode(detectedLanguages.map((e) => e.code).toList()))
            : const Value.absent(),
        status: status != null ? Value(status.name) : const Value.absent(),
        startedAt: startedAt != null ? Value(startedAt) : const Value.absent(),
        endedAt: endedAt != null ? Value(endedAt) : const Value.absent(),
        durationSeconds: durationSeconds != null
            ? Value(durationSeconds)
            : const Value.absent(),
        executiveSummary: executiveSummary != null
            ? Value(executiveSummary)
            : const Value.absent(),
        speakerMapJson: speakerMap != null
            ? Value(jsonEncode(speakerMap))
            : const Value.absent(),
        attendees: attendees != null ? Value(attendees) : const Value.absent(),
        agenda: agenda != null ? Value(agenda) : const Value.absent(),
        notesBody: notesBody != null ? Value(notesBody) : const Value.absent(),
        decisionsBody: decisionsBody != null
            ? Value(decisionsBody)
            : const Value.absent(),
        isDeleted: isDeleted != null ? Value(isDeleted) : const Value.absent(),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> softDeleteMeeting(String meetingId) async {
    await updateMeeting(meetingId: meetingId, isDeleted: true);
  }

  Future<void> restoreMeeting(String meetingId) async {
    await updateMeeting(meetingId: meetingId, isDeleted: false);
  }

  Future<void> renameSpeaker({
    required String meetingId,
    required String speakerId,
    required String newName,
  }) async {
    final meeting = await getMeeting(meetingId);
    if (meeting == null) return;
    final updated = Map<String, String>.from(meeting.speakerMap);
    if (newName.trim().isEmpty) {
      updated.remove(speakerId);
    } else {
      updated[speakerId] = newName.trim();
    }
    await updateMeeting(meetingId: meetingId, speakerMap: updated);
  }

  /// Idempotently registers a recorded audio chunk.
  Future<MeetingChunkEntity> upsertChunk({
    required String meetingId,
    required int sequenceNumber,
    required String filePath,
    required int startOffsetSeconds,
    required int endOffsetSeconds,
    required int durationSeconds,
  }) async {
    final existing = await (_db.select(_db.meetingChunks)
          ..where((t) =>
              t.meetingId.equals(meetingId) &
              t.sequenceNumber.equals(sequenceNumber)))
        .getSingleOrNull();

    final now = DateTime.now();
    if (existing != null) {
      return _mapChunk(existing);
    }

    final id = _uuid.v4();
    await _db.into(_db.meetingChunks).insert(
          MeetingChunksCompanion.insert(
            id: id,
            meetingId: meetingId,
            sequenceNumber: sequenceNumber,
            filePath: filePath,
            startOffsetSeconds: Value(startOffsetSeconds),
            endOffsetSeconds: Value(endOffsetSeconds),
            durationSeconds: Value(durationSeconds),
            processingStatus: const Value('pending'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    final row = await (_db.select(_db.meetingChunks)
          ..where((t) => t.id.equals(id)))
        .getSingle();
    return _mapChunk(row);
  }

  Future<void> updateChunkStatus({
    required String chunkId,
    required ChunkStatus status,
    int? retryCount,
    String? errorMessage,
  }) async {
    await (_db.update(_db.meetingChunks)..where((t) => t.id.equals(chunkId)))
        .write(
      MeetingChunksCompanion(
        processingStatus: Value(status.code),
        retryCount:
            retryCount != null ? Value(retryCount) : const Value.absent(),
        errorMessage: Value(errorMessage),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Idempotently adds a transcript segment (prevents duplicates on retry).
  Future<MeetingTranscriptSegmentEntity> addTranscriptSegment({
    String? id,
    required String meetingId,
    String? chunkId,
    required int sequenceNumber,
    required String speakerId,
    required int startTimeSeconds,
    required int endTimeSeconds,
    required String originalText,
    required DetectedLanguage detectedLanguage,
  }) async {
    final existing = await (_db.select(_db.meetingTranscriptSegments)
          ..where((t) =>
              t.meetingId.equals(meetingId) &
              t.sequenceNumber.equals(sequenceNumber)))
        .getSingleOrNull();
    if (existing != null) {
      return _mapSegment(existing);
    }

    final segId = id ?? _uuid.v4();
    await _db.into(_db.meetingTranscriptSegments).insert(
          MeetingTranscriptSegmentsCompanion.insert(
            id: segId,
            meetingId: meetingId,
            chunkId: Value(chunkId),
            sequenceNumber: sequenceNumber,
            speakerId: Value(speakerId),
            startTimeSeconds: Value(startTimeSeconds),
            endTimeSeconds: Value(endTimeSeconds),
            originalText: originalText,
            detectedLanguage: Value(detectedLanguage.code),
            createdAt: Value(DateTime.now()),
          ),
        );
    final row = await (_db.select(_db.meetingTranscriptSegments)
          ..where((t) => t.id.equals(segId)))
        .getSingle();
    return _mapSegment(row);
  }

  Future<void> insertNote({
    String? id,
    required String meetingId,
    required NoteCategory category,
    required String content,
    String importance = 'normal',
    List<String> sourceSegmentIds = const [],
  }) async {
    final now = DateTime.now();
    await _db.into(_db.meetingNotes).insert(
          MeetingNotesCompanion.insert(
            id: id ?? _uuid.v4(),
            meetingId: meetingId,
            category: category.code,
            content: content,
            importance: Value(importance),
            sourceSegmentIdsJson: Value(jsonEncode(sourceSegmentIds)),
            historyJson: const Value('[]'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> updateNoteContent({
    required String noteId,
    required String newContent,
    List<String>? addSourceSegmentIds,
    bool markAsEdited = false,
  }) async {
    final existing = await (_db.select(_db.meetingNotes)
          ..where((t) => t.id.equals(noteId)))
        .getSingleOrNull();
    if (existing == null) return;

    final history = MeetingNoteEntity.decodeStringList(existing.historyJson);
    if (existing.content != newContent) {
      history.add(existing.content);
    }

    final sources =
        MeetingNoteEntity.decodeStringList(existing.sourceSegmentIdsJson);
    if (addSourceSegmentIds != null) {
      for (final s in addSourceSegmentIds) {
        if (!sources.contains(s)) sources.add(s);
      }
    }

    await (_db.update(_db.meetingNotes)..where((t) => t.id.equals(noteId)))
        .write(
      MeetingNotesCompanion(
        content: Value(newContent),
        historyJson: Value(jsonEncode(history)),
        sourceSegmentIdsJson: Value(jsonEncode(sources)),
        isEdited: markAsEdited ? const Value(true) : const Value.absent(),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> insertActionItem({
    String? id,
    required String meetingId,
    required String title,
    String? description,
    String? assignee,
    DateTime? dueDate,
    String? dueDateText,
    List<String> sourceSegmentIds = const [],
  }) async {
    final now = DateTime.now();
    await _db.into(_db.meetingActionItems).insert(
          MeetingActionItemsCompanion.insert(
            id: id ?? _uuid.v4(),
            meetingId: meetingId,
            title: title,
            description: Value(description),
            assignee: Value(assignee),
            dueDate: Value(dueDate),
            dueDateText: Value(dueDateText),
            status: const Value('pending_confirmation'),
            sourceSegmentIdsJson: Value(jsonEncode(sourceSegmentIds)),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> updateActionItem({
    required String actionItemId,
    String? title,
    String? description,
    String? assignee,
    DateTime? dueDate,
    String? dueDateText,
    ActionItemStatus? status,
    String? taskId,
    List<String>? addSourceSegmentIds,
  }) async {
    final existing = await (_db.select(_db.meetingActionItems)
          ..where((t) => t.id.equals(actionItemId)))
        .getSingleOrNull();
    if (existing == null) return;

    final sources =
        MeetingNoteEntity.decodeStringList(existing.sourceSegmentIdsJson);
    if (addSourceSegmentIds != null) {
      for (final s in addSourceSegmentIds) {
        if (!sources.contains(s)) sources.add(s);
      }
    }

    await (_db.update(_db.meetingActionItems)
          ..where((t) => t.id.equals(actionItemId)))
        .write(
      MeetingActionItemsCompanion(
        title: title != null ? Value(title) : const Value.absent(),
        description:
            description != null ? Value(description) : const Value.absent(),
        assignee: assignee != null ? Value(assignee) : const Value.absent(),
        dueDate: dueDate != null ? Value(dueDate) : const Value.absent(),
        dueDateText:
            dueDateText != null ? Value(dueDateText) : const Value.absent(),
        status: status != null ? Value(status.code) : const Value.absent(),
        taskId: taskId != null ? Value(taskId) : const Value.absent(),
        sourceSegmentIdsJson: Value(jsonEncode(sources)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Approves a detected action item and creates a linked TaskMitra task.
  Future<String?> approveActionItemToTask({
    required String actionItemId,
    String? overrideTitle,
    String? overrideDescription,
    DateTime? overrideDueDate,
    String? overrideProjectId,
  }) async {
    final row = await (_db.select(_db.meetingActionItems)
          ..where((t) => t.id.equals(actionItemId)))
        .getSingleOrNull();
    if (row == null) return null;

    final meeting = await getMeeting(row.meetingId);
    final taskId = _uuid.v4();
    final now = DateTime.now();

    final notesBuffer = StringBuffer();
    if ((overrideDescription ?? row.description)?.trim().isNotEmpty == true) {
      notesBuffer.writeln((overrideDescription ?? row.description)!.trim());
    }
    if (row.assignee?.trim().isNotEmpty == true) {
      notesBuffer.writeln('Assignee: ${row.assignee!.trim()}');
    }
    if (meeting != null) {
      notesBuffer.writeln('From Mitra Meeting: ${meeting.title}');
    }

    await _db.transaction(() async {
      await _db.into(_db.tasks).insert(
            TasksCompanion.insert(
              id: taskId,
              title: (overrideTitle ?? row.title).trim(),
              notes: Value(notesBuffer.toString().trim().isEmpty
                  ? null
                  : notesBuffer.toString().trim()),
              dueDate: Value(overrideDueDate ?? row.dueDate),
              projectId: Value(overrideProjectId ?? meeting?.projectId),
              priority: const Value(2),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );

      await (_db.update(_db.meetingActionItems)
            ..where((t) => t.id.equals(actionItemId)))
          .write(
        MeetingActionItemsCompanion(
          taskId: Value(taskId),
          status: Value(ActionItemStatus.approved.code),
          updatedAt: Value(now),
        ),
      );
    });

    return taskId;
  }

  /// Watches completion status of all TaskMitra tasks linked to a meeting.
  Stream<Map<String, bool>> watchLinkedTaskCompletionMap(String meetingId) {
    final query = _db.select(_db.meetingActionItems).join([
      innerJoin(
        _db.tasks,
        _db.tasks.id.equalsExp(_db.meetingActionItems.taskId),
      ),
    ])
      ..where(_db.meetingActionItems.meetingId.equals(meetingId));

    return query.watch().map((rows) {
      final map = <String, bool>{};
      for (final row in rows) {
        final task = row.readTable(_db.tasks);
        map[task.id] = task.isCompleted;
      }
      return map;
    });
  }

  /// Turns any note line or checkbox into a real TaskMitra task and links it
  /// back to the meeting note via [MeetingActionItems].
  Future<String> createTaskFromNoteLine({
    required String meetingId,
    required String title,
    String? projectId,
    DateTime? dueDate,
  }) async {
    final meeting = await getMeeting(meetingId);
    final taskId = _uuid.v4();
    final actionId = _uuid.v4();
    final now = DateTime.now();
    final cleanTitle = title.trim();

    await _db.transaction(() async {
      await _db.into(_db.tasks).insert(
            TasksCompanion.insert(
              id: taskId,
              title: cleanTitle,
              notes: Value(meeting != null
                  ? 'From Meeting: ${meeting.title}'
                  : 'From Meeting Note'),
              dueDate: Value(dueDate),
              projectId: Value(projectId ?? meeting?.projectId),
              priority: const Value(2),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );

      await _db.into(_db.meetingActionItems).insert(
            MeetingActionItemsCompanion.insert(
              id: actionId,
              meetingId: meetingId,
              taskId: Value(taskId),
              title: cleanTitle,
              dueDate: Value(dueDate),
              status: Value(ActionItemStatus.approved.code),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    });

    return taskId;
  }

  /// Permanently deletes a meeting, all associated DB records, and local audio files.
  Future<void> deleteMeetingPermanently(String meetingId) async {
    final meeting = await getMeeting(meetingId);
    await _db.transaction(() async {
      await (_db.delete(_db.meetingActionItems)
            ..where((t) => t.meetingId.equals(meetingId)))
          .go();
      await (_db.delete(_db.meetingNotes)
            ..where((t) => t.meetingId.equals(meetingId)))
          .go();
      await (_db.delete(_db.meetingTranscriptSegments)
            ..where((t) => t.meetingId.equals(meetingId)))
          .go();
      await (_db.delete(_db.meetingChunks)
            ..where((t) => t.meetingId.equals(meetingId)))
          .go();
      await (_db.delete(_db.meetings)..where((t) => t.id.equals(meetingId)))
          .go();
    });

    if (meeting?.audioDirectoryPath != null) {
      try {
        final dir = Directory(meeting!.audioDirectoryPath!);
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      } catch (_) {}
    }
  }
}
