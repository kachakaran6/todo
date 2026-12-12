import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../projects/application/projects_provider.dart';
import '../../application/tasks_provider.dart';
import '../../domain/task_nl_parser.dart';
import '../../domain/task_priority.dart';

/// Opens the Add Task bottom sheet above the bottom bar and keyboard.
Future<void> showQuickAdd(
  BuildContext context, {
  String? initialProjectId,
  DateTime? initialDueDate,
  int? initialQuadrant,
}) {
  return showTmSheet<void>(
    context: context,
    builder: (ctx) => TaskQuickAddSheet(
      initialProjectId: initialProjectId,
      initialDueDate: initialDueDate,
      initialQuadrant: initialQuadrant,
    ),
  );
}

class TaskQuickAddSheet extends ConsumerStatefulWidget {
  const TaskQuickAddSheet({
    super.key,
    this.initialProjectId,
    this.initialDueDate,
    this.initialQuadrant,
  });

  final String? initialProjectId;
  final DateTime? initialDueDate;
  final int? initialQuadrant;

  @override
  ConsumerState<TaskQuickAddSheet> createState() => _TaskQuickAddSheetState();
}

class _TaskQuickAddSheetState extends ConsumerState<TaskQuickAddSheet> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  final _subtaskController = TextEditingController();
  final _titleFocus = FocusNode();

  DateTime? _dueDate;
  String? _dueTime;
  TaskPriority _priority = TaskPriority.none;
  String? _projectId;
  String? _assignee;
  bool _showDetails = false;
  bool _addAnother = false;
  bool _submitting = false;
  final List<String> _pendingSubtasks = [];
  ParsedTaskInput _parsed = const ParsedTaskInput(cleanTitle: '');

  @override
  void initState() {
    super.initState();
    _projectId = widget.initialProjectId;
    _dueDate = widget.initialDueDate;
    if (widget.initialQuadrant == 1 || widget.initialQuadrant == 2) {
      _priority = TaskPriority.high;
    }
    _titleController.addListener(_onTitleChanged);
  }

  @override
  void dispose() {
    _titleController.removeListener(_onTitleChanged);
    _titleController.dispose();
    _notesController.dispose();
    _subtaskController.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _onTitleChanged() {
    final entities = ref.read(projectsProvider).valueOrNull ?? const [];
    final parsed = parseTaskInput(
      _titleController.text,
      projects: entities.map((e) => e.project).toList(),
    );
    setState(() {
      _parsed = parsed;
    });
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool _isSameDay(DateTime? a, DateTime b) {
    if (a == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  DateTime get _nextMonday {
    final t = _today;
    final diff = (8 - t.weekday) % 7;
    return t.add(Duration(days: diff == 0 ? 7 : diff));
  }

  void _applyParsedTokens() {
    if (!_parsed.hasAny) return;
    setState(() {
      if (_parsed.dueDate != null) _dueDate = _parsed.dueDate;
      if (_parsed.dueTime != null) _dueTime = _parsed.dueTime;
      if (_parsed.priority != null) _priority = _parsed.priority!;
      if (_parsed.projectId != null) _projectId = _parsed.projectId;
      _titleController.text = _parsed.cleanTitle;
      _titleController.selection = TextSelection.collapsed(
        offset: _titleController.text.length,
      );
      _parsed = ParsedTaskInput(cleanTitle: _titleController.text);
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? _today,
      firstDate: _today.subtract(const Duration(days: 365)),
      lastDate: _today.add(const Duration(days: 365 * 5)),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = picked);
    }
  }

  Future<void> _pickPriority() async {
    final tm = context.tm;
    final picked = await showModalBottomSheet<TaskPriority>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      backgroundColor: tm.popover,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in [
              TaskPriority.none,
              TaskPriority.low,
              TaskPriority.medium,
              TaskPriority.high,
            ])
              TmListRow(
                title: p.label,
                leading: Icon(
                  Icons.flag_rounded,
                  color: _priorityColor(tm, p),
                ),
                trailing: _priority == p
                    ? Icon(Icons.check_rounded, color: context.cs.primary)
                    : null,
                onTap: () => Navigator.of(ctx).pop(p),
              ),
            const SizedBox(height: AppTokens.s2),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _priority = picked);
    }
  }

  Future<void> _pickProject() async {
    final projects = ref.read(projectsProvider).valueOrNull ?? const [];
    final tm = context.tm;
    final picked = await showModalBottomSheet<String?>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      backgroundColor: tm.popover,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TmListRow(
                title: 'Inbox',
                leading: Icon(Icons.inbox_rounded, color: tm.mutedFg),
                trailing: _projectId == null
                    ? Icon(Icons.check_rounded, color: context.cs.primary)
                    : null,
                onTap: () => Navigator.of(ctx).pop('__inbox__'),
              ),
              for (final p in projects.where((p) => !p.isArchived))
                TmListRow(
                  title: p.name,
                  leading: Icon(Icons.folder_rounded, color: context.cs.primary),
                  trailing: _projectId == p.id
                      ? Icon(Icons.check_rounded, color: context.cs.primary)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(p.id),
                ),
              const SizedBox(height: AppTokens.s2),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _projectId = picked == '__inbox__' ? null : picked;
      });
    }
  }

  Future<void> _pickAssignee() async {
    final controller = TextEditingController(text: _assignee ?? '');
    final existingTasks = ref.read(allActiveTasksProvider).valueOrNull ?? const [];
    final recentAssignees = existingTasks
        .map((t) => t.assignee)
        .whereType<String>()
        .where((a) => a.trim().isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign task'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Person name (e.g. Alex)',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
            ),
            if (recentAssignees.isNotEmpty) ...[
              const SizedBox(height: AppTokens.s3),
              Wrap(
                spacing: AppTokens.s2,
                runSpacing: AppTokens.s2,
                children: [
                  for (final name in recentAssignees.take(6))
                    ActionChip(
                      label: Text(name),
                      onPressed: () => Navigator.of(ctx).pop(name),
                    ),
                ],
              ),
            ],
          ],
        ),
        actions: [
          if (_assignee != null)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(''),
              child: const Text('Unassign'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) {
      setState(() {
        _assignee = result.isEmpty ? null : result;
      });
    }
  }

  Color _priorityColor(TmColors tm, TaskPriority p) => switch (p) {
        TaskPriority.urgent || TaskPriority.high => tm.destructive,
        TaskPriority.medium => tm.warning,
        TaskPriority.low => tm.info,
        TaskPriority.none => tm.mutedFg,
      };

  Future<void> _submit() async {
    final raw = _titleController.text.trim();
    if (raw.isEmpty || _submitting) return;

    setState(() => _submitting = true);
    HapticFeedback.lightImpact();

    final entities = ref.read(projectsProvider).valueOrNull ?? const [];
    final parsed = parseTaskInput(
      raw,
      projects: entities.map((e) => e.project).toList(),
    );

    final finalTitle = parsed.cleanTitle.isNotEmpty ? parsed.cleanTitle : raw;
    final finalDue = _dueDate ?? parsed.dueDate;
    final finalTime = _dueTime ?? parsed.dueTime;
    final finalPriority =
        _priority != TaskPriority.none ? _priority : (parsed.priority ?? TaskPriority.none);
    final finalProject = _projectId ?? parsed.projectId;
    final finalNotes = _notesController.text.trim();

    bool? urgentOverride;
    bool? importantOverride;
    if (widget.initialQuadrant != null) {
      urgentOverride =
          widget.initialQuadrant == 1 || widget.initialQuadrant == 3;
      importantOverride =
          widget.initialQuadrant == 1 || widget.initialQuadrant == 2;
    }

    try {
      final repo = ref.read(taskRepositoryProvider);
      final id = await repo.createTask(
        title: finalTitle,
        notes: finalNotes.isEmpty ? null : finalNotes,
        dueDate: finalDue,
        dueTime: finalTime,
        priority: finalPriority,
        projectId: finalProject,
        urgentOverride: urgentOverride,
        importantOverride: importantOverride,
        assignee: _assignee,
      );
      for (final st in _pendingSubtasks) {
        if (st.trim().isNotEmpty) {
          await repo.addSubtask(id, st.trim());
        }
      }

      if (!mounted) return;
      if (_addAnother) {
        _titleController.clear();
        _notesController.clear();
        _subtaskController.clear();
        setState(() {
          _assignee = null;
          _pendingSubtasks.clear();
          _parsed = const ParsedTaskInput(cleanTitle: '');
          _submitting = false;
        });
        _titleFocus.requestFocus();
      } else {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitting = false);
        showTmSnack(context, 'Couldn\'t save. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final projects = ref.watch(projectsProvider).valueOrNull ?? const [];

    final today = _today;
    final tomorrow = today.add(const Duration(days: 1));
    final nextWeek = _nextMonday;

    final selectedProjectName = _projectId == null
        ? 'Inbox'
        : projects
                .cast<dynamic>()
                .firstWhere(
                  (p) => p.id == _projectId,
                  orElse: () => null,
                )
                ?.name ??
            'Inbox';

    final hasCustomDate = _dueDate != null &&
        !_isSameDay(_dueDate, today) &&
        !_isSameDay(_dueDate, tomorrow) &&
        !_isSameDay(_dueDate, nextWeek);

    final canSubmit = _titleController.text.trim().isNotEmpty && !_submitting;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.s4,
        0,
        AppTokens.s4,
        AppTokens.s4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _titleController,
            focusNode: _titleFocus,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            style: tt.titleLarge,
            decoration: const InputDecoration(
              hintText: 'What needs to be done?',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          if (_parsed.humanSummary != null) ...[
            const SizedBox(height: AppTokens.s1),
            InkWell(
              onTap: _applyParsedTokens,
              borderRadius: BorderRadius.circular(AppTokens.rSm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTokens.s1),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, size: 14, color: cs.primary),
                    const SizedBox(width: AppTokens.s1),
                    Expanded(
                      child: Text(
                        _parsed.humanSummary!,
                        style: tt.bodySmall?.copyWith(
                          color: cs.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppTokens.s2),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TmChip(
                  label: 'Today',
                  icon: Icons.today_rounded,
                  selected: _isSameDay(_dueDate, today),
                  onTap: () => setState(() {
                    _dueDate = _isSameDay(_dueDate, today) ? null : today;
                  }),
                ),
                const SizedBox(width: AppTokens.s2),
                TmChip(
                  label: 'Tomorrow',
                  icon: Icons.wb_sunny_outlined,
                  selected: _isSameDay(_dueDate, tomorrow),
                  onTap: () => setState(() {
                    _dueDate = _isSameDay(_dueDate, tomorrow) ? null : tomorrow;
                  }),
                ),
                const SizedBox(width: AppTokens.s2),
                TmChip(
                  label: 'Next week',
                  icon: Icons.date_range_rounded,
                  selected: _isSameDay(_dueDate, nextWeek),
                  onTap: () => setState(() {
                    _dueDate = _isSameDay(_dueDate, nextWeek) ? null : nextWeek;
                  }),
                ),
                const SizedBox(width: AppTokens.s2),
                TmChip(
                  label: hasCustomDate
                      ? '${_dueDate!.day}/${_dueDate!.month}'
                      : 'Pick date',
                  icon: Icons.calendar_today_rounded,
                  selected: hasCustomDate,
                  onTap: _pickDate,
                  onClear: hasCustomDate
                      ? () => setState(() => _dueDate = null)
                      : null,
                ),
                const SizedBox(width: AppTokens.s2),
                TmChip(
                  label: _priority == TaskPriority.none
                      ? 'Priority'
                      : _priority.label,
                  icon: Icons.flag_rounded,
                  selected: _priority != TaskPriority.none,
                  color: _priority == TaskPriority.none
                      ? null
                      : _priorityColor(tm, _priority),
                  onTap: _pickPriority,
                ),
                const SizedBox(width: AppTokens.s2),
                TmChip(
                  label: selectedProjectName,
                  icon: Icons.folder_outlined,
                  selected: _projectId != null,
                  onTap: _pickProject,
                ),
                const SizedBox(width: AppTokens.s2),
                TmChip(
                  label: _assignee ?? 'Assign',
                  icon: Icons.person_outline_rounded,
                  selected: _assignee != null,
                  onTap: _pickAssignee,
                  onClear: _assignee != null
                      ? () => setState(() => _assignee = null)
                      : null,
                ),
              ],
            ),
          ),
          if (_showDetails) ...[
            const SizedBox(height: AppTokens.s3),
            TextField(
              controller: _notesController,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Add notes',
              ),
            ),
            const SizedBox(height: AppTokens.s2),
            for (var i = 0; i < _pendingSubtasks.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.s1),
                child: Row(
                  children: [
                    Icon(Icons.radio_button_unchecked,
                        size: 16, color: tm.mutedFg),
                    const SizedBox(width: AppTokens.s2),
                    Expanded(
                      child: Text(
                        _pendingSubtasks[i],
                        style: tt.bodyMedium,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded,
                          size: 16, color: tm.mutedFg),
                      onPressed: () =>
                          setState(() => _pendingSubtasks.removeAt(i)),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _subtaskController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Add subtask',
                    ),
                    onSubmitted: (val) {
                      if (val.trim().isNotEmpty) {
                        setState(() {
                          _pendingSubtasks.add(val.trim());
                          _subtaskController.clear();
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: AppTokens.s2),
                IconButton(
                  tooltip: 'Add subtask',
                  onPressed: () {
                    final val = _subtaskController.text.trim();
                    if (val.isNotEmpty) {
                      setState(() {
                        _pendingSubtasks.add(val);
                        _subtaskController.clear();
                      });
                    }
                  },
                  icon: Icon(Icons.add_rounded, color: cs.primary),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppTokens.s3),
          const Divider(),
          const SizedBox(height: AppTokens.s2),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => setState(() => _showDetails = !_showDetails),
                icon: Icon(
                  _showDetails
                      ? Icons.expand_less_rounded
                      : Icons.notes_rounded,
                  size: 18,
                ),
                label: Text(_showDetails ? 'Hide details' : 'Add details'),
              ),
              const SizedBox(width: AppTokens.s1),
              FilterChip(
                label: const Text('Add another'),
                selected: _addAnother,
                onSelected: (v) => setState(() => _addAnother = v),
              ),
              const Spacer(),
              TmButton(
                label: 'Add task',
                isLoading: _submitting,
                onPressed: canSubmit ? _submit : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
