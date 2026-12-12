/// Result of running [ResponseSanitizer.sanitize] on an LLM response string.
class SanitizeResult {
  const SanitizeResult({required this.text, required this.wasTruncated});

  /// Clean response text with any detected spam/gambling tail removed.
  final String text;

  /// True when spam/gambling degeneration was detected and truncated.
  final bool wasTruncated;
}

/// Detects and strips LLM web-crawl spam / Indonesian gambling SEO degeneration
/// (e.g., `poker88`, `slot gacor`, `link alternatif`, `tanpa deposit`, spam
/// short-links) both in real time during SSE streaming and before history
/// messages are re-sent to the API.
class ResponseSanitizer {
  const ResponseSanitizer();

  /// Patterns that strongly indicate LLM degeneration into gambling/ad spam.
  /// Ordered to catch the earliest start token of the injected spam block.
  static final List<RegExp> _spamStartPatterns = <RegExp>[
    // Specific gambling brands / SEO spam anchors (often glued directly to prior word, e.g. `wkwkGRatis poker88`).
    RegExp(
      r'(?:gratis\s+)?(?:poker\s*88|slot\s*88|judi\s*online|judol|sbobet|togel\s*\d*|bandar\s*(?:togel|judi|slot|poker)|situs\s*(?:slot|judi|poker|gacor)|slot\s*gacor|gacor\s*hari\s*ini|maxwin|rtp\s*live|daftar\s*slot|agen\s*(?:slot|poker|judi|bola)|casino\s*online)',
      caseSensitive: false,
    ),
    // Gambling promotional phrasing / links.
    RegExp(
      r'(?:link\s*alternatif\b|main\s*gratis\s*tanpa\s*deposit|tanpa\s*deposit\s+dengan\s+link|bonus\s*new\s*member|withdraw\s*cepat|deposit\s*pulsa)',
      caseSensitive: false,
    ),
    // Promotional CTA paired with shortened / external spam links.
    RegExp(
      r'(?:daftar\s*sekarang|klik\s*(?:link\s*)?di\s*bawah\s*ini|klik\s*di\s*sini)[\s\S]{0,80}(?:https?://|bit\.ly|tinyurl|poker|slot|gacor|judi)',
      caseSensitive: false,
    ),
    // Bare gambling-themed short URLs.
    RegExp(
      r'https?://(?:bit\.ly|tinyurl\.com|s\.id|t\.ly)/\S*(?:poker|slot|gacor|judi|togel|bet|casino|maxwin)\S*',
      caseSensitive: false,
    ),
  ];

  /// Optional leading promotional words glued right before a spam match
  /// (e.g. `wkwkGRatis poker88` -> cuts before `GRatis`).
  static final RegExp _leadingPromoSuffix = RegExp(
    r'(?:gratis|promo|bonus|login|daftar|klik)\s*$',
    caseSensitive: false,
  );

  /// Returns `true` if [text] contains gambling/ad spam degeneration.
  bool containsSpam(String text) => _findEarliestSpamIndex(text) != -1;

  /// Truncates [text] cleanly right before the earliest detected spam/gambling
  /// degeneration sequence while preserving natural preceding dialogue.
  SanitizeResult sanitize(String text) {
    if (text.isEmpty) {
      return const SanitizeResult(text: '', wasTruncated: false);
    }

    final spamIndex = _findEarliestSpamIndex(text);
    if (spamIndex == -1) {
      return SanitizeResult(text: text, wasTruncated: false);
    }

    var cutIndex = spamIndex;
    if (cutIndex > 0) {
      final prefix = text.substring(0, cutIndex);
      final promoMatch = _leadingPromoSuffix.firstMatch(prefix);
      if (promoMatch != null) {
        cutIndex = promoMatch.start;
      }
    }

    final clean = text.substring(0, cutIndex).trimRight();
    return SanitizeResult(text: clean, wasTruncated: true);
  }

  int _findEarliestSpamIndex(String text) {
    var earliest = -1;
    for (final pattern in _spamStartPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null && (earliest == -1 || match.start < earliest)) {
        earliest = match.start;
      }
    }
    return earliest;
  }
}
