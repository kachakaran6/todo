import 'dart:convert';
import 'package:equatable/equatable.dart';

enum MeetingStatus {
  recording,
  paused,
  processing,
  completed,
  interrupted;

  static MeetingStatus fromString(String value) => switch (value) {
        'recording' => MeetingStatus.recording,
        'paused' => MeetingStatus.paused,
        'processing' => MeetingStatus.processing,
        'completed' => MeetingStatus.completed,
        'interrupted' => MeetingStatus.interrupted,
        _ => MeetingStatus.completed,
      };

  String get label => switch (this) {
        MeetingStatus.recording => 'Recording',
        MeetingStatus.paused => 'Paused',
        MeetingStatus.processing => 'Processing',
        MeetingStatus.completed => 'Completed',
        MeetingStatus.interrupted => 'Interrupted',
      };
}

enum NotesLanguage {
  en('en', 'English'),
  hi('hi', 'हिन्दी'),
  gu('gu', 'ગુજરાતી');

  const NotesLanguage(this.code, this.displayName);
  final String code;
  final String displayName;

  static NotesLanguage fromCode(String code) => switch (code) {
        'hi' => NotesLanguage.hi,
        'gu' => NotesLanguage.gu,
        _ => NotesLanguage.en,
      };
}

enum DetectedLanguage {
  en('en', 'English'),
  hi('hi', 'Hindi'),
  gu('gu', 'Gujarati'),
  gujlish('gujlish', 'Gujlish'),
  hinglish('hinglish', 'Hinglish'),
  guHi('gu_hi', 'Gujarati + Hindi');

  const DetectedLanguage(this.code, this.label);
  final String code;
  final String label;

  static DetectedLanguage fromCode(String code) => switch (code) {
        'hi' => DetectedLanguage.hi,
        'gu' => DetectedLanguage.gu,
        'gujlish' => DetectedLanguage.gujlish,
        'hinglish' => DetectedLanguage.hinglish,
        'gu_hi' => DetectedLanguage.guHi,
        _ => DetectedLanguage.en,
      };
}

enum NoteCategory {
  discussion('discussion', 'Discussion Points'),
  decision('decision', 'Decisions'),
  idea('idea', 'Ideas'),
  deadline('deadline', 'Deadlines & Reminders'),
  question('question', 'Questions & Issues'),
  announcement('announcement', 'Announcements');

  const NoteCategory(this.code, this.label);
  final String code;
  final String label;

  static NoteCategory fromCode(String code) => switch (code) {
        'decision' => NoteCategory.decision,
        'idea' => NoteCategory.idea,
        'deadline' => NoteCategory.deadline,
        'question' => NoteCategory.question,
        'announcement' => NoteCategory.announcement,
        _ => NoteCategory.discussion,
      };
}

enum ActionItemStatus {
  pendingConfirmation('pending_confirmation', 'Pending confirmation'),
  approved('approved', 'Added to DoIt'),
  dismissed('dismissed', 'Dismissed');

  const ActionItemStatus(this.code, this.label);
  final String code;
  final String label;

  static ActionItemStatus fromCode(String code) => switch (code) {
        'approved' => ActionItemStatus.approved,
        'dismissed' => ActionItemStatus.dismissed,
        _ => ActionItemStatus.pendingConfirmation,
      };
}

enum ChunkStatus {
  pending('pending'),
  processing('processing'),
  completed('completed'),
  failed('failed');

  const ChunkStatus(this.code);
  final String code;

  static ChunkStatus fromCode(String code) => switch (code) {
        'processing' => ChunkStatus.processing,
        'completed' => ChunkStatus.completed,
        'failed' => ChunkStatus.failed,
        _ => ChunkStatus.pending,
      };
}

class MeetingEntity extends Equatable {
  const MeetingEntity({
    required this.id,
    this.projectId,
    required this.title,
    required this.preferredNotesLanguage,
    required this.detectedLanguages,
    required this.status,
    required this.startedAt,
    this.endedAt,
    required this.durationSeconds,
    this.executiveSummary,
    this.audioDirectoryPath,
    required this.speakerMap,
    required this.consentConfirmed,
    this.retentionDays,
    this.attendees,
    this.agenda,
    this.notesBody,
    this.decisionsBody,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? projectId;
  final String title;
  final NotesLanguage preferredNotesLanguage;
  final List<DetectedLanguage> detectedLanguages;
  final MeetingStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationSeconds;
  final String? executiveSummary;
  final String? audioDirectoryPath;
  final Map<String, String> speakerMap;
  final bool consentConfirmed;
  final int? retentionDays;
  final String? attendees;
  final String? agenda;
  final String? notesBody;
  final String? decisionsBody;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  String resolveSpeakerName(String speakerId) =>
      speakerMap[speakerId] ?? speakerId;

  String get formattedDuration {
    final h = durationSeconds ~/ 3600;
    final m = (durationSeconds % 3600) ~/ 60;
    final s = durationSeconds % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static List<DetectedLanguage> decodeLanguages(String raw) {
    try {
      final list = (jsonDecode(raw) as List<dynamic>).cast<String>();
      return list.map(DetectedLanguage.fromCode).toList();
    } catch (_) {
      return const [];
    }
  }

  static Map<String, String> decodeSpeakerMap(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return const {};
    }
  }

  @override
  List<Object?> get props => [
        id,
        projectId,
        title,
        preferredNotesLanguage,
        detectedLanguages,
        status,
        startedAt,
        endedAt,
        durationSeconds,
        executiveSummary,
        audioDirectoryPath,
        speakerMap,
        consentConfirmed,
        retentionDays,
        attendees,
        agenda,
        notesBody,
        decisionsBody,
        isDeleted,
        createdAt,
        updatedAt,
      ];
}

class MeetingChunkEntity extends Equatable {
  const MeetingChunkEntity({
    required this.id,
    required this.meetingId,
    required this.sequenceNumber,
    required this.filePath,
    required this.startOffsetSeconds,
    required this.endOffsetSeconds,
    required this.durationSeconds,
    required this.processingStatus,
    required this.retryCount,
    this.errorMessage,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String meetingId;
  final int sequenceNumber;
  final String filePath;
  final int startOffsetSeconds;
  final int endOffsetSeconds;
  final int durationSeconds;
  final ChunkStatus processingStatus;
  final int retryCount;
  final String? errorMessage;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [
        id,
        meetingId,
        sequenceNumber,
        filePath,
        startOffsetSeconds,
        endOffsetSeconds,
        durationSeconds,
        processingStatus,
        retryCount,
        errorMessage,
        createdAt,
        updatedAt,
      ];
}

class MeetingTranscriptSegmentEntity extends Equatable {
  const MeetingTranscriptSegmentEntity({
    required this.id,
    required this.meetingId,
    this.chunkId,
    required this.sequenceNumber,
    required this.speakerId,
    required this.startTimeSeconds,
    required this.endTimeSeconds,
    required this.originalText,
    required this.detectedLanguage,
    required this.processingStatus,
    required this.createdAt,
  });

  final String id;
  final String meetingId;
  final String? chunkId;
  final int sequenceNumber;
  final String speakerId;
  final int startTimeSeconds;
  final int endTimeSeconds;
  final String originalText;
  final DetectedLanguage detectedLanguage;
  final String processingStatus;
  final DateTime createdAt;

  String get formattedTimestamp {
    final m = (startTimeSeconds % 3600) ~/ 60;
    final s = startTimeSeconds % 60;
    final h = startTimeSeconds ~/ 3600;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  List<Object?> get props => [
        id,
        meetingId,
        chunkId,
        sequenceNumber,
        speakerId,
        startTimeSeconds,
        endTimeSeconds,
        originalText,
        detectedLanguage,
        processingStatus,
        createdAt,
      ];
}

class MeetingNoteEntity extends Equatable {
  const MeetingNoteEntity({
    required this.id,
    required this.meetingId,
    required this.category,
    required this.content,
    required this.importance,
    required this.sourceSegmentIds,
    required this.history,
    required this.isEdited,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String meetingId;
  final NoteCategory category;
  final String content;
  final String importance;
  final List<String> sourceSegmentIds;
  final List<String> history;
  final bool isEdited;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isHighImportance => importance == 'high';

  static List<String> decodeStringList(String raw) {
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<String>();
    } catch (_) {
      return const [];
    }
  }

  @override
  List<Object?> get props => [
        id,
        meetingId,
        category,
        content,
        importance,
        sourceSegmentIds,
        history,
        isEdited,
        createdAt,
        updatedAt,
      ];
}

class MeetingActionItemEntity extends Equatable {
  const MeetingActionItemEntity({
    required this.id,
    required this.meetingId,
    this.taskId,
    required this.title,
    this.description,
    this.assignee,
    this.dueDate,
    this.dueDateText,
    required this.status,
    required this.sourceSegmentIds,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String meetingId;
  final String? taskId;
  final String title;
  final String? description;
  final String? assignee;
  final DateTime? dueDate;
  final String? dueDateText;
  final ActionItemStatus status;
  final List<String> sourceSegmentIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [
        id,
        meetingId,
        taskId,
        title,
        description,
        assignee,
        dueDate,
        dueDateText,
        status,
        sourceSegmentIds,
        createdAt,
        updatedAt,
      ];
}

class MeetingReport {
  const MeetingReport({
    required this.meeting,
    required this.segments,
    required this.notes,
    required this.actionItems,
  });

  final MeetingEntity meeting;
  final List<MeetingTranscriptSegmentEntity> segments;
  final List<MeetingNoteEntity> notes;
  final List<MeetingActionItemEntity> actionItems;

  List<MeetingNoteEntity> notesFor(NoteCategory category) =>
      notes.where((n) => n.category == category).toList();

  Map<String, List<MeetingActionItemEntity>> get assignedResponsibilities {
    final map = <String, List<MeetingActionItemEntity>>{};
    for (final item in actionItems) {
      if (item.status == ActionItemStatus.dismissed) continue;
      final owner = (item.assignee != null && item.assignee!.trim().isNotEmpty)
          ? item.assignee!.trim()
          : 'Unassigned';
      map.putIfAbsent(owner, () => []).add(item);
    }
    return map;
  }

  String toMarkdown() {
    final b = StringBuffer();
    b.writeln('# ${meeting.title}');
    b.writeln();
    b.writeln('**Date:** ${meeting.startedAt.toLocal().toString().split('.').first}');
    b.writeln('**Duration:** ${meeting.formattedDuration}');
    if (meeting.attendees?.trim().isNotEmpty == true) {
      b.writeln('**Attendees:** ${meeting.attendees!.trim()}');
    }
    if (meeting.detectedLanguages.isNotEmpty) {
      b.writeln(
          '**Languages:** ${meeting.detectedLanguages.map((e) => e.label).join(', ')}');
    }
    b.writeln();
    if (meeting.agenda?.trim().isNotEmpty == true) {
      b.writeln('## Agenda');
      b.writeln(meeting.agenda!.trim());
      b.writeln();
    }
    if (meeting.notesBody?.trim().isNotEmpty == true) {
      b.writeln('## Notes');
      b.writeln(meeting.notesBody!.trim());
      b.writeln();
    }
    if (meeting.decisionsBody?.trim().isNotEmpty == true) {
      b.writeln('## Key Decisions');
      b.writeln(meeting.decisionsBody!.trim());
      b.writeln();
    }
    b.writeln('## Executive Summary');
    b.writeln(meeting.executiveSummary?.trim().isNotEmpty == true
        ? meeting.executiveSummary!
        : 'No summary generated yet.');
    b.writeln();

    void writeSection(String title, NoteCategory cat) {
      final list = notesFor(cat);
      b.writeln('## $title');
      if (list.isEmpty) {
        b.writeln('- None recorded.');
      } else {
        for (final n in list) {
          b.writeln('- ${n.content}');
        }
      }
      b.writeln();
    }

    writeSection('Important Discussion Points', NoteCategory.discussion);
    writeSection('Decisions Made', NoteCategory.decision);

    b.writeln('## Action Items');
    final activeActions =
        actionItems.where((a) => a.status != ActionItemStatus.dismissed).toList();
    if (activeActions.isEmpty) {
      b.writeln('- None recorded.');
    } else {
      for (final a in activeActions) {
        final parts = <String>[a.title];
        if (a.assignee != null && a.assignee!.isNotEmpty) {
          parts.add('Assignee: ${a.assignee}');
        }
        if (a.dueDateText != null && a.dueDateText!.isNotEmpty) {
          parts.add('Due: ${a.dueDateText}');
        }
        parts.add('Status: ${a.status.label}');
        b.writeln('- ${parts.join(' | ')}');
      }
    }
    b.writeln();

    b.writeln('## Assigned Responsibilities');
    if (assignedResponsibilities.isEmpty) {
      b.writeln('- None assigned.');
    } else {
      for (final entry in assignedResponsibilities.entries) {
        b.writeln('- **${entry.key}**: ${entry.value.map((e) => e.title).join('; ')}');
      }
    }
    b.writeln();

    writeSection('Deadlines & Reminders', NoteCategory.deadline);
    writeSection('Important Ideas', NoteCategory.idea);
    writeSection('Unresolved Questions', NoteCategory.question);
    writeSection('Follow-Up & Announcements', NoteCategory.announcement);

    b.writeln('## Complete Transcript');
    if (segments.isEmpty) {
      b.writeln('_No transcript segments recorded._');
    } else {
      for (final s in segments) {
        final speaker = meeting.resolveSpeakerName(s.speakerId);
        b.writeln(
            '- `[${s.formattedTimestamp}]` **$speaker** (${s.detectedLanguage.label}): ${s.originalText}');
      }
    }
    return b.toString();
  }
}
