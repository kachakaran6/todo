import 'package:flutter/material.dart';
import '../../tasks/domain/task_entity.dart';
import '../../tasks/domain/task_priority.dart';

/// The 4 Eisenhower Matrix quadrants.
enum MatrixQuadrantType {
  q1(
    id: 'I',
    name: 'Do First',
    description: 'Urgent & Important',
    subtitle: 'Crises, deadlines & pressing issues',
    color: Color(0xFFEF4444),
    darkColor: Color(0xFFF87171),
    icon: Icons.local_fire_department_rounded,
    defaultPriority: TaskPriority.urgent,
  ),
  q2(
    id: 'II',
    name: 'Schedule',
    description: 'Not Urgent & Important',
    subtitle: 'Strategic planning & long-term goals',
    color: Color(0xFFF59E0B),
    darkColor: Color(0xFFFBBF24),
    icon: Icons.calendar_today_rounded,
    defaultPriority: TaskPriority.high,
  ),
  q3(
    id: 'III',
    name: 'Delegate',
    description: 'Urgent & Not Important',
    subtitle: 'Routine chores, quick errands & tasks',
    color: Color(0xFF3B82F6),
    darkColor: Color(0xFF60A5FA),
    icon: Icons.group_outlined,
    defaultPriority: TaskPriority.medium,
  ),
  q4(
    id: 'IV',
    name: 'Backlog',
    description: 'Not Urgent & Not Important',
    subtitle: 'Someday ideas & low-impact tasks',
    color: Color(0xFF10B981),
    darkColor: Color(0xFF34D399),
    icon: Icons.inventory_2_outlined,
    defaultPriority: TaskPriority.low,
  );

  const MatrixQuadrantType({
    required this.id,
    required this.name,
    required this.description,
    required this.subtitle,
    required this.color,
    required this.darkColor,
    required this.icon,
    required this.defaultPriority,
  });

  final String id;
  final String name;
  final String description;
  final String subtitle;
  final Color color;
  final Color darkColor;
  final IconData icon;
  final TaskPriority defaultPriority;

  Color colorFor(Brightness brightness) =>
      brightness == Brightness.light ? color : darkColor;
}

/// Categorization mode for the matrix.
enum MatrixCategorizationMode {
  smartEisenhower('Smart Eisenhower (Urgency × Importance)'),
  priorityLevels('Priority Levels');

  const MatrixCategorizationMode(this.label);
  final String label;
}

/// Helper for categorizing tasks into the 4 Eisenhower quadrants.
class MatrixCategorizer {
  /// Checks if a task is "Urgent" in the Eisenhower sense.
  /// A task is urgent if it has an urgent priority, is overdue, is due today,
  /// or is due within the next 48 hours.
  static bool isTaskUrgent(TaskEntity task) {
    if (task.priority == TaskPriority.urgent) return true;
    if (task.isOverdue || task.isDueToday) return true;
    if (task.dueDate != null) {
      final now = DateTime.now();
      final diff = task.dueDate!.difference(now);
      if (!diff.isNegative && diff.inHours <= 48) {
        return true;
      }
    }
    return false;
  }

  /// Checks if a task is "Important" in the Eisenhower sense.
  /// A task is important if marked high or urgent priority.
  static bool isTaskImportant(TaskEntity task) {
    return task.priority == TaskPriority.urgent ||
        task.priority == TaskPriority.high;
  }

  /// Classifies [task] into its appropriate [MatrixQuadrantType].
  static MatrixQuadrantType categorize(
    TaskEntity task, {
    MatrixCategorizationMode mode = MatrixCategorizationMode.smartEisenhower,
  }) {
    if (mode == MatrixCategorizationMode.priorityLevels) {
      return switch (task.priority) {
        TaskPriority.urgent => MatrixQuadrantType.q1,
        TaskPriority.high => MatrixQuadrantType.q2,
        TaskPriority.medium => MatrixQuadrantType.q3,
        TaskPriority.low || TaskPriority.none => MatrixQuadrantType.q4,
      };
    }

    final urgent = isTaskUrgent(task);
    final important = isTaskImportant(task);

    if (urgent && important) {
      return MatrixQuadrantType.q1;
    } else if (!urgent && important) {
      return MatrixQuadrantType.q2;
    } else if (urgent && !important) {
      return MatrixQuadrantType.q3;
    } else {
      return MatrixQuadrantType.q4;
    }
  }
}
