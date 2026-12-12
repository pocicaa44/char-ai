<p align="center">
  <img src="assets/logo.png" alt="Char AI Logo" width="140" />
</p>

<h1 align="center">Char AI</h1>

<p align="center">
  A local-first, zero-authentication Flutter Android AI character chat app featuring Hybrid Long-Term Memory (SQLite FTS5), token compression, bilingual EN/ID support, and real-time OpenAI-compatible SSE streaming.
</p>

---

## Overview

**Char AI** (`char_ai`) lets a single device owner create custom AI characters, define a personal User Persona Profile, and hold persistent, real-time streaming conversations against **any OpenAI-compatible API endpoint** (OpenAI, OpenRouter, Gemini OpenAI endpoint, Ollama/LM Studio LAN servers, custom proxies, etc.) — with **no accounts, no login screen, no telemetry, and no central backend server**.

All chat history, characters, and long-term memories stay on-device in SQLite (Drift), while your API key is stored exclusively in Android Keystore-backed encrypted storage (`flutter_secure_storage`).

---

## Features

- **Zero-Auth Local-First Launch:** Opens straight to the Character List with no login or onboarding gate.
- **Character Management (CRUD):** Create, edit, and delete custom AI characters with Name, compressed local Profile Photo (`image_picker` with deterministic initials fallback), Language (`Follow App`, `EN`, `ID`), Description, Personality, Scenario, optional Speaking Style, First Message, and SillyTavern-style Example Dialogue (`{{char}}` / `{{user}}` macros).
- **Import Character via JSON:** Import single characters from `.json` files directly from the Home Screen (**Import JSON**), with strict schema/type validation and a one-tap **Download Template** button that saves `character_template.json` to your device's `Downloads` folder.
- **User Persona Profile:** Singleton personal persona (`Name` + `Persona Context`) automatically injected into every character's system prompt and macro replacement.
- **Real-Time SSE Streaming Chat:** Persistent single-session-per-character conversations with manual UTF-8 Server-Sent Events streaming, Stop generating (persisting partial replies), Regenerate / Retry without duplicating user turns, spam/degeneration guardrails, and confirmed Reset Chat.
- **Hybrid Long-Term Memory (Token-Optimized):**
  - **Short-Term Memory (Sliding Window):** Keeps the last **6–8 messages** verbatim (`8` in Balanced, `6` in Max, `20` in Off).
  - **Medium-Term Memory (Rolling Summary):** Background job runs automatically every **10 unprocessed messages** to summarize recent turns concisely.
  - **Long-Term Memory (Fact Book + Hierarchical Core Memory):**
    - Extracts permanent hard facts (≤ 10 words per bullet, ignores small talk via `NONE`) with near-duplicate filtering into SQLite **FTS5** (`memory_facts_fts`).
    - Merges every **4 accumulated rolling summaries** into **1 dense Core Memory paragraph (≤ 150 tokens)** and deletes the merged short summaries.
    - **Selective Injection:** Uses FTS5 + bilingual EN/ID morphological & trigram scoring to inject only the top **2–3 relevant facts** per turn using zero-fluff bracket tags (`[Core: ...]`, `[Summary: ...]`, `[Memory: ...]`).
  - **Character Memory Inspector:** View Core Memory, Rolling Summaries, and Fact Book from any chat's menu; manually trigger extraction, add/delete facts, or clear memory.
- **AI Token Compression:** Switch live between `Off`, `Balanced` (default), and `Max` to cut input/output token usage while preserving natural human-like dialogue and inline `*italic*` micro-actions.
- **Universal API Settings & Optional Memory Model:** Configure any OpenAI-compatible **URL**, masked/encrypted **API Key**, primary **Model**, and an optional faster/cheaper **Background Memory Model** (e.g., `gpt-4o-mini` or `flash` tier; blank falls back to the main model).
- **Neobrutalist Adaptive UI & Bilingual Support:** Adaptive Light ("Warm Paper") and Dark ("Graphite Ink") themes (`System` / `Light` / `Dark`) with full English (`en`) and Bahasa Indonesia (`id`) UI and chat localization.

---

## Architecture

Built with **Feature-First Clean Architecture** (`domain/`, `data/`, `presentation/`) using **Riverpod 3.5.0** and **Drift 2.36.0**:

```text
lib/
├── main.dart                                # Entrypoint wrapping CharAiApp in ProviderScope
├── app/
│   ├── app.dart                             # Root MaterialApp, BrutalTheme light/dark, ThemeMode
│   └── router.dart                          # Named routes (/, /character/edit, /chat, /chat/memory, /profile, /settings)
├── core/
│   ├── constants/app_constants.dart         # API defaults, compression & memory thresholds
│   ├── database/                            # Drift AppDatabase (schema v5 + FTS5) & generated code
│   ├── errors/app_exceptions.dart           # AppException, MissingApiConfig, ApiRequest, StreamInterrupted
│   ├── localization/                        # AppLanguage, CharacterLanguage, AppStrings (EN/ID)
│   ├── providers/core_providers.dart        # DI providers (DB, SecureStorage, API, Repositories, MemoryManager)
│   ├── theme/brutal_theme.dart              # Neobrutalist design tokens & ThemeData
│   └── widgets/brutal_widgets.dart          # Shared Neobrutalist UI components
└── features/
    ├── characters/                          # Character list, editor, JSON import validator/modal/file service, avatar service, CRUD repo
    ├── chat/                                # Persistent chat repo, PromptBuilder, SSE/JSON ApiService, ChatController
    ├── memory/                              # Hybrid Long-Term Memory (retriever, prompts, FTS5 repo, manager, inspector UI)
    ├── profile/                             # Singleton local User Persona Profile
    └── settings/                            # Encrypted API key, universal endpoint config, theme, language, compression, memory toggle
```

---

## Local Database Schema (Drift / SQLite v5)

All non-secret data is stored locally in `char_ai_db` with `PRAGMA foreign_keys = ON`, `journal_mode = WAL`, `synchronous = NORMAL`, and `temp_store = MEMORY`.

| Table | Primary Key | Purpose & Key Columns |
| :--- | :--- | :--- |
| **`Characters`** | `id` (UUID v4) | `name`, `avatarPath`, `description`, `personality`, `scenario`, `speakingStyle`, `firstMessage`, `exampleDialogue`, `language`, `createdAt`, `updatedAt` |
| **`Chats`** | `id` (UUID v4) | Single persistent session per character (`characterId` UNIQUE FK → `Characters.id` `ON DELETE CASCADE`) |
| **`Messages`** | `id` (UUID v4) | Ordered turns (`chatId` FK → `Chats.id` `ON DELETE CASCADE`, `role`, `content`, monotonic `sequence`, `createdAt`) |
| **`ChatMemoryStates`** | `chatId` (FK → `Chats.id`) | Per-chat `coreMemory` (≤ 150 tokens), `lastProcessedSequence`, `updatedAt` |
| **`MemorySummaries`** | `id` (UUID v4) | Unmerged rolling summaries (`chatId`, `summary`, `startSequence`, `endSequence`, `createdAt`); deleted once folded into `coreMemory` |
| **`MemoryFacts`** | `id` (UUID v4) | Long-Term Fact Book (`chatId`, `content`, `normalizedContent`, `searchTokens`, `sourceSequence`, `hitCount`, `createdAt`, `updatedAt`) |
| **`memory_facts_fts`** | Virtual FTS5 | SQLite FTS5 full-text index (`unicode61 remove_diacritics 2`) with automatic pure-Dart fallback if unavailable |
| **`UserProfiles`** | `id = 1` | Singleton local user persona (`name`, `personaContext`, `updatedAt`) |
| **`AppSettings`** | `id = 1` | `baseUrl`, `modelId`, `appLanguage`, `tokenCompression`, `themeMode`, `longTermMemoryEnabled`, `memoryModelId`, `updatedAt` |

> **Security:** Your **API Key is never stored in SQLite**. It is persisted exclusively in Android Keystore-backed encrypted storage (`flutter_secure_storage`) under key `nine_router_api_key` and redacted in logs/`toString()`.

---

## Tech Stack

- **Flutter / Dart:** Flutter `3.50.2`, Dart `^3.14.2`
- **Android Target:** `minSdk = 24`, `compileSdk = 36`, `targetSdk = 36`, Java/Kotlin 17
- **UI:** `material_ui ^1.1.0` (Material 3 without deprecated `package:flutter/material.dart`)
- **State Management:** `flutter_riverpod ^3.5.0`
- **Database:** `drift ^2.36.0`, `drift_flutter ^0.3.1`, `drift_dev ^2.36.0`, `build_runner ^2.17.1`
- **Networking & Storage:** `http ^1.6.0`, `flutter_secure_storage ^11.2.0`, `path_provider ^2.1.6`, `path ^1.9.1`, `image_picker ^1.2.4`, `uuid ^4.7.0`

---

## Getting Started

### Prerequisites

- Flutter SDK (`3.50+`) and Dart SDK (`^3.14.2`)
- Android SDK / connected Android device or emulator (API 24+)

### 1. Install Dependencies

```bash
flutter pub get
```

### 2. Run Drift Code Generation

Whenever `lib/core/database/app_database.dart` is modified, regenerate `app_database.g.dart`:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 3. Run Static Analysis, Formatting & Tests

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

> **Note for Windows host tests:** `pubspec.yaml` configures `hooks.user_defines.sqlite3` to use Windows's built-in `winsqlite3` on Windows while bundling precompiled `libsqlite3.so` for Android builds.

### 4. Run or Build Release APK

```bash
# Run on connected Android device / emulator
flutter run

# Build release APK -> build/app/outputs/flutter-apk/app-release.apk
flutter build apk --release
```

---

## In-App Configuration

No API keys are hardcoded in the repository. On first launch:

1. Tap the **Settings** icon on the home screen.
2. Enter your OpenAI-compatible **API URL** (defaults to `https://api.openai.com/v1`).
3. Enter your **API Key** (masked by default, saved encrypted via Android Keystore).
4. Enter your primary **Model** (defaults to `gpt-4o-mini`).
5. *(Optional)* Set a cheaper/faster **Background Memory Model** for automatic fact extraction and summary compression, or leave it blank to reuse the primary model.
6. Adjust **Language** (`English` / `Bahasa Indonesia`), **Theme** (`System` / `Light` / `Dark`), **AI Token Compression** (`Off` / `Balanced` / `Max`), and **Long-Term Memory** (`On` / `Off`), then tap **Save Settings**.

---

## Importing Characters via JSON

You can import a single AI character configuration from a `.json` file directly on the Home Screen:

1. Tap **Import JSON** (positioned above the **New Character** button on the Home Screen).
2. *(Optional)* Tap **Download Template** to save a valid `character_template.json` directly into your device's public `Downloads` folder.
3. Tap **Choose .json file** to pick a `.json` file from your device.
4. Tap **Import** to validate and add the character—it appears immediately in the character list.

### Supported JSON Schema

Every field mirrors the Character Creation form. Unknown/extra keys, wrong value types, malformed JSON, or unsupported `language` codes are strictly rejected before saving.

| Key | Type | Required | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `name` | `string` | **Yes** | — | Character display name (must be non-empty) |
| `language` | `string` | No | `"auto"` | Conversation language: `"auto"` (follow app language), `"en"`, or `"id"` |
| `description` | `string` | No | `""` | Brief summary of appearance, role, and background |
| `personality` | `string` | No | `""` | Core traits, quirks, values, and emotional tendencies |
| `scenario` | `string` | No | `""` | World context and how `{{char}}` and `{{user}}` meet |
| `speakingStyle` | `string` | No | `""` | Tone, cadence, slang, or verbal habits |
| `firstMessage` | `string` | No | `""` | Opening greeting sent when a chat begins (supports `{{char}}`, `{{user}}`, `*italic*`, `**bold**`) |
| `exampleDialogue` | `string` | No | `""` | SillyTavern-style dialogue examples anchoring voice and formatting |

### Example (`character_template.json`)

```json
{
  "name": "Aria Vance",
  "language": "auto",
  "description": "Orbital archivist in a weathered flight jacket with sharp eyes for small details.",
  "personality": "Calm, curious, witty, and fiercely loyal.",
  "scenario": "{{char}} and {{user}} cross paths on the observation deck of Horizon Station during a solar storm.",
  "speakingStyle": "Warm, grounded, and dryly humorous.",
  "firstMessage": "*Taps the viewport glass lightly before glancing over.* Hey {{user}}, thought I was the only one still awake up here.",
  "exampleDialogue": "{{user}}: What brings you here?\n{{char}}: *smiles faintly* Looking for a quiet view and someone worth talking to."
}
```

### Validation & Storage Notes

- **File constraints:** Must use the `.json` extension, valid UTF-8 text (BOM supported), top-level JSON object, and size ≤ 1 MB.
- **Avatar photo:** Profile photos remain local app assets and are not imported via JSON; you can add or change a character's photo afterward via **Edit**.
- **Android permissions:** Picking files uses the Storage Access Framework (`ACTION_OPEN_DOCUMENT`) with zero storage permissions. Downloading `character_template.json` uses `MediaStore.Downloads` on Android 10+ (API 29+, zero permissions) and requests `WRITE_EXTERNAL_STORAGE` at runtime on Android 7–9 (API 24–28).

---

## Documentation

- [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) — Detailed technical context, module map, and conventions
- [PRD.md](PRD.md) — Product requirements specification
- [DESIGN.md](DESIGN.md) — Neobrutalist design system specification
- [AGENTS.md](AGENTS.md) — Engineering workflow and code modification guidelines
