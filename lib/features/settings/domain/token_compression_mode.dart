/// Controls how aggressively `char_ai` compresses system prompts, conversation
/// history, and output caps to reduce AI token usage while keeping natural,
/// human-like character replies.
enum TokenCompressionMode {
  /// Sends full uncompressed system prompt and up to 20 raw recent messages.
  off('off'),

  /// Default balanced mode (~45-60% fewer tokens): dense human-like system
  /// prompt, compact whitespace, 8 recent turns (sliding window) paired with
  /// selective Long-Term Memory (core summary + top 3 relevant facts), and
  /// 140 max output tokens.
  balanced('balanced'),

  /// Maximum savings (~65-80% fewer tokens): ultra-dense human-like system
  /// prompt, 6 recent turns within a tight budget paired with compact selective
  /// Long-Term Memory (top 2 relevant facts), omitted example dialogue once the
  /// character's voice is established, and 110 max output tokens.
  aggressive('aggressive');

  const TokenCompressionMode(this.code);

  /// Stable persisted identifier stored in SQLite (`AppSettings`).
  final String code;

  /// Whether system prompt instructions should use the compact human-like form.
  bool get useCompactSystemPrompt => this != TokenCompressionMode.off;

  /// Maximum number of recent verbatim messages included in the payload.
  int get maxHistoryMessages => switch (this) {
    TokenCompressionMode.off => 20,
    TokenCompressionMode.balanced => 8,
    TokenCompressionMode.aggressive => 6,
  };

  /// Soft character budget for the verbatim recent history window (`null` = uncapped).
  int? get maxHistoryChars => switch (this) {
    TokenCompressionMode.off => null,
    TokenCompressionMode.balanced => 2200,
    TokenCompressionMode.aggressive => 1400,
  };

  /// Output token cap sent as `max_tokens` to keep replies concise and natural.
  int get maxResponseTokens => switch (this) {
    TokenCompressionMode.off => 180,
    TokenCompressionMode.balanced => 140,
    TokenCompressionMode.aggressive => 110,
  };

  /// Maximum characters retained per character profile field (`null` = uncapped).
  int? get maxPersonaFieldChars => switch (this) {
    TokenCompressionMode.off => null,
    TokenCompressionMode.balanced => 340,
    TokenCompressionMode.aggressive => 240,
  };

  /// Maximum characters retained for `[Example Dialogue]` (`null` = uncapped).
  int? get maxExampleDialogueChars => switch (this) {
    TokenCompressionMode.off => null,
    TokenCompressionMode.balanced => 360,
    TokenCompressionMode.aggressive => 200,
  };

  /// Maximum characters for older individual history messages (`null` = uncapped).
  /// The latest user message is never truncated.
  int? get maxOlderMessageChars => switch (this) {
    TokenCompressionMode.off => null,
    TokenCompressionMode.balanced => 320,
    TokenCompressionMode.aggressive => 220,
  };

  /// Maximum characters for the fallback extractive `[Earlier Context]` line
  /// when older dropped turns have not yet been captured in persistent memory.
  int get maxEarlierContextChars => switch (this) {
    TokenCompressionMode.off => 0,
    TokenCompressionMode.balanced => 240,
    TokenCompressionMode.aggressive => 160,
  };

  /// Total character budget for selectively injected Long-Term Memory blocks
  /// (`[Core:]`, `[Summary:]`, `[Memory:]`) targeting ~100–150 tokens.
  int get maxMemoryChars => switch (this) {
    TokenCompressionMode.off => 900,
    TokenCompressionMode.balanced => 620,
    TokenCompressionMode.aggressive => 460,
  };

  /// Maximum relevant facts selectively injected per request (2–3 facts).
  int get maxInjectedFacts => switch (this) {
    TokenCompressionMode.off => 3,
    TokenCompressionMode.balanced => 3,
    TokenCompressionMode.aggressive => 2,
  };

  /// Parses a persisted string code into a [TokenCompressionMode], defaulting
  /// to [TokenCompressionMode.balanced].
  static TokenCompressionMode fromCode(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return switch (normalized) {
      'off' => TokenCompressionMode.off,
      'aggressive' || 'max' || 'high' => TokenCompressionMode.aggressive,
      'balanced' || 'on' || 'medium' => TokenCompressionMode.balanced,
      _ => TokenCompressionMode.balanced,
    };
  }
}
