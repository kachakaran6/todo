import 'package:drift/drift.dart';

/// Drift table definition for Tasks.
/// Stores all task data with proper column types and defaults.
class Tasks extends Table {
  // Primary key — UUID string
  TextColumn get id => text()();

  // Core fields
  TextColumn get title => text()();
  TextColumn get notes => text().nullable()();

  // Completion state
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();

  // Scheduling
  DateTimeColumn get dueDate => dateTime().nullable()();
  TextColumn get dueTime => text().nullable()(); // "HH:mm" format
  DateTimeColumn get startDate => dateTime().nullable()();

  // Priority: 0=none, 1=low, 2=medium, 3=high, 4=urgent
  IntColumn get priority => integer().withDefault(const Constant(0))();

  // Organisation
  TextColumn get projectId => text().nullable().references(Projects, #id)();
  IntColumn get estimatedMinutes => integer().nullable()();
  TextColumn get recurrenceRule => text().nullable()(); // RFC-like rule JSON

  // Ordering
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  // Matrix overrides & Focus tracking (v4)
  BoolColumn get urgentOverride => boolean().nullable()();
  BoolColumn get importantOverride => boolean().nullable()();
  IntColumn get focusSessions => integer().withDefault(const Constant(0))();
  DateTimeColumn get remindAt => dateTime().nullable()();

  // Delegation / assignment (v6)
  TextColumn get assignee => text().nullable()();

  // Soft delete / archive
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  // Audit
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Drift table definition for Projects / Lists.
class Projects extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get colorHex => text().withDefault(const Constant('#4F46E5'))();
  TextColumn get icon => text().withDefault(const Constant('list'))(); // icon name
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Drift table definition for Tags / Labels.
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get colorHex => text().withDefault(const Constant('#6B7280'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Many-to-many: Tasks <-> Tags
class TaskTags extends Table {
  TextColumn get taskId => text().references(Tasks, #id)();
  TextColumn get tagId => text().references(Tags, #id)();

  @override
  Set<Column> get primaryKey => {taskId, tagId};
}

/// Subtasks belonging to a parent task.
class Subtasks extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text().references(Tasks, #id)();
  TextColumn get title => text()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Links / attachments stored with a task.
class TaskLinks extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text().references(Tasks, #id)();
  TextColumn get url => text()();
  TextColumn get title => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Key-value store for user preferences.
class UserPreferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()(); // JSON encoded

  @override
  Set<Column> get primaryKey => {key};
}

/// Smart list definitions — serialized filter query.
class SmartLists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text().withDefault(const Constant('filter_list'))();
  TextColumn get filterJson => text()(); // JSON serialized filter
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Custom field definitions (PRD Section 4.4).
class CustomFieldDefinitions extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().nullable().references(Projects, #id)(); // null = global
  TextColumn get name => text()();
  TextColumn get type => text()(); // text, number, checkbox, single_select, date, url
  TextColumn get optionsJson => text().nullable()(); // JSON list for single_select
  TextColumn get defaultValue => text().nullable()();
  BoolColumn get isVisibleInDetails => boolean().withDefault(const Constant(true))();
  BoolColumn get isVisibleInRow => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Stored values for custom fields.
class CustomFieldValues extends Table {
  TextColumn get id => text()();
  TextColumn get fieldId => text().references(CustomFieldDefinitions, #id)();
  TextColumn get taskId => text().references(Tasks, #id)();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Saved task templates (PRD Section 4.5).
class TaskTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get notes => text().nullable()();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  TextColumn get projectId => text().nullable().references(Projects, #id)();
  TextColumn get subtasksJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Scheduled local task reminders & alarms (PRD Section 5.3).
class Reminders extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text().references(Tasks, #id)();
  DateTimeColumn get scheduledTime => dateTime()();
  IntColumn get offsetMinutes => integer().withDefault(const Constant(0))(); // 0 = at due time
  BoolColumn get isTriggered => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Habits table definition for Habit Tracker feature.
class Habits extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get icon => text().withDefault(const Constant('star'))();
  TextColumn get colorHex => text().withDefault(const Constant('#3B82F6'))();
  IntColumn get targetCount => integer().withDefault(const Constant(1))();
  TextColumn get unit => text().nullable()(); // "Cups", "Pages", "Mins", etc.
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Daily logs for habits.
class HabitLogs extends Table {
  TextColumn get id => text()();
  TextColumn get habitId => text().references(Habits, #id)();
  DateTimeColumn get date => dateTime()(); // Truncated to day
  IntColumn get count => integer().withDefault(const Constant(0))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Completed or in-progress Focus / Pomodoro sessions (v4).
class FocusSessions extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text().nullable().references(Tasks, #id)();
  TextColumn get kind => text()(); // focus | short | long | stopwatch
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime()();
  IntColumn get plannedSeconds => integer()();
  BoolColumn get completed => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mitra Intelligence: Recorded meetings (v5).
class Meetings extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().nullable().references(Projects, #id)();
  TextColumn get title => text()();
  TextColumn get preferredNotesLanguage =>
      text().withDefault(const Constant('en'))(); // en | hi | gu
  TextColumn get detectedLanguagesJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get status => text().withDefault(
      const Constant('recording'))(); // recording | paused | processing | completed | interrupted
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();
  TextColumn get executiveSummary => text().nullable()();
  TextColumn get audioDirectoryPath => text().nullable()();
  TextColumn get speakerMapJson =>
      text().withDefault(const Constant('{}'))(); // {"Speaker 1": "Karan"}
  BoolColumn get consentConfirmed =>
      boolean().withDefault(const Constant(false))();
  IntColumn get retentionDays => integer().nullable()();
  TextColumn get attendees => text().nullable()();
  TextColumn get agenda => text().nullable()();
  TextColumn get notesBody => text().nullable()();
  TextColumn get decisionsBody => text().nullable()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mitra Intelligence: Incremental audio chunks for crash-safe long meetings (v5).
class MeetingChunks extends Table {
  TextColumn get id => text()();
  TextColumn get meetingId => text().references(Meetings, #id)();
  IntColumn get sequenceNumber => integer()();
  TextColumn get filePath => text()();
  IntColumn get startOffsetSeconds => integer().withDefault(const Constant(0))();
  IntColumn get endOffsetSeconds => integer().withDefault(const Constant(0))();
  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();
  TextColumn get processingStatus => text().withDefault(
      const Constant('pending'))(); // pending | processing | completed | failed
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mitra Intelligence: Incremental transcript segments (v5).
class MeetingTranscriptSegments extends Table {
  TextColumn get id => text()();
  TextColumn get meetingId => text().references(Meetings, #id)();
  TextColumn get chunkId => text().nullable().references(MeetingChunks, #id)();
  IntColumn get sequenceNumber => integer()();
  TextColumn get speakerId =>
      text().withDefault(const Constant('Speaker 1'))();
  IntColumn get startTimeSeconds => integer().withDefault(const Constant(0))();
  IntColumn get endTimeSeconds => integer().withDefault(const Constant(0))();
  TextColumn get originalText => text()();
  TextColumn get detectedLanguage =>
      text().withDefault(const Constant('en'))(); // gu | hi | en | gujlish | hinglish | gu_hi
  TextColumn get processingStatus =>
      text().withDefault(const Constant('completed'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mitra Intelligence: Structured AI notes (v5).
class MeetingNotes extends Table {
  TextColumn get id => text()();
  TextColumn get meetingId => text().references(Meetings, #id)();
  TextColumn get category => text()(); // discussion | decision | idea | deadline | question | announcement
  TextColumn get content => text()();
  TextColumn get importance =>
      text().withDefault(const Constant('normal'))(); // normal | high
  TextColumn get sourceSegmentIdsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get historyJson => text().withDefault(const Constant('[]'))();
  BoolColumn get isEdited => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mitra Intelligence: Extracted action items linked to DoIt tasks (v5).
class MeetingActionItems extends Table {
  TextColumn get id => text()();
  TextColumn get meetingId => text().references(Meetings, #id)();
  TextColumn get taskId => text().nullable().references(Tasks, #id)();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get assignee => text().nullable()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  TextColumn get dueDateText => text().nullable()();
  TextColumn get status => text().withDefault(
      const Constant('pending_confirmation'))(); // pending_confirmation | approved | dismissed
  TextColumn get sourceSegmentIdsJson =>
      text().withDefault(const Constant('[]'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

