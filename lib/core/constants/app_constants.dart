/// Application-wide constant values and storage keys for `char_ai`.
abstract final class AppConstants {
  /// Default OpenAI-compatible API base URL.
  static const String defaultBaseUrl = 'https://api.openai.com/v1';

  /// Default AI model identifier.
  static const String defaultModelId = 'gpt-4o-mini';

  /// Secure storage key used to persist the API key.
  /// Kept as `nine_router_api_key` for backward compatibility with existing
  /// encrypted local installs.
  static const String apiKeyStorageKey = 'nine_router_api_key';

  /// Fallback display name for the local user persona profile.
  static const String defaultUserName = 'User';

  /// Default application UI & fallback chat language code (`en` or `id`).
  static const String defaultAppLanguage = 'en';

  /// Default per-character language setting (`auto` follows app language).
  static const String defaultCharacterLanguage = 'auto';

  /// Default AI token compression mode (`off`, `balanced`, or `aggressive`).
  static const String defaultTokenCompression = 'balanced';

  /// Default application theme mode (`system`, `light`, or `dark`).
  static const String defaultThemeMode = 'system';

  /// Whether Hybrid Long-Term Memory is enabled by default.
  static const bool defaultLongTermMemoryEnabled = true;

  /// Optional dedicated lightweight model for background memory extraction.
  /// When empty, falls back to [defaultModelId] / the user's configured model.
  static const String defaultMemoryModelId = '';

  /// Default maximum generated tokens per reply when compression is off.
  static const int defaultMaxResponseTokens = 180;

  /// Default sampling temperature balancing natural variation and consistency.
  static const double defaultTemperature = 0.65;

  /// Default sliding window of recent messages sent when compression is off.
  static const int defaultMaxHistoryMessages = 20;

  /// Number of new unprocessed messages before triggering background fact
  /// extraction and rolling summary generation.
  static const int memoryExtractionInterval = 10;

  /// Maximum messages processed in a single background extraction batch.
  static const int memoryExtractionBatchSize = 12;

  /// Number of accumulated short rolling summaries that triggers hierarchical
  /// compression into a single dense Core Memory paragraph.
  static const int memoryHierarchicalMergeThreshold = 4;

  /// Hard token cap for hierarchical Core Memory compression requests.
  static const int memoryCoreMaxTokens = 150;

  /// Character safety cap (~150 tokens) enforced on persisted Core Memory.
  static const int memoryCoreMaxChars = 600;

  /// Output token cap for a background fact-extraction + rolling-summary call.
  static const int memoryExtractionMaxTokens = 240;

  /// Default maximum relevant facts selectively injected per turn (2-3).
  static const int memoryMaxInjectedFacts = 3;

  /// Maximum facts accepted from a single 10-message extraction batch.
  static const int memoryMaxFactsPerBatch = 6;
}
