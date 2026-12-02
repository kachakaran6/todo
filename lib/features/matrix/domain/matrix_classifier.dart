import '../../tasks/domain/task_entity.dart';
import '../../tasks/domain/task_priority.dart';

enum MatrixBucket {
  doFirst,
  schedule,
  delegate,
  someday;

  String get title => switch (this) {
        MatrixBucket.doFirst => 'Do first',
        MatrixBucket.schedule => 'Schedule',
        MatrixBucket.delegate => 'Delegate',
        MatrixBucket.someday => 'Someday',
      };

  String get subtitle => switch (this) {
        MatrixBucket.doFirst => 'Urgent and important',
        MatrixBucket.schedule => 'Important, not urgent',
        MatrixBucket.delegate => 'Urgent, not important',
        MatrixBucket.someday => 'Not urgent, not important',
      };

  bool get isUrgent =>
      this == MatrixBucket.doFirst || this == MatrixBucket.delegate;

  bool get isImportant =>
      this == MatrixBucket.doFirst || this == MatrixBucket.schedule;
}

/// Pure, deterministic Eisenhower Matrix classifier (single source of truth).
///
/// Formula:
///   urgent    = urgentOverride ?? (smartSort && (overdue || dueToday))
///   important = importantOverride ?? (priority in [medium, high, urgent])
MatrixBucket classifyTask(
  TaskEntity task, {
  bool smartSort = true,
  DateTime? now,
}) {
  final refNow = now ?? DateTime.now();
  final today = DateTime(refNow.year, refNow.month, refNow.day);

  bool isOverdueOrToday() {
    final due = task.dueDate;
    if (due == null) return false;
    final d = DateTime(due.year, due.month, due.day);
    return !d.isAfter(today);
  }

  final urgent =
      task.urgentOverride ?? (smartSort && isOverdueOrToday());
  final important = task.importantOverride ??
      (task.priority == TaskPriority.medium ||
          task.priority == TaskPriority.high ||
          task.priority == TaskPriority.urgent);

  if (urgent && important) return MatrixBucket.doFirst;
  if (!urgent && important) return MatrixBucket.schedule;
  if (urgent && !important) return MatrixBucket.delegate;
  return MatrixBucket.someday;
}

class MatrixSnapshot {
  const MatrixSnapshot({
    required this.doFirst,
    required this.schedule,
    required this.delegate,
    required this.someday,
    required this.openCount,
    required this.doneTodayCount,
  });

  final List<TaskEntity> doFirst;
  final List<TaskEntity> schedule;
  final List<TaskEntity> delegate;
  final List<TaskEntity> someday;
  final int openCount;
  final int doneTodayCount;

  List<TaskEntity> bucket(MatrixBucket b) => switch (b) {
        MatrixBucket.doFirst => doFirst,
        MatrixBucket.schedule => schedule,
        MatrixBucket.delegate => delegate,
        MatrixBucket.someday => someday,
      };
}

MatrixSnapshot buildMatrixSnapshot(
  List<TaskEntity> tasks, {
  bool smartSort = true,
  bool includeDone = false,
  DateTime? now,
}) {
  final refNow = now ?? DateTime.now();
  final q1 = <TaskEntity>[];
  final q2 = <TaskEntity>[];
  final q3 = <TaskEntity>[];
  final q4 = <TaskEntity>[];

  var openCount = 0;
  var doneTodayCount = 0;

  for (final t in tasks) {
    if (!t.isCompleted) {
      openCount++;
    } else if (t.completedAt != null &&
        t.completedAt!.year == refNow.year &&
        t.completedAt!.month == refNow.month &&
        t.completedAt!.day == refNow.day) {
      doneTodayCount++;
    }

    if (t.isCompleted && !includeDone) continue;

    switch (classifyTask(t, smartSort: smartSort, now: refNow)) {
      case MatrixBucket.doFirst:
        q1.add(t);
      case MatrixBucket.schedule:
        q2.add(t);
      case MatrixBucket.delegate:
        q3.add(t);
      case MatrixBucket.someday:
        q4.add(t);
    }
  }

  return MatrixSnapshot(
    doFirst: q1,
    schedule: q2,
    delegate: q3,
    someday: q4,
    openCount: openCount,
    doneTodayCount: doneTodayCount,
  );
}
