# Product Requirements Document (PRD)

## 1. Document Information

| Field | Value |
| :--- | :--- |
| **Product Name** | char ai |
| **Document Version** | 1.0 |
| **Document Status** | Draft (Confirmed Requirements) |
| **Last Updated** | 2026-12-10 |
| **Target Platform** | Android (built with Flutter) |

---

## 2. Product Overview

### Product Description
**char ai** is a free, personal-use Android AI character chatbot application built with Flutter. It allows a single device owner to create custom AI characters—complete with distinct personas, backgrounds, traits, speaking styles, profile photos, and greetings—define their own user persona profile, and converse with those characters via the user's configured **9router** API combo provider without requiring account registration or login.

### Product Vision
To provide a private, simple, and subscription-free personal AI character chat experience on Android where all characters, user profiles, and chat histories stay under the user's local control.

### Product Purpose
To enable personal roleplay, creative interaction, and character-based AI conversations without mandatory authentication, recurring subscription fees, or third-party cloud storage of personal conversation data.

### Problem Statement
Existing character AI chatbot applications typically require user registration/login, lock core usage behind paid subscriptions, and transmit or store user personas and chat histories on third-party application servers, raising cost and data-privacy concerns for personal use.

### Proposed Solution
A local-first Android application (**char ai**) with zero authentication barriers that stores character definitions, user persona data, and conversation logs directly on the user's device, while acting as a persona-injection and chat-delivery client connected directly to the user's **9router** API configuration.

### Background and Context
The developer has already prepared an AI backend combo provider using **9router**. The application's primary responsibility is managing character and user personas locally, formatting them into conversational context for the 9router API, and presenting streamed AI responses cleanly on Android.

---

## 3. Goals and Objectives

### Product Goals
- Deliver a simple, focused initial release covering character creation/management, user persona customization, 9router API configuration, and local AI chat.
- Eliminate account onboarding friction (no login, no registration).
- Keep personal data local to the device while communicating only with the user-configured 9router endpoint.

### Business Objectives
- Provide a zero-subscription personal alternative to commercial character AI platforms.

### User Objectives
- Open the app and immediately see and access created characters.
- Create, edit, and delete custom AI characters with rich personality attributes.
- Define and update a personal user persona so AI characters recognize who they are talking to.
- Hold persistent, responsive AI conversations with real-time text streaming, response regeneration, and conversation resets.
- Configure and switch 9router connection details (Base URL, API Key, and Model/Combo) directly inside the app.

### Success Metrics
Because this is a personal-use, telemetry-free application, automated usage tracking or analytics will not be embedded. Success for the initial release is measured qualitatively and functionally:
- 100% of core workflows (character CRUD, user persona editing, 9router configuration, and streaming chat with regenerate/reset) pass acceptance testing without requiring authentication.
- All character, profile, and chat history data persist locally across application restarts.

---

## 4. Target Users and Personas

### Target Audience
The sole personal user (the developer / device owner) running the application on their Android device.

### User Personas
- **Personal Creator & Chatter (Device Owner):** Wants full creative control over AI character personalities and their own roleplay/chat persona without paying subscription fees, creating accounts, or sharing chat logs with external character-AI platforms.

### User Roles
| Role | Description |
| :--- | :--- |
| **Personal User** | The single local owner of the device. Has unrestricted access to all application features. No guest, moderator, or administrator roles exist. |

### User Needs
- Immediate access to the character list upon launching the app.
- Structured fields to shape how each AI character thinks, behaves, and speaks.
- A single editable personal profile describing who the user is in conversations.
- Control over which 9router endpoint, API key, and model/combo handles responses.

### User Permissions
- Full create, read, update, and delete permissions over all local characters, the single user persona profile, local chat history, and 9router settings.

---

## 5. Product Scope

### In Scope (Initial Release)
- **No-Auth Launch Flow:** Direct launch into the character list with no login, registration, or onboarding gate.
- **Character List (Home):** Display all created characters and navigate to chat, character creation/editing, user persona profile, and 9router settings.
- **Character Management (CRUD):** Create, edit, and delete characters with Name, Profile Photo, Description, Persona, Background, Traits, Speaking Style, and Greeting.
- **User Persona Profile:** Single editable user profile containing Name and a unified Persona Context Description.
- **AI Chat Session:** Single persistent conversation session per character with Greeting initialization, real-time text streaming, response regeneration, and reset/clear chat.
- **9router API Settings:** In-app configuration for Base URL, API Key, and Model/Combo.
- **Local Persistence:** Local on-device storage for characters, user profile, chat history, and 9router settings.

### Out of Scope (Initial Release)
- User authentication (login, registration, password recovery, or multi-user accounts).
- Multiple chat threads or branching conversations per character.
- Cloud synchronization, remote backup, or cross-device account sync.
- Public character sharing, community discovery, or marketplace features.
- Voice chat, text-to-speech (TTS), speech-to-text (STT), or AI image generation.
- Group chats involving multiple AI characters simultaneously.
- Data export/import backup files, character search/filtering, and custom theme switching (deferred to keep the initial release simple).

### Assumptions
- The user already possesses valid **9router** access (a working Base URL, API Key, and at least one configured Model/Combo identifier).
- The 9router API follows standard HTTP chat completion conventions supporting system/developer context instructions and server-sent streaming responses (exact request/response payload format to be verified against the user's 9router setup).
- The Android device has active internet connectivity when sending chat messages or regenerating responses.

### Constraints
- **Platform & Framework:** Must be built with Flutter targeting Android.
- **Zero Central Backend:** The application must operate without a dedicated application server; all persistence is local, and API calls go directly to the configured 9router Base URL.
- **Simplicity:** Features must remain minimal and focused for the initial release.

---

## 6. User Stories and Use Cases

### User Stories
- **US-01:** As a personal user, I want to open the app directly to my character list without logging in, so I can start chatting immediately with zero account setup.
- **US-02:** As a personal user, I want to create an AI character with a name, profile photo, description, persona, background, traits, speaking style, and greeting, so each character behaves and speaks uniquely.
- **US-03:** As a personal user, I want to edit or delete any character I created, so I can refine its personality or remove characters I no longer want.
- **US-04:** As a personal user, I want to create and update my own persona profile (name and context description), so AI characters adapt their responses to who I am.
- **US-05:** As a personal user, I want each character to maintain one continuous local chat session starting from its greeting, so I can pick up right where I left off.
- **US-06:** As a personal user, I want AI responses to stream word-by-word in real time, and I want options to regenerate the last response or reset the conversation, so the chat feels responsive and easy to steer.
- **US-07:** As a personal user, I want to configure my 9router Base URL, API Key, and Model/Combo inside the app settings, so I can connect and adjust my AI provider without rebuilding the app.

### Primary Use Cases

#### UC-01: First Launch & Initial Setup
1. User opens **char ai** for the first time.
2. App displays an empty character list with a clear call-to-action to create a character, plus navigation access to User Profile and 9router Settings.
3. User opens Settings, enters Base URL, API Key, and Model/Combo, and saves.
4. User optionally opens User Profile to set their Name and Persona Context Description.

#### UC-02: Create Character and Start Chatting
1. User taps the create-character action from the Home screen.
2. User fills in Name, selects a Profile Photo, and enters Description, Persona, Background, Traits, Speaking Style, and Greeting.
3. User saves the character; the character appears in the Home list.
4. User selects the character to open its single chat session.
5. Because no conversation history exists yet, the chat displays the character's Greeting message.
6. User sends a message; the app combines the character's persona attributes, the user's persona profile, and the chat history, sends the request to 9router, and streams the AI reply onto the screen.

#### UC-03: Regenerate Response or Reset Conversation
1. During an active chat session, the user taps **Regenerate** on the latest AI reply (or via the chat action menu).
2. The app discards/replaces the previous last AI reply, re-submits the conversation context up to the latest user message to 9router, and streams a new AI response.
3. Alternatively, if the user wants to start fresh, the user selects **Reset / Clear Chat** and confirms the prompt; all messages in that character's session are cleared and the character's initial Greeting is restored.

### Alternative Scenarios
- **Edit Character Mid-Conversation:** User edits a character's persona or speaking style. Existing chat messages remain intact, while subsequent messages sent to 9router use the updated character attributes.
- **Edit User Persona Profile:** User updates their own persona profile at any time; all subsequent AI requests immediately reflect the updated user persona context.
- **Empty Greeting on Character:** If the user leaves Greeting blank (pending final required/optional field decision), a new or reset chat starts with an empty message list ready for the user's first message.

### Exceptional Scenarios
- **Missing 9router Configuration:** User attempts to send a message before Base URL, API Key, or Model/Combo is configured; the app blocks the request and prompts the user to complete 9router Settings.
- **Network Offline or Timeout:** Device loses connectivity while sending or streaming; the app displays a clear error state and allows retrying without losing the user's typed message.
- **9router API Error (401/403/429/5xx):** 9router rejects the API key, rate-limits, or fails; the app displays a human-readable error message indicating the failure and offers a retry or settings shortcut.
- **Interrupted Stream:** Streaming is interrupted mid-response due to connection drop or user navigation; partial response state is handled cleanly without corrupting stored chat history (exact partial-save vs. discard rule marked `TBD`).

---

## 7. Functional Requirements

### Module 1: Character List & Home Navigation

#### FR-001: Display Character List on Launch
- **Description:** The application's start screen displays all AI characters created by the user.
- **Objective:** Give immediate access to characters and core actions without a login screen.
- **User Roles:** Personal User.
- **Preconditions:** Application is launched.
- **Main Workflow:**
  1. App loads locally stored characters upon startup.
  2. If characters exist, display them in a scrollable list showing each character's Profile Photo, Name, and short Description (or preview).
  3. If no characters exist, display an empty state prompting the user to create their first character.
  4. Provide entry points to: open a character's chat, create a new character, edit/delete a character, open User Persona Profile, and open 9router Settings.
- **Expected Output:** Updated list of locally stored characters or an empty-state view.
- **Priority:** High

---

### Module 2: Character Management (CRUD)

#### FR-002: Create Character
- **Description:** Allows the user to create a new custom AI character.
- **Objective:** Enable rich persona definition for tailored AI roleplay and conversations.
- **User Roles:** Personal User.
- **Preconditions:** User navigates to the Create Character screen from Home.
- **Input Requirements:**
  - **Name** (Required)
  - **Profile Photo** (Optional — pick image from device gallery; fallback to default placeholder/initials if omitted, `TBD` on exact cropping/size constraints)
  - **Description** (Short summary of the character)
  - **Persona** (Core identity/role instructions)
  - **Background** (Backstory and lore)
  - **Traits** (Behavioral characteristics and personality)
  - **Speaking Style** (Tone, vocabulary, speech mannerisms)
  - **Greeting** (Opening message displayed when a chat starts or resets)
  - *Note:* Whether Description, Persona, Background, Traits, Speaking Style, and Greeting are strictly required or allow blank values during creation is `TBD` (confirm whether only Name is mandatory).
- **Main Workflow:**
  1. User fills out the character fields and optionally picks a profile photo.
  2. User taps **Save**.
  3. App validates inputs and persists the character locally.
  4. App returns to the Home screen showing the newly created character.
- **Validation Rules:**
  - Character Name must not be empty or whitespace-only.
- **Error Handling:**
  - Highlight missing required fields inline before saving.
  - Display an error message if image selection or local storage write fails.
- **Priority:** High

#### FR-003: Edit Character
- **Description:** Allows the user to modify any attribute of an existing AI character.
- **Objective:** Let the user refine character behavior, appearance, or greetings at any time.
- **User Roles:** Personal User.
- **Preconditions:** At least one character exists.
- **Main Workflow:**
  1. User triggers **Edit** for a selected character.
  2. Form opens pre-populated with the character's current attributes and profile photo.
  3. User updates one or more fields and taps **Save**.
  4. App validates inputs, updates local storage, and reflects changes in the character list and future chat API prompts.
- **Validation Rules:** Same as `FR-002`.
- **Business Rules:** Editing a character does not erase its existing chat history. Updating the Greeting applies to future chat resets (unless no messages beyond the initial greeting exist — `TBD`).
- **Priority:** High

#### FR-004: Delete Character
- **Description:** Allows the user to permanently remove a character from the device.
- **Objective:** Keep the character list clean and remove unwanted local data.
- **User Roles:** Personal User.
- **Preconditions:** At least one character exists.
- **Main Workflow:**
  1. User triggers **Delete** on a character.
  2. App displays a confirmation dialog warning that the character and its chat history will be permanently deleted.
  3. Upon confirmation, app deletes the character record, associated local photo reference/copy, and its local chat history.
  4. App updates the character list.
- **Business Rules:** Deletion is permanent on the local device and cannot be undone.
- **Priority:** High

---

### Module 3: User Persona Profile Management

#### FR-005: View and Edit User Persona Profile
- **Description:** Allows the user to maintain a single personal persona profile describing themselves to AI characters.
- **Objective:** Provide AI characters with consistent context about who the user is during conversations.
- **User Roles:** Personal User.
- **Preconditions:** None.
- **Input Requirements:**
  - **Name** (Display name / persona name used in chat context)
  - **Persona Context Description** (Single free-text field combining short profile, traits, background, and other personal context)
- **Main Workflow:**
  1. User opens the User Persona Profile screen from the Home screen (or navigation menu).
  2. App loads the current saved Name and Persona Context Description (or blank defaults if not yet set).
  3. User edits the fields and taps **Save**.
  4. App persists the updated profile locally.
- **Validation Rules:**
  - Both fields may be left blank before first setup (`TBD` whether Name becomes mandatory once edited).
- **Business Rules:** Only one user persona profile exists at any time; saving overwrites the previous profile and takes effect on all subsequent AI requests across all characters.
- **Priority:** High

---

### Module 4: AI Character Chat

#### FR-006: Single Persistent Chat Session & Greeting Initialization
- **Description:** Provides a dedicated, single continuous chat session per character stored locally on the device.
- **Objective:** Maintain seamless ongoing conversations without managing multiple threads.
- **User Roles:** Personal User.
- **Preconditions:** Character exists.
- **Main Workflow:**
  1. User taps a character from the Home screen to open the Chat screen.
  2. App loads the character's stored local conversation history.
  3. If the session has no messages (first open or post-reset) and the character has a non-empty **Greeting**, the app automatically inserts and displays the Greeting as the initial AI message.
- **Business Rules:** Each character has strictly one active chat session. Starting a new conversation requires resetting the existing session (`FR-009`).
- **Priority:** High

#### FR-007: Send Message and Stream AI Response via 9router
- **Description:** Sends the user's message along with character persona, user persona, and chat history to the configured 9router API and streams the AI's reply in real time.
- **Objective:** Deliver fast, in-character responses powered by the user's 9router combo provider.
- **User Roles:** Personal User.
- **Preconditions:**
  - 9router Base URL, API Key, and Model/Combo are configured (`FR-010`).
  - Device has network access to the Base URL.
- **Main Workflow:**
  1. User types a message and taps **Send**.
  2. App appends the user message to the local chat history and clears the input field.
  3. App builds the prompt payload containing:
     - System/persona instructions assembled from the character's Name, Description, Persona, Background, Traits, and Speaking Style.
     - User persona context assembled from the User Persona Profile (Name and Persona Context Description, if set).
     - Conversation message history in chronological order.
  4. App sends the streaming request to the configured 9router endpoint using the saved API Key and Model/Combo.
  5. App displays a placeholder AI bubble and updates text incrementally in real time as stream chunks arrive.
  6. Once streaming completes, app persists the full AI message locally.
- **Validation Rules:**
  - Empty or whitespace-only user messages cannot be sent.
  - Sending is disabled while a response is actively streaming (or a stop-generation action may be provided — `TBD`).
- **Error Handling:**
  - If 9router settings are incomplete, notify the user and provide a direct action to open Settings.
  - If the request fails (network error, timeout, HTTP 4xx/5xx), show an error indicator/message with a **Retry** action without duplicating the user message.
- **Priority:** High

#### FR-008: Regenerate Last AI Response
- **Description:** Allows the user to request a fresh AI reply for the latest conversation turn.
- **Objective:** Let the user iterate on AI responses when a reply is unsatisfactory or off-character.
- **User Roles:** Personal User.
- **Preconditions:**
  - At least one user message or regenerable AI turn exists in the current chat session (`TBD` whether the initial Greeting itself can be regenerated if no user message has been sent yet).
  - No stream is currently in progress.
- **Main Workflow:**
  1. User triggers **Regenerate** on the latest AI message.
  2. App removes or marks the previous latest AI message for replacement.
  3. App re-sends the updated prompt context (including any recent character or user profile edits) to 9router.
  4. App streams the new AI reply and saves it as the latest message upon completion.
- **Error Handling:** If regeneration fails, inform the user and allow retrying (preserving the user's previous message so context is not lost).
- **Priority:** High

#### FR-009: Reset / Clear Chat Session
- **Description:** Clears all messages in the current character's chat session so the user can restart from the beginning.
- **Objective:** Provide a clean way to restart conversations given the single-session-per-character rule.
- **User Roles:** Personal User.
- **Preconditions:** User is inside a character's chat screen.
- **Main Workflow:**
  1. User selects **Reset / Clear Chat** from the chat screen actions.
  2. App displays a confirmation dialog warning that the current conversation history will be cleared.
  3. Upon confirmation, app deletes all stored messages for that character.
  4. If the character has a Greeting configured, the app immediately displays the Greeting as the fresh starting message.
- **Business Rules:** Resetting chat affects only the selected character and does not alter character attributes or the user's persona profile.
- **Priority:** High

---

### Module 5: 9router API Configuration

#### FR-010: Configure 9router Settings
- **Description:** Provides a Settings screen where the user can enter, view/mask, and update 9router connection details.
- **Objective:** Allow flexible configuration of the AI provider endpoint, credentials, and model/combo without editing code or rebuilding the app.
- **User Roles:** Personal User.
- **Preconditions:** User navigates to Settings.
- **Input Requirements:**
  - **Base URL** (Valid HTTP/HTTPS endpoint URL)
  - **API Key** (Secret string, masked by default with optional reveal toggle)
  - **Model / Combo** (Model or combo identifier string supported by the user's 9router instance)
- **Main Workflow:**
  1. User opens Settings.
  2. App loads previously saved Base URL, API Key (masked), and Model/Combo.
  3. User updates fields and taps **Save**.
  4. App validates the inputs and stores them locally (API Key stored using secure local storage).
- **Validation Rules:**
  - Base URL must be a valid URL format (`http://` or `https://`).
  - API Key and Model/Combo must be non-empty when saving an active configuration.
- **Error Handling:** Display clear inline validation errors if URL format is invalid or required fields are blank.
- **Priority:** High

---

## 8. Business Rules

1. **BR-001 (No Authentication):** The application must never require login, sign-up, email verification, or external account binding to launch or use any feature.
2. **BR-002 (Single Personal User & Single Profile):** The application supports a single device owner and exactly one editable User Persona Profile.
3. **BR-003 (Single Chat Session per Character):** Each AI character has at most one active conversation session at any time. Starting a fresh conversation requires executing Reset / Clear Chat (`FR-009`).
4. **BR-004 (Greeting Initialization):** Whenever a character's chat session is empty (newly opened or immediately after Reset), the character's Greeting (if non-empty) must appear as the opening message.
5. **BR-005 (Persona Prompt Injection):** Every chat and regenerate request sent to 9router must include both the target character's persona attributes (Name, Description, Persona, Background, Traits, Speaking Style) and the active User Persona Profile (Name and Persona Context Description, when provided).
6. **BR-006 (Destructive Action Confirmation):** Deleting a character (`FR-004`) and resetting a chat session (`FR-009`) must require explicit user confirmation before erasing local data.
7. **BR-007 (Local-First Data Ownership):** All characters, profile information, and chat logs remain exclusively on the local Android device and are never uploaded to any central app server; only active prompt/context payloads are sent to the user-configured 9router Base URL.

---

## 9. Non-Functional Requirements

### Security & Privacy
- **NFR-001 (Secure API Key Storage):** The 9router API Key must be stored using Android secure encrypted storage mechanisms (e.g., Android Keystore-backed storage) rather than plain unencrypted preferences, and must be masked in UI inputs by default.
- **NFR-002 (Zero Third-Party Telemetry):** The application must not include third-party analytics, crash-tracking uploads of user chat content, or advertising SDKs.
- **NFR-003 (Transport Security):** Communication with remote 9router endpoints should use HTTPS by default (HTTP allowed only if the user explicitly configures a local/LAN 9router URL).

### Reliability
- **NFR-004 (Local Data Persistence):** Created characters, User Persona Profile data, chat histories, and 9router settings must survive app restarts and device reboots.
- **NFR-005 (Graceful Network & API Failure Handling):** Failed 9router requests, timeouts, or malformed stream responses must never crash the app or corrupt existing chat history.

### Usability
- **NFR-006 (Immediate Onboarding-Free Access):** Opening the app must land directly on the Character List screen with intuitive access to create characters, chat, edit profile, and configure 9router.
- **NFR-007 (Responsive Streaming Feedback):** Chat UI must smoothly render incoming streamed text chunks and display clear loading/streaming states.

### Compatibility
- **NFR-008 (Android Target Compatibility):** The application must run on Android smartphones via Flutter (minimum supported Android SDK / API level: `TBD`).

### Maintainability
- **NFR-009 (Configurable Provider Decoupling):** Changing the 9router Base URL, API Key, or Model/Combo must work dynamically from the Settings screen without requiring code modifications.

*Note: Quantitative performance SLAs (such as response latency targets) are not imposed because response speed depends directly on the user's chosen 9router provider and network conditions.*

---

## 10. UI/UX Requirements

### Target Platforms
- Android mobile devices (portrait orientation primary; tablet/landscape responsiveness `TBD`).

### Navigation Structure
Simple, flat navigation centered around the Character List:
1. **Home (Character List)** — Launch screen
   - Action to **Create Character**
   - Tap character card/item → **Chat Screen**
   - Item menu/action → **Edit Character** or **Delete Character**
   - Top bar / drawer / navigation actions → **User Persona Profile** and **9router Settings**
2. **Character Form Screen** (Create / Edit modes)
3. **Chat Screen** (with top actions for **Regenerate** / **Reset Chat** and character info/edit access)
4. **User Persona Profile Screen**
5. **9router Settings Screen**

### Required Screens and Pages
- **Character List Screen:** List/grid of characters (avatar, name, short description), empty state view, create button, and quick access to Profile & Settings.
- **Create / Edit Character Screen:** Scrollable form with Profile Photo picker and text inputs for Name, Description, Persona, Background, Traits, Speaking Style, and Greeting.
- **Chat Screen:** Header with character avatar & name, scrollable message list distinguishing user vs. character bubbles, real-time streaming message view, message input bar with send button, and controls for **Regenerate** and **Reset / Clear Chat**.
- **User Persona Profile Screen:** Simple form with Name and a multi-line Persona Context Description field.
- **9router Settings Screen:** Form with Base URL input, masked API Key input (with visibility toggle), Model/Combo input, and Save action.

### Design Direction
- Clean, minimal, distraction-free mobile chat interface prioritizing readability of long character descriptions and streaming conversations.
- Visual theme (Light/Dark default) and exact branding/color palette: `TBD`.

### Interaction Requirements
- Clear visual distinction between user messages and AI character messages.
- Visual indicator while awaiting initial stream bytes and while streaming is active.
- Confirmation dialogs before deleting a character or resetting chat history.

---

## 11. Data Requirements

### Required Data Entities
1. **Character**
2. **ChatMessage** (associated with one Character's single session)
3. **UserProfile** (single record)
4. **RouterSettings** (single configuration record)

### Data Attributes

#### Character
| Attribute | Type / Format | Required | Notes |
| :--- | :--- | :--- | :--- |
| `id` | Unique Identifier | Yes | System-generated |
| `name` | Text | Yes | Character display name |
| `avatarPath` | Local Image Path / URI | No | Selected from device gallery; local app copy recommended |
| `description` | Text | `TBD` | Short summary of character |
| `persona` | Text | `TBD` | Role and core identity instructions |
| `background` | Text | `TBD` | Character backstory |
| `traits` | Text | `TBD` | Personality traits |
| `speakingStyle` | Text | `TBD` | Tone and speech patterns |
| `greeting` | Text | No | Opening message when chat starts or resets |
| `createdAt` | Timestamp | Yes | System-generated |
| `updatedAt` | Timestamp | Yes | Updated on edit |

#### ChatMessage
| Attribute | Type / Format | Required | Notes |
| :--- | :--- | :--- | :--- |
| `id` | Unique Identifier | Yes | System-generated |
| `characterId` | Reference to Character | Yes | Links message to character's single session |
| `role` | Enum (`user` \| `assistant`) | Yes | Identifies sender |
| `content` | Text | Yes | Message body |
| `createdAt` | Timestamp | Yes | Ordering within session |

#### UserProfile
| Attribute | Type / Format | Required | Notes |
| :--- | :--- | :--- | :--- |
| `name` | Text | No | User's persona name |
| `personaContext` | Text | No | Unified description (profile, traits, background, etc.) |
| `updatedAt` | Timestamp | Yes | Last updated timestamp |

#### RouterSettings
| Attribute | Type / Format | Required | Notes |
| :--- | :--- | :--- | :--- |
| `baseUrl` | URL String | Yes (for chat) | 9router API base endpoint |
| `apiKey` | Secret String | Yes (for chat) | Stored in encrypted secure storage |
| `modelCombo` | String | Yes (for chat) | Target model or combo identifier in 9router |

### Data Relationships
- **Character 1 — N ChatMessage:** Each character owns zero or more ordered messages forming its single conversation session.
- **UserProfile (Singleton):** One global local profile applied across all character chat sessions.
- **RouterSettings (Singleton):** One global local API configuration used for all AI requests.

### Data Lifecycle
- **Creation & Updates:** Stored immediately on local device storage upon save or message completion.
- **Reset Chat:** Deletes all `ChatMessage` records for the target `Character` and re-inserts the `greeting` (if present).
- **Delete Character:** Deletes the `Character` record, its local copied avatar image (if stored internally), and all associated `ChatMessage` records.

### Data Access Rules
- Only the local application on the user's Android device accesses stored entities. No remote sync or external read access exists.

---

## 12. Acceptance Criteria

1. **AC-01 (No-Auth Launch):** Launching the app opens directly to the Character List screen without showing any login, registration, or account prompt.
2. **AC-02 (Character CRUD):** The user can create a character with Name, Profile Photo, Description, Persona, Background, Traits, Speaking Style, and Greeting; view it on the Home list; edit any field and see changes persisted; and delete it after confirming, which also removes its chat history.
3. **AC-03 (User Persona Profile):** The user can save and update their single Name and Persona Context Description, and the saved profile persists across app restarts and is included in subsequent AI chat prompts.
4. **AC-04 (Single Chat & Greeting):** Opening a new or freshly reset character displays its Greeting message (if configured), maintains one continuous conversation history per character across app restarts, and clears back to the Greeting upon confirmed Reset / Clear Chat.
5. **AC-05 (Streaming Chat):** Sending a message with valid 9router settings transmits the character attributes, user persona context, and chat history to the configured 9router endpoint and renders the AI reply incrementally in real time.
6. **AC-06 (Regenerate):** Triggering Regenerate replaces the latest AI reply with a newly streamed response from 9router for the same conversation turn.
7. **AC-07 (9router Settings & Error Handling):** The user can configure and persist Base URL, API Key (masked), and Model/Combo in Settings; missing settings or failed API calls present clear user-facing messages without crashing or losing user data.

---

## 13. Dependencies and Integrations

| Dependency / Integration | Purpose | Notes |
| :--- | :--- | :--- |
| **9router API** | Combo LLM provider gateway | User-supplied Base URL, API Key, and Model/Combo; exact endpoint path and streaming protocol (e.g., OpenAI-compatible `/chat/completions` SSE) to be confirmed against user's 9router setup (`TBD`). |
| **Android OS & Flutter Framework** | Target mobile runtime and UI framework | Requires device storage, secure credential storage, gallery/photo picker permission, and network access. |

---

## 14. Risks and Considerations

- **API Key Exposure on Device:** Storing an API key client-side carries inherent risk if the device is compromised; mitigated for personal use via Android Keystore-backed encrypted local storage and zero third-party data sharing.
- **Context Window Overflow:** Long single-session chat histories combined with detailed character and user personas may exceed the active model/combo's token context limit on 9router. Handling strategy (e.g., sliding window of recent messages or error display) is `TBD`.
- **9router Protocol Compatibility:** Different combo providers behind 9router may vary in streaming behavior or error formats; prompt formatting and SSE chunk parsing must handle variations gracefully.
- **Unrecoverable Local Deletion:** Because there is no cloud backup in the initial release, deleting a character or uninstalling the app permanently erases local characters and chat histories.

---

## 15. Future Considerations

The following capabilities were explicitly excluded or deferred from the initial simple release and may be considered in future versions:
- Export and import (local JSON/ZIP backup) for characters, user profile, and chat histories.
- Multiple chat sessions/threads per character.
- Character search, sorting, or tagging.
- Light/Dark theme customization and UI personalization.
- Stop-generation button during active streaming and message-level editing/deletion.
- Context-window management controls (e.g., max history message limit or token budgeting).

---

## 16. Glossary

| Term | Definition |
| :--- | :--- |
| **9router** | The AI API routing/combo provider configured by the user to supply LLM responses across one or more underlying models/providers. |
| **Model / Combo** | The target model or multi-provider routing configuration identifier specified in 9router Settings. |
| **Character Persona** | The combined set of attributes (Description, Persona, Background, Traits, Speaking Style) that instructs the AI on how to roleplay and respond. |
| **User Persona Profile** | The user's single editable personal identity (Name and Persona Context Description) passed to the AI so characters understand who they are conversing with. |
| **Greeting** | The pre-configured opening message displayed automatically by an AI character when starting a new chat or after resetting a conversation. |
| **Streaming** | Rendering the AI's text response incrementally as tokens/chunks arrive from the API rather than waiting for the complete response. |
| **Regenerate** | Requesting a new AI response for the most recent conversation turn, replacing the previous last AI message. |
