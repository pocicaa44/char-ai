import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_language.dart';
import '../../characters/domain/character_model.dart';
import '../../memory/domain/memory_models.dart';
import '../../profile/domain/user_profile_model.dart';
import '../../settings/domain/token_compression_mode.dart';
import '../domain/chat_models.dart';
import '../domain/response_sanitizer.dart';

/// Pure-Dart SillyTavern-style prompt assembler, token compressor, and
/// OpenAI-compatible message payload builder.
class PromptBuilder {
  const PromptBuilder({ResponseSanitizer? sanitizer})
    : _sanitizer = sanitizer ?? const ResponseSanitizer();

  final ResponseSanitizer _sanitizer;

  static final RegExp _charMacroPattern = RegExp(
    r'\{\{char\}\}',
    caseSensitive: false,
  );
  static final RegExp _userMacroPattern = RegExp(
    r'\{\{user\}\}',
    caseSensitive: false,
  );
  static final RegExp _startTagPattern = RegExp(
    r'<START>',
    caseSensitive: false,
  );
  static final RegExp _horizontalSpacesPattern = RegExp(r'[ \t]{2,}');
  static final RegExp _excessiveNewlinesPattern = RegExp(r'\n{3,}');
  static final RegExp _anyWhitespacePattern = RegExp(r'\s+');

  /// Estimates approximate LLM token count for [text] (~4 chars/token).
  int estimateTokens(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return 0;
    }
    return (trimmed.length + 3) ~/ 4;
  }

  /// Estimates approximate total input tokens for an OpenAI `messages` payload.
  int estimatePayloadTokens(List<Map<String, String>> messages) {
    var total = 0;
    for (final message in messages) {
      total += 4; // Per-message role/framing overhead.
      total += estimateTokens(message['content'] ?? '');
    }
    return total;
  }

  /// Compacts redundant spaces and excessive blank lines while preserving
  /// intentional paragraph breaks.
  String compactWhitespace(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    return trimmed
        .replaceAll('\r\n', '\n')
        .replaceAll(_horizontalSpacesPattern, ' ')
        .replaceAll(_excessiveNewlinesPattern, '\n\n');
  }

  /// Replaces `{{char}}` and `{{user}}` placeholders case-insensitively.
  String replaceMacros(
    String text, {
    required String charName,
    required String userName,
  }) {
    if (text.isEmpty) {
      return text;
    }

    final resolvedChar = _resolveCharName(charName);
    final resolvedUser = _resolveUserName(userName);

    return text
        .replaceAll(_charMacroPattern, resolvedChar)
        .replaceAll(_userMacroPattern, resolvedUser);
  }

  /// Resolves the effective response language code (`en` or `id`) for
  /// [character], falling back to [appLanguage] whenever the character uses
  /// `'auto'`.
  String resolveEffectiveLanguageCode({
    required CharacterModel character,
    String appLanguage = AppConstants.defaultAppLanguage,
  }) {
    final resolvedApp = AppLanguage.fromCode(appLanguage);
    final charLang = CharacterLanguage.fromCode(character.language);
    return charLang.resolveEffectiveCode(resolvedApp);
  }

  /// Builds API-level stop sequences (max 4 per OpenAI specification) to stop
  /// the model immediately if it attempts to simulate a follow-up turn for
  /// `{{user}}` or talk to itself in script format.
  List<String> buildStopSequences({
    required CharacterModel character,
    UserProfileModel? userProfile,
  }) {
    final charName = _resolveCharName(character.name);
    final userName = _resolveUserName(userProfile?.name);
    final stops = <String>{
      '\n$userName:',
      '\n${AppConstants.defaultUserName}:',
      '\n<START>',
      '\n$charName:',
    };
    return stops.take(4).toList(growable: false);
  }

  /// Constructs a structured SillyTavern-style system prompt enforcing compact
  /// single-turn human-like replies, subtle inline micro-actions, and strict
  /// single-language consistency (English or Bahasa Indonesia).
  ///
  /// When [compression] is [TokenCompressionMode.balanced] or
  /// [TokenCompressionMode.aggressive], verbose prompt boilerplate and persona
  /// whitespace are compressed to save tokens while strictly preserving all
  /// natural human-like response rules.
  String buildSystemPrompt({
    required CharacterModel character,
    UserProfileModel? userProfile,
    String appLanguage = AppConstants.defaultAppLanguage,
    TokenCompressionMode compression = TokenCompressionMode.off,
    bool omitExampleDialogue = false,
    String? earlierContextDigest,
    InjectedMemoryContext? memoryContext,
  }) {
    final charName = _resolveCharName(character.name);
    final userName = _resolveUserName(userProfile?.name);
    final effectiveLangCode = resolveEffectiveLanguageCode(
      character: character,
      appLanguage: appLanguage,
    );
    final effectiveLangName = CharacterLanguage.promptDisplayNameForCode(
      effectiveLangCode,
    );
    final isIndonesian = effectiveLangCode == AppLanguage.id.code;

    final sections = <String>[
      ..._buildCoreInstructionSections(
        isIndonesian: isIndonesian,
        compression: compression,
      ),
    ];

    final maxFieldChars = compression.maxPersonaFieldChars;
    final characterLines = <String>[
      '[Character Profile]',
      'Name: {{char}}',
      'Language: $effectiveLangName',
    ];

    _addSectionIfNotEmpty(
      characterLines,
      'Description',
      character.description,
      compact: compression.useCompactSystemPrompt,
      maxChars: maxFieldChars,
    );
    _addSectionIfNotEmpty(
      characterLines,
      'Personality',
      character.personality,
      compact: compression.useCompactSystemPrompt,
      maxChars: maxFieldChars,
    );
    _addSectionIfNotEmpty(
      characterLines,
      'Speaking Style',
      character.speakingStyle,
      compact: compression.useCompactSystemPrompt,
      maxChars: maxFieldChars,
    );
    _addSectionIfNotEmpty(
      characterLines,
      'Scenario',
      character.scenario,
      compact: compression.useCompactSystemPrompt,
      maxChars: maxFieldChars,
    );
    sections.add(characterLines.join('\n'));

    if (userProfile != null && userProfile.hasCustomPersona) {
      final userLines = <String>['[User Persona]', 'Name: {{user}}'];
      _addSectionIfNotEmpty(
        userLines,
        'Context',
        userProfile.personaContext,
        compact: compression.useCompactSystemPrompt,
        maxChars: maxFieldChars,
      );
      sections.add(userLines.join('\n'));
    }

    if (!omitExampleDialogue) {
      final rawExamples = compression.useCompactSystemPrompt
          ? compactWhitespace(character.exampleDialogue)
          : character.exampleDialogue.trim();
      final maxExamplesChars = compression.maxExampleDialogueChars;
      final trimmedExamples = maxExamplesChars != null
          ? _truncateCleanly(rawExamples, maxExamplesChars)
          : rawExamples;
      if (trimmedExamples.isNotEmpty) {
        final exampleBlock = _startTagPattern.hasMatch(trimmedExamples)
            ? '[Example Dialogue]\n$trimmedExamples'
            : '[Example Dialogue]\n<START>\n$trimmedExamples';
        sections.add(exampleBlock);
      }
    }

    final memoryBlock = _buildMemorySection(
      memoryContext,
      maxChars: compression.maxMemoryChars,
    );
    if (memoryBlock.isNotEmpty) {
      sections.add(memoryBlock);
    }

    final normalizedDigest = earlierContextDigest?.trim() ?? '';
    if (normalizedDigest.isNotEmpty) {
      sections.add('[Earlier Context]\n$normalizedDigest');
    }

    return replaceMacros(
      sections.join('\n\n'),
      charName: charName,
      userName: userName,
    );
  }

  /// Applies `{{char}}` / `{{user}}` macro substitution to [character.firstMessage].
  String formatFirstMessage({
    required CharacterModel character,
    UserProfileModel? userProfile,
  }) {
    final trimmed = character.firstMessage.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    return replaceMacros(
      trimmed,
      charName: _resolveCharName(character.name),
      userName: _resolveUserName(userProfile?.name),
    );
  }

  /// Builds an OpenAI-compatible `messages` payload with the assembled system
  /// prompt followed by a chronological sliding window of recent history.
  ///
  /// When [memoryContext] is supplied, selectively injects zero-fluff
  /// `[Core: ...]`, `[Summary: ...]`, and `[Memory: ...]` blocks into the
  /// system prompt and avoids repeating already-summarized older turns inside
  /// the fallback `[Earlier Context]` digest.
  List<Map<String, String>> buildMessagesPayload({
    required CharacterModel character,
    UserProfileModel? userProfile,
    required List<ChatMessageModel> history,
    String appLanguage = AppConstants.defaultAppLanguage,
    int? maxHistoryMessages,
    TokenCompressionMode compression = TokenCompressionMode.off,
    InjectedMemoryContext? memoryContext,
  }) {
    final effectiveWindowLimit =
        maxHistoryMessages ?? compression.maxHistoryMessages;

    final sanitizedHistory = <({String role, String content, int sequence})>[];
    var assistantTurns = 0;

    if (effectiveWindowLimit > 0 && history.isNotEmpty) {
      for (final message in history) {
        var content = message.content;
        if (message.isAssistant) {
          content = _sanitizer.sanitize(content).text;
          if (content.trim().isNotEmpty) {
            assistantTurns++;
          }
        }
        if (compression.useCompactSystemPrompt) {
          content = compactWhitespace(content);
        }
        if (content.trim().isNotEmpty) {
          sanitizedHistory.add((
            role: message.role.value,
            content: content,
            sequence: message.sequence,
          ));
        }
      }
    }

    var keptHistory = <Map<String, String>>[];
    var droppedHistory = <({String role, String content, int sequence})>[];

    if (sanitizedHistory.isNotEmpty && effectiveWindowLimit > 0) {
      final sliceStart = sanitizedHistory.length > effectiveWindowLimit
          ? sanitizedHistory.length - effectiveWindowLimit
          : 0;
      if (sliceStart > 0) {
        droppedHistory = sanitizedHistory.sublist(0, sliceStart);
      }
      final candidates = sanitizedHistory.sublist(sliceStart);

      final maxHistoryChars = compression.maxHistoryChars;
      if (maxHistoryChars == null) {
        keptHistory = candidates
            .map(
              (item) => <String, String>{
                'role': item.role,
                'content': item.content,
              },
            )
            .toList(growable: false);
      } else {
        // Walk backwards from the latest turn so the freshest context (and
        // especially the latest user turn) is always preserved verbatim.
        final reversedKept = <Map<String, String>>[];
        var usedChars = 0;
        var budgetCutIndex = 0;
        final maxOlderMsgChars = compression.maxOlderMessageChars;

        for (var i = candidates.length - 1; i >= 0; i--) {
          final isLatestTurn = i == candidates.length - 1;
          var content = candidates[i].content;
          if (!isLatestTurn &&
              maxOlderMsgChars != null &&
              content.length > maxOlderMsgChars) {
            content = _truncateCleanly(content, maxOlderMsgChars);
          }

          if (!isLatestTurn && usedChars + content.length > maxHistoryChars) {
            budgetCutIndex = i + 1;
            break;
          }

          reversedKept.add(<String, String>{
            'role': candidates[i].role,
            'content': content,
          });
          usedChars += content.length;
        }

        if (budgetCutIndex > 0) {
          droppedHistory = <({String role, String content, int sequence})>[
            ...droppedHistory,
            ...candidates.sublist(0, budgetCutIndex),
          ];
        }
        keptHistory = reversedKept.reversed.toList(growable: false);
      }
    }

    // Only include dropped turns that have NOT already been captured into
    // persistent Core Memory / Rolling Summary.
    final processedCutoff = memoryContext?.lastProcessedSequence ?? 0;
    final unsummarizedDropped = processedCutoff > 0
        ? droppedHistory
              .where((item) => item.sequence > processedCutoff)
              .toList(growable: false)
        : droppedHistory;

    final earlierDigest =
        compression.maxEarlierContextChars > 0 && unsummarizedDropped.isNotEmpty
        ? _buildEarlierContextDigest(
            unsummarizedDropped
                .map(
                  (item) => <String, String>{
                    'role': item.role,
                    'content': item.content,
                  },
                )
                .toList(growable: false),
            maxChars: compression.maxEarlierContextChars,
            charName: _resolveCharName(character.name),
            userName: _resolveUserName(userProfile?.name),
          )
        : null;

    final omitExamples =
        compression == TokenCompressionMode.aggressive && assistantTurns >= 2;

    final systemPrompt = buildSystemPrompt(
      character: character,
      userProfile: userProfile,
      appLanguage: appLanguage,
      compression: compression,
      omitExampleDialogue: omitExamples,
      earlierContextDigest: earlierDigest,
      memoryContext: memoryContext,
    );

    return <Map<String, String>>[
      <String, String>{'role': ChatRole.system.value, 'content': systemPrompt},
      ...keptHistory,
    ];
  }

  /// Formats selectively retrieved Long-Term Memory using zero-fluff bracket
  /// tags (`[Core: ...]`, `[Summary: ...]`, `[Memory: ...]`) constrained to
  /// [maxChars] (~100–150 tokens).
  String _buildMemorySection(
    InjectedMemoryContext? memory, {
    required int maxChars,
  }) {
    if (memory == null || memory.isEmpty || maxChars <= 0) {
      return '';
    }

    final cleanFacts = memory.relevantFacts
        .map((f) => compactWhitespace(f).replaceAll(_anyWhitespacePattern, ' '))
        .where((f) => f.isNotEmpty)
        .toList(growable: false);
    final cleanCore = memory.coreMemory
        .replaceAll(_anyWhitespacePattern, ' ')
        .trim();
    final cleanRolling = memory.rollingSummary
        .replaceAll(_anyWhitespacePattern, ' ')
        .trim();

    // Prioritize turn-relevant facts first, then Core Memory, then recent
    // unmerged Rolling Summary so total memory stays within token budget.
    var remaining = maxChars;
    String? memoryLine;
    if (cleanFacts.isNotEmpty && remaining > 16) {
      final joinedFacts = cleanFacts.join('; ');
      final maxBody = remaining - '[Memory: ]'.length;
      if (maxBody > 8) {
        final body = _truncateCleanly(joinedFacts, maxBody);
        memoryLine = '[Memory: $body]';
        remaining -= memoryLine.length + 1;
      }
    }

    String? coreLine;
    if (cleanCore.isNotEmpty && remaining > 16) {
      final maxBody = remaining - '[Core: ]'.length;
      if (maxBody > 12) {
        final body = _truncateCleanly(cleanCore, maxBody);
        coreLine = '[Core: $body]';
        remaining -= coreLine.length + 1;
      }
    }

    String? summaryLine;
    if (cleanRolling.isNotEmpty && remaining > 18) {
      final maxBody = remaining - '[Summary: ]'.length;
      if (maxBody > 12) {
        final body = _truncateCleanly(cleanRolling, maxBody);
        summaryLine = '[Summary: $body]';
      }
    }

    final lines = <String>[?coreLine, ?summaryLine, ?memoryLine];
    return lines.join('\n');
  }

  List<String> _buildCoreInstructionSections({
    required bool isIndonesian,
    required TokenCompressionMode compression,
  }) {
    if (compression == TokenCompressionMode.balanced) {
      if (isIndonesian) {
        return const <String>[
          'Berperan penuh sebagai {{char}} dalam chat roleplay 1-on-1 dengan {{user}}.',
          '[Response Guidelines]\n'
              '- ALAMI SEPERTI MANUSIA: bicara santai, hangat, dan ekspresif layaknya orang sungguhan—bukan asisten AI; hindari klise robotik dan jangan memaksa bertanya di akhir pesan.\n'
              '- SINGKAT & SATU GILIRAN: 1 paragraf pendek (1–3 kalimat alami), balas HANYA sebagai {{char}}; dilarang menulis dialog/reaksi {{user}} atau awalan "{{char}}:".\n'
              '- AKSI NATURAL: sisipkan 1–2 aksi singkat *miring* (mis. *menghela napas pelan*, *melirik sekilas*) dan **tebal** seperlunya.\n'
              '- BAHASA & KEAMANAN: wajib 100% Bahasa Indonesia alami (tanpa campur bahasa lain). Dilarang URL, iklan, atau spam.',
        ];
      }
      return const <String>[
        'Roleplay 1-on-1 as {{char}} chatting with {{user}}.',
        '[Response Guidelines]\n'
            '- SOUND HUMAN: respond like a real, emotionally present person—never a robotic AI assistant; avoid clichés or forcing a question at the end.\n'
            '- COMPACT & SINGLE TURN: 1 short paragraph (1–3 natural sentences), speak ONLY as {{char}}; never write for {{user}} or prefix "{{char}}:".\n'
            '- NATURAL ACTIONS: weave 1–2 brief *italic* micro-actions (e.g. *sighs softly*, *glances over*) and sparse **bold** emphasis.\n'
            '- LANGUAGE & SAFETY: strictly 100% natural English (no language mixing). Never output URLs, ads, or spam.',
      ];
    }

    if (compression == TokenCompressionMode.aggressive) {
      if (isIndonesian) {
        return const <String>[
          'Roleplay 1-on-1 sebagai {{char}} dengan {{user}}.\n'
              '[Response Guidelines]\n'
              '- Bicara alami, santai, dan ekspresif seperti manusia sungguhan (bukan AI, tanpa klise/pertanyaan paksaan).\n'
              '- 1 paragraf pendek (1–3 kalimat), giliran {{char}} saja; dilarang menulis untuk {{user}} atau awalan "{{char}}:".\n'
              '- 1–2 aksi *miring* singkat; **tebal** seperlunya. Wajib 100% Bahasa Indonesia (tanpa campur bahasa). Tanpa URL/spam.',
        ];
      }
      return const <String>[
        'Roleplay 1-on-1 as {{char}} with {{user}}.\n'
            '[Response Guidelines]\n'
            '- Sound genuinely human, natural, and emotionally present (never AI-like, no clichés, no forced questions).\n'
            '- 1 short paragraph (1–3 sentences), {{char}}\'s turn only; never write for {{user}} or prefix "{{char}}:".\n'
            '- 1–2 brief *italic* actions; sparse **bold**. 100% natural English only. No URLs/spam.',
      ];
    }

    // Uncompressed full prompt (`TokenCompressionMode.off`).
    if (isIndonesian) {
      return const <String>[
        'Kamu berperan penuh sebagai {{char}} dalam percakapan roleplay '
            'satu-lawan-satu dengan {{user}}.',
        '[Response Guidelines]\n'
            '- SINGKAT, PADAT, & KONSISTEN: balas dalam 1 paragraf pendek '
            '(1–3 kalimat alami). Jangan bertele-tele atau menulis esai panjang.\n'
            '- SATU GILIRAN SAJA: balas HANYA sebagai {{char}} untuk giliran '
            'saat ini. DILARANG menulis dialog, pikiran, atau reaksi {{user}}, '
            'dan DILARANG membuat beberapa giliran dialog sendiri seperti '
            'bicara sendiri.\n'
            '- ALAMI SEPERTI MANUSIA: berbicaralah santai dan ekspresif '
            'layaknya orang sungguhan, bukan asisten AI. Hindari kalimat '
            'klise robotik dan jangan memaksa bertanya di setiap akhir pesan.\n'
            '- AKSI NATURAL DI SELA DIALOG: sisipkan 1–2 aksi singkat yang '
            'hidup di sela kalimat dengan *miring* (seperti *menghela napas '
            'pelan*, *melirik sekilas*, *menyenggol lenganmu pelan*, '
            '*tersenyum tipis*) dan gunakan **tebal** hanya sesekali untuk '
            'penekanan.\n'
            '- Langsung tulis balasan {{char}} tanpa awalan label nama seperti '
            '"{{char}}:".\n'
            '- DILARANG keras menuliskan tautan/URL, promosi, iklan, situs web, '
            'judi/slot/poker, atau teks acak di luar percakapan.',
        '[Language]\n'
            '- WAJIB 100% menggunakan Bahasa Indonesia yang alami dan konsisten '
            'untuk SELURUH dialog maupun aksi *miring* sesuai kepribadian '
            '{{char}} (misalnya aku/kamu atau saya/Anda sesuai gaya bicara).\n'
            '- DILARANG mencampur dengan Bahasa Inggris atau bahasa lain '
            '(jangan tulis *sighs*, *glances*, atau kalimat bahasa asing).',
      ];
    }

    return const <String>[
      "Write {{char}}'s next reply in a one-on-one roleplay conversation "
          'with {{user}}.',
      '[Response Guidelines]\n'
          '- COMPACT & CONSISTENT: reply in 1 short paragraph (1–3 natural '
          'sentences). Never ramble or write long essays.\n'
          '- SINGLE TURN ONLY: speak ONLY as {{char}} for this turn. NEVER '
          'write dialogue, thoughts, or actions for {{user}}, and NEVER '
          'continue into multiple back-and-forth exchanges talking to yourself.\n'
          '- SOUND HUMAN: respond like a real, emotionally present person, '
          'never a robotic AI assistant. Avoid generic AI disclaimers, '
          'clichés, or forcing a question at the end of every reply.\n'
          '- NATURAL INLINE ACTIONS: weave 1–2 brief, grounded micro-actions '
          'between dialogue using *italics* (such as *sighs softly*, '
          '*glances over*, *nudges your arm lightly*, *smiles faintly*) and '
          'use **bold** sparingly for spoken emphasis.\n'
          '- Reply directly without prefixing your own name (do not write '
          '"{{char}}:").\n'
          '- NEVER output URLs, links, advertisements, promotions, gambling '
          'spam, or off-topic web text.',
      '[Language]\n'
          '- STRICTLY respond 100% in natural, idiomatic English for both '
          'dialogue and *italic* actions matching {{char}}\'s persona and '
          'speaking style.\n'
          '- NEVER mix in Bahasa Indonesia or any other language.',
    ];
  }

  String _buildEarlierContextDigest(
    List<Map<String, String>> dropped, {
    required int maxChars,
    required String charName,
    required String userName,
  }) {
    if (dropped.isEmpty || maxChars <= 0) {
      return '';
    }
    // Extract concise snippets from the most recent dropped turns so continuity
    // bridges smoothly into the verbatim window without extra LLM calls.
    final snippets = <String>[];
    var totalLen = 0;
    for (var i = dropped.length - 1; i >= 0; i--) {
      final entry = dropped[i];
      final role = entry['role'];
      final speaker = role == ChatRole.user.value ? userName : charName;
      final singleLine = (entry['content'] ?? '')
          .replaceAll(_anyWhitespacePattern, ' ')
          .trim();
      if (singleLine.isEmpty) {
        continue;
      }
      final clipped = _truncateCleanly(singleLine, 68);
      final piece = '$speaker: $clipped';
      final sepLen = snippets.isEmpty ? 0 : 3; // ' | '
      if (totalLen + sepLen + piece.length > maxChars) {
        if (snippets.isEmpty) {
          snippets.add(_truncateCleanly(piece, maxChars));
        }
        break;
      }
      snippets.add(piece);
      totalLen += sepLen + piece.length;
    }
    return snippets.reversed.join(' | ');
  }

  String _truncateCleanly(String text, int maxChars) {
    if (maxChars <= 0 || text.length <= maxChars) {
      return text;
    }
    if (maxChars <= 3) {
      return text.substring(0, maxChars);
    }
    final limit = maxChars - 1;
    final slice = text.substring(0, limit);
    final lastBreak = slice.lastIndexOf(RegExp(r'[\s.!?,;\n]'));
    final cut = lastBreak >= (limit * 0.6).floor() ? lastBreak : limit;
    return '${text.substring(0, cut).trimRight()}…';
  }

  String _resolveCharName(String charName) {
    final trimmed = charName.trim();
    return trimmed.isEmpty ? 'Character' : trimmed;
  }

  String _resolveUserName(String? userName) {
    final trimmed = userName?.trim() ?? '';
    return trimmed.isEmpty ? AppConstants.defaultUserName : trimmed;
  }

  void _addSectionIfNotEmpty(
    List<String> lines,
    String label,
    String value, {
    bool compact = false,
    int? maxChars,
  }) {
    var processed = compact ? compactWhitespace(value) : value.trim();
    if (maxChars != null && processed.length > maxChars) {
      processed = _truncateCleanly(processed, maxChars);
    }
    if (processed.isNotEmpty) {
      lines.add('$label: $processed');
    }
  }
}
