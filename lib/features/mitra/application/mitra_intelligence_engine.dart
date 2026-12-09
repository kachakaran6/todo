import 'dart:convert';
import 'dart:io';

import '../data/mitra_repository.dart';
import '../domain/mitra_models.dart';
import 'mitra_language_detector.dart';
import 'mitra_stt_service.dart';

class ExtractedDeadline {
  const ExtractedDeadline({this.date, this.text});
  final DateTime? date;
  final String? text;
}

class ExtractedActionCandidate {
  const ExtractedActionCandidate({
    required this.title,
    this.assignee,
    this.dueDate,
    this.dueDateText,
  });

  final String title;
  final String? assignee;
  final DateTime? dueDate;
  final String? dueDateText;
}

/// Free, offline-first multilingual meeting intelligence engine.
/// Extracts structured notes, decisions, action items, deadlines, ideas,
/// questions, and announcements, and merges them incrementally without duplicates.
class MitraIntelligenceEngine {
  MitraIntelligenceEngine(this._repo);

  final MitraRepository _repo;

  /// Processes a single new transcript segment and incrementally updates
  /// meeting notes, action items, and detected languages.
  Future<void> processSegment({
    required MeetingEntity meeting,
    required MeetingTranscriptSegmentEntity segment,
  }) async {
    final text = segment.originalText.trim();
    if (text.isEmpty) return;

    // 1. Update detected languages list on the meeting
    final detected = MitraLanguageDetector.detect(text);
    final langs = List<DetectedLanguage>.from(meeting.detectedLanguages);
    if (!langs.contains(detected)) {
      langs.add(detected);
      await _repo.updateMeeting(
        meetingId: meeting.id,
        detectedLanguages: langs,
      );
    }

    final existingNotes = await _repo.getNotes(meeting.id);
    final existingActions = await _repo.getActionItems(meeting.id);

    // Split multi-sentence segments so each statement is analyzed cleanly
    final sentences = _splitSentences(text);
    for (final sentence in sentences) {
      if (sentence.length < 4) continue;

      final deadline = extractDeadline(sentence, meeting.startedAt);
      if (deadline.text != null) {
        await _upsertSmartNote(
          meetingId: meeting.id,
          category: NoteCategory.deadline,
          content: '$sentence (${deadline.text})',
          importance: 'high',
          segmentId: segment.id,
          existingNotes: existingNotes,
        );
      }

      if (_isQuestion(sentence)) {
        await _upsertSmartNote(
          meetingId: meeting.id,
          category: NoteCategory.question,
          content: sentence,
          importance: 'normal',
          segmentId: segment.id,
          existingNotes: existingNotes,
        );
        continue;
      }

      if (_isDecision(sentence)) {
        await _upsertSmartNote(
          meetingId: meeting.id,
          category: NoteCategory.decision,
          content: _cleanPrefix(sentence, [
            'decision:',
            'decided:',
            'we decided to',
            'we decided',
            'agreed to',
          ]),
          importance: 'high',
          segmentId: segment.id,
          existingNotes: existingNotes,
        );
      } else if (_isIdea(sentence)) {
        await _upsertSmartNote(
          meetingId: meeting.id,
          category: NoteCategory.idea,
          content: _cleanPrefix(sentence, ['idea:', 'suggestion:', 'proposal:']),
          importance: 'normal',
          segmentId: segment.id,
          existingNotes: existingNotes,
        );
      }

      if (_isAnnouncement(sentence)) {
        await _upsertSmartNote(
          meetingId: meeting.id,
          category: NoteCategory.announcement,
          content: _cleanPrefix(sentence, ['announcement:', 'note:']),
          importance: 'high',
          segmentId: segment.id,
          existingNotes: existingNotes,
        );
      }

      final action = extractActionItem(sentence, meeting.startedAt);
      if (action != null) {
        await _upsertSmartActionItem(
          meetingId: meeting.id,
          candidate: action,
          segmentId: segment.id,
          sourceText: sentence,
          existingActions: existingActions,
        );
      }

      // Always capture substantive discussion points
      if (_isSubstantiveDiscussion(sentence)) {
        await _upsertSmartNote(
          meetingId: meeting.id,
          category: NoteCategory.discussion,
          content: sentence,
          importance: deadline.text != null ? 'high' : 'normal',
          segmentId: segment.id,
          existingNotes: existingNotes,
        );
      }
    }
  }

  /// Generates a complete executive summary when the meeting ends.
  /// Uses optional self-hosted Ollama if configured & reachable, otherwise
  /// uses the free deterministic local summarizer.
  Future<String> generateExecutiveSummary({
    required MeetingReport report,
    MitraAiConfig? aiConfig,
  }) async {
    if (aiConfig != null &&
        aiConfig.hasOllamaServer &&
        MitraSpeechToTextService.isAllowedFreeEndpoint(
            aiConfig.selfHostedOllamaUrl)) {
      final ollamaSummary = await _tryOllamaSummary(report, aiConfig);
      if (ollamaSummary != null && ollamaSummary.trim().isNotEmpty) {
        await _repo.updateMeeting(
          meetingId: report.meeting.id,
          executiveSummary: ollamaSummary.trim(),
        );
        return ollamaSummary.trim();
      }
    }

    final localSummary = buildLocalExecutiveSummary(report);
    await _repo.updateMeeting(
      meetingId: report.meeting.id,
      executiveSummary: localSummary,
    );
    return localSummary;
  }

  String buildLocalExecutiveSummary(MeetingReport report) {
    final lang = report.meeting.preferredNotesLanguage;
    final discussions = report.notesFor(NoteCategory.discussion);
    final decisions = report.notesFor(NoteCategory.decision);
    final actions = report.actionItems
        .where((a) => a.status != ActionItemStatus.dismissed)
        .toList();
    final questions = report.notesFor(NoteCategory.question);

    final b = StringBuffer();
    switch (lang) {
      case NotesLanguage.hi:
        b.writeln(
            'मीटिंग "${report.meeting.title}" (${report.meeting.formattedDuration}) में '
            '${discussions.length} मुख्य बिंदु, ${decisions.length} निर्णय, '
            '${actions.length} कार्य और ${questions.length} अनुत्तरित प्रश्न दर्ज किए गए।');
      case NotesLanguage.gu:
        b.writeln(
            'મીટિંગ "${report.meeting.title}" (${report.meeting.formattedDuration}) માં '
            '${discussions.length} મુખ્ય મુદ્દા, ${decisions.length} નિર્ણયો, '
            '${actions.length} કાર્યો અને ${questions.length} અનુત્તરિત પ્રશ્નો નોંધાયા.');
      case NotesLanguage.en:
        b.writeln(
            'Meeting "${report.meeting.title}" (${report.meeting.formattedDuration}) captured '
            '${discussions.length} key discussion point${discussions.length == 1 ? '' : 's'}, '
            '${decisions.length} decision${decisions.length == 1 ? '' : 's'}, '
            '${actions.length} action item${actions.length == 1 ? '' : 's'}, and '
            '${questions.length} open question${questions.length == 1 ? '' : 's'}.');
    }

    if (decisions.isNotEmpty) {
      b.writeln();
      b.writeln(
          'Key Decisions: ${decisions.take(3).map((d) => d.content).join(' • ')}');
    }
    if (actions.isNotEmpty) {
      b.writeln();
      b.writeln(
          'Top Actions: ${actions.take(3).map((a) => a.assignee != null ? '${a.title} (${a.assignee})' : a.title).join(' • ')}');
    }
    return b.toString().trim();
  }

  Future<String?> _tryOllamaSummary(
      MeetingReport report, MitraAiConfig config) async {
    final uri = Uri.tryParse(config.selfHostedOllamaUrl.trim());
    if (uri == null) return null;

    final generateUri = uri.path.endsWith('/api/generate')
        ? uri
        : uri.replace(path: '/api/generate');

    final transcriptPreview = report.segments
        .take(40)
        .map((s) => '${report.meeting.resolveSpeakerName(s.speakerId)}: ${s.originalText}')
        .join('\n');
    if (transcriptPreview.trim().isEmpty) return null;

    final prompt =
        'Summarize this multilingual meeting concisely in ${report.meeting.preferredNotesLanguage.displayName}. '
        'Do not invent facts, owners, or deadlines.\n\n$transcriptPreview';

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client.postUrl(generateUri);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'model': config.ollamaModel,
        'prompt': prompt,
        'stream': false,
      }));
      final res = await req.close().timeout(const Duration(seconds: 25));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = await utf8.decodeStream(res);
      final map = jsonDecode(body) as Map<String, dynamic>;
      return map['response'] as String?;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  // ── Extraction Helpers ──────────────────────────────────────────────────

  List<String> _splitSentences(String text) {
    return text
        .split(RegExp(r'(?<=[.!?।])\s+|\n+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  bool _isQuestion(String s) {
    if (s.endsWith('?')) return true;
    final lower = s.toLowerCase();
    return RegExp(
      r'^(what|why|how|when|who|where|which|should we|can we|is there|are we|kya|kaise|kab|kyu|શું|કેવી રીતે|ક્યારે|કોણ)\b',
    ).hasMatch(lower);
  }

  bool _isDecision(String s) {
    final lower = s.toLowerCase();
    return RegExp(
      r'\b(decision|decided|agreed to|we agreed|finalized|approved|let us use|let’s use|lets use|confirmed|નક્કી|ફાઇનલ|decide kiya|final hai|taya kiya)\b',
    ).hasMatch(lower);
  }

  bool _isIdea(String s) {
    final lower = s.toLowerCase();
    return RegExp(
      r'\b(idea|maybe we could|what if|we could try|suggest|proposal|propose|ek idea|vichar|વિચાર|સૂચન)\b',
    ).hasMatch(lower);
  }

  bool _isAnnouncement(String s) {
    final lower = s.toLowerCase();
    return RegExp(
      r'\b(announcement|scope change|priority change|new deadline|moving release|shifting|जाहिर|જાહેરાત|बदलाव)\b',
    ).hasMatch(lower);
  }

  bool _isSubstantiveDiscussion(String s) {
    final words = s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    return words >= 4;
  }

  String _cleanPrefix(String s, List<String> prefixes) {
    var out = s.trim();
    final lower = out.toLowerCase();
    for (final p in prefixes) {
      if (lower.startsWith(p)) {
        out = out.substring(p.length).trim();
        break;
      }
    }
    return out;
  }

  /// Extracts an action item only when clear work/obligation is stated.
  /// Never fabricates an assignee or deadline.
  ExtractedActionCandidate? extractActionItem(
      String sentence, DateTime meetingDate) {
    final lower = sentence.toLowerCase();
    final isAction = RegExp(
      r'\b(please|need to|have to|must|should|finish|complete|fix|implement|send|prepare|review|handle|deploy|integrate|karna|karenge|karega|kar dena|karo|bhejna|banav|karvanu|karvu|karse|karshe)\b',
    ).hasMatch(lower) ||
        sentence.contains('કરવાનું છે') ||
        sentence.contains('કરશે') ||
        sentence.contains('करना है');

    if (!isAction) return null;
    if (_isQuestion(sentence) && !lower.contains('please')) return null;

    final assignee = _extractAssignee(sentence);
    final deadline = extractDeadline(sentence, meetingDate);

    var title = sentence.trim();
    if (title.endsWith('.') || title.endsWith('।')) {
      title = title.substring(0, title.length - 1).trim();
    }

    return ExtractedActionCandidate(
      title: title,
      assignee: assignee,
      dueDate: deadline.date,
      dueDateText: deadline.text,
    );
  }

  /// Extracts an explicitly named assignee without inventing one.
  String? _extractAssignee(String sentence) {
    // Pattern 1: "Karan, please finish..." or "Karan please..."
    final p1 = RegExp(
      r'^([A-Z][a-z]{1,20}),?\s+(?:please|kindly|can you|finish|complete|handle|fix|send)\b',
    ).firstMatch(sentence);
    if (p1 != null) return p1.group(1);

    // Pattern 2: "... Karan handle કરશે" or "... Karan karega"
    final p2 = RegExp(
      r'\b([A-Z][a-z]{1,20})\s+(?:handle|karega|karenge|will|should)\b',
    ).firstMatch(sentence);
    if (p2 != null) {
      final candidate = p2.group(1)!;
      const stopWords = {'We', 'They', 'This', 'That', 'Please', 'Team', 'The'};
      if (!stopWords.contains(candidate)) return candidate;
    }

    // Pattern 3: "assign to Karan" / "assigned to Karan"
    final p3 = RegExp(
      r'(?:assign(?:ed)?\s+to|owner[:\s]+)\s*([A-Z][a-z]{1,20})\b',
      caseSensitive: false,
    ).firstMatch(sentence);
    if (p3 != null) return p3.group(1);

    return null;
  }

  /// Resolves relative deadlines against [meetingDate] only when explicit.
  ExtractedDeadline extractDeadline(String sentence, DateTime meetingDate) {
    final lower = sentence.toLowerCase();
    final baseDay =
        DateTime(meetingDate.year, meetingDate.month, meetingDate.day);

    if (RegExp(r'\b(today|aaj|aaje)\b').hasMatch(lower) ||
        sentence.contains('આજે') ||
        sentence.contains('आज')) {
      return ExtractedDeadline(date: baseDay, text: 'Today');
    }

    if (RegExp(r'\b(tomorrow|kal|kaale)\b').hasMatch(lower) ||
        sentence.contains('કાલે') ||
        sentence.contains('कल')) {
      return ExtractedDeadline(
        date: baseDay.add(const Duration(days: 1)),
        text: 'Tomorrow',
      );
    }

    if (RegExp(r'\bnext week\b').hasMatch(lower) ||
        sentence.contains('આવતા અઠવાડિયે') ||
        sentence.contains('अगले हफ्ते')) {
      final daysUntilNextMon = (8 - baseDay.weekday) % 7;
      return ExtractedDeadline(
        date: baseDay.add(Duration(days: daysUntilNextMon == 0 ? 7 : daysUntilNextMon)),
        text: 'Next week',
      );
    }

    const weekdays = {
      'monday': DateTime.monday,
      'tuesday': DateTime.tuesday,
      'wednesday': DateTime.wednesday,
      'thursday': DateTime.thursday,
      'friday': DateTime.friday,
      'saturday': DateTime.saturday,
      'sunday': DateTime.sunday,
    };

    for (final entry in weekdays.entries) {
      if (RegExp('\\b${entry.key}\\b').hasMatch(lower)) {
        var diff = (entry.value - baseDay.weekday) % 7;
        if (diff == 0) diff = 7;
        final label =
            entry.key[0].toUpperCase() + entry.key.substring(1);
        return ExtractedDeadline(
          date: baseDay.add(Duration(days: diff)),
          text: label,
        );
      }
    }

    return const ExtractedDeadline();
  }

  // ── Smart Deduplication & Merging ───────────────────────────────────────

  Future<void> _upsertSmartNote({
    required String meetingId,
    required NoteCategory category,
    required String content,
    required String importance,
    required String segmentId,
    required List<MeetingNoteEntity> existingNotes,
  }) async {
    final normalized = _normalizeTokens(content);
    if (normalized.isEmpty) return;

    for (final existing in existingNotes) {
      if (existing.category != category) continue;
      final sim = _jaccardSimilarity(normalized, _normalizeTokens(existing.content));
      if (sim >= 0.58) {
        // Merge instead of creating a duplicate
        final mergedContent = content.length > existing.content.length
            ? content
            : existing.content;
        await _repo.updateNoteContent(
          noteId: existing.id,
          newContent: mergedContent,
          addSourceSegmentIds: [segmentId],
        );
        return;
      }
    }

    await _repo.insertNote(
      meetingId: meetingId,
      category: category,
      content: content,
      importance: importance,
      sourceSegmentIds: [segmentId],
    );
    existingNotes.add(
      MeetingNoteEntity(
        id: 'temp_${existingNotes.length}',
        meetingId: meetingId,
        category: category,
        content: content,
        importance: importance,
        sourceSegmentIds: [segmentId],
        history: const [],
        isEdited: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> _upsertSmartActionItem({
    required String meetingId,
    required ExtractedActionCandidate candidate,
    required String segmentId,
    required String sourceText,
    required List<MeetingActionItemEntity> existingActions,
  }) async {
    final candidateTokens = _normalizeTokens(candidate.title);
    for (final existing in existingActions) {
      final sim =
          _jaccardSimilarity(candidateTokens, _normalizeTokens(existing.title));
      if (sim >= 0.58) {
        await _repo.updateActionItem(
          actionItemId: existing.id,
          assignee: existing.assignee ?? candidate.assignee,
          dueDate: existing.dueDate ?? candidate.dueDate,
          dueDateText: existing.dueDateText ?? candidate.dueDateText,
          addSourceSegmentIds: [segmentId],
        );
        return;
      }
    }

    await _repo.insertActionItem(
      meetingId: meetingId,
      title: candidate.title,
      description: 'From transcript: "$sourceText"',
      assignee: candidate.assignee,
      dueDate: candidate.dueDate,
      dueDateText: candidate.dueDateText,
      sourceSegmentIds: [segmentId],
    );
    existingActions.add(
      MeetingActionItemEntity(
        id: 'temp_act_${existingActions.length}',
        meetingId: meetingId,
        title: candidate.title,
        description: 'From transcript: "$sourceText"',
        assignee: candidate.assignee,
        dueDate: candidate.dueDate,
        dueDateText: candidate.dueDateText,
        status: ActionItemStatus.pendingConfirmation,
        sourceSegmentIds: [segmentId],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  Set<String> _normalizeTokens(String text) {
    const stopWords = {
      'the',
      'a',
      'an',
      'is',
      'are',
      'to',
      'for',
      'of',
      'in',
      'on',
      'and',
      'or',
      'we',
      'need',
      'please',
      'let',
      'lets',
    };
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length > 1 && !stopWords.contains(t))
        .toSet();
  }

  double _jaccardSimilarity(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    final intersection = a.intersection(b).length;
    final union = a.union(b).length;
    return union == 0 ? 0.0 : intersection / union;
  }
}
