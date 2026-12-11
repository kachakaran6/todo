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
    final displayedMeetings = _searchResults ?? allMeetings;
    final pendingCount = pendingCountAsync.valueOrNull ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mitra Intelligence'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Free AI Settings',
            onPressed: _showAiConfigSheet,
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
                          style: tt.bodySmall?.copyWith(color: tm.mutedFg),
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

          // Hero Start Meeting Card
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
                        borderRadius: BorderRadius.circular(AppTokens.rCard),
                      ),
                      child: Icon(Icons.graphic_eq_rounded, color: cs.primary),
                    ),
                    const SizedBox(width: AppTokens.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('AI Meeting Assistant', style: tt.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            aiConfig.hasWhisperServer || aiConfig.hasOllamaServer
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
                SizedBox(
                  width: double.infinity,
                  child: TmButton(
                    label: 'Start Meeting',
                    icon: Icons.mic_rounded,
                    onPressed: _showStartMeetingSheet,
                  ),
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
                        'Recorded Meetings',
                        style:
                            tt.bodySmall?.copyWith(color: tm.mutedFg),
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
                          color: pendingCount > 0 ? tm.warning : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pending Action Items',
                        style:
                            tt.bodySmall?.copyWith(color: tm.mutedFg),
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
              hintText: 'Search meetings, transcripts, decisions, tasks...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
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
                  for (final p in projects.where((p) => !p.isArchived)) ...[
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
            title: 'Recent Meetings',
            padding: EdgeInsets.only(bottom: AppTokens.s2),
          ),

          if (displayedMeetings.isEmpty)
            const TmEmptyState(
              icon: Icons.mic_none_rounded,
              title: 'No meetings yet',
              subtitle:
                  'Tap Start Meeting to record continuously and turn conversations into structured notes and DoIt tasks.',
            )
          else
            for (final m in displayedMeetings) ...[
              TmCard(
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
                      '${m.startedAt.toLocal().toString().split('.').first} • ${m.formattedDuration}',
                      style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                    ),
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
              ),
              const SizedBox(height: AppTokens.s2),
            ],
        ],
      ),
    );
  }
}
