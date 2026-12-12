import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../application/mitra_providers.dart';
import '../../domain/mitra_models.dart';

enum _LiveFilter { all, important, tasks, decisions, ideas, questions, deadlines }

class MitraRecordingScreen extends ConsumerStatefulWidget {
  const MitraRecordingScreen({super.key});

  @override
  ConsumerState<MitraRecordingScreen> createState() =>
      _MitraRecordingScreenState();
}

class _MitraRecordingScreenState extends ConsumerState<MitraRecordingScreen> {
  final List<double> _waveform = List.filled(28, 0.08, growable: true);
  final _liveInputCtrl = TextEditingController();
  int _selectedTab = 0; // 0 = Live Notes, 1 = Live Transcript
  _LiveFilter _filter = _LiveFilter.all;
  String _selectedSpeaker = 'Speaker 1';

  @override
  void dispose() {
    _liveInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmEndMeeting() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End Meeting?'),
        content: const Text(
          'Mitra Intelligence will finalize the transcript and generate your complete meeting report.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Recording'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('End Meeting'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final meetingId = ref.read(mitraSessionProvider).activeMeetingId;
    await ref.read(mitraSessionProvider.notifier).endMeeting();
    if (mounted && meetingId != null) {
      context.pushReplacement('/mitra/meeting/$meetingId');
    } else if (mounted) {
      context.pop();
    }
  }

  Future<void> _renameSpeakerDialog(
      MeetingEntity meeting, String speakerId) async {
    final ctrl =
        TextEditingController(text: meeting.resolveSpeakerName(speakerId));
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Rename $speakerId'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'Enter speaker name'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result != null) {
      await ref.read(mitraRepositoryProvider).renameSpeaker(
            meetingId: meeting.id,
            speakerId: speakerId,
            newName: result,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;

    ref.listen<MitraSessionState>(mitraSessionProvider, (prev, next) {
      if (!mounted) return;
      setState(() {
        _waveform.removeAt(0);
        _waveform.add(next.isPaused ? 0.05 : next.amplitude.clamp(0.06, 1.0));
      });
    });

    final session = ref.watch(mitraSessionProvider);
    final meetingId = session.activeMeetingId;

    if (meetingId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mitra Recording')),
        body: const Center(
          child: TmEmptyState(
            icon: Icons.mic_off_rounded,
            title: 'No active meeting',
            subtitle: 'Start a meeting from the Mitra Intelligence dashboard.',
          ),
        ),
      );
    }

    final meeting = ref.watch(meetingProvider(meetingId)).valueOrNull;
    final segments =
        ref.watch(meetingSegmentsProvider(meetingId)).valueOrNull ?? const [];
    final notes =
        ref.watch(meetingNotesProvider(meetingId)).valueOrNull ?? const [];
    final actions =
        ref.watch(meetingActionItemsProvider(meetingId)).valueOrNull ?? const [];

    return PopScope(
      canPop: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(meeting?.title ?? 'Meeting in Progress'),
          actions: [
            if (meeting != null)
              PopupMenuButton<NotesLanguage>(
                tooltip: 'Preferred Final Notes Language',
                icon: const Icon(Icons.translate_rounded),
                onSelected: (lang) {
                  ref.read(mitraRepositoryProvider).updateMeeting(
                        meetingId: meeting.id,
                        preferredNotesLanguage: lang,
                      );
                },
                itemBuilder: (_) => [
                  for (final l in NotesLanguage.values)
                    PopupMenuItem(
                      value: l,
                      child: Row(
                        children: [
                          if (meeting.preferredNotesLanguage == l)
                            Icon(Icons.check_rounded, size: 18, color: cs.primary)
                          else
                            const SizedBox(width: 18),
                          const SizedBox(width: 8),
                          Text('Notes: ${l.displayName}'),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
        body: Column(
          children: [
            // Recording Status & Controls Card
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                AppTokens.s2,
                AppTokens.s4,
                AppTokens.s2,
              ),
              child: TmCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: session.isPaused
                                ? tm.warning
                                : tm.destructive,
                          ),
                        ),
                        const SizedBox(width: AppTokens.s2),
                        Text(
                          session.isPaused ? 'PAUSED' : 'RECORDING',
                          style: tt.labelMedium?.copyWith(
                            color: session.isPaused
                                ? tm.warning
                                : tm.destructive,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          session.micReady
                              ? Icons.mic_rounded
                              : Icons.mic_off_rounded,
                          size: 16,
                          color: tm.mutedFg,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          session.formattedElapsed,
                          style: tt.titleLarge?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s2),
                    // Live Waveform
                    SizedBox(
                      height: 36,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          for (final amp in _waveform)
                            Container(
                              width: 4,
                              height: (amp * 34).clamp(4.0, 34.0),
                              decoration: BoxDecoration(
                                color: session.isPaused
                                    ? tm.mutedFg.withValues(alpha: 0.4)
                                    : cs.primary,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.s2),
                    Text(
                      session.isProcessingChunk
                          ? 'Analyzing segment with Free AI...'
                          : session.processingStatusText,
                      style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                    ),
                    if (session.partialTranscript.isNotEmpty) ...[
                      const SizedBox(height: AppTokens.s1),
                      Text(
                        '“${session.partialTranscript}”',
                        style: tt.bodySmall?.copyWith(
                          color: cs.primary,
                          fontStyle: FontStyle.italic,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (session.errorMessage != null) ...[
                      const SizedBox(height: AppTokens.s2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.s3,
                          vertical: AppTokens.s2,
                        ),
                        decoration: BoxDecoration(
                          color: tm.destructive.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppTokens.rSm),
                          border: Border.all(
                            color: tm.destructive.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded,
                                size: 16, color: tm.destructive),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: Text(
                                session.errorMessage!,
                                style: tt.bodySmall
                                    ?.copyWith(color: tm.destructive),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Dismiss',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: Icon(Icons.close_rounded,
                                  size: 16, color: tm.destructive),
                              onPressed: () => ref
                                  .read(mitraSessionProvider.notifier)
                                  .clearError(),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTokens.s3),
                    Row(
                      children: [
                        Expanded(
                          child: TmButton(
                            label: session.isPaused ? 'Resume' : 'Pause',
                            icon: session.isPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            variant: TmButtonVariant.secondary,
                            onPressed: () {
                              if (session.isPaused) {
                                ref
                                    .read(mitraSessionProvider.notifier)
                                    .resumeMeeting();
                              } else {
                                ref
                                    .read(mitraSessionProvider.notifier)
                                    .pauseMeeting();
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: AppTokens.s3),
                        Expanded(
                          child: TmButton(
                            label: 'End Meeting',
                            icon: Icons.stop_rounded,
                            variant: TmButtonVariant.destructive,
                            onPressed: _confirmEndMeeting,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Segmented Switch: Live AI Notes vs Live Transcript
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.s4),
              child: TmSegmented<int>(
                selected: _selectedTab,
                items: [
                  TmSegmentItem(
                    value: 0,
                    label: 'AI Notes (${notes.length + actions.length})',
                  ),
                  TmSegmentItem(
                    value: 1,
                    label: 'Transcript (${segments.length})',
                  ),
                ],
                onChanged: (v) => setState(() => _selectedTab = v),
              ),
            ),
            const SizedBox(height: AppTokens.s2),

            if (_selectedTab == 0) ...[
              // Smart Filtering Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppTokens.s4),
                child: Row(
                  children: [
                    for (final f in _LiveFilter.values) ...[
                      TmChip(
                        label: switch (f) {
                          _LiveFilter.all => 'All',
                          _LiveFilter.important => 'Important',
                          _LiveFilter.tasks => 'Tasks',
                          _LiveFilter.decisions => 'Decisions',
                          _LiveFilter.ideas => 'Ideas',
                          _LiveFilter.questions => 'Questions',
                          _LiveFilter.deadlines => 'Deadlines',
                        },
                        selected: _filter == f,
                        onTap: () => setState(() => _filter = f),
                      ),
                      const SizedBox(width: AppTokens.s2),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.s2),
              Expanded(
                child: _LiveNotesView(
                  notes: notes,
                  actions: actions,
                  filter: _filter,
                ),
              ),
            ] else ...[
              Expanded(
                child: segments.isEmpty
                    ? LayoutBuilder(
                        builder: (context, constraints) => SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: const Center(
                              child: TmEmptyState(
                                icon: Icons.subtitles_outlined,
                                title: 'Listening for speech...',
                                subtitle:
                                    'Transcript segments will appear here continuously in their original language (Gujarati, Hindi, English, Gujlish, Hinglish).',
                              ),
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.s4),
                        itemCount: segments.length,
                        itemBuilder: (ctx, i) {
                          final s = segments[i];
                          final speakerLabel = meeting?.resolveSpeakerName(s.speakerId) ?? s.speakerId;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppTokens.s2),
                            child: TmCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      InkWell(
                                        onTap: meeting == null
                                            ? null
                                            : () => _renameSpeakerDialog(
                                                meeting, s.speakerId),
                                        child: Text(
                                          speakerLabel,
                                          style: tt.labelLarge
                                              ?.copyWith(color: cs.primary),
                                        ),
                                      ),
                                      const SizedBox(width: AppTokens.s2),
                                      Text(
                                        s.formattedTimestamp,
                                        style: tt.bodySmall?.copyWith(
                                            color: tm.mutedFg),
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
                          );
                        },
                      ),
              ),
            ],

            // Quick Live Speech / Note Input Bar
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s2,
                  AppTokens.s4,
                  AppTokens.s2,
                ),
                decoration: BoxDecoration(
                  color: tm.card,
                  border: Border(top: BorderSide(color: tm.border)),
                ),
                child: Row(
                  children: [
                    PopupMenuButton<String>(
                      tooltip: 'Speaker',
                      onSelected: (v) => setState(() => _selectedSpeaker = v),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'Speaker 1', child: Text('Speaker 1')),
                        PopupMenuItem(
                            value: 'Speaker 2', child: Text('Speaker 2')),
                        PopupMenuItem(
                            value: 'Speaker 3', child: Text('Speaker 3')),
                      ],
                      child: TmBadge(label: _selectedSpeaker),
                    ),
                    const SizedBox(width: AppTokens.s2),
                    Expanded(
                      child: TextField(
                        controller: _liveInputCtrl,
                        textInputAction: TextInputAction.send,
                        decoration: const InputDecoration(
                          hintText:
                              'Add live spoken note (EN / HI / GU)...',
                          isDense: true,
                        ),
                        onSubmitted: (val) async {
                          final text = val.trim();
                          if (text.isEmpty) return;
                          _liveInputCtrl.clear();
                          await ref
                              .read(mitraSessionProvider.notifier)
                              .addTranscriptText(
                                meetingId: meetingId,
                                text: text,
                                speakerId: _selectedSpeaker,
                              );
                        },
                      ),
                    ),
                    const SizedBox(width: AppTokens.s2),
                    IconButton(
                      icon: Icon(Icons.send_rounded, color: cs.primary),
                      tooltip: 'Process with Mitra AI',
                      onPressed: () async {
                        final text = _liveInputCtrl.text.trim();
                        if (text.isEmpty) return;
                        _liveInputCtrl.clear();
                        await ref
                            .read(mitraSessionProvider.notifier)
                            .addTranscriptText(
                              meetingId: meetingId,
                              text: text,
                              speakerId: _selectedSpeaker,
                            );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveNotesView extends StatelessWidget {
  const _LiveNotesView({
    required this.notes,
    required this.actions,
    required this.filter,
  });

  final List<MeetingNoteEntity> notes;
  final List<MeetingActionItemEntity> actions;
  final _LiveFilter filter;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;

    final filteredNotes = notes.where((n) {
      return switch (filter) {
        _LiveFilter.all => true,
        _LiveFilter.important => n.isHighImportance,
        _LiveFilter.tasks => false,
        _LiveFilter.decisions => n.category == NoteCategory.decision,
        _LiveFilter.ideas => n.category == NoteCategory.idea,
        _LiveFilter.questions => n.category == NoteCategory.question,
        _LiveFilter.deadlines => n.category == NoteCategory.deadline,
      };
    }).toList();

    final showActions =
        filter == _LiveFilter.all || filter == _LiveFilter.tasks;

    if (filteredNotes.isEmpty && (!showActions || actions.isEmpty)) {
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: const Center(
              child: TmEmptyState(
                icon: Icons.auto_awesome_outlined,
                title: 'Live AI Notes',
                subtitle:
                    'Discussion points, tasks, decisions, deadlines, and questions will organize here automatically as the meeting progresses.',
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.s4,
        AppTokens.s1,
        AppTokens.s4,
        AppTokens.s4,
      ),
      children: [
        if (showActions && actions.isNotEmpty) ...[
          const TmSectionHeader(
            title: 'Detected Tasks',
            padding: EdgeInsets.only(bottom: AppTokens.s2),
          ),
          for (final a in actions) ...[
            TmCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.task_alt_rounded, size: 18, color: cs.primary),
                      const SizedBox(width: AppTokens.s2),
                      Expanded(child: Text(a.title, style: tt.titleSmall)),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s1),
                  Wrap(
                    spacing: AppTokens.s2,
                    children: [
                      if (a.assignee != null)
                        TmBadge(label: 'Owner: ${a.assignee}'),
                      if (a.dueDateText != null)
                        TmBadge(
                          label: 'Due: ${a.dueDateText}',
                          color: tm.warning,
                        ),
                      TmBadge(label: a.status.label),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s2),
          ],
          const SizedBox(height: AppTokens.s2),
        ],
        for (final n in filteredNotes) ...[
          TmCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TmBadge(
                      label: n.category.label,
                      color: n.category == NoteCategory.decision
                          ? tm.success
                          : n.category == NoteCategory.deadline
                              ? tm.warning
                              : n.category == NoteCategory.question
                                  ? tm.info
                                  : null,
                    ),
                    if (n.isHighImportance) ...[
                      const SizedBox(width: AppTokens.s1),
                      TmBadge(label: 'Important', color: tm.destructive),
                    ],
                  ],
                ),
                const SizedBox(height: AppTokens.s1),
                Text(n.content, style: tt.bodyMedium),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s2),
        ],
      ],
    );
  }
}
