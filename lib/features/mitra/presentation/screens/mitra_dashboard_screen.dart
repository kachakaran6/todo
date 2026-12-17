import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../projects/application/projects_provider.dart';
import '../../application/mitra_providers.dart';
import '../../domain/mitra_models.dart';

class MitraDashboardScreen extends ConsumerStatefulWidget {
  const MitraDashboardScreen({super.key});

  @override
  ConsumerState<MitraDashboardScreen> createState() =>
      _MitraDashboardScreenState();
}

class _MitraDashboardScreenState extends ConsumerState<MitraDashboardScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _selectedProjectId;
  bool _sortNewestFirst = true;
  List<MeetingEntity>? _searchResults;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(mitraSessionProvider.notifier).recoverInterruptedSessions();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final repo = ref.read(mitraRepositoryProvider);
    final results = await repo.searchMeetings(
      query: _query,
      projectId: _selectedProjectId,
    );
    if (mounted) {
      setState(() => _searchResults = results);
    }
  }

  Future<void> _showNewNoteSheet() async {
    final titleCtrl = TextEditingController();
    final attendeesCtrl = TextEditingController();
    var selectedDate = DateTime.now();
    String? selectedProjectId = _selectedProjectId;
    final projects = ref.read(projectsProvider).valueOrNull ?? [];

    try {
      await showTmSheet<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) {
            final tm = ctx.tm;
            final tt = ctx.tt;
            final dateLabel =
                '${selectedDate.day}/${selectedDate.month}/${selectedDate.year} '
                '${selectedDate.hour.toString().padLeft(2, '0')}:'
                '${selectedDate.minute.toString().padLeft(2, '0')}';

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
                  Text('New Meeting Note', style: tt.titleLarge),
                  const SizedBox(height: AppTokens.s1),
                  Text(
                    'Capture agenda, notes, decisions, and action items.',
                    style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                  ),
                  const SizedBox(height: AppTokens.s3),
                  TextField(
                    controller: titleCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Meeting title',
                      hintText: 'e.g. Weekly Sync, Design Review',
                    ),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  TextField(
                    controller: attendeesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Attendees (optional)',
                      hintText: 'e.g. Karan, Priya, Alex',
                    ),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  InkWell(
                    borderRadius: BorderRadius.circular(AppTokens.rSm),
                    onTap: () async {
                      final pickedDate = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (pickedDate == null || !ctx.mounted) return;
                      final pickedTime = await showTimePicker(
                        context: ctx,
                        initialTime: TimeOfDay.fromDateTime(selectedDate),
                      );
                      setSheetState(() {
                        selectedDate = DateTime(
                          pickedDate.year,
                          pickedDate.month,
                          pickedDate.day,
                          pickedTime?.hour ?? selectedDate.hour,
                          pickedTime?.minute ?? selectedDate.minute,
                        );
                      });
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Icon(Icons.event_rounded, size: 18, color: tm.mutedFg),
                          const SizedBox(width: AppTokens.s2),
                          Text('Date & time: $dateLabel', style: tt.bodyMedium),
                        ],
                      ),
                    ),
                  ),
                  if (projects.where((p) => !p.isArchived).isNotEmpty) ...[
                    const SizedBox(height: AppTokens.s2),
                    Text('Project', style: tt.labelLarge),
                    const SizedBox(height: AppTokens.s2),
                    Wrap(
                      spacing: AppTokens.s2,
                      runSpacing: AppTokens.s2,
                      children: [
                        TmChip(
                          label: 'None',
                          selected: selectedProjectId == null,
                          onTap: () =>
                              setSheetState(() => selectedProjectId = null),
                        ),
                        for (final p in projects.where((p) => !p.isArchived))
                          TmChip(
                            label: p.name,
                            selected: selectedProjectId == p.id,
                            onTap: () =>
                                setSheetState(() => selectedProjectId = p.id),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppTokens.s3),
                  SizedBox(
                    width: double.infinity,
                    child: TmButton(
                      label: 'Create Note',
                      icon: Icons.note_add_rounded,
                      onPressed: () async {
                        final created = await ref
                            .read(mitraRepositoryProvider)
                            .createManualMeetingNote(
                              title: titleCtrl.text,
                              startedAt: selectedDate,
                              projectId: selectedProjectId,
                              attendees: attendeesCtrl.text.trim().isEmpty
                                  ? null
                                  : attendeesCtrl.text.trim(),
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          context.push('/mitra/meeting/${created.id}');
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
      attendeesCtrl.dispose();
    }
  }

  Future<void> _showStartMeetingSheet() async {
    final titleController = TextEditingController();
    var selectedLang = NotesLanguage.en;
    String? selectedProjectId = _selectedProjectId;
    var consentChecked = true;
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
                Text('Start Mitra Meeting', style: tt.titleLarge),
                const SizedBox(height: AppTokens.s1),
                Text(
                  'Continuous offline-first recording with free multilingual AI notes.',
                  style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                ),
                const SizedBox(height: AppTokens.s3),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Meeting title (optional)',
                    hintText: 'e.g. Sprint Planning, Client Sync',
                  ),
                ),
                const SizedBox(height: AppTokens.s3),
                Text('Preferred Final Notes Language', style: tt.labelLarge),
                const SizedBox(height: AppTokens.s2),
                TmSegmented<NotesLanguage>(
                  selected: selectedLang,
                  items: const [
                    TmSegmentItem(value: NotesLanguage.en, label: 'English'),
                    TmSegmentItem(value: NotesLanguage.hi, label: 'हिन्दी'),
                    TmSegmentItem(value: NotesLanguage.gu, label: 'ગુજરાતી'),
                  ],
                  onChanged: (v) => setSheetState(() => selectedLang = v),
                ),
                if (projects.where((p) => !p.isArchived).isNotEmpty) ...[
                  const SizedBox(height: AppTokens.s3),
                  Text('Workspace / Project', style: tt.labelLarge),
                  const SizedBox(height: AppTokens.s2),
                  Wrap(
                    spacing: AppTokens.s2,
                    runSpacing: AppTokens.s2,
                    children: [
                      TmChip(
                        label: 'None',
                        selected: selectedProjectId == null,
                        onTap: () =>
                            setSheetState(() => selectedProjectId = null),
                      ),
                      for (final p in projects.where((p) => !p.isArchived))
                        TmChip(
                          label: p.name,
                          selected: selectedProjectId == p.id,
                          onTap: () =>
                              setSheetState(() => selectedProjectId = p.id),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppTokens.s3),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: consentChecked,
                  onChanged: (v) =>
                      setSheetState(() => consentChecked = v ?? false),
                  title: Text(
                    'Participants are aware & consent to local recording',
                    style: tt.bodyMedium,
                  ),
                  subtitle: Text(
                    'Audio stays on your device. Never sent to paid cloud APIs.',
                    style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                  ),
                ),
                const SizedBox(height: AppTokens.s3),
                SizedBox(
                  width: double.infinity,
                  child: TmButton(
                    label: 'Start Recording',
                    icon: Icons.mic_rounded,
                    onPressed: consentChecked
                        ? () async {
                            Navigator.of(ctx).pop();
                            final id = await ref
                                .read(mitraSessionProvider.notifier)
                                .startMeeting(
                                  title: titleController.text,
                                  projectId: selectedProjectId,
                                  preferredNotesLanguage: selectedLang,
                                  consentConfirmed: true,
                                );
                            if (id != null && mounted) {
                              context.push('/mitra/record');
                            } else if (mounted) {
                              final err =
                                  ref.read(mitraSessionProvider).errorMessage;
                              showTmSnack(
                                context,
                                err ?? 'Could not start recording',
                              );
                            }
                          }
                        : null,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showAiConfigSheet() async {
    final config = ref.read(mitraAiConfigProvider);
    final whisperCtrl =
        TextEditingController(text: config.selfHostedWhisperUrl);
    final ollamaCtrl = TextEditingController(text: config.selfHostedOllamaUrl);
    final modelCtrl = TextEditingController(text: config.ollamaModel);

    await showTmSheet<void>(
      context: context,
      builder: (ctx) {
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
              Text('Free AI Engine Settings', style: tt.titleLarge),
              const SizedBox(height: AppTokens.s1),
              Text(
                '100% Free Local Engine is always active. Optionally connect your own self-hosted whisper.cpp / faster-whisper or Ollama (Qwen2.5). Paid APIs are blocked.',
                style: tt.bodySmall?.copyWith(color: tm.mutedFg),
              ),
              const SizedBox(height: AppTokens.s3),
              TextField(
                controller: whisperCtrl,
                decoration: const InputDecoration(
                  labelText: 'Self-Hosted Whisper URL (optional)',
                  hintText: 'http://192.168.1.10:8080/inference',
                ),
              ),
              const SizedBox(height: AppTokens.s2),
              TextField(
                controller: ollamaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Self-Hosted Ollama URL (optional)',
                  hintText: 'http://192.168.1.10:11434',
                ),
              ),
              const SizedBox(height: AppTokens.s2),
              TextField(
                controller: modelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ollama Model',
                  hintText: 'qwen2.5:3b',
                ),
              ),
              const SizedBox(height: AppTokens.s3),
              SizedBox(
                width: double.infinity,
                child: TmButton(
                  label: 'Save Free AI Config',
                  onPressed: () async {
                    final ok = await ref
                        .read(mitraAiConfigProvider.notifier)
                        .updateConfig(
                          whisperUrl: whisperCtrl.text,
                          ollamaUrl: ollamaCtrl.text,
                          ollamaModel: modelCtrl.text,
                        );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (mounted) {
                      showTmSnack(
                        context,
                        ok
                            ? 'Mitra AI settings saved'
                            : 'Blocked: Only free local or self-hosted endpoints are allowed.',
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;

    final session = ref.watch(mitraSessionProvider);
    final meetingsAsync = ref.watch(allMeetingsProvider);
    final pendingCountAsync = ref.watch(pendingMitraActionCountProvider);
    final aiConfig = ref.watch(mitraAiConfigProvider);
    final projects = ref.watch(projectsProvider).valueOrNull ?? [];

    final allMeetings = meetingsAsync.valueOrNull ?? const <MeetingEntity>[];
    final rawDisplayed = _searchResults ?? allMeetings;
    final displayedMeetings = List<MeetingEntity>.from(rawDisplayed)
      ..sort((a, b) => _sortNewestFirst
          ? b.startedAt.compareTo(a.startedAt)
          : a.startedAt.compareTo(b.startedAt));
    final pendingCount = pendingCountAsync.valueOrNull ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mitra Intelligence'),
        actions: [
          IconButton(
            icon: Icon(
              _sortNewestFirst
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
            ),
            tooltip: _sortNewestFirst
                ? 'Sorted newest first'
                : 'Sorted oldest first',
            onPressed: () =>
                setState(() => _sortNewestFirst = !_sortNewestFirst),
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Free AI Settings',
            onPressed: _showAiConfigSheet,
          ),
        ],
      ),
      body: meetingsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppTokens.s4),
          child: TmSkeletonList(),
        ),
        error: (_, _) => TmErrorState(
          message: 'Could not load meeting notes.',
          onRetry: () => ref.invalidate(allMeetingsProvider),
        ),
        data: (_) => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                AppTokens.s2,
                AppTokens.s4,
                AppTokens.s2,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (session.activeMeetingId != null) ...[
                      TmCard(
                        leadingStripeColor: cs.primary,
                        onTap: () => context.push('/mitra/record'),
                        child: Row(
                          children: [
                            Icon(Icons.mic_rounded, color: cs.primary),
                            const SizedBox(width: AppTokens.s3),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Meeting in progress (${session.formattedElapsed})',
                                    style: tt.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    session.processingStatusText,
                                    style: tt.bodySmall
                                        ?.copyWith(color: tm.mutedFg),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            TmButton(
                              label: 'Open',
                              onPressed: () => context.push('/mitra/record'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.s3),
                    ],

                    // Hero Start Meeting / New Note Card
                    TmCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(AppTokens.s2),
                                decoration: BoxDecoration(
                                  color: cs.primary.withValues(alpha: 0.12),
                                  borderRadius:
                                      BorderRadius.circular(AppTokens.rCard),
                                ),
                                child: Icon(Icons.graphic_eq_rounded,
                                    color: cs.primary),
                              ),
                              const SizedBox(width: AppTokens.s3),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('AI Meeting Assistant',
                                        style: tt.titleMedium),
                                    const SizedBox(height: 2),
                                    Text(
                                      aiConfig.hasWhisperServer ||
                                              aiConfig.hasOllamaServer
                                          ? 'Free Local + Self-Hosted Open-Source AI'
                                          : '100% Free Local Offline AI • Gujarati, Hindi, English',
                                      style: tt.bodySmall
                                          ?.copyWith(color: tm.mutedFg),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.s3),
                          Wrap(
                            spacing: AppTokens.s2,
                            runSpacing: AppTokens.s2,
                            children: [
                              TmButton(
                                label: 'Start Meeting',
                                icon: Icons.mic_rounded,
                                onPressed: _showStartMeetingSheet,
                              ),
                              TmButton(
                                label: 'New Note',
                                icon: Icons.note_add_outlined,
                                variant: TmButtonVariant.secondary,
                                onPressed: _showNewNoteSheet,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),

                    // Stats Row
                    Row(
                      children: [
                        Expanded(
                          child: TmCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${allMeetings.length}',
                                  style: tt.headlineSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Meeting Notes',
                                  style: tt.bodySmall
                                      ?.copyWith(color: tm.mutedFg),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.s3),
                        Expanded(
                          child: TmCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$pendingCount',
                                  style: tt.headlineSmall?.copyWith(
                                    color:
                                        pendingCount > 0 ? tm.warning : null,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Pending Action Items',
                                  style: tt.bodySmall
                                      ?.copyWith(color: tm.mutedFg),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s4),

                    // Search & Filter
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText:
                            'Search meetings, notes, decisions, tasks...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _query = '';
                                    _searchResults = null;
                                  });
                                },
                              )
                            : null,
                      ),
                      onChanged: (v) {
                        setState(() => _query = v);
                        if (v.trim().isEmpty && _selectedProjectId == null) {
                          setState(() => _searchResults = null);
                        } else {
                          _runSearch();
                        }
                      },
                    ),
                    if (projects.where((p) => !p.isArchived).isNotEmpty) ...[
                      const SizedBox(height: AppTokens.s2),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            TmChip(
                              label: 'All Projects',
                              selected: _selectedProjectId == null,
                              onTap: () {
                                setState(() => _selectedProjectId = null);
                                if (_query.trim().isEmpty) {
                                  setState(() => _searchResults = null);
                                } else {
                                  _runSearch();
                                }
                              },
                            ),
                            const SizedBox(width: AppTokens.s2),
                            for (final p
                                in projects.where((p) => !p.isArchived)) ...[
                              TmChip(
                                label: p.name,
                                selected: _selectedProjectId == p.id,
                                onTap: () {
                                  setState(() => _selectedProjectId = p.id);
                                  _runSearch();
                                },
                              ),
                              const SizedBox(width: AppTokens.s2),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTokens.s4),
                    const TmSectionHeader(
                      title: 'Meeting Notes',
                      padding: EdgeInsets.only(bottom: AppTokens.s2),
                    ),
                  ],
                ),
              ),
            ),
            if (displayedMeetings.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppTokens.s4),
                sliver: SliverToBoxAdapter(
                  child: TmEmptyState(
                    icon: Icons.mic_none_rounded,
                    title: 'No meeting notes yet',
                    subtitle:
                        'Create a meeting note or tap Start Meeting to record and extract action items.',
                    actionLabel: 'Add',
                    onAction: _showNewNoteSheet,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  0,
                  AppTokens.s4,
                  AppTokens.s6,
                ),
                sliver: SliverList.separated(
                  itemCount: displayedMeetings.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTokens.s2),
                  itemBuilder: (ctx, i) {
                    final m = displayedMeetings[i];
                    return TmCard(
                      onTap: () => context.push('/mitra/meeting/${m.id}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  m.title,
                                  style: tt.titleMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: AppTokens.s2),
                              TmBadge(
                                label: m.status.label,
                                color: m.status == MeetingStatus.completed
                                    ? tm.success
                                    : m.status == MeetingStatus.interrupted
                                        ? tm.warning
                                        : cs.primary,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.s1),
                          Text(
                            m.durationSeconds > 0
                                ? '${m.startedAt.toLocal().toString().split('.').first} • ${m.formattedDuration}'
                                : m.startedAt.toLocal().toString().split('.').first,
                            style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                          ),
                          if (m.attendees?.trim().isNotEmpty == true) ...[
                            const SizedBox(height: 2),
                            Text(
                              m.attendees!,
                              style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          if (m.detectedLanguages.isNotEmpty) ...[
                            const SizedBox(height: AppTokens.s2),
                            Wrap(
                              spacing: AppTokens.s1,
                              children: [
                                for (final lang in m.detectedLanguages)
                                  TmBadge(label: lang.label),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
