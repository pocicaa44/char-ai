import '../../../core/constants/app_constants.dart';
import 'memory_models.dart';

/// Pure-Dart bilingual (English & Bahasa Indonesia) tokenizer, morphological
/// root expander, SQLite FTS5 query builder, deduplicator, and selective fact
/// relevance ranker.
class MemoryRetriever {
  const MemoryRetriever();

  static final RegExp _tokenPattern = RegExp(r'[a-z0-9]+');
  static final RegExp _leadingBulletPattern = RegExp(
    r'^\s*(?:[-*•–—]+|\d+[.)])\s*',
  );
  static final RegExp _nonAlnumPattern = RegExp(r'[^a-z0-9\s]+');
  static final RegExp _multiSpacePattern = RegExp(r'\s+');

  /// High-frequency EN + ID stopwords and meta-words omitted from relevance
  /// scoring so generic pronouns or `"user"` never pollute fact retrieval.
  static const Set<String> _stopwords = <String>{
    // English
    'a', 'an', 'the', 'and', 'or', 'but', 'if', 'in', 'on', 'at', 'to', 'of',
    'for', 'with', 'by', 'from', 'as', 'is', 'am', 'are', 'was', 'were', 'be',
    'been', 'being', 'have', 'has', 'had', 'do', 'does', 'did', 'will', 'would',
    'could', 'should', 'can', 'may', 'might', 'must', 'i', 'me', 'my', 'mine',
    'you', 'your', 'yours', 'he', 'him', 'his', 'she', 'her', 'hers', 'it',
    'its', 'we', 'us', 'our', 'they', 'them', 'their', 'this', 'that', 'these',
    'those', 'here', 'there', 'just', 'very', 'really', 'so', 'too', 'also',
    'now', 'then', 'about', 'into', 'out', 'up', 'down', 'not', 'no', 'yes',
    'yeah', 'ok', 'okay', 'oh', 'uh', 'um', 'hey', 'hi', 'hello', 'lol', 'haha',
    'user', 'character', 'char', 'assistant', 'like', 'want', 'wanna', 'feel',
    'feeling', 'right', 'today', 'tonight', 'something', 'anything',
    // Bahasa Indonesia
    'yang', 'dan', 'di', 'ke', 'dari', 'ini', 'itu', 'pada', 'untuk', 'dengan',
    'atau', 'juga', 'sudah', 'udah', 'belum', 'lagi', 'sedang', 'akan', 'mau',
    'pengen', 'ingin', 'bisa', 'dapat', 'harus', 'tidak', 'nggak', 'enggak',
    'gak',
    'ga',
    'tak',
    'bukan',
    'ada',
    'jadi',
    'sama',
    'oleh',
    'karena',
    'kalau',
    'kalo', 'jika', 'tapi', 'tetapi', 'namun', 'saja', 'aja', 'hanya', 'cuma',
    'cuman', 'masih', 'sangat', 'banget', 'sekali', 'aku', 'saya', 'gue', 'gua',
    'gw', 'kamu', 'kau', 'anda', 'lo', 'lu', 'dia', 'ia', 'kita', 'kami',
    'mereka', 'nya', 'nih', 'sih', 'dong', 'deh', 'kok', 'kan', 'yah', 'ya',
    'iya', 'halo', 'hai', 'hei', 'hmm', 'hehe', 'wkwk', 'karakter', 'tentang',
    'antara', 'sekarang', 'nanti', 'tadi', 'baru', 'lebih', 'paling', 'semua',
    'apa', 'siapa', 'mana', 'kapan', 'kenapa', 'bagaimana', 'gimana', 'yuk',
  };

  static const Set<String> _vowels = <String>{'a', 'e', 'i', 'o', 'u'};

  /// Normalizes a fact string for exact and near-duplicate checks.
  String normalizeForDedup(String text) {
    final withoutBullet = text.replaceFirst(_leadingBulletPattern, '');
    return withoutBullet
        .toLowerCase()
        .replaceAll(_nonAlnumPattern, ' ')
        .replaceAll(_multiSpacePattern, ' ')
        .trim();
  }

  /// Extracts lowercase meaningful tokens (excluding stopwords and 1-char noise).
  List<String> extractContentTokens(String text) {
    final lower = text.toLowerCase();
    final tokens = <String>[];
    for (final match in _tokenPattern.allMatches(lower)) {
      final token = match.group(0)!;
      if (token.length < 2 || _stopwords.contains(token)) {
        continue;
      }
      tokens.add(token);
    }
    return tokens;
  }

  /// Expands a single normalized word into morphological root variants covering
  /// common Bahasa Indonesia (nasal verb prefixes like `ngopi -> kopi`,
  /// `nyari -> cari`, `nulis -> tulis`, possessive clitics `-ku/-mu/-nya`,
  /// affixes `me-/di-/ber-/ter-/-kan/-an`) and English inflections.
  Set<String> expandWordVariants(String rawWord) {
    final word = rawWord.toLowerCase().trim();
    if (word.length < 2) {
      return const <String>{};
    }

    final variants = <String>{word};

    void addCandidate(String candidate) {
      if (candidate.length >= 3 && !_stopwords.contains(candidate)) {
        variants.add(candidate);
      }
    }

    // 1. Strip Indonesian clitics / possessives.
    var base = word;
    for (final suffix in const <String>['nya', 'lah', 'kah', 'ku', 'mu']) {
      if (base.length >= suffix.length + 3 && base.endsWith(suffix)) {
        base = base.substring(0, base.length - suffix.length);
        addCandidate(base);
        break;
      }
    }

    // 2. Indonesian colloquial & formal nasalization (`ngopi` -> `kopi`, `nyari` -> `cari`).
    if (base.startsWith('ng') &&
        base.length >= 4 &&
        _vowels.contains(base[2])) {
      final rest = base.substring(2); // e.g., `opi` from `ngopi`
      addCandidate('k$rest'); // `kopi`
      addCandidate(rest); // `obrol` from `ngobrol`
    } else if (base.startsWith('ny') &&
        base.length >= 4 &&
        _vowels.contains(base[2])) {
      final rest = base.substring(
        2,
      ); // e.g., `ari` from `nyari`, `apu` from `nyapu`
      addCandidate('s$rest'); // `sapu`
      addCandidate('c$rest'); // `cari`
    } else if (base.startsWith('meng') && base.length >= 6) {
      final rest = base.substring(4);
      addCandidate(rest);
      if (_vowels.contains(rest[0])) {
        addCandidate('k$rest');
      }
    } else if (base.startsWith('meny') && base.length >= 6) {
      final rest = base.substring(4);
      addCandidate('s$rest');
      addCandidate('c$rest');
    } else if (base.startsWith('mem') && base.length >= 5) {
      final rest = base.substring(3);
      addCandidate(rest);
      addCandidate('p$rest');
    } else if (base.startsWith('men') && base.length >= 5) {
      final rest = base.substring(3);
      addCandidate(rest);
      addCandidate('t$rest');
    } else if (base.startsWith('ber') && base.length >= 6) {
      addCandidate(base.substring(3));
    } else if (base.startsWith('ter') && base.length >= 6) {
      addCandidate(base.substring(3));
    } else if (base.startsWith('di') && base.length >= 5) {
      addCandidate(base.substring(2));
    } else if (base.startsWith('n') &&
        base.length >= 4 &&
        _vowels.contains(base[1])) {
      // Colloquial `nulis` -> `tulis`, `nanya` -> `tanya`, `nonton` -> `tonton`
      addCandidate('t${base.substring(1)}');
    } else if (base.startsWith('m') &&
        base.length >= 5 &&
        _vowels.contains(base[1])) {
      // Colloquial `mancing` -> `pancing`, `mesan` -> `pesan`
      addCandidate('p${base.substring(1)}');
    }

    // 3. Common Indonesian derivational suffixes (`-kan`, `-an`).
    for (final candidate in List<String>.of(variants)) {
      if (candidate.length >= 6 && candidate.endsWith('kan')) {
        addCandidate(candidate.substring(0, candidate.length - 3));
      } else if (candidate.length >= 5 && candidate.endsWith('an')) {
        addCandidate(candidate.substring(0, candidate.length - 2));
      }
    }

    // 4. Common English inflections (`coffees`, `playing`, `stories`, `liked`).
    if (base.length >= 5 && base.endsWith('ies')) {
      addCandidate('${base.substring(0, base.length - 3)}y');
    } else if (base.length >= 6 && base.endsWith('ing')) {
      final stem = base.substring(0, base.length - 3);
      addCandidate(stem);
      addCandidate('${stem}e');
    } else if (base.length >= 5 && base.endsWith('ed')) {
      final stem = base.substring(0, base.length - 2);
      addCandidate(stem);
      addCandidate('${stem}e');
    } else if (base.length >= 5 && base.endsWith('es')) {
      addCandidate(base.substring(0, base.length - 2));
    } else if (base.length >= 4 && base.endsWith('s') && !base.endsWith('ss')) {
      addCandidate(base.substring(0, base.length - 1));
    }

    return variants;
  }

  /// Expands all meaningful tokens in [text] into a space-separated token
  /// string suitable for persisting in `MemoryFacts.searchTokens` and indexing
  /// inside SQLite FTS5.
  String buildSearchTokens(String text) {
    final expanded = <String>{};
    for (final token in extractContentTokens(text)) {
      expanded.addAll(expandWordVariants(token));
    }
    if (expanded.isEmpty) {
      return normalizeForDedup(text);
    }
    final sorted = expanded.toList(growable: false)..sort();
    return sorted.join(' ');
  }

  /// Builds a sanitized SQLite FTS5 `MATCH` query expression (`term1* OR term2*`)
  /// from [queryText], returning an empty string when no searchable terms exist.
  String buildFtsQuery(String queryText, {int maxTerms = 14}) {
    final terms = <String>{};
    for (final token in extractContentTokens(queryText)) {
      for (final variant in expandWordVariants(token)) {
        if (variant.length >= 2 &&
            variant != 'and' &&
            variant != 'or' &&
            variant != 'not' &&
            variant != 'near') {
          terms.add(variant);
        }
        if (terms.length >= maxTerms) {
          break;
        }
      }
      if (terms.length >= maxTerms) {
        break;
      }
    }

    if (terms.isEmpty) {
      return '';
    }

    return terms.map((t) => t.length >= 3 ? '$t*' : t).join(' OR ');
  }

  /// Returns `true` if [candidateFact] is an exact or near-duplicate of any
  /// fact in [existingFacts].
  bool isNearDuplicate(String candidateFact, Iterable<String> existingFacts) {
    final normalizedCandidate = normalizeForDedup(candidateFact);
    if (normalizedCandidate.isEmpty) {
      return true;
    }

    final candidateTokens = extractContentTokens(normalizedCandidate).toSet();

    for (final existing in existingFacts) {
      final normalizedExisting = normalizeForDedup(existing);
      if (normalizedExisting.isEmpty) {
        continue;
      }
      if (normalizedCandidate == normalizedExisting) {
        return true;
      }
      if (normalizedCandidate.length >= 12 && normalizedExisting.length >= 12) {
        final shorterLen =
            normalizedCandidate.length < normalizedExisting.length
            ? normalizedCandidate.length
            : normalizedExisting.length;
        final longerLen = normalizedCandidate.length > normalizedExisting.length
            ? normalizedCandidate.length
            : normalizedExisting.length;
        if (shorterLen / longerLen >= 0.78 &&
            (normalizedCandidate.contains(normalizedExisting) ||
                normalizedExisting.contains(normalizedCandidate))) {
          return true;
        }
      }

      if (candidateTokens.length >= 2) {
        final existingTokens = extractContentTokens(normalizedExisting).toSet();
        if (existingTokens.length >= 2) {
          final intersection = candidateTokens
              .intersection(existingTokens)
              .length;
          final total = candidateTokens.length + existingTokens.length;
          final dice = (2 * intersection) / total;
          if (intersection >= 2 && dice >= 0.74) {
            return true;
          }
        }
      }
    }

    return false;
  }

  /// Ranks [candidates] against [queryText] and returns only the top
  /// [maxResults] genuinely relevant facts (dropping unrelated noise).
  List<MemoryFactModel> rankFacts({
    required String queryText,
    required List<MemoryFactModel> candidates,
    int maxResults = AppConstants.memoryMaxInjectedFacts,
    Set<String> ftsMatchedIds = const <String>{},
    double minScoreThreshold = 0.30,
  }) {
    if (candidates.isEmpty || maxResults <= 0) {
      return const <MemoryFactModel>[];
    }

    final queryRawTokens = extractContentTokens(queryText);
    if (queryRawTokens.isEmpty) {
      return const <MemoryFactModel>[];
    }

    final queryExpanded = <String>{};
    for (final token in queryRawTokens) {
      queryExpanded.addAll(expandWordVariants(token));
    }
    final queryTrigrams = _buildWordTrigrams(queryRawTokens);

    final newestEpochMs = candidates
        .map((f) => f.updatedAt.millisecondsSinceEpoch)
        .reduce((a, b) => a > b ? a : b);
    final oldestEpochMs = candidates
        .map((f) => f.updatedAt.millisecondsSinceEpoch)
        .reduce((a, b) => a < b ? a : b);
    final timeSpanMs = newestEpochMs - oldestEpochMs;

    final scored = <({MemoryFactModel fact, double score})>[];

    for (final fact in candidates) {
      final factTokens = _factTokenSet(fact);
      if (factTokens.isEmpty) {
        continue;
      }

      var tokenScore = 0.0;
      var matchedCount = 0;

      for (final qToken in queryExpanded) {
        if (factTokens.contains(qToken)) {
          matchedCount++;
          // Longer content nouns (e.g. "konser", "mochi", "kopi") carry higher signal.
          tokenScore += qToken.length >= 5 ? 1.25 : 0.90;
        } else if (qToken.length >= 4) {
          // Prefix match for partial stems (`kopi` vs `kopinya`).
          for (final fToken in factTokens) {
            if (fToken.length >= 4 &&
                (fToken.startsWith(qToken) || qToken.startsWith(fToken))) {
              matchedCount++;
              tokenScore += 0.65;
              break;
            }
          }
        }
      }

      // Character 3-gram overlap provides resilient fuzzy recall even for
      // colloquial spelling variants not covered by affix rules.
      var trigramScore = 0.0;
      if (queryTrigrams.isNotEmpty) {
        final factRawTokens = extractContentTokens(fact.content);
        final factTrigrams = _buildWordTrigrams(factRawTokens);
        if (factTrigrams.isNotEmpty) {
          final overlap = queryTrigrams.intersection(factTrigrams).length;
          if (overlap >= 2) {
            final union = queryTrigrams.union(factTrigrams).length;
            trigramScore = (overlap / union) * 1.4;
          }
        }
      }

      final ftsBonus = ftsMatchedIds.contains(fact.id) ? 0.35 : 0.0;
      final baseRelevance = tokenScore + trigramScore + ftsBonus;

      if (baseRelevance < minScoreThreshold && matchedCount == 0) {
        continue;
      }

      final recencyNorm = timeSpanMs > 0
          ? (fact.updatedAt.millisecondsSinceEpoch - oldestEpochMs) / timeSpanMs
          : 1.0;
      final finalScore = baseRelevance + (recencyNorm * 0.08);

      if (finalScore >= minScoreThreshold) {
        scored.add((fact: fact, score: finalScore));
      }
    }

    scored.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) {
        return scoreCmp;
      }
      return b.fact.updatedAt.compareTo(a.fact.updatedAt);
    });

    return scored
        .take(maxResults)
        .map((entry) => entry.fact)
        .toList(growable: false);
  }

  Set<String> _factTokenSet(MemoryFactModel fact) {
    final result = <String>{};
    if (fact.searchTokens.trim().isNotEmpty) {
      for (final match in _tokenPattern.allMatches(
        fact.searchTokens.toLowerCase(),
      )) {
        final token = match.group(0)!;
        if (token.length >= 2 && !_stopwords.contains(token)) {
          result.add(token);
        }
      }
    }
    for (final token in extractContentTokens(fact.content)) {
      result.addAll(expandWordVariants(token));
    }
    return result;
  }

  Set<String> _buildWordTrigrams(List<String> tokens) {
    final trigrams = <String>{};
    for (final token in tokens) {
      if (token.length < 3) {
        continue;
      }
      for (var i = 0; i <= token.length - 3; i++) {
        trigrams.add(token.substring(i, i + 3));
      }
    }
    return trigrams;
  }
}
