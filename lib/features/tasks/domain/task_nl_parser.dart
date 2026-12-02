import '../../../data/local/database.dart';
import 'task_priority.dart';

class ParsedToken {
  const ParsedToken({
    required this.raw,
    required this.kind,
    required this.label,
  });

  final String raw;
  final String kind; // 'date' | 'time' | 'priority' | 'project'
  final String label;
}

class ParsedTaskInput {
  const ParsedTaskInput({
    required this.cleanTitle,
    this.dueDate,
    this.dueTime,
    this.priority,
    this.projectId,
    this.projectName,
    this.tokens = const [],
  });

  final String cleanTitle;
  final DateTime? dueDate;
  final String? dueTime; // "HH:mm"
  final TaskPriority? priority;
  final String? projectId;
  final String? projectName;
  final List<ParsedToken> tokens;

  bool get hasAny =>
      dueDate != null ||
      dueTime != null ||
      priority != null ||
      projectId != null;

  String? get humanSummary {
    final parts = <String>[];
    if (dueDate != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
      final diff = due.difference(today).inDays;
      final dateText = switch (diff) {
        0 => 'today',
        1 => 'tomorrow',
        _ =>
          '${_weekdayShort(due.weekday)} ${due.day} ${_monthShort(due.month)}',
      };
      if (dueTime != null) {
        parts.add('Due $dateText, ${_formatTime12(dueTime!)}');
      } else {
        parts.add('Due $dateText');
      }
    } else if (dueTime != null) {
      parts.add('At ${_formatTime12(dueTime!)}');
    }
    if (priority != null && priority != TaskPriority.none) {
      parts.add('${priority!.label} priority');
    }
    if (projectName != null) {
      parts.add('#$projectName');
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static String _weekdayShort(int weekday) => const [
        'Mon',
        'Tue',
        'Wed',
        'Thu',
        'Fri',
        'Sat',
        'Sun',
      ][weekday - 1];

  static String _monthShort(int month) => const [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ][month - 1];

  static String _formatTime12(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final suffix = h >= 12 ? 'pm' : 'am';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $suffix';
  }
}

/// Deterministic, offline natural-language task parser.
/// Recognizes:
/// - Dates: today, tomorrow, tmr, mon..sun, next week, in N days
/// - Times: 5pm, 5:30pm, 17:30, at 5, at 5:30 pm
/// - Priority: !low, !med, !medium, !high, !urgent, !1, !2, !3
/// - Project: #projectname (case-insensitive prefix/fuzzy match)
ParsedTaskInput parseTaskInput(
  String input, {
  DateTime? now,
  List<Project> projects = const [],
}) {
  final baseNow = now ?? DateTime.now();
  final today = DateTime(baseNow.year, baseNow.month, baseNow.day);

  var working = input;
  DateTime? dueDate;
  String? dueTime;
  TaskPriority? priority;
  String? projectId;
  String? projectName;
  final tokens = <ParsedToken>[];

  // 1. Priority: !low, !med, !medium, !high, !urgent, !1, !2, !3
  final prioRegex = RegExp(
    r'(?:^|\s)(!(?:urgent|high|medium|med|low|[1-4]))\b',
    caseSensitive: false,
  );
  final prioMatch = prioRegex.firstMatch(working);
  if (prioMatch != null) {
    final raw = prioMatch.group(1)!;
    final lower = raw.toLowerCase();
    priority = switch (lower) {
      '!low' || '!1' => TaskPriority.low,
      '!med' || '!medium' || '!2' => TaskPriority.medium,
      '!high' || '!3' => TaskPriority.high,
      '!urgent' || '!4' => TaskPriority.urgent,
      _ => null,
    };
    if (priority != null) {
      tokens.add(ParsedToken(raw: raw, kind: 'priority', label: priority.label));
      working = working.replaceFirst(prioMatch.group(0)!, ' ');
    }
  }

  // 2. Project: #projectname
  final projRegex = RegExp(r'(?:^|\s)(#[A-Za-z0-9_-]+)\b');
  final projMatch = projRegex.firstMatch(working);
  if (projMatch != null && projects.isNotEmpty) {
    final raw = projMatch.group(1)!;
    final query = raw.substring(1).toLowerCase();
    Project? matched;
    for (final p in projects) {
      if (p.name.toLowerCase() == query) {
        matched = p;
        break;
      }
    }
    matched ??= projects.cast<Project?>().firstWhere(
          (p) => p!.name.toLowerCase().startsWith(query),
          orElse: () => null,
        );
    matched ??= projects.cast<Project?>().firstWhere(
          (p) => p!.name.toLowerCase().contains(query),
          orElse: () => null,
        );
    if (matched != null) {
      projectId = matched.id;
      projectName = matched.name;
      tokens.add(ParsedToken(raw: raw, kind: 'project', label: matched.name));
      working = working.replaceFirst(projMatch.group(0)!, ' ');
    }
  }

  // 3. Relative days: "in N days"
  final inDaysRegex = RegExp(r'\b(in\s+(\d+)\s+days?)\b', caseSensitive: false);
  final inDaysMatch = inDaysRegex.firstMatch(working);
  if (inDaysMatch != null) {
    final n = int.tryParse(inDaysMatch.group(2)!);
    if (n != null && n >= 0 && n <= 3650) {
      dueDate = today.add(Duration(days: n));
      final raw = inDaysMatch.group(1)!;
      tokens.add(ParsedToken(raw: raw, kind: 'date', label: 'In $n days'));
      working = working.replaceFirst(raw, ' ');
    }
  }

  // 4. "next week"
  if (dueDate == null) {
    final nextWeekRegex = RegExp(r'\b(next\s+week)\b', caseSensitive: false);
    final nwMatch = nextWeekRegex.firstMatch(working);
    if (nwMatch != null) {
      final daysUntilNextMonday = (8 - today.weekday) % 7;
      dueDate = today.add(
        Duration(days: daysUntilNextMonday == 0 ? 7 : daysUntilNextMonday),
      );
      final raw = nwMatch.group(1)!;
      tokens.add(ParsedToken(raw: raw, kind: 'date', label: 'Next week'));
      working = working.replaceFirst(raw, ' ');
    }
  }

  // 5. "today", "tomorrow", "tmr"
  if (dueDate == null) {
    final dayRegex = RegExp(
      r'\b(today|tomorrow|tmr)\b',
      caseSensitive: false,
    );
    final dayMatch = dayRegex.firstMatch(working);
    if (dayMatch != null) {
      final raw = dayMatch.group(1)!;
      final lower = raw.toLowerCase();
      if (lower == 'today') {
        dueDate = today;
        tokens.add(ParsedToken(raw: raw, kind: 'date', label: 'Today'));
      } else {
        dueDate = today.add(const Duration(days: 1));
        tokens.add(ParsedToken(raw: raw, kind: 'date', label: 'Tomorrow'));
      }
      working = working.replaceFirst(raw, ' ');
    }
  }

  // 6. Weekday names: mon..sun / monday..sunday
  if (dueDate == null) {
    final weekdayRegex = RegExp(
      r'\b(monday|mon|tuesday|tue|wednesday|wed|thursday|thu|friday|fri|saturday|sat|sunday|sun)\b',
      caseSensitive: false,
    );
    final wdMatch = weekdayRegex.firstMatch(working);
    if (wdMatch != null) {
      final raw = wdMatch.group(1)!;
      final targetWd = switch (raw.toLowerCase().substring(0, 3)) {
        'mon' => DateTime.monday,
        'tue' => DateTime.tuesday,
        'wed' => DateTime.wednesday,
        'thu' => DateTime.thursday,
        'fri' => DateTime.friday,
        'sat' => DateTime.saturday,
        'sun' => DateTime.sunday,
        _ => today.weekday,
      };
      var diff = (targetWd - today.weekday) % 7;
      if (diff == 0) diff = 7;
      dueDate = today.add(Duration(days: diff));
      tokens.add(ParsedToken(raw: raw, kind: 'date', label: raw));
      working = working.replaceFirst(raw, ' ');
    }
  }

  // 7. Time: "at 5:30 pm", "5:30pm", "5pm", "17:30", "at 5"
  final timeRegex = RegExp(
    r'\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b',
    caseSensitive: false,
  );
  for (final m in timeRegex.allMatches(working)) {
    final full = m.group(0)!;
    final hasAt = full.toLowerCase().startsWith('at ');
    final hourRaw = int.tryParse(m.group(1)!);
    final minRaw = m.group(2) != null ? int.tryParse(m.group(2)!) : 0;
    final ampm = m.group(3)?.toLowerCase();
    final hasColon = m.group(2) != null;

    // Require either am/pm, colon (HH:mm), or "at H" to avoid matching plain numbers like "3".
    if (!hasAt && !hasColon && ampm == null) continue;
    if (hourRaw == null || minRaw == null || minRaw > 59) continue;

    int hour = hourRaw;
    if (ampm != null) {
      if (hour < 1 || hour > 12) continue;
      if (ampm == 'pm' && hour != 12) hour += 12;
      if (ampm == 'am' && hour == 12) hour = 0;
    } else {
      if (hour > 23) continue;
    }

    dueTime =
        '${hour.toString().padLeft(2, '0')}:${minRaw.toString().padLeft(2, '0')}';
    tokens.add(
      ParsedToken(
        raw: full,
        kind: 'time',
        label: ParsedTaskInput._formatTime12(dueTime),
      ),
    );
    working = working.replaceFirst(full, ' ');
    break;
  }

  final clean = working.replaceAll(RegExp(r'\s+'), ' ').trim();
  return ParsedTaskInput(
    cleanTitle: clean.isEmpty ? input.trim() : clean,
    dueDate: dueDate,
    dueTime: dueTime,
    priority: priority,
    projectId: projectId,
    projectName: projectName,
    tokens: tokens,
  );
}
