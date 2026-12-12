import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_language.dart';
import '../../chat/domain/chat_models.dart';
import 'memory_models.dart';

/// Pure-Dart prompt builders and resilient response parsers for background
/// Long-Term Memory jobs:
/// 1. Fact Extraction + Rolling Summary (every ~10 messages).
/// 2. Hierarchical Summary Compression (merging 3–5 short summaries into 1
///    dense Core Memory paragraph capped at ≤ 150 tokens).
class MemoryPromptTemplates {
  const MemoryPromptTemplates();

  static final RegExp _thinkTagPattern = RegExp(
    r'<think>[\s\S]*?</think>',
    caseSensitive: false,
  );
  static final RegExp _codeFencePattern = RegExp(r'```[a-zA-Z]*\n?|```');
  static final RegExp _leadingBulletPattern = RegExp(
    r'^\s*(?:[-*•–—]+|\d+[.)])\s*',
  );
  static final RegExp _factsHeaderPattern = RegExp(
    r'^(?:facts?|fakta(?:\s+baru)?)\s*:\s*(.*)$',
    caseSensitive: false,
  );
  static final RegExp _summaryHeaderPattern = RegExp(
    r'^(?:summary|ringkasan(?:\s+singkat)?)\s*:\s*(.*)$',
    caseSensitive: false,
  );
  static final RegExp _coreHeaderPattern = RegExp(
    r'^(?:core\s*memory|core|summary|ringkasan(?:\s+inti)?)\s*:\s*',
    caseSensitive: false,
  );
  static final RegExp _nonePattern = RegExp(
    r'^(?:none|tidak\s+ada|nihil|kosong|n/?a|-)\.?$',
    caseSensitive: false,
  );
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  /// Builds an OpenAI-compatible `messages` payload instructing a fast/cheap
  /// background LLM to extract permanent hard facts (max 10 words/bullet, or
  /// `NONE`) plus a concise 1–2 sentence Rolling Summary from [messages].
  List<Map<String, String>> buildExtractionMessages({
    required List<ChatMessageModel> messages,
    required String charName,
    required String userName,
    required String languageCode,
  }) {
    final resolvedChar = charName.trim().isEmpty
        ? 'Character'
        : charName.trim();
    final resolvedUser = userName.trim().isEmpty
        ? AppConstants.defaultUserName
        : userName.trim();
    final isIndonesian = languageCode == AppLanguage.id.code;
    final transcript = _formatTranscript(
      messages,
      charName: resolvedChar,
      userName: resolvedUser,
    );

    if (isIndonesian) {
      return <Map<String, String>>[
        const <String, String>{
          'role': 'system',
          'content': 'Kamu adalah mesin ekstraksi memori chatbot AI yang sangat ringkas dan akurat. Ikuti format output dengan ketat tanpa basa-basi.',
        },
        <String, String>{
          'role': 'user',
          'content':
              'Tugas: Ekstrak fakta baru yang penting dan permanen tentang $resolvedUser atau hubungan antara $resolvedUser dan $resolvedChar, serta buat ringkasan singkat dari potongan obrolan berikut.\n\n'
              'Aturan:\n'
              '1. Di bagian FACTS, tulis poin singkat (maksimal 10 kata per poin, awali dengan "- ").\n'
              '2. Abaikan basa-basi atau obrolan yang tidak berdampak jangka panjang.\n'
              '3. Jika tidak ada fakta baru yang penting, tulis hanya: NONE di bawah FACTS.\n'
              '4. Di bagian SUMMARY, tulis 1–2 kalimat sangat padat (maksimal 40 kata) merangkum kejadian inti di obrolan ini.\n\n'
              'Format wajib:\n'
              'FACTS:\n'
              '- <fakta singkat>\n'
              'SUMMARY:\n'
              '<ringkasan 1-2 kalimat>\n\n'
              'Obrolan:\n'
              '$transcript',
        },
      ];
    }

    return <Map<String, String>>[
      const <String, String>{
        'role': 'system',
        'content': 'You are a concise, accurate AI chatbot memory extraction engine. Follow the output format strictly with zero filler.',
      },
      <String, String>{
        'role': 'user',
        'content':
            'Task: Extract important, permanent new facts about $resolvedUser or the relationship between $resolvedUser and $resolvedChar, plus a brief rolling summary of this chat excerpt.\n\n'
            'Rules:\n'
            '1. Under FACTS, write concise bullets (max 10 words per bullet, prefixed with "- ").\n'
            '2. Ignore small talk or details without long-term significance.\n'
            '3. If there are no important new facts, write only: NONE under FACTS.\n'
            '4. Under SUMMARY, write 1–2 dense sentences (max 40 words) capturing key events or topics.\n\n'
            'Required format:\n'
            'FACTS:\n'
            '- <concise fact>\n'
            'SUMMARY:\n'
            '<1-2 sentence summary>\n\n'
            'Conversation:\n'
            '$transcript',
      },
    ];
  }

  /// Parses the LLM output of [buildExtractionMessages], gracefully handling
  /// structured `FACTS:`/`SUMMARY:` output, plain `NONE`, bullet-only replies,
  /// and reasoning `<think>` tags.
  MemoryExtractionOutput parseExtractionResponse(String raw) {
    final cleaned = _stripReasoningAndFences(raw);
    if (cleaned.isEmpty || _nonePattern.hasMatch(cleaned)) {
      return const MemoryExtractionOutput();
    }

    final lines = cleaned.split('\n');
    final facts = <String>[];
    final summaryLines = <String>[];
    var section = _ParseSection.none;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }

      final factsMatch = _factsHeaderPattern.firstMatch(line);
      if (factsMatch != null) {
        section = _ParseSection.facts;
        final inline = factsMatch.group(1)?.trim() ?? '';
        if (inline.isNotEmpty && !_nonePattern.hasMatch(inline)) {
          final normalizedFact = _cleanFactLine(inline);
          if (normalizedFact.isNotEmpty) {
            facts.add(normalizedFact);
          }
        }
        continue;
      }

      final summaryMatch = _summaryHeaderPattern.firstMatch(line);
      if (summaryMatch != null) {
        section = _ParseSection.summary;
        final inline = summaryMatch.group(1)?.trim() ?? '';
        if (inline.isNotEmpty && !_nonePattern.hasMatch(inline)) {
          summaryLines.add(inline);
        }
        continue;
      }

      if (section == _ParseSection.facts) {
        if (_nonePattern.hasMatch(line)) {
          continue;
        }
        final normalizedFact = _cleanFactLine(line);
        if (normalizedFact.isNotEmpty) {
          facts.add(normalizedFact);
        }
      } else if (section == _ParseSection.summary) {
        if (!_nonePattern.hasMatch(line)) {
          summaryLines.add(line);
        }
      } else {
        // Fallback for models that omit headings and return raw `- ...` bullets.
        if (_leadingBulletPattern.hasMatch(line)) {
          final normalizedFact = _cleanFactLine(line);
          if (normalizedFact.isNotEmpty) {
            facts.add(normalizedFact);
          }
        }
      }
    }

    final limitedFacts = facts
        .take(AppConstants.memoryMaxFactsPerBatch)
        .toList(growable: false);
    final rawSummary = summaryLines
        .join(' ')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
    final boundedSummary = _truncateCleanly(rawSummary, 280);

    return MemoryExtractionOutput(
      facts: limitedFacts,
      rollingSummary: boundedSummary,
    );
  }

  /// Builds an OpenAI-compatible `messages` payload that merges existing
  /// [existingCoreMemory] (if any) and accumulated short [rollingSummaries]
  /// into 1 dense Core Memory paragraph capped at ≤ 150 tokens.
  List<Map<String, String>> buildCoreCompressionMessages({
    required String existingCoreMemory,
    required List<String> rollingSummaries,
    required String charName,
    required String userName,
    required String languageCode,
  }) {
    final resolvedChar = charName.trim().isEmpty
        ? 'Character'
        : charName.trim();
    final resolvedUser = userName.trim().isEmpty
        ? AppConstants.defaultUserName
        : userName.trim();
    final isIndonesian = languageCode == AppLanguage.id.code;

    final buffer = StringBuffer();
    if (existingCoreMemory.trim().isNotEmpty) {
      buffer.writeln(
        isIndonesian
            ? 'Core Memory sebelumnya:\n${existingCoreMemory.trim()}\n'
            : 'Previous Core Memory:\n${existingCoreMemory.trim()}\n',
      );
    }
    buffer.writeln(
      isIndonesian ? 'Ringkasan pendek terbaru:' : 'Recent short summaries:',
    );
    for (var i = 0; i < rollingSummaries.length; i++) {
      buffer.writeln('${i + 1}. ${rollingSummaries[i].trim()}');
    }

    if (isIndonesian) {
      return <Map<String, String>>[
        const <String, String>{
          'role': 'system',
          'content': 'Kamu mengompresi riwayat memori percakapan menjadi satu paragraf inti yang sangat padat tanpa basa-basi.',
        },
        <String, String>{
          'role': 'user',
          'content':
              'Gabungkan dan peras seluruh ringkasan percakapan antara $resolvedUser dan $resolvedChar berikut menjadi 1 paragraf Core Memory yang padat.\n'
              'Aturan:\n'
              '- Maksimal 150 token (~100 kata).\n'
              '- Pertahankan dinamika hubungan, kejadian penting, janji, dan konteks cerita berjalan.\n'
              '- Hapus pengulangan dan detail sepele.\n'
              '- Balas HANYA dengan 1 paragraf tersebut tanpa judul atau kalimat pengantar.\n\n'
              '${buffer.toString().trim()}',
        },
      ];
    }

    return <Map<String, String>>[
      const <String, String>{
        'role': 'system',
        'content': 'You compress conversation summaries into a single dense Core Memory paragraph with zero preamble.',
      },
      <String, String>{
        'role': 'user',
        'content':
            'Merge and compress the following summaries between $resolvedUser and $resolvedChar into 1 dense Core Memory paragraph.\n'
            'Rules:\n'
            '- Maximum 150 tokens (~100 words).\n'
            '- Preserve relationship dynamics, key milestones, promises, and active context.\n'
            '- Remove repetition and trivial details.\n'
            '- Output ONLY the single compressed paragraph with no heading or intro.\n\n'
            '${buffer.toString().trim()}',
      },
    ];
  }

  /// Cleans and enforces the ~150-token ([AppConstants.memoryCoreMaxChars])
  /// safety cap on a compressed Core Memory paragraph.
  String parseCoreCompressionResponse(String raw) {
    final cleaned = _stripReasoningAndFences(raw)
        .replaceFirst(_coreHeaderPattern, '')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
    if (cleaned.isEmpty || _nonePattern.hasMatch(cleaned)) {
      return '';
    }
    return _truncateCleanly(cleaned, AppConstants.memoryCoreMaxChars);
  }

  String _formatTranscript(
    List<ChatMessageModel> messages, {
    required String charName,
    required String userName,
  }) {
    final lines = <String>[];
    for (final message in messages) {
      final compact = message.content
          .replaceAll(_whitespacePattern, ' ')
          .trim();
      if (compact.isEmpty) {
        continue;
      }
      final speaker = message.isUser ? userName : charName;
      lines.add('$speaker: ${_truncateCleanly(compact, 220)}');
    }
    return lines.join('\n');
  }

  String _stripReasoningAndFences(String raw) {
    return raw
        .replaceAll(_thinkTagPattern, '')
        .replaceAll(_codeFencePattern, '')
        .replaceAll('\r\n', '\n')
        .trim();
  }

  String _cleanFactLine(String rawLine) {
    var cleaned = rawLine
        .replaceFirst(_leadingBulletPattern, '')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
    if (cleaned.isEmpty || _nonePattern.hasMatch(cleaned)) {
      return '';
    }
    // Strip surrounding quotes if a model wraps bullets in `"..."`.
    if (cleaned.length >= 2 &&
        ((cleaned.startsWith('"') && cleaned.endsWith('"')) ||
            (cleaned.startsWith("'") && cleaned.endsWith("'")))) {
      cleaned = cleaned.substring(1, cleaned.length - 1).trim();
    }
    if (cleaned.length < 4 || _nonePattern.hasMatch(cleaned)) {
      return '';
    }
    // Keep facts tightly compressed (~10 words; soft cap 14 words / 110 chars).
    final words = cleaned.split(' ');
    if (words.length > 14) {
      cleaned =
          '${words.take(14).join(' ').replaceAll(RegExp(r'[,;:]+$'), '')}.';
    }
    return _truncateCleanly(cleaned, 110);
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
    final lastSentence = slice.lastIndexOf(RegExp(r'[.!?]'));
    if (lastSentence >= (limit * 0.65).floor()) {
      return text.substring(0, lastSentence + 1).trimRight();
    }
    final lastBreak = slice.lastIndexOf(RegExp(r'[\s,;:\n]'));
    final cut = lastBreak >= (limit * 0.6).floor() ? lastBreak : limit;
    return '${text.substring(0, cut).trimRight()}…';
  }
}

enum _ParseSection { none, facts, summary }
