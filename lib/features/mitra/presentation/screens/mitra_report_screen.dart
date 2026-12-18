import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/services/ecosystem_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../projects/application/projects_provider.dart';
import '../../../tasks/application/tasks_provider.dart';
import '../../application/mitra_providers.dart';
import '../../domain/mitra_models.dart';

class MitraReportScreen extends ConsumerStatefulWidget {
  const MitraReportScreen({super.key, required this.meetingId});

  final String meetingId;

  @override
  ConsumerState<MitraReportScreen> createState() => _MitraReportScreenState();
}

class _MitraReportScreenState extends ConsumerState<MitraReportScreen> {
  final _titleCtrl = TextEditingController();
  final _attendeesCtrl = TextEditingController();
  final _agendaCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _decisionsCtrl = TextEditingController();

  Timer? _saveDebounce;
  bool _initialized = false;
  bool _isSaving = false;
  String _lastSavedTitle = '';
  String _lastSavedAttendees = '';
  String _lastSavedAgenda = '';
  String _lastSavedNotes = '';
  String _lastSavedDecisions = '';
  String _transcriptQuery = '';

  @override
  void dispose() {
    _saveDebounce?.cancel();
    unawaited(_flushPendingEdits(fromDispose: true));
    _titleCtrl.dispose();
    _attendeesCtrl.dispose();
    _agendaCtrl.dispose();
    _notesCtrl.dispose();
    _decisionsCtrl.dispose();
    super.dispose();
  }

  void _syncControllers(MeetingEntity meeting) {
    if (_initialized) return;
    _titleCtrl.text = meeting.title;
    _attendeesCtrl.text = meeting.attendees ?? '';
    _agendaCtrl.text = meeting.agenda ?? '';
    _notesCtrl.text = meeting.notesBody ?? '';
    _decisionsCtrl.text = meeting.decisionsBody ?? '';
    _lastSavedTitle = meeting.title;
    _lastSavedAttendees = meeting.attendees ?? '';
    _lastSavedAgenda = meeting.agenda ?? '';
    _lastSavedNotes = meeting.notesBody ?? '';
    _lastSavedDecisions = meeting.decisionsBody ?? '';
    _initialized = true;
  }

  void _scheduleAutosave() {
    _saveDebounce?.cancel();
    if (mounted) {
      setState(() => _isSaving = true);
    }
    _saveDebounce =
        Timer(const Duration(milliseconds: 400), () => _flushPendingEdits());
  }

  Future<void> _flushPendingEdits({bool fromDispose = false}) async {
    if (!_initialized) return;
    final title = _titleCtrl.text.trim().isEmpty
        ? _lastSavedTitle
        : _titleCtrl.text.trim();
    final attendees = _attendeesCtrl.text.trim();
    final agenda = _agendaCtrl.text;
    final notes = _notesCtrl.text;
    final decisions = _decisionsCtrl.text;

    if (title == _lastSavedTitle &&
        attendees == _lastSavedAttendees &&
        agenda == _lastSavedAgenda &&
        notes == _lastSavedNotes &&
        decisions == _lastSavedDecisions) {
      if (!fromDispose && mounted && _isSaving) {
        setState(() => _isSaving = false);
      }
      return;
    }

    _lastSavedTitle = title;
    _lastSavedAttendees = attendees;
    _lastSavedAgenda = agenda;
    _lastSavedNotes = notes;
    _lastSavedDecisions = decisions;

    await ref.read(mitraRepositoryProvider).updateMeeting(
          meetingId: widget.meetingId,
          title: title,
          attendees: attendees,
          agenda: agenda,
          notesBody: notes,
          decisionsBody: decisions,
        );
    if (!fromDispose && mounted) {
      setState(() => _isSaving = false);
    }
  }

  void _insertLinePrefix(String prefix) {
    final text = _notesCtrl.text;
    final sel = _notesCtrl.selection;
    final pos = sel.isValid ? sel.start : text.length;
    final needsNewline = pos > 0 && text[pos - 1] != '\n';
    final insertion = '${needsNewline ? '\n' : ''}$prefix';
    final updated = text.replaceRange(pos, pos, insertion);
    _notesCtrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: pos + insertion.length),
    );
    _scheduleAutosave();
  }

  void _toggleCheckboxLine(int lineIndex) {
    final lines = _notesCtrl.text.split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return;
    final line = lines[lineIndex];
    if (line.trimLeft().startsWith('- [ ] ')) {
      lines[lineIndex] = line.replaceFirst('- [ ] ', '- [x] ');
    } else if (line.trimLeft().startsWith('- [x] ') ||
        line.trimLeft().startsWith('- [X] ')) {
      lines[lineIndex] = line.replaceFirst(RegExp(r'- \[[xX]\] '), '- [ ] ');
    }
    _notesCtrl.text = lines.join('\n');
    _scheduleAutosave();
  }

  Future<void> _convertLineToTask(
    MeetingEntity meeting,
    String rawLine,
  ) async {
    final clean = rawLine
        .trim()
        .replaceFirst(RegExp(r'^(- \[[ xX]\] |• |- |\* )'), '')
        .trim();
    if (clean.isEmpty) return;

    final titleCtrl = TextEditingController(text: clean);
    DateTime? dueDate;
    String? projectId = meeting.projectId;
    final projects = ref.read(projectsProvider).valueOrNull ?? [];

    try {
      await showTmSheet<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) {
            final tt = ctx.tt;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                0,
                AppTokens.s4,
                AppTokens.s4,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Create Task from Note', style: tt.titleLarge),
                  const SizedBox(height: AppTokens.s3),
                  TextField(
                    controller: titleCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Task Title'),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  TextButton.icon(
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(
                      dueDate != null
                          ? '${dueDate!.day}/${dueDate!.month}/${dueDate!.year}'
                          : 'Set Due Date',
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: dueDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setSheetState(() => dueDate = picked);
                      }
                    },
                  ),
                  if (projects.where((p) => !p.isArchived).isNotEmpty) ...[
                    const SizedBox(height: AppTokens.s2),
                    Wrap(
                      spacing: AppTokens.s2,
                      runSpacing: AppTokens.s2,
                      children: [
                        TmChip(
                          label: 'Inbox',
                          selected: projectId == null,
                          onTap: () => setSheetState(() => projectId = null),
                        ),
                        for (final p in projects.where((p) => !p.isArchived))
                          TmChip(
                            label: p.name,
                            selected: projectId == p.id,
                            onTap: () => setSheetState(() => projectId = p.id),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppTokens.s3),
                  SizedBox(
                    width: double.infinity,
                    child: TmButton(
                      label: 'Create Task',
                      icon: Icons.add_task_rounded,
                      onPressed: () async {
                        if (titleCtrl.text.trim().isEmpty) return;
                        final taskId = await ref
                            .read(mitraRepositoryProvider)
                            .createTaskFromNoteLine(
                              meetingId: meeting.id,
                              title: titleCtrl.text,
                              projectId: projectId,
                              dueDate: dueDate,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          showTmSnack(
                            context,
                            'Task created and linked',
                            actionLabel: 'View',
                            onAction: () => context.push('/task/$taskId'),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    } finally {
      titleCtrl.dispose();
    }
  }

  Future<void> _pickDateTime(MeetingEntity meeting) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: meeting.startedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(meeting.startedAt),
    );
    final updated = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime?.hour ?? meeting.startedAt.hour,
      pickedTime?.minute ?? meeting.startedAt.minute,
    );
    await ref.read(mitraRepositoryProvider).updateMeeting(
          meetingId: meeting.id,
          startedAt: updated,
        );
  }

  Future<void> _copyReport(MeetingReport report) async {
    await _flushPendingEdits();
    await Clipboard.setData(ClipboardData(text: report.toMarkdown()));
    if (mounted) {
      showTmSnack(context, 'Meeting note copied to clipboard');
    }
  }

  Future<void> _shareReport(MeetingReport report) async {
    await _flushPendingEdits();
    final markdown = report.toMarkdown();
    final shared = await EcosystemService.shareText(
      markdown,
      subject: report.meeting.title,
    );
    if (!shared && mounted) {
      await Clipboard.setData(ClipboardData(text: markdown));
      if (mounted) {
        showTmSnack(context, 'Copied to clipboard for sharing');
      }
    }
  }

  Future<void> _reviewAndCreateTask(
    MeetingActionItemEntity item,
    MeetingEntity meeting,
  ) async {
    final titleCtrl = TextEditingController(text: item.title);
    final descCtrl = TextEditingController(text: item.description ?? '');
    DateTime? dueDate = item.dueDate;
    String? projectId = meeting.projectId;
    final projects = ref.read(projectsProvider).valueOrNull ?? [];

    try {
      await showTmSheet<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) {
            final tm = ctx.tm;
            final tt = ctx.tt;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                0,
                AppTokens.s4,
                AppTokens.s4,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Review & Create Task', style: tt.titleLarge),
                  const SizedBox(height: AppTokens.s1),
                  Text(
                    'Confirm details before adding to your task list.',
                    style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                  ),
                  const SizedBox(height: AppTokens.s3),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Task Title'),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  Row(
                    children: [
                      if (item.assignee != null)
                        TmBadge(label: 'Assignee: ${item.assignee}'),
                      const Spacer(),
                      TextButton.icon(
                        icon: const Icon(Icons.calendar_today_rounded, size: 16),
                        label: Text(
                          dueDate != null
                              ? '${dueDate!.day}/${dueDate!.month}/${dueDate!.year}'
                              : (item.dueDateText ?? 'Set Due Date'),
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: dueDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => dueDate = picked);
                          }
                        },
                      ),
                    ],
                  ),
                  if (projects.where((p) => !p.isArchived).isNotEmpty) ...[
                    const SizedBox(height: AppTokens.s2),
                    Wrap(
                      spacing: AppTokens.s2,
                      runSpacing: AppTokens.s2,
                      children: [
                        TmChip(
                          label: 'Inbox',
                          selected: projectId == null,
                          onTap: () => setSheetState(() => projectId = null),
                        ),
                        for (final p in projects.where((p) => !p.isArchived))
                          TmChip(
                            label: p.name,
                            selected: projectId == p.id,
                            onTap: () => setSheetState(() => projectId = p.id),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppTokens.s3),
                  SizedBox(
                    width: double.infinity,
                    child: TmButton(
                      label: 'Add to Tasks',
                      icon: Icons.check_rounded,
                      onPressed: () async {
                        final taskId = await ref
                            .read(mitraRepositoryProvider)
                            .approveActionItemToTask(
                              actionItemId: item.id,
                              overrideTitle: titleCtrl.text,
                              overrideDescription: descCtrl.text,
                              overrideDueDate: dueDate,
                              overrideProjectId: projectId,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted && taskId != null) {
                          showTmSnack(
                            context,
                            'Task added and linked',
                            actionLabel: 'View',
                            onAction: () => context.push('/task/$taskId'),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    } finally {
      titleCtrl.dispose();
      descCtrl.dispose();
    }
  }

  Future<void> _deleteWithUndo(MeetingEntity meeting) async {
    final repo = ref.read(mitraRepositoryProvider);
    await repo.softDeleteMeeting(meeting.id);
    if (!mounted) return;
    context.pop();
    showTmSnack(
      context,
      'Meeting note deleted',
      actionLabel: 'Undo',
      onAction: () => repo.restoreMeeting(meeting.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;

    final meetingAsync = ref.watch(meetingProvider(widget.meetingId));
    final segments =
        ref.watch(meetingSegmentsProvider(widget.meetingId)).valueOrNull ??
            const [];
    final notes =
        ref.watch(meetingNotesProvider(widget.meetingId)).valueOrNull ??
            const [];
    final actions =
        ref.watch(meetingActionItemsProvider(widget.meetingId)).valueOrNull ??
            const [];
    final chunks =
        ref.watch(meetingChunksProvider(widget.meetingId)).valueOrNull ??
            const [];
    final linkedCompletion =
        ref.watch(linkedTaskCompletionProvider(widget.meetingId)).valueOrNull ??
            const <String, bool>{};
    final projects = ref.watch(projectsProvider).valueOrNull ?? [];

    return meetingAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Meeting Note')),
        body: const Padding(
          padding: EdgeInsets.all(AppTokens.s4),
          child: TmSkeletonList(),
        ),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Meeting Note')),
        body: TmErrorState(
          message: 'Could not load meeting note.',
          onRetry: () => ref.invalidate(meetingProvider(widget.meetingId)),
        ),
      ),
      data: (meeting) {
        if (meeting == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Meeting Note')),
            body: TmEmptyState(
              icon: Icons.event_note_outlined,
              title: 'Meeting note not found',
              subtitle: 'It may have been deleted.',
              actionLabel: 'Go back',
              onAction: () => context.pop(),
            ),
          );
        }

        _syncControllers(meeting);

        final report = MeetingReport(
          meeting: meeting,
          segments: segments,
          notes: notes,
          actionItems: actions,
        );

        final pendingChunks = chunks
            .where((c) => c.processingStatus != ChunkStatus.completed)
            .length;

        final filteredSegments = _transcriptQuery.trim().isEmpty
            ? segments
            : segments
                .where((s) => s.originalText
                    .toLowerCase()
                    .contains(_transcriptQuery.trim().toLowerCase()))
                .toList();

        final noteLines = _notesCtrl.text
            .split('\n')
            .asMap()
            .entries
            .where((e) => e.value.trim().isNotEmpty)
            .toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(_isSaving ? 'Saving...' : 'Meeting Note'),
            actions: [
              IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: 'Share Meeting Note',
                onPressed: () => _shareReport(report),
              ),
              PopupMenuButton<String>(
                tooltip: 'More options',
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: (value) {
                  switch (value) {
                    case 'copy':
                      _copyReport(report);
                    case 'delete':
                      _deleteWithUndo(meeting);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'copy',
                    child: Text('Copy Markdown'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete Note',
                      style: TextStyle(color: tm.destructive),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.s4,
              AppTokens.s2,
              AppTokens.s4,
              AppTokens.s6,
            ),
            children: [
              // 1. Metadata & Title (Debounced Autosave)
              TmCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _titleCtrl,
                      style: tt.headlineSmall,
                      decoration: const InputDecoration(
                        labelText: 'Meeting Title',
                        border: InputBorder.none,
                      ),
                      onChanged: (_) => _scheduleAutosave(),
                    ),
                    const SizedBox(height: AppTokens.s1),
                    InkWell(
                      borderRadius: BorderRadius.circular(AppTokens.rSm),
                      onTap: () => _pickDateTime(meeting),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          children: [
                            Icon(Icons.event_rounded,
                                size: 16, color: tm.mutedFg),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: Text(
                                meeting.durationSeconds > 0
                                    ? '${meeting.startedAt.toLocal().toString().split('.').first} • ${meeting.formattedDuration}'
                                    : meeting.startedAt
                                        .toLocal()
                                        .toString()
                                        .split('.')
                                        .first,
                                style:
                                    tt.bodySmall?.copyWith(color: tm.mutedFg),
                              ),
                            ),
                            Text('Edit time',
                                style: tt.labelSmall
                                    ?.copyWith(color: cs.primary)),
                          ],
                        ),
                      ),
                    ),
                    TextField(
                      controller: _attendeesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Attendees (optional)',
                        hintText: 'e.g. Karan, Priya, Alex',
                        prefixIcon: Icon(Icons.people_outline_rounded),
                      ),
                      onChanged: (_) => _scheduleAutosave(),
                    ),
                    if (projects.where((p) => !p.isArchived).isNotEmpty) ...[
                      const SizedBox(height: AppTokens.s3),
                      Text('Project', style: tt.labelLarge),
                      const SizedBox(height: AppTokens.s2),
                      Wrap(
                        spacing: AppTokens.s2,
                        runSpacing: AppTokens.s2,
                        children: [
                          TmChip(
                            label: 'None',
                            selected: meeting.projectId == null,
                            onTap: () => ref
                                .read(mitraRepositoryProvider)
                                .updateMeeting(
                                  meetingId: meeting.id,
                                  clearProject: true,
                                ),
                          ),
                          for (final p in projects.where((p) => !p.isArchived))
                            TmChip(
                              label: p.name,
                              selected: meeting.projectId == p.id,
                              onTap: () => ref
                                  .read(mitraRepositoryProvider)
                                  .updateMeeting(
                                    meetingId: meeting.id,
                                    projectId: p.id,
                                  ),
                            ),
                        ],
                      ),
                    ],
                    if (pendingChunks > 0) ...[
                      const SizedBox(height: AppTokens.s2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$pendingChunks audio segment(s) saved offline awaiting transcription.',
                              style: tt.bodySmall?.copyWith(color: tm.warning),
                            ),
                          ),
                          TextButton(
                            onPressed: () => ref
                                .read(mitraSessionProvider.notifier)
                                .retryPendingChunks(meeting.id),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.s3),

              // 2. Agenda & Rich Notes & Decisions (Autosaved)
              const TmSectionHeader(
                title: 'Agenda',
                padding: EdgeInsets.only(bottom: AppTokens.s2),
              ),
              TmCard(
                child: TextField(
                  controller: _agendaCtrl,
                  maxLines: null,
                  minLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Topics to cover...',
                    border: InputBorder.none,
                  ),
                  onChanged: (_) => _scheduleAutosave(),
                ),
              ),
              const SizedBox(height: AppTokens.s3),

              const TmSectionHeader(
                title: 'Notes & Checkboxes',
                padding: EdgeInsets.only(bottom: AppTokens.s2),
              ),
              TmCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppTokens.s2,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.format_list_bulleted_rounded,
                              size: 16),
                          label: const Text('Bullet'),
                          onPressed: () => _insertLinePrefix('• '),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.check_box_outlined, size: 16),
                          label: const Text('Checkbox'),
                          onPressed: () => _insertLinePrefix('- [ ] '),
                        ),
                      ],
                    ),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: null,
                      minLines: 4,
                      decoration: const InputDecoration(
                        hintText:
                            'Write meeting notes, bullets (• ), or checkboxes (- [ ] )...',
                        border: InputBorder.none,
                      ),
                      onChanged: (_) {
                        setState(() {});
                        _scheduleAutosave();
                      },
                    ),
                    if (noteLines.isNotEmpty) ...[
                      const Divider(),
                      Text(
                        'Quick Actions from Notes',
                        style: tt.labelMedium?.copyWith(color: tm.mutedFg),
                      ),
                      const SizedBox(height: AppTokens.s1),
                      for (final entry in noteLines)
                        Row(
                          children: [
                            if (entry.value.trimLeft().startsWith('- [ ] ') ||
                                entry.value.trimLeft().startsWith('- [x] ') ||
                                entry.value.trimLeft().startsWith('- [X] '))
                              Checkbox(
                                value: entry.value
                                        .trimLeft()
                                        .startsWith('- [x] ') ||
                                    entry.value.trimLeft().startsWith('- [X] '),
                                onChanged: (_) =>
                                    _toggleCheckboxLine(entry.key),
                              )
                            else
                              const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                entry.value
                                    .trim()
                                    .replaceFirst(RegExp(r'^- \[[ xX]\] '), ''),
                                style: tt.bodySmall,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  _convertLineToTask(meeting, entry.value),
                              child: const Text('To Task'),
                            ),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.s3),

              const TmSectionHeader(
                title: 'Decisions',
                padding: EdgeInsets.only(bottom: AppTokens.s2),
              ),
              TmCard(
                child: TextField(
                  controller: _decisionsCtrl,
                  maxLines: null,
                  minLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Key decisions made...',
                    border: InputBorder.none,
                  ),
                  onChanged: (_) => _scheduleAutosave(),
                ),
              ),
              const SizedBox(height: AppTokens.s3),

              // 3. Action Items (synced with TaskMitra tasks)
              const TmSectionHeader(
                title: 'Action Items',
                padding: EdgeInsets.only(bottom: AppTokens.s2),
              ),
              if (actions.isEmpty)
                const TmCard(
                    child: Text(
                        'No action items yet. Convert any note line above with "To Task".'))
              else
                for (final a in actions) ...[
                  Builder(
                    builder: (context) {
                      final isTaskDone =
                          a.taskId != null && (linkedCompletion[a.taskId!] ?? false);
                      return TmCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (a.taskId != null)
                                  Checkbox(
                                    value: isTaskDone,
                                    onChanged: (val) => ref
                                        .read(taskRepositoryProvider)
                                        .toggleTaskCompleted(
                                          a.taskId!,
                                          completed: val ?? !isTaskDone,
                                        ),
                                  ),
                                Expanded(
                                  child: Text(
                                    a.title,
                                    style: tt.titleSmall?.copyWith(
                                      decoration: isTaskDone
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: isTaskDone ? tm.mutedFg : null,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (a.description != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                a.description!,
                                style:
                                    tt.bodySmall?.copyWith(color: tm.mutedFg),
                              ),
                            ],
                            const SizedBox(height: AppTokens.s2),
                            Wrap(
                              spacing: AppTokens.s2,
                              runSpacing: AppTokens.s1,
                              children: [
                                if (a.assignee != null)
                                  TmBadge(label: 'Assignee: ${a.assignee}'),
                                if (a.dueDateText != null)
                                  TmBadge(
                                    label: 'Due: ${a.dueDateText}',
                                    color: tm.warning,
                                  ),
                                TmBadge(
                                  label: isTaskDone
                                      ? 'Task Completed'
                                      : a.status.label,
                                  color: (isTaskDone ||
                                          a.status == ActionItemStatus.approved)
                                      ? tm.success
                                      : null,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppTokens.s2),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (a.status ==
                                    ActionItemStatus.pendingConfirmation) ...[
                                  TextButton(
                                    onPressed: () => ref
                                        .read(mitraRepositoryProvider)
                                        .updateActionItem(
                                          actionItemId: a.id,
                                          status: ActionItemStatus.dismissed,
                                        ),
                                    child: const Text('Dismiss'),
                                  ),
                                  const SizedBox(width: AppTokens.s2),
                                  TmButton(
                                    label: 'Review & Add Task',
                                    icon: Icons.add_task_rounded,
                                    onPressed: () =>
                                        _reviewAndCreateTask(a, meeting),
                                  ),
                                ] else if (a.taskId != null)
                                  TextButton.icon(
                                    icon: Icon(Icons.open_in_new_rounded,
                                        size: 16, color: cs.primary),
                                    label: const Text('Open Linked Task'),
                                    onPressed: () =>
                                        context.push('/task/${a.taskId}'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppTokens.s2),
                ],
              const SizedBox(height: AppTokens.s2),

              // 4. AI-Extracted Notes & Transcript (shown when recording/AI notes exist)
              if (meeting.executiveSummary?.trim().isNotEmpty == true ||
                  segments.isNotEmpty ||
                  notes.isNotEmpty) ...[
                const TmSectionHeader(
                  title: 'Executive Summary',
                  padding: EdgeInsets.only(bottom: AppTokens.s2),
                ),
                TmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        meeting.executiveSummary?.trim().isNotEmpty == true
                            ? meeting.executiveSummary!
                            : 'No summary generated yet.',
                        style: tt.bodyMedium,
                      ),
                      const SizedBox(height: AppTokens.s2),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                          label: const Text('Regenerate Summary'),
                          onPressed: () async {
                            final config = ref.read(mitraAiConfigProvider);
                            final messenger = ScaffoldMessenger.of(context);
                            await ref
                                .read(mitraIntelligenceEngineProvider)
                                .generateExecutiveSummary(
                                  report: report,
                                  aiConfig: config,
                                );
                            if (mounted) {
                              messenger.showSnackBar(
                                const SnackBar(
                                    content: Text('Executive summary updated')),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.s3),
                if (notes.isNotEmpty) ...[
                  _ReportNotesSection(
                    title: 'Extracted Discussion Points',
                    notes: report.notesFor(NoteCategory.discussion),
                  ),
                  _ReportNotesSection(
                    title: 'Extracted Decisions',
                    notes: report.notesFor(NoteCategory.decision),
                    badgeColor: tm.success,
                  ),
                ],
                const TmSectionHeader(
                  title: 'Complete Transcript',
                  padding: EdgeInsets.only(bottom: AppTokens.s2),
                ),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search transcript...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _transcriptQuery = v),
                ),
                const SizedBox(height: AppTokens.s2),
                if (filteredSegments.isEmpty)
                  const TmCard(child: Text('No transcript segments recorded.'))
                else
                  for (final s in filteredSegments) ...[
                    TmCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                meeting.resolveSpeakerName(s.speakerId),
                                style:
                                    tt.labelLarge?.copyWith(color: cs.primary),
                              ),
                              const SizedBox(width: AppTokens.s2),
                              Text(
                                s.formattedTimestamp,
                                style:
                                    tt.bodySmall?.copyWith(color: tm.mutedFg),
                              ),
                              const Spacer(),
                              TmBadge(label: s.detectedLanguage.label),
                            ],
                          ),
                          const SizedBox(height: AppTokens.s1),
                          Text(s.originalText, style: tt.bodyMedium),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.s2),
                  ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ReportNotesSection extends StatelessWidget {
  const _ReportNotesSection({
    required this.title,
    required this.notes,
    this.badgeColor,
  });

  final String title;
  final List<MeetingNoteEntity> notes;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TmSectionHeader(
          title: title,
          padding: const EdgeInsets.only(bottom: AppTokens.s2),
        ),
        TmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final n in notes) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• ',
                      style: TextStyle(
                        color: badgeColor ?? context.cs.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Expanded(
                      child: Text(n.content, style: context.tt.bodyMedium),
                    ),
                  ],
                ),
                if (n != notes.last) const SizedBox(height: AppTokens.s2),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.s3),
      ],
    );
  }
}
