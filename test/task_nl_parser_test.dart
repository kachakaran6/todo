import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/tasks/domain/task_nl_parser.dart';
import 'package:orbit_todo/features/tasks/domain/task_priority.dart';

void main() {
  // Fixed reference: Wednesday, 2 Dec 2026
  final refNow = DateTime(2026, 12, 2, 10, 0);
  final projects = [
    Project(
      id: 'p-work',
      name: 'Work',
      colorHex: '#107FB2',
      icon: 'work',
      sortOrder: 0,
      isArchived: false,
      createdAt: refNow,
      updatedAt: refNow,
    ),
    Project(
      id: 'p-home',
      name: 'Home',
      colorHex: '#218355',
      icon: 'home',
      sortOrder: 1,
      isArchived: false,
      createdAt: refNow,
      updatedAt: refNow,
    ),
  ];

  group('parseTaskInput (30+ phrases)', () {
    test('parses dates, times, priorities, and projects', () {
      final cases = <(String, String, DateTime?, String?, TaskPriority?, String?)>[
        ('Buy milk', 'Buy milk', null, null, null, null),
        ('Call Raj today', 'Call Raj', DateTime(2026, 12, 2), null, null, null),
        ('Call Raj tomorrow', 'Call Raj', DateTime(2026, 12, 3), null, null, null),
        ('Call Raj tmr', 'Call Raj', DateTime(2026, 12, 3), null, null, null),
        ('Pay bills next week', 'Pay bills', DateTime(2026, 12, 7), null, null, null),
        ('Follow up in 3 days', 'Follow up', DateTime(2026, 12, 5), null, null, null),
        ('Dentist in 1 day', 'Dentist', DateTime(2026, 12, 3), null, null, null),
        ('Review PR mon', 'Review PR', DateTime(2026, 12, 7), null, null, null),
        ('Sync tue', 'Sync', DateTime(2026, 12, 8), null, null, null),
        ('Demo wed', 'Demo', DateTime(2026, 12, 9), null, null, null),
        ('Standup thu', 'Standup', DateTime(2026, 12, 3), null, null, null),
        ('Deploy fri', 'Deploy', DateTime(2026, 12, 4), null, null, null),
        ('Groceries sat', 'Groceries', DateTime(2026, 12, 5), null, null, null),
        ('Rest sun', 'Rest', DateTime(2026, 12, 6), null, null, null),
        ('Team lunch monday', 'Team lunch', DateTime(2026, 12, 7), null, null, null),
        ('Sprint retro friday', 'Sprint retro', DateTime(2026, 12, 4), null, null, null),
        ('Call Raj 5pm', 'Call Raj', null, '17:00', null, null),
        ('Call Raj 5:30pm', 'Call Raj', null, '17:30', null, null),
        ('Call Raj 5:30 pm', 'Call Raj', null, '17:30', null, null),
        ('Call Raj at 5', 'Call Raj', null, '05:00', null, null),
        ('Meeting 17:30', 'Meeting', null, '17:30', null, null),
        ('Morning jog 7:00am', 'Morning jog', null, '07:00', null, null),
        ('Midnight check 12am', 'Midnight check', null, '00:00', null, null),
        ('Noon call 12pm', 'Noon call', null, '12:00', null, null),
        ('Fix bug !high', 'Fix bug', null, null, TaskPriority.high, null),
        ('Fix bug !med', 'Fix bug', null, null, TaskPriority.medium, null),
        ('Fix bug !medium', 'Fix bug', null, null, TaskPriority.medium, null),
        ('Fix bug !low', 'Fix bug', null, null, TaskPriority.low, null),
        ('Fix bug !1', 'Fix bug', null, null, TaskPriority.low, null),
        ('Fix bug !2', 'Fix bug', null, null, TaskPriority.medium, null),
        ('Fix bug !3', 'Fix bug', null, null, TaskPriority.high, null),
        ('Send invoice #Work', 'Send invoice', null, null, null, 'p-work'),
        ('Clean kitchen #home', 'Clean kitchen', null, null, null, 'p-home'),
        (
          'Call Raj tomorrow 5pm !high #Work',
          'Call Raj',
          DateTime(2026, 12, 3),
          '17:00',
          TaskPriority.high,
          'p-work',
        ),
        (
          'Buy 3 apples today at 6pm !low #hom',
          'Buy 3 apples',
          DateTime(2026, 12, 2),
          '18:00',
          TaskPriority.low,
          'p-home',
        ),
      ];

      expect(cases.length, greaterThanOrEqualTo(30));

      for (final (raw, expectedTitle, expectedDate, expectedTime, expectedPrio, expectedProj) in cases) {
        final parsed = parseTaskInput(raw, now: refNow, projects: projects);
        expect(parsed.cleanTitle, expectedTitle, reason: 'cleanTitle for "$raw"');
        expect(parsed.dueDate, expectedDate, reason: 'dueDate for "$raw"');
        expect(parsed.dueTime, expectedTime, reason: 'dueTime for "$raw"');
        expect(parsed.priority, expectedPrio, reason: 'priority for "$raw"');
        expect(parsed.projectId, expectedProj, reason: 'projectId for "$raw"');
      }
    });
  });
}
