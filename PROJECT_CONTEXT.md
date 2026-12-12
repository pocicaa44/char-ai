# Project Context — `char_ai`

> **Status Summary:** **Implemented.** `char_ai` is a local-first, zero-authentication Flutter Android AI Character Chat application built with Feature-First Clean Architecture, `material_ui`, Riverpod `3.5.0`, Drift SQLite (`2.36.0`), `flutter_secure_storage` (`11.2.0`), and a manual Server-Sent Events (SSE) HTTP client for any user-configured OpenAI-compatible AI API endpoint (URL, API Key, Model).

---

## 1. Project Overview

- **Product Name:** `char ai` (`char_ai`, version `1.0.0+1`)
- **Purpose:** Free, personal-use, zero-authentication Android AI character chatbot where a single device owner creates and edits custom AI characters, maintains a singleton personal User Persona Profile, and holds persistent local conversations with real-time SSE token streaming directly against a user-configured **9router** API endpoint.
- **Target Platform & User:** Android mobile devices (portrait primary, `minSdk = 24`); single local device owner (no accounts, no login screen, no telemetry, no central backend).
- **Implemented Core Scope:**
  - Direct zero-auth launch into `CharacterListScreen` with an API setup banner when 9router settings are incomplete.
  - Character CRUD (`CharacterListScreen` + `CharacterEditorScreen`) supporting `Name`, `Description`, `Personality`, `Scenario`, optional `Speaking Style`, `First Message`, `Example Dialogue`, deterministic initials avatars (plus local `avatarPath` rendering fallback), and confirmed cascade deletion.
  - Singleton User Persona Profile (`UserProfileScreen`) storing `name` (defaults to `'User'`) and `personaContext`, injected into prompts and replacing `{{user}}` macros.
  - Persistent single-session-per-character chat (`ChatScreen` + `ChatController`) with automatic formatted `firstMessage` greeting initialization, real-time SSE token streaming, Stop generating (persisting non-empty partial replies), Regenerate last response / Retry without duplicating user turns, confirmed Reset Chat (also clearing character memory), and error banners with quick Settings navigation.
  - **Hybrid Long-Term Memory (`features/memory/`):** Three-layer token-optimized memory architecture: (1) Short-Term Sliding Window (6–8 recent messages), (2) Medium-Term Rolling Summaries generated asynchronously every 10 unprocessed messages, and (3) Long-Term Fact Book (`MemoryFacts` + SQLite FTS5 `memory_facts_fts` with EN/ID morphological/trigram selective retrieval injecting only top 2–3 relevant facts) plus Hierarchical Core Memory (merging every 4 short summaries into 1 dense paragraph ≤ 150 tokens and deleting merged summaries). Injected with zero-fluff `[Core:]` / `[Summary:]` / `[Memory:]` tags and inspectable/editable via `MemoryScreen`.
  - In-app universal API Settings (`SettingsScreen`, titled `"Settings"` / `"Pengaturan"`) supporting any OpenAI-compatible **URL**, masked **API Key** (stored exclusively in `flutter_secure_storage` with in-memory session cache), primary **Model**, optional lightweight **Background Memory Model**, **Long-Term Memory** toggle, **Theme Mode** (`System` / `Light` / `Dark`), **AI Token Compression** (`Off` / `Balanced` / `Max`), and Reset to Defaults / Clear API Key.
- **Repository Notes:** No `.git` directory is initialized yet; only the `android` platform target directory is present (alongside `root` in `.metadata`).

---

## 2. Technology Stack

### Verified Toolchain
- **Language:** Dart (`sdk: ^3.14.2`, observed `3.14.2`)
- **Framework:** Flutter (`3.50.2`, `stable` channel)
- **Android Build Configuration (`android/app/build.gradle.kts` & `AndroidManifest.xml`):**
  - `namespace` / `applicationId`: `com.example.char_ai`
  - Java / Kotlin JVM target: `JavaVersion.VERSION_17` / `JvmTarget.JVM_17`
  - `minSdk`: `flutter.minSdkVersion` (resolves to API `24`, matching `flutter_secure_storage 11.2.0`)
  - `compileSdk` / `targetSdk`: delegated to `flutter.*` Gradle properties (`36`)
  - Manifest declares `<uses-permission android:name="android.permission.INTERNET" />`
  - Release signing currently uses `debug` signing config (template default)

### Direct Dependencies (`pubspec.yaml` / `pubspec.lock`)
| Package | Constraint | Resolved | Role |
| :--- | :--- | :--- | :--- |
| `material_ui` | `^1.1.0` | `1.13.0` | Material 3 UI library (replaces deprecated `package:flutter/material.dart`) |
| `cupertino_icons` | `^1.0.8` | `1.0.9` | Cupertino icon glyphs |
| `flutter_riverpod` | `^3.5.0` | `3.5.0` | State management (`riverpod 3.5.0`, unified Notifier API) |
| `drift` | `^2.36.0` | `2.36.0` | Type-safe reactive SQLite ORM |
| `drift_flutter` | `^0.3.1` | `0.3.1` | Drift database opener (`sqlite3 3.9.3` via Dart native code assets) |
| `path_provider` | `^2.1.6` | `2.1.6` | Local filesystem paths |
| `path` | `^1.9.1` | `1.9.1` | Cross-platform path joining |
| `http` | `^1.6.0` | `1.6.0` | HTTP client and manual SSE byte-stream client |
| `flutter_secure_storage` | `^11.2.0` | `11.2.0` | Android Keystore / Tink encrypted storage for 9router API Key |
| `uuid` | `^4.7.0` | `4.7.0` | UUID v4 generation for characters, chats, and messages |

### Dev Dependencies (`pubspec.yaml` / `pubspec.lock`)
| Package | Constraint | Resolved | Role |
| :--- | :--- | :--- | :--- |
| `flutter_test` | SDK | SDK | Flutter unit & widget testing framework |
| `flutter_lints` | `^6.0.0` | `6.0.0` | Lint rules activated in `analysis_options.yaml` |
| `drift_dev` | `^2.36.0` | `2.36.0` | Drift code generator (`app_database.g.dart`) |
| `build_runner` | `^2.17.1` | `2.17.1` | Dart build-time codegen runner |

### Native Asset Hook Configuration (`pubspec.yaml`)
- `hooks.user_defines.sqlite3` is configured using `package:sqlite3`'s documented per-OS user defines:
  - `windows`: `source: system`, `name: winsqlite3` (uses built-in Windows `winsqlite3.dll` during host tests/tools without requiring a GitHub DLL download).
  - `default` (including Android): `source: sqlite3`, `name: sqlite3` (bundles precompiled `libsqlite3.so` for Android builds).

---

## 3. Project Structure

```text
char_ai/
├── AGENTS.md
├── PRD.md
├── PROJECT_CONTEXT.md
├── README.md
├── analysis_options.yaml
├── pubspec.yaml
├── pubspec.lock
├── android/
│   └── app/
│       ├── build.gradle.kts
│       └── src/main/AndroidManifest.xml
├── lib/
│   ├── main.dart
│   ├── app/
│   │   ├── app.dart
│   │   └── router.dart
│   ├── core/
│   │   ├── constants/app_constants.dart
│   │   ├── database/
│   │   │   ├── app_database.dart
│   │   │   └── app_database.g.dart
│   │   ├── errors/app_exceptions.dart
│   │   └── providers/core_providers.dart
│   └── features/
│       ├── characters/
│       │   ├── data/character_repository.dart
│       │   ├── domain/character_model.dart
│       │   └── presentation/
│       │       ├── providers/character_providers.dart
│       │       ├── screens/
│       │       │   ├── character_editor_screen.dart
│       │       │   └── character_list_screen.dart
│       │       └── widgets/
│       │           ├── character_avatar.dart
│       │           └── character_card.dart
│       ├── chat/
│       │   ├── data/
│       │   │   ├── api_service.dart
│       │   │   ├── chat_repository.dart
│       │   │   └── prompt_builder.dart
│       │   ├── domain/
│       │   │   ├── chat_models.dart
│       │   │   └── sse_models.dart
│       │   └── presentation/
│       │       ├── providers/chat_controller.dart
│       │       ├── screens/chat_screen.dart
│       │       └── widgets/message_bubble.dart
│       ├── memory/
│       │   ├── data/
│       │   │   ├── memory_manager.dart
│       │   │   └── memory_repository.dart
│       │   ├── domain/
│       │   │   ├── memory_models.dart
│       │   │   ├── memory_prompt_templates.dart
│       │   │   └── memory_retriever.dart
│       │   └── presentation/
│       │       ├── providers/memory_providers.dart
│       │       └── screens/memory_screen.dart
│       ├── profile/
│       │   ├── data/user_profile_repository.dart
│       │   ├── domain/user_profile_model.dart
│       │   └── presentation/
│       │       ├── providers/user_profile_provider.dart
│       │       └── screens/user_profile_screen.dart
│       └── settings/
│           ├── data/
│           │   ├── secure_storage_service.dart
│           │   └── settings_repository.dart
│           ├── domain/router_settings_model.dart
│           └── presentation/
│               ├── providers/settings_provider.dart
│               └── screens/settings_screen.dart
└── test/
    ├── widget_test.dart
    ├── helpers/
    │   ├── fake_http_client.dart
    │   └── fake_repositories.dart
    └── features/
        ├── characters/presentation/character_editor_screen_test.dart
        └── chat/
            ├── data/
            │   ├── api_service_test.dart
            │   └── prompt_builder_test.dart
            └── presentation/chat_screen_test.dart
```

---

## 4. Architecture Overview

- **Feature-First Clean Architecture:** Each feature (`characters`, `chat`, `profile`, `settings`) separates immutable `domain/` models, `data/` repositories/services, and `presentation/` Riverpod providers, screens, and widgets.
- **Entrypoint & Shell (`lib/main.dart`, `lib/app/app.dart`, `lib/app/router.dart`):**
  - `main()` initializes Flutter bindings and wraps `CharAiApp` in `ProviderScope`.
  - `CharAiApp` builds adaptive Neobrutalist light ("Warm Paper") and dark ("Graphite Ink") `ThemeData` (`ThemeMode.system`) via `lib/core/theme/brutal_theme.dart` and `lib/core/widgets/brutal_widgets.dart`, launching directly to `AppRoutes.home` (`/`).
  - `AppRouter` manages named routes (`/`, `/character/edit`, `/chat`, `/profile`, `/settings`) with typed navigation helpers (`openCharacterCreate`, `openCharacterEdit`, `openChat`, `openProfile`, `openSettings`).
- **Dependency Injection & Lifecycle (`lib/core/providers/core_providers.dart`):**
  - `appDatabaseProvider` (`ref.onDispose(db.close)`), `secureStorageServiceProvider`, `promptBuilderProvider`, `apiServiceProvider` (`ref.onDispose(service.dispose)`), and repository providers (`characterRepositoryProvider`, `chatRepositoryProvider`, `userProfileRepositoryProvider`, `settingsRepositoryProvider`).
- **State Management (`flutter_riverpod 3.5.0`):**
  - `charactersStreamProvider`, `characterByIdProvider` (autoDispose family), `userProfileProvider`, `routerSettingsProvider`.
  - `chatControllerProvider`: `NotifierProvider.autoDispose.family<ChatController, ChatUiState, String>` managing per-character session initialization, reactive Drift streams, epoch/run-ID guarded SSE streaming, partial cancellation, regeneration, and reset.

---

## 5. Feature Implementation Map

| Feature / Requirement | Status | Key Files | Implementation Notes |
| :--- | :--- | :--- | :--- |
| App Shell & Zero-Auth Routing (`BR-001`) | **Implemented** | `lib/main.dart`, `lib/app/app.dart`, `lib/app/router.dart` | Direct launch to Character List; adaptive Material 3 light/dark theme |
| Character List & Home (`FR-001`) | **Implemented** | `character_list_screen.dart`, `character_card.dart`, `character_avatar.dart` | Reactive Drift list, setup banner when unconfigured, empty state, nav to Profile/Settings/Editor/Chat |
| Character CRUD (`FR-002`–`FR-004`) | **Implemented (Text Fields + Avatar Display)** | `character_editor_screen.dart`, `character_repository.dart`, `character_model.dart` | Full create/edit/delete with confirmation dialog & cascade delete; `Name`, `Description`, `Personality`, `Scenario`, `Speaking Style`, `First Message`, `Example Dialogue`. Renders local `avatarPath` when present with Unicode-safe initials fallback; interactive gallery photo picker UI is not yet added |
| User Persona Profile (`FR-005`) | **Implemented** | `user_profile_screen.dart`, `user_profile_repository.dart`, `user_profile_model.dart` | Singleton `UserProfiles` row (`id = 1`); defaults to `'User'`; injects into system prompt & `{{user}}` macros |
| Persistent Chat & Greeting (`FR-006`, `FR-009`) | **Implemented** | `chat_repository.dart`, `chat_controller.dart`, `chat_screen.dart`, `message_bubble.dart` | 1 session/character (`Chats.characterId` unique FK), formatted `firstMessage` init, monotonic `Messages.sequence`, confirmed Reset Chat (including safe reset mid-stream) |
| SillyTavern Prompt Assembly & 9router SSE (`FR-007`, `FR-008`) | **Implemented** | `prompt_builder.dart`, `api_service.dart`, `sse_models.dart`, `chat_controller.dart` | Case-insensitive `{{char}}`/`{{user}}` macros, `<START>` example dialogue, 50-message sliding window, manual UTF-8 `StreamController` SSE parser with immediate cancellation, Stop (partial persist), Regenerate/Retry without duplicating user turns |
| Universal API Settings & Token Compression (`FR-010`, `NFR-001`) | **Implemented** | `settings_screen.dart`, `settings_repository.dart`, `secure_storage_service.dart`, `router_settings_model.dart`, `token_compression_mode.dart` | `baseUrl`, `modelId`, `appLanguage`, & `tokenCompression` in Drift (`AppSettings`, schema v3); `apiKey` exclusively in `flutter_secure_storage` (cached in memory); masked field + visibility toggle; redacted `toString()`; Reset to Defaults & Clear API Key |

---

## 6. Data Flow and Integrations

- **Prompt Assembly (`PromptBuilder`):**
  1. Builds a SillyTavern-style system prompt combining roleplay directives, `[Character Profile]` (`Name`, non-empty `Description`, `Personality`, `Speaking Style`, `Scenario`), optional `[User Persona]` (when customized), and optional `[Example Dialogue]` (auto-prefixed with `<START>` if absent).
  2. Resolves `{{char}}` and `{{user}}` macros case-insensitively across all sections and `firstMessage`.
  3. Prepends the system message and appends up to `maxHistoryMessages` (default `50`) recent non-empty chronological messages.
- **9router Streaming Client (`ApiService`):**
  - Normalizes `baseUrl` to `{baseUrl}/chat/completions` (supporting `http://` LAN endpoints and `https://`, without duplicating `/chat/completions`).
  - Sends `POST` with `Authorization: Bearer <apiKey>`, `Content-Type: application/json`, `Accept: text/event-stream`, `Cache-Control: no-cache`, and `{"model": ..., "messages": ..., "stream": true}`.
  - `parseSseByteStream` uses a `StreamController` over `Utf8Decoder(allowMalformed: true)` + `LineSplitter` so multi-byte UTF-8 chunks split cleanly across arbitrary byte boundaries, `[DONE]` halts immediately, and downstream `cancel()` immediately cancels the upstream HTTP byte stream and closes the request-scoped `http.Client` strictly once (avoiding Dart `async*` cancellation deadlocks).
  - Handles HTTP non-2xx errors (`ApiRequestException`), inline SSE `error` objects, non-streaming `application/json` responses, unexpected `text/html` HTTP 200 proxy/tunnel error pages, connection timeouts, and mid-stream failures (`StreamInterruptedException` with `partialContent`).

---

## 7. Database Overview (Drift / SQLite)

Implemented in [app_database.dart](file:///d:/project_dewanto/char_ai/lib/core/database/app_database.dart) (generated code in [app_database.g.dart](file:///d:/project_dewanto/char_ai/lib/core/database/app_database.g.dart)), `schemaVersion = 5`, with `PRAGMA foreign_keys = ON`, `PRAGMA journal_mode = WAL`, `PRAGMA synchronous = NORMAL`, `PRAGMA temp_store = MEMORY`, and automatic SQLite FTS5 virtual table (`memory_facts_fts`) setup executed in `MigrationStrategy.beforeOpen`. Opens `driftDatabase(name: 'char_ai_db')` in production and accepts an injectable `QueryExecutor` for in-memory testing.

| Table | Primary Key | Key Columns & Relationships |
| :--- | :--- | :--- |
| **`Characters`** | `id` (TEXT, UUID v4) | `name`, `avatarPath` (nullable), `description`, `personality`, `scenario`, `speakingStyle`, `firstMessage`, `exampleDialogue`, `language`, `createdAt`, `updatedAt` |
| **`Chats`** | `id` (TEXT, UUID v4) | `characterId` (TEXT UNIQUE FK → `Characters.id`, `ON DELETE CASCADE`), `title`, `createdAt`, `updatedAt` |
| **`Messages`** | `id` (TEXT, UUID v4) | `chatId` (TEXT FK → `Chats.id`, `ON DELETE CASCADE`), `role` (`'user'` \| `'assistant'` \| `'system'`), `content`, `createdAt`, `sequence` (INTEGER, indexed via `idx_messages_chat_sequence`) |
| **`ChatMemoryStates`** | `chatId` (TEXT FK → `Chats.id`, `ON DELETE CASCADE`) | `coreMemory` (compressed ≤150-token paragraph), `lastProcessedSequence`, `updatedAt` |
| **`MemorySummaries`** | `id` (TEXT, UUID v4) | `chatId` (TEXT FK → `Chats.id`, `ON DELETE CASCADE`), `summary`, `startSequence`, `endSequence`, `createdAt` (indexed via `idx_memory_summaries_chat_seq`) |
| **`MemoryFacts`** | `id` (TEXT, UUID v4) | `chatId` (TEXT FK → `Chats.id`, `ON DELETE CASCADE`), `content`, `normalizedContent`, `searchTokens`, `sourceSequence`, `hitCount`, `createdAt`, `updatedAt` (indexed via `idx_memory_facts_chat_updated` + FTS5 `memory_facts_fts`) |
| **`UserProfiles`** | `id` (INTEGER, singleton `1`) | `name` (default `'User'`), `personaContext`, `updatedAt` |
| **`AppSettings`** | `id` (INTEGER, singleton `1`) | `baseUrl` (default `https://api.openai.com/v1`), `modelId` (default `gpt-4o-mini`), `appLanguage` (default `'en'`), `tokenCompression` (default `'balanced'`), `themeMode` (default `'system'`), `longTermMemoryEnabled` (default `true`), `memoryModelId` (default `''`), `updatedAt` |

- **Secret Separation:** `apiKey` is **never** stored in SQLite; it lives exclusively in `FlutterSecureStorage` under key `nine_router_api_key`. `SettingsRepository.saveSettings()` writes encrypted storage before updating `AppSettings` so Drift watchers always observe the current key.

---

## 8. Authentication and Security

- **Zero Authentication (`BR-001`):** No login, sign-up, account, or telemetry flows exist anywhere in the app.
- **Credential Protection (`NFR-001`):**
  - Zero hardcoded API keys or secrets anywhere in `lib/` or `test/`.
  - `SecureStorageService` uses `flutter_secure_storage 11.2.0` defaults (Tink AES-GCM + Android KeyStore RSA OAEP on Android API 24+).
  - `SettingsScreen` masks the API Key by default (`obscureText: true`) with an explicit visibility toggle.
  - `RouterSettingsModel.toString()` redacts `apiKey` as `[REDACTED]`.

---

## 9. Development Conventions

- **UI Package:** Always import `package:material_ui/material_ui.dart` (never deprecated `package:flutter/material.dart`).
- **Riverpod 3.5.0:** Use unified `Notifier`, `Provider`, `StreamProvider`, and constructor-injected `.family` notifiers with parameterless `build()`.
- **Drift Codegen:** After modifying `lib/core/database/app_database.dart`, run `dart run build_runner build --delete-conflicting-outputs`.
- **Lints & Formatting:** `flutter_lints ^6.0.0` (`analysis_options.yaml`), `dart format --output=none --set-exit-if-changed lib test`, and `flutter analyze` must report 0 issues.

---

## 10. Build, Run, and Test Verification

### Commands
- **Install dependencies:** `flutter pub get` (or `flutter pub get --offline` when offline/cached)
- **Codegen:** `dart run build_runner build --delete-conflicting-outputs`
- **Format check:** `dart format --output=none --set-exit-if-changed lib test`
- **Static analysis:** `flutter analyze`
- **Test suite:** `flutter test`
- **Run on Android:** `flutter run` (requires connected Android API 24+ device or emulator)

### Test Suite Inventory (47 Test Cases across 5 Test Files + 2 Helpers)
- `test/features/chat/data/prompt_builder_test.dart` (**11 unit tests**)
- `test/features/chat/data/api_service_test.dart` (**20 unit tests**)
- `test/features/characters/presentation/character_editor_screen_test.dart` (**5 widget tests**)
- `test/features/chat/presentation/chat_screen_test.dart` (**9 widget tests**)
- `test/widget_test.dart` (**2 widget tests**)
- Helpers: `test/helpers/fake_http_client.dart`, `test/helpers/fake_repositories.dart`

### Latest Verification Results
- `flutter pub get --offline`: **PASS** (exit `0`)
- `dart format --output=none --set-exit-if-changed lib test`: **PASS** (exit `0`, `39 files (0 changed)`)
- `flutter analyze`: **PASS** (exit `0`, `No issues found!`)
- Pure-Dart runtime verification (`dart --packages=.dart_tool/package_config.json` exercising `PromptBuilder`, `ApiService` SSE/cancellation/errors, and `RouterSettingsModel`): **PASS** (`13/13` runtime check groups passed)
- `flutter test`: **Blocked by shell sandbox environment** — native asset hooks (`sqlite3`) and all 5 test files compile cleanly, then `flutter_tester` fails before executing tests with `WebSocketException: Connection to 'http://127.0.0.1:<port>#' was not upgraded to websocket, HTTP status code: 403` (the same pre-existing sandbox loopback proxy restriction observed on the initial empty starter template). Run `flutter test` on a standard developer workstation to execute all 47 unit/widget tests.

---

## 11. Known Limitations & Remaining Optional Work

1. **Interactive Avatar Photo Picker Not Yet Added:** `CharacterModel.avatarPath`, the `Characters.avatarPath` column, and `CharacterAvatar` local-file rendering (with safe fallback) are implemented, but an Android gallery picker plugin (e.g., `image_picker`) and local file-copy flow are not yet wired into `CharacterEditorScreen`.
2. **Android Release Signing & Package ID:** `android/app/build.gradle.kts` retains starter `com.example.char_ai` and `signingConfigs.getByName("debug")` for release builds.
3. **No Git Repository Yet:** `.git/` is not initialized.
4. **Sandbox `flutter test` Blocker:** `flutter_tester` cannot establish its local `127.0.0.1` WebSocket inside this restricted shell sandbox (HTTP 403); full `flutter test` execution must be run outside the sandboxed shell.

---

## 12. Important File References

- [PRD.md](file:///d:/project_dewanto/char_ai/PRD.md) — Confirmed v1.0 requirements specification
- [AGENTS.md](file:///d:/project_dewanto/char_ai/AGENTS.md) — Engineering workflow and code modification rules
- [README.md](file:///d:/project_dewanto/char_ai/README.md) — Setup, architecture, and manual 9router configuration guide
- [pubspec.yaml](file:///d:/project_dewanto/char_ai/pubspec.yaml) — Dependencies and `sqlite3` native hook user defines
- [lib/app/app.dart](file:///d:/project_dewanto/char_ai/lib/app/app.dart) & [lib/app/router.dart](file:///d:/project_dewanto/char_ai/lib/app/router.dart) — App theme and routing
- [lib/core/database/app_database.dart](file:///d:/project_dewanto/char_ai/lib/core/database/app_database.dart) — Drift SQLite schema
- [lib/core/providers/core_providers.dart](file:///d:/project_dewanto/char_ai/lib/core/providers/core_providers.dart) — Shared Riverpod providers
- [lib/features/chat/data/prompt_builder.dart](file:///d:/project_dewanto/char_ai/lib/features/chat/data/prompt_builder.dart) — SillyTavern prompt builder
- [lib/features/chat/data/api_service.dart](file:///d:/project_dewanto/char_ai/lib/features/chat/data/api_service.dart) — 9router OpenAI-compatible manual SSE streaming client
- [lib/features/chat/presentation/providers/chat_controller.dart](file:///d:/project_dewanto/char_ai/lib/features/chat/presentation/providers/chat_controller.dart) — Per-character streaming chat state controller
- [lib/features/settings/data/settings_repository.dart](file:///d:/project_dewanto/char_ai/lib/features/settings/data/settings_repository.dart) — Combined Drift + `flutter_secure_storage` settings repository
