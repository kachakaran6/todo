import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/matrix/domain/matrix_quadrant.dart';
import 'package:orbit_todo/features/tasks/domain/task_entity.dart';
import 'package:orbit_todo/features/tasks/domain/task_priority.dart';

TaskEntity _createTask({
  String id = 'task_1',
  String title = 'Sample Task',
  int priority = 0,
  DateTime? dueDate,
  bool isCompleted = false,
}) {
  final now = DateTime.now();
  return TaskEntity(
    task: Task(
      id: id,
      title: title,
      isCompleted: isCompleted,
      dueDate: dueDate,
      priority: priority,
      sortOrder: 0,
      focusSessions: 0,
      isArchived: false,
      isDeleted: false,
      createdAt: now,
      updatedAt: now,
    ),
  );
}

void main() {
  group('MatrixCategorizer Urgency and Importance logic', () {
    test('Overdue tasks are marked urgent', () {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final task = _createTask(
        title: 'Overdue task',
        priority: TaskPriority.none.value,
        dueDate: yesterday,
      );

      expect(MatrixCategorizer.isTaskUrgent(task), isTrue);
    });

    test('Tasks due today are marked urgent', () {
      final today = DateTime.now();
      final task = _createTask(
        title: 'Today task',
        priority: TaskPriority.none.value,
        dueDate: today,
      );

      expect(MatrixCategorizer.isTaskUrgent(task), isTrue);
    });

    test('Tasks due within 48 hours are marked urgent', () {
      final tomorrow = DateTime.now().add(const Duration(hours: 24));
      final task = _createTask(
        title: 'Tomorrow task',
        priority: TaskPriority.none.value,
        dueDate: tomorrow,
      );

      expect(MatrixCategorizer.isTaskUrgent(task), isTrue);
    });

    test('Tasks due in 10 days with no urgent priority are not urgent', () {
      final nextWeek = DateTime.now().add(const Duration(days: 10));
      final task = _createTask(
        title: 'Future task',
        priority: TaskPriority.low.value,
        dueDate: nextWeek,
      );

      expect(MatrixCategorizer.isTaskUrgent(task), isFalse);
    });

    test('Urgent priority tasks are always urgent even without due date', () {
      final task = _createTask(
        title: 'Critical bug',
        priority: TaskPriority.urgent.value,
      );

      expect(MatrixCategorizer.isTaskUrgent(task), isTrue);
    });

    test('Important tasks are high or urgent priority', () {
      final urgentTask = _createTask(priority: TaskPriority.urgent.value);
      final highTask = _createTask(priority: TaskPriority.high.value);
      final mediumTask = _createTask(priority: TaskPriority.medium.value);
      final lowTask = _createTask(priority: TaskPriority.low.value);
      final noneTask = _createTask(priority: TaskPriority.none.value);

      expect(MatrixCategorizer.isTaskImportant(urgentTask), isTrue);
      expect(MatrixCategorizer.isTaskImportant(highTask), isTrue);
      expect(MatrixCategorizer.isTaskImportant(mediumTask), isFalse);
      expect(MatrixCategorizer.isTaskImportant(lowTask), isFalse);
      expect(MatrixCategorizer.isTaskImportant(noneTask), isFalse);
    });
  });

  group('Smart Eisenhower Categorization (Urgency × Importance)', () {
    test('Q1 (Do First): Urgent AND Important', () {
      // Urgent priority task
      final q1Urgent = _createTask(priority: TaskPriority.urgent.value);
      expect(MatrixCategorizer.categorize(q1Urgent), equals(MatrixQuadrantType.q1));

      // High priority task due today
      final q1HighDueToday = _createTask(
        priority: TaskPriority.high.value,
        dueDate: DateTime.now(),
      );
      expect(MatrixCategorizer.categorize(q1HighDueToday), equals(MatrixQuadrantType.q1));
    });

    test('Q2 (Schedule): Important AND NOT Urgent', () {
      // High priority task scheduled in 2 weeks
      final q2Task = _createTask(
        priority: TaskPriority.high.value,
        dueDate: DateTime.now().add(const Duration(days: 14)),
      );
      expect(MatrixCategorizer.categorize(q2Task), equals(MatrixQuadrantType.q2));

      // High priority task with no due date
      final q2NoDate = _createTask(
        priority: TaskPriority.high.value,
      );
      expect(MatrixCategorizer.categorize(q2NoDate), equals(MatrixQuadrantType.q2));
    });

    test('Q3 (Delegate): Urgent AND NOT Important', () {
      // Low priority task due today (chore/errand)
      final q3LowToday = _createTask(
        priority: TaskPriority.low.value,
        dueDate: DateTime.now(),
      );
      expect(MatrixCategorizer.categorize(q3LowToday), equals(MatrixQuadrantType.q3));

      // Medium priority task overdue
      final q3MedOverdue = _createTask(
        priority: TaskPriority.medium.value,
        dueDate: DateTime.now().subtract(const Duration(days: 2)),
      );
      expect(MatrixCategorizer.categorize(q3MedOverdue), equals(MatrixQuadrantType.q3));

      // Default none priority task due today
      final q3NoneToday = _createTask(
        priority: TaskPriority.none.value,
        dueDate: DateTime.now(),
      );
      expect(MatrixCategorizer.categorize(q3NoneToday), equals(MatrixQuadrantType.q3));
    });

    test('Q4 (Backlog): NOT Urgent AND NOT Important', () {
      // Low priority task with no due date
      final q4Low = _createTask(
        priority: TaskPriority.low.value,
      );
      expect(MatrixCategorizer.categorize(q4Low), equals(MatrixQuadrantType.q4));

      // None priority task with no due date
      final q4None = _createTask(
        priority: TaskPriority.none.value,
      );
      expect(MatrixCategorizer.categorize(q4None), equals(MatrixQuadrantType.q4));
    });
  });

  group('Priority Levels Categorization Mode', () {
    test('Direct priority level mapping', () {
      final urgent = _createTask(priority: TaskPriority.urgent.value);
      final high = _createTask(priority: TaskPriority.high.value);
      final medium = _createTask(priority: TaskPriority.medium.value);
      final low = _createTask(priority: TaskPriority.low.value);
      final none = _createTask(priority: TaskPriority.none.value);

      expect(
        MatrixCategorizer.categorize(urgent, mode: MatrixCategorizationMode.priorityLevels),
        equals(MatrixQuadrantType.q1),
      );
      expect(
        MatrixCategorizer.categorize(high, mode: MatrixCategorizationMode.priorityLevels),
        equals(MatrixQuadrantType.q2),
      );
      expect(
        MatrixCategorizer.categorize(medium, mode: MatrixCategorizationMode.priorityLevels),
        equals(MatrixQuadrantType.q3),
      );
      expect(
        MatrixCategorizer.categorize(low, mode: MatrixCategorizationMode.priorityLevels),
        equals(MatrixQuadrantType.q4),
      );
      expect(
        MatrixCategorizer.categorize(none, mode: MatrixCategorizationMode.priorityLevels),
        equals(MatrixQuadrantType.q4),
      );
    });
  });
}
