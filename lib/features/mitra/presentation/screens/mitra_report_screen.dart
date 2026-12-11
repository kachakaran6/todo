import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../projects/application/projects_provider.dart';
import '../../application/mitra_providers.dart';
import '../../domain/mitra_models.dart';

class MitraReportScreen extends ConsumerStatefulWidget {
  const MitraReportScreen({super.key, required this.meetingId});

  final String meetingId;

  @override
  ConsumerState<MitraReportScreen> createState() => _MitraReportScreenState();
}

class _MitraReportScreenState extends ConsumerState<MitraReportScreen> {
  String _transcriptQuery = '';

  Future<void> _copyReport(MeetingReport report) async {
    await Clipboard.setData(ClipboardData(text: report.toMarkdown()));
    if (mounted) {
      showTmSnack(context, 'Meeting report copied to clipboard');
    }
  }

  Future<void> _editTitleAndSummary(MeetingEntity meeting) async {
    final titleCtrl = TextEditingController(text: meeting.title);
    final summaryCtrl =
        TextEditingController(text: meeting.executiveSummary ?? '');

    await showTmSheet<void>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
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
            Text('Edit Meeting Report', style: ctx.tt.titleLarge),
            const SizedBox(height: AppTokens.s3),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Meeting Title'),
            ),
            const SizedBox(height: AppTokens.s2),
            TextField(
              controller: summaryCtrl,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Executive Summary'),
            ),
            const SizedBox(height: AppTokens.s3),
            SizedBox(
              width: double.infinity,
              child: TmButton(
                label: 'Save Changes',
                onPressed: () async {
                  await ref.read(mitraRepositoryProvider).updateMeeting(
                        meetingId: meeting.id,
                        title: titleCtrl.text.trim().isEmpty
                            ? meeting.title
                            : titleCtrl.text.trim(),
                        executiveSummary: summaryCtrl.text.trim(),
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) showTmSnack(context, 'Report updated');
                },
              ),
            ),
          ],
        ),
      ),
    );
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
                Text('Review & Create DoIt Task', style: tt.titleLarge),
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
                    label: 'Add to DoIt Tasks',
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
                          'Task added to DoIt',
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
  }

  Future<void> _confirmDelete(MeetingEntity meeting) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Meeting Permanently?'),
        content: const Text(
          'This will permanently delete the audio chunks, transcript, notes, and report from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref
        .read(mitraRepositoryProvider)
        .deleteMeetingPermanently(meeting.id);
    if (mounted) {
      context.pop();
      showTmSnack(context, 'Meeting and audio deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;

    final meeting = ref.watch(meetingProvider(widget.meetingId)).valueOrNull;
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

    if (meeting == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Meeting Report')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final report = MeetingReport(
      meeting: meeting,
      segments: segments,
      notes: notes,
      actionItems: actions,
    );

    final pendingChunks =
        chunks.where((c) => c.processingStatus != ChunkStatus.completed).length;

    final filteredSegments = _transcriptQuery.trim().isEmpty
        ? segments
        : segments
            .where((s) => s.originalText
                .toLowerCase()
                .contains(_transcriptQuery.trim().toLowerCase()))
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meeting Report'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Report',
            onPressed: () => _editTitleAndSummary(meeting),
          ),
          IconButton(
            icon: const Icon(Icons.copy_rounded),
            tooltip: 'Copy Markdown',
            onPressed: () => _copyReport(report),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: 'Delete Permanently',
            onPressed: () => _confirmDelete(meeting),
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
          // 1 & 2. Title, Date, Duration, Languages
          TmCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(meeting.title, style: tt.headlineSmall),
                const SizedBox(height: AppTokens.s1),
                Text(
                  '${meeting.startedAt.toLocal().toString().split('.').first} • ${meeting.formattedDuration}',
                  style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                ),
                const SizedBox(height: AppTokens.s2),
                Wrap(
                  spacing: AppTokens.s1,
                  runSpacing: AppTokens.s1,
                  children: [
                    TmBadge(label: meeting.status.label),
                    TmBadge(
                        label:
                            'Notes: ${meeting.preferredNotesLanguage.displayName}'),
                    for (final l in meeting.detectedLanguages)
                      TmBadge(label: l.label),
                  ],
                ),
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

          // 3. Executive Summary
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

          // 4. Discussion Points
          _ReportNotesSection(
            title: 'Important Discussion Points',
            notes: report.notesFor(NoteCategory.discussion),
          ),

          // 5. Decisions Made
          _ReportNotesSection(
            title: 'Decisions Made',
            notes: report.notesFor(NoteCategory.decision),
            badgeColor: tm.success,
          ),

          // 6. Action Items (with DoIt Task Integration)
          const TmSectionHeader(
            title: 'Action Items',
            padding: EdgeInsets.only(bottom: AppTokens.s2),
          ),
          if (actions.isEmpty)
            const TmCard(child: Text('No action items detected.'))
          else
            for (final a in actions) ...[
              TmCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.title, style: tt.titleSmall),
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
                      children: [
                        if (a.assignee != null)
                          TmBadge(label: 'Assignee: ${a.assignee}'),
                        if (a.dueDateText != null)
                          TmBadge(
                            label: 'Due: ${a.dueDateText}',
                            color: tm.warning,
                          ),
                        TmBadge(
                          label: a.status.label,
                          color: a.status == ActionItemStatus.approved
                              ? tm.success
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (a.status == ActionItemStatus.pendingConfirmation) ...[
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
                            label: 'Review & Add to DoIt',
                            icon: Icons.add_task_rounded,
                            onPressed: () => _reviewAndCreateTask(a, meeting),
                          ),
                        ] else if (a.taskId != null)
                          TextButton.icon(
                            icon: Icon(Icons.open_in_new_rounded,
                                size: 16, color: cs.primary),
                            label: const Text('Open Linked Task'),
                            onPressed: () => context.push('/task/${a.taskId}'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.s2),
            ],
          const SizedBox(height: AppTokens.s2),

          // 7. Assigned Responsibilities
          const TmSectionHeader(
            title: 'Assigned Responsibilities',
            padding: EdgeInsets.only(bottom: AppTokens.s2),
          ),
          TmCard(
            child: report.assignedResponsibilities.isEmpty
                ? const Text('No assigned responsibilities.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry
                          in report.assignedResponsibilities.entries) ...[
                        Text(entry.key, style: tt.titleSmall),
                        const SizedBox(height: 2),
                        for (final item in entry.value)
                          Text('• ${item.title}', style: tt.bodySmall),
                        const SizedBox(height: AppTokens.s2),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: AppTokens.s3),

          // 8. Deadlines
          _ReportNotesSection(
            title: 'Deadlines & Reminders',
            notes: report.notesFor(NoteCategory.deadline),
            badgeColor: tm.warning,
          ),

          // 9. Important Ideas
          _ReportNotesSection(
            title: 'Important Ideas',
            notes: report.notesFor(NoteCategory.idea),
          ),

          // 10. Unresolved Questions
          _ReportNotesSection(
            title: 'Unresolved Questions',
            notes: report.notesFor(NoteCategory.question),
            badgeColor: tm.info,
          ),

          // 11. Follow-up & Announcements
          _ReportNotesSection(
            title: 'Follow-Up Requirements & Announcements',
            notes: report.notesFor(NoteCategory.announcement),
          ),

          // 12. Complete Transcript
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
                          style: tt.labelLarge?.copyWith(color: cs.primary),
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
      ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TmSectionHeader(
          title: title,
          padding: const EdgeInsets.only(bottom: AppTokens.s2),
        ),
        if (notes.isEmpty)
          const TmCard(child: Text('None recorded.'))
        else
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
