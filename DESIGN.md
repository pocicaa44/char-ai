# DESIGN.md — `char_ai` Neobrutalism UI/UX Design System

> **Scope:** Complete, implementation-ready Neobrutalism UI/UX specification for **`char_ai`** (Flutter Android AI Character Chat app built with `package:material_ui/material_ui.dart`, Riverpod, and Drift).
> **Design Goal:** Transform raw Neobrutalism—flat solid fills, crisp ink borders, zero-blur offset shadows, and bold typography—into a **tactile, high-legibility, mobile-first** experience built for long-form AI character roleplay, streaming chat, and bilingual (`EN` / `ID`) Android ergonomics.

---

## 1. Design Philosophy & Core Directives

Neobrutalism in `char_ai` is **structured playfulness with zero visual mush**. Every surface looks physically stamped onto paper (Light Mode) or dark matte stock (Dark Mode): distinct ink outlines, hard directional drop shadows, and saturated accent blocks communicate hierarchy without blurs or gradients.

### Non-Negotiable Directives
1. **NO Gradients:** Never use linear, radial, or sweep gradients anywhere in UI chrome, buttons, cards, or chat bubbles.
2. **NO Blurred Shadows:** `blurRadius` must always be `0.0` (and `elevation: 0` on Material widgets where custom `BoxShadow` is applied).
3. **NO Glassmorphism or Translucent Chrome:** Never use `BackdropFilter` or low-opacity muddy fills (avoid `.withValues(alpha: 0.45)` container backgrounds). Every card, banner, and bubble uses a solid, opaque fill.
4. **ALWAYS Separate Layers with Ink + Hard Offset:** Interactive elements, cards, banners, and overlays must use explicit solid borders (`1.5–2.5 dp`) paired with hard offset shadows (`2–6 dp` down-right) where elevation matters.
5. **ALWAYS Pair Pastel/Vibrant Fills with High-Contrast Ink:** Saturated and pastel brand colors (`#FFD700`, `#89CFF0`, `#FF9BDE`, `#90EE90`, `#FF7F50`, `#FF6961`) **always** take `#000000` ink for text and icons in both Light and Dark themes.
6. **Touch-First Physics (No Hover Assumptions):** Mobile Android has no `:hover` cursor. Tactile feedback relies on **press-down displacement** (translating the widget into its shadow on tap-down) + subtle `HapticFeedback`, plus clear focus, disabled, loading, and error states.

---

## 2. Audit of Original Draft (`v0.1` -> `v1.0` Resolutions)

The initial `DESIGN.md` draft served as a generic web-CSS moodboard and had six critical blockers for production Flutter use. This specification resolves all of them:

| Gap in Original `DESIGN.md` | Resolution in This Specification |
| :--- | :--- |
| **Web-only CSS (`box-shadow`, `:hover`, Grid)** | Translated to Flutter `material_ui` (`BoxDecoration`, `BoxShadow(blurRadius: 0)`, `ThemeExtension`, `GestureDetector` press physics). |
| **No Dark Mode (`#000` borders disappear on dark UI)** | Added **Graphite Ink** Dark Theme (`#24262E` slate canvas, `#363A46` lifted cards, pure `#000000` borders & hard shadows, dark-tuned low-glare accents with `#000000` ink). |
| **Contradictory Radius Rules (`0/8/999` vs `12px`)** | Unified into a strict 4-token radius scale (`0`, `6`, `10`, `999` dp). |
| **Inconsistent Border & Shadow Sizes (`2/3/4px`, `2/4/6/8px`)** | Calibrated for 360–412 dp Android viewports: `1.5 / 2.0 / 2.5 dp` borders and `2 / 4 / 6 dp` hard shadows. |
| **Color Accessibility & Semantic Ambiguity** | Mapped every hex token to explicit semantic roles (`Primary`, `Secondary`, `Creative`, `Success`, `Warning`, `Danger`) with verified `>= 4.5:1` WCAG AA/AAA ink pairings and a 10-color `CharacterAvatar` palette. |
| **Missing `char_ai` Screens & Mobile Flows** | Added full specs for all 5 screens (`CharacterListScreen`, `CharacterEditorScreen`, `ChatScreen`, `UserProfileScreen`, `SettingsScreen`), SSE streaming states, banners, dialogs, bottom sheets, and sticky action bars. |

---

## 3. Color System (Light & Dark Modes)

### 3.1 Surface, Ink & Border Tokens

| Token | Light Mode ("Warm Paper") | Dark Mode ("Graphite Ink") | Usage |
| :--- | :--- | :--- | :--- |
| `bgCanvas` | `#F4F4F0` | `#24262E` | `Scaffold` background, chat scroll canvas (elevated slate so `#000000` shadows stay crisp) |
| `bgSurface` | `#FFFFFF` | `#363A46` | Cards, inputs, assistant bubbles, dialogs, sheets (clearly lifted above `bgCanvas`) |
| `bgSurfaceAlt` | `#EAEAE2` | `#2C2F39` | System message pills, secondary containers, unselected segmented controls |
| `bgAppBar` | `#FFFFFF` | `#2C2F39` | Top `AppBar` and sticky bottom action bars (anchors `#000000` `2.5 dp` rules & boxed icons) |
| `inkPrimary` | `#0D0D0D` | `#F4F4F0` | Primary body copy, headings, input text (`10.3:1+` contrast on dark surfaces) |
| `inkMuted` | `#4A4A45` | `#C2C5D0` | Previews, helper text, timestamps, `*italic*` roleplay action text (`6.4:1+` contrast on dark surfaces) |
| `inkBorder` | `#000000` | `#000000` | **Always pure black `#000000`** across Light and Dark modes for authentic Neobrutalist ink outlines |
| `inkShadow` | `#000000` | `#000000` | **Always pure black `#000000`** zero-blur hard offset drop shadow |
| `disabledBg` | `#DCDCD3` | `#2A2D36` | Disabled buttons and read-only inputs (recessed flat) |
| `disabledInk` | `#7A7A72` | `#9397A8` | Disabled labels and icons |
| `disabledBorder` | `#8C8C82` | `#121318` | Subtle muted dark outline for disabled controls |
| `errorText` | `#C62828` | `#FF8A84` | Inline form validation messages (`>= 6.0:1` contrast on canvas) |

### 3.2 Semantic & Accent Palette (Light & Dark-Tuned Solids)

All accent colors are opaque solids. In Dark Mode, accents are slightly softened (~8–12%) to eliminate night-time eye glare on OLED/LCD screens while staying vibrant. **Text, icons, borders, and hard shadows on every accent fill MUST use `#000000` in both Light and Dark modes.**

| Token | Light Hex | Dark Hex | `onAccentInk` | Min Contrast | Primary Usage in `char_ai` |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `accentYellow` | `#FFD700` | `#F5CC36` | `#000000` | `13.2:1` | Primary CTAs (`Save`, `Create Character`, `New Character` FAB), User chat bubble, Active segmented tab |
| `accentBlue` | `#89CFF0` | `#74BCE0` | `#000000` | `9.8:1` | Secondary buttons, Info callouts (`User Persona`), Language badges (`EN`/`ID`) |
| `accentPink` | `#FF9BDE` | `#F08CCB` | `#000000` | `9.2:1` | Creative highlights, Character persona section accents, Avatar picker badge, Token compression hint |
| `accentGreen` | `#90EE90` | `#7CD986` | `#000000` | `11.4:1` | Success snackbars, Encrypted storage notice, Streaming `Typing...` status badge |
| `accentCoral` | `#FF7F50` | `#F07850` | `#000000` | `7.2:1` | Warning / Action-needed banners (`_ApiSetupBanner` when API settings aren't configured) |
| `dangerRed` | `#FF6961` | `#F0645C` | `#000000` | `6.0:1` | Destructive actions (`Delete`, `Clear API Key`), Stop Generating button, `_ChatErrorBanner`, error borders |

### 3.3 Dark Mode Contrast Rule ("Graphite Ink" Tonal Lift)
Pure `#000000` borders and `#000000` hard shadows vanish on pitch-black (`#000000`–`#16161A`) backgrounds, while inverting borders to bright white (`#F4F4F0`) turns Neobrutalism into harsh wireframe boxes. **Graphite Ink** solves both by keeping `#000000` as the deepest ink layer and stepping neutral surfaces upward in cool slate:

- **Layer 0 (Ink, Borders & Hard Shadows):** `#000000` — unchanged from Light Mode.
- **Layer 1 (Scaffold Canvas):** `#24262E` — dark enough for comfortable night viewing, lifted enough that `(4, 4)` and `(6, 6)` `#000000` shadows remain unmistakably chunky.
- **Layer 2 (Chrome & Recessed Surfaces):** `#2C2F39` (`bgAppBar`, `bgSurfaceAlt`) — anchors `2.5 dp #000000` top/bottom structural dividers and frames boxed icon buttons.
- **Layer 3 (Interactive Cards, Inputs, Assistant Bubbles & Modals):** `#363A46` (`bgSurface`) — clean tonal lift above `#24262E` so every card pops with its `2.0–2.5 dp #000000` outline and `#000000` stamp shadow.
- **Layer 4 (Accent Solids):** Dark-tuned vibrant fills (`#F5CC36`, `#74BCE0`, `#F08CCB`, `#7CD986`, `#F07850`, `#F0645C`) with `#000000` ink, `#000000` border, and `#000000` shadow.
- **Readable Neutrals:** `#F4F4F0` primary ink (`10.3:1` on `#363A46`) and `#C2C5D0` muted ink (`6.4:1` on `#363A46`) guarantee effortless long-form chat reading.

### 3.4 `CharacterAvatar` Brutalist Palette (10 Deterministic Swatches)
Replaces soft Material seed colors in `lib/features/characters/presentation/widgets/character_avatar.dart` so fallback initials match Neobrutalism and guarantee readable `#000000` initials:

| Index | Name | Hex | Initials Ink |
| :--- | :--- | :--- | :--- |
| `0` | Electric Gold | `#FFD700` | `#000000` |
| `1` | Sky Cyan | `#89CFF0` | `#000000` |
| `2` | Bubblegum Pink | `#FF9BDE` | `#000000` |
| `3` | Mint Punch | `#90EE90` | `#000000` |
| `4` | Tangerine | `#FF9F68` | `#000000` |
| `5` | Lavender Pop | `#C5A3FF` | `#000000` |
| `6` | Lime Acid | `#C8F560` | `#000000` |
| `7` | Coral Red | `#FF7A70` | `#000000` |
| `8` | Aqua Mint | `#7CE8D8` | `#000000` |
| `9` | Buttercream | `#FFE875` | `#000000` |

> Every swatch achieves **>= 7.5:1** contrast with `#000000` initials and removes the need for dark-mode alpha-blending hacks.

---

## 4. Typography & Bilingual Chat Legibility

### 4.1 Font Families
- **Display & UI Headings:** `Space Grotesk` (fallback: `Roboto` / system sans with `FontWeight.w800`).
- **Body & Long-Form Chat:** `Inter` or `Lexend` (fallback: system sans — optimized for 15–30 minute roleplay reading sessions on Android).
- **Technical / Prompt Macros:** `JetBrains Mono` / `monospace` for Base URLs, Model IDs, Masked API Keys, and `{{char}}` / `{{user}}` / `<START>` examples.

> **Bundle Note:** Until custom `.ttf` font assets are added to `pubspec.yaml`, apply the exact weights, letter-spacing, and line heights below to the default platform sans-serif (`Roboto` on Android) and `monospace`.

### 4.2 Type Scale (Flutter `TextStyle` Tokens)

| Role | Size (`sp`) | Weight | Line Height | Letter Spacing | Usage |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `displayTitle` | `26` | `w800` | `1.15` | `-0.6` | Empty state headlines, hero headings |
| `appBarTitle` | `20` | `w800` | `1.20` | `-0.4` | Screen `AppBar` titles (`char ai`, `Settings`) |
| `sectionHeader` | `12` | `w800` | `1.25` | `+0.8` | Uppercase form section headers (`IDENTITY`, `PERSONA`, `OPENING`) |
| `cardTitle` | `17` | `w700` | `1.25` | `-0.2` | Character card names, dialog titles, banner titles |
| `bodyChat` | `15.5` | `w500` | `1.45` | `0.0` | User & assistant message bubble text |
| `bodyDefault` | `14.5` | `w500` | `1.42` | `0.0` | Form inputs, character previews, descriptions |
| `buttonLabel` | `14.5` | `w800` | `1.15` | `+0.2` | Buttons, FAB label, segmented tabs |
| `captionMeta` | `12` | `w600` | `1.35` | `+0.1` | Helper text, streaming status (`Thinking...`), character name tag above bubble |
| `microBadge` | `10.5` | `w800` | `1.10` | `+0.4` | Language chips (`EN`, `ID`, `AUTO`), uppercase tags |
| `monoField` | `13.5` | `w600` | `1.40` | `0.0` | Base URL, Model ID, Example Dialogue `<START>` |

### 4.3 Roleplay Markdown & Bilingual Rules
- **Roleplay Inline Formatting (`MessageBubble`):**
  - Normal dialogue: `bodyChat` (`w500`, `inkPrimary` / `onAccentInk`).
  - `*italic actions/narration*`: `FontStyle.italic`, `w500`, `inkMuted` on neutral assistant bubbles, or `#2B2600` (dark warm ink, >10:1 contrast) inside `#FFD700` user bubbles.
  - `**bold emphasis**`: `FontWeight.w800` (extra punchy so bold stands out clearly against `w500` body).
- **Bilingual (`EN` / `ID`) Text Resilience:**
  - Indonesian labels are often 15–25% longer than English (e.g., `"Buat Karakter"`, `"Pengaturan 9router"`).
  - Never fix button widths. Use `Flexible` / `Expanded` inside `Row`, `Wrap` for multi-button action rows, and `maxLines: 1` + `TextOverflow.ellipsis` only on single-line titles/badges.
  - Respect system accessibility font scaling (`1.0x` to `1.35x`) without clipping inside fixed-height boxes.

---

## 5. Geometry, Borders & Hard-Shadow Tokens ("The Brutal Physics")

### 5.1 Unified Border Radius Scale
No arbitrary `12px`/`14px`/`16px`/`18px` mixing. Use only these 4 values:

| Token | Value (`dp`) | Usage |
| :--- | :--- | :--- |
| `rSharp` | `0` | Top/bottom full-width structural bars (`AppBar` bottom rule, sticky bottom save bar, chat composer dock, `_ChatErrorBanner`) |
| `rTag` | `6` | Micro-badges (`EN` / `ID` / `AUTO`), inline status chips, square typing dots |
| `rBrutal` | `10` | **Default everywhere:** Cards, inputs, dropdowns, buttons, dialogs, bottom sheets (`topLeft`/`topRight: 16`), snackbars, setup banner, chat bubbles (with `2 dp` sharp corner on speaker tail) |
| `rPill` | `999` | Circular `CharacterAvatar`, Extended FAB, `SegmentedButton` pill track, `System` chat notice pill |

### 5.2 Calibrated Mobile Stroke Widths
On a 360–412 dp phone screen, `3–4px` desktop borders feel bloated on nested components. Use:

| Token | Width (`dp`) | Usage |
| :--- | :--- | :--- |
| `bMicro` | `1.5` | Micro language badges, system message pill |
| `bStandard` | `2.0` | Cards, buttons, inputs, chat bubbles, avatars, snackbars, setup banner |
| `bHeavy` | `2.5` | `AppBar` bottom divider, sticky bottom bar top divider, `AlertDialog`, `ModalBottomSheet`, focused `TextField`, FAB |

### 5.3 Hard-Shadow Offset Scale
Every shadow has **`blurRadius: 0.0`**, **`spreadRadius: 0.0`**, and **`color: shadowColor`**.

| Token | Offset (`dx, dy`) | Usage |
| :--- | :--- | :--- |
| `sNone` | `(0, 0)` | Pressed state (`active`), disabled controls, static flush bars (`AppBar`, composer dock) |
| `sSm` | `(2, 2)` | Avatars (`CharacterAvatar`), compact icon buttons, micro-tags |
| `sMd` | `(4, 4)` | Standard buttons, `CharacterCard`, callout cards, focused `TextField`, chat bubbles, `_ApiSetupBanner`, `SnackBar` |
| `sLg` | `(6, 6)` | Extended FAB, `AlertDialog`, empty-state hero container |

---

## 6. Interaction, Motion & Touch Ergonomics

### 6.1 Mobile State Matrix (No Hover Dependency)

| State | Visual Transform | Shadow | Border | Opacity |
| :--- | :--- | :--- | :--- | :--- |
| **Default** | `Offset(0, 0)` | `sMd` `(4, 4)` (or `sSm`/`sLg`) | `bStandard` (`2.0`) | `1.0` |
| **Pressed (Tap Down)** | `Translate(+dx, +dy)` matching shadow (`+4, +4` for `sMd`) | `sNone` `(0, 0)` | `bStandard` (`2.0`) | `1.0` |
| **Focused (Keyboard/IME)** | `Offset(0, 0)` | `sMd` `(4, 4)` | `bHeavy` (`2.5`) | `1.0` |
| **Disabled** | `Offset(+2, +2)` (flat/recessed) | `sNone` `(0, 0)` | `bStandard` (`2.0`, `disabledInk`) | `1.0` (never fade whole button with alpha!) |
| **Loading / Busy** | Locked at pressed `(0,0)` or default; inline square/thick spinner | `sSm` `(2, 2)` | `bStandard` | `1.0` |
| **Error (Validation)** | `Offset(0, 0)` | `sMd` `(4, 4)` with `dangerRed` shadow | `bHeavy` (`2.5`) `dangerRed` | `1.0` |

### 6.2 Tactile Motion & Haptics
- **Press Animation:** `AnimatedContainer` with `duration: Duration(milliseconds: 85)` and `curve: Curves.easeOutCubic`—snappy and mechanical, never floaty.
- **Reduced Motion:** Check `MediaQuery.disableAnimationsOf(context)`; when `true`, set press transition duration to `Duration.zero` and stop repeating typing/cursor animations (show static `...` / `▌`).
- **Haptic Feedback:**
  - `HapticFeedback.selectionClick()` on language toggle, avatar picker tap, and menu selection.
  - `HapticFeedback.lightImpact()` on primary button tap (`Send`, `Save`, `New Character`).
  - `HapticFeedback.mediumImpact()` on destructive confirmations (`Delete Character`, `Reset Chat`, `Stop Generating`, `Clear API Key`).

### 6.3 Touch Targets & Android Ergonomics
- **Minimum Hit Target:** `48 x 48 dp` on every `IconButton`, `PopupMenuButton`, `TextButton`, and `CharacterCard` menu trigger.
- **FAB Clearance:** List views with an Extended FAB (`CharacterListScreen`) keep `padding.bottom >= 96 dp` so the last card's `PopupMenuButton` is never covered.
- **Keyboard Avoidance:** Sticky `bottomNavigationBar` action bars (`CharacterEditorScreen`, `UserProfileScreen`, `SettingsScreen`) and `ChatScreen` composer use `SafeArea(top: false)` and remain anchored cleanly above system navigation gestures and the soft keyboard.

---

## 7. Component Specifications

### 7.1 Brutalist Buttons (`BrutalButton` / `FilledButton` & `OutlinedButton` Overrides)
- **Primary Button:** Fill `accentYellow` (`#FFD700`), Text/Icon `#000000` (`buttonLabel`), Border `2.0 dp` `inkBorder`, Radius `rBrutal` (`10`), Shadow `sMd` `(4, 4)`, Min height `48 dp`, Horizontal padding `20 dp`.
- **Secondary Button:** Fill `accentBlue` (`#89CFF0`) or `bgSurface`, Text/Icon `#000000` (or `inkPrimary` on `bgSurface`), Border `2.0 dp` `inkBorder`, Shadow `sMd` `(4, 4)`.
- **Danger / Destructive Button:** Fill `dangerRed` (`#FF6961`), Text/Icon `#000000`, Border `2.0 dp` `inkBorder`, Shadow `sMd` `(4, 4)`.
- **Compact Text Action (inside Banners):** Solid small pill/box with `1.5 dp` border and `sSm` `(2, 2)` shadow rather than borderless floating text—ensures unmistakable tap affordance.
- **Icon Button (AppBar / Composer):** `48 x 48 dp` tap area; visual inner box `40 x 40 dp` (`rBrutal` `10`), `2.0 dp` border, `sSm` `(2, 2)` shadow (`accentYellow` for Send, `dangerRed` for Stop, `bgSurface` for AppBar utility icons).
- **Extended FAB (`New Character`):** Fill `accentYellow`, Ink `#000000`, Border `2.5 dp`, Radius `rPill` (`999`), Shadow `sLg` `(6, 6)`.

### 7.2 Inputs, Textareas & Dropdowns
- **Container:** Fill `bgSurface` (`#FFFFFF` / `#363A46`), Border `2.0 dp` `inkBorder` (`#000000`), Radius `rBrutal` (`10`), Padding `14 dp` horizontal × `12 dp` vertical.
- **Focus State:** Upgrade border to `2.5 dp` `#000000` and expand hard shadow from `sSm` `(2, 2)` to `sMd` `(4, 4)` (`#000000`).
- **Error State:** Border `2.5 dp` `dangerRed`, error text rendered below in `captionMeta` (`w700`, `#C62828` in Light / `#FF8A84` in Dark for >= 6.0:1 text contrast on canvas).
- **Floating Label vs Top Label:** Prefer crisp **external bold field labels** or high-contrast `FloatingLabelBehavior.auto` with `bgSurface` fill behind the notched label so thick `2.0 dp` borders never collide with label text.
- **Obscured API Key Field:** Uses `monoField` font when visible, clear `visibility_outlined` / `visibility_off_outlined` `48 x 48 dp` suffix icon button.

### 7.3 Cards & Banners
- **Standard Card (`CharacterCard`):** Fill `bgSurface`, Border `2.0 dp` `inkBorder`, Radius `rBrutal` (`10`), Shadow `sMd` `(4, 4)`, Internal padding `14 dp`. Press-down animation on tap to open chat.
- **Callout / Info Card (`UserProfileScreen`, `SettingsScreen`):** Solid fill `accentBlue` (`#89CFF0`) with `#000000` ink, `2.0 dp` border, `sMd` `(4, 4)` shadow. **No alpha-diluted backgrounds.**
- **Warning Setup Banner (`_ApiSetupBanner`):** Solid `accentCoral` (`#FF7F50`) with `#000000` ink, `2.0 dp` border, `rBrutal` (`10`), `sMd` `(4, 4)` shadow, `key` icon + message + bold boxed `Settings` CTA button.
- **Error Banner (`_ChatErrorBanner`):** Full-width docked top strip (`rSharp` `0`), solid `dangerRed` (`#FF6961`) fill, `#000000` ink, `2.5 dp` bottom border `inkBorder`, `Retry` and `Open Settings` boxed mini-buttons + `Close` icon button.

### 7.4 Avatars (`CharacterAvatar`)
- **Shape:** Circle (`rPill`), `2.0 dp` solid `inkBorder` (`2.5 dp` for large `radius >= 36` hero avatars).
- **Shadow:** `sSm` `(2, 2)` hard shadow.
- **Initials:** `w800` uppercase, `#000000` ink on deterministic 10-color brutalist swatch (`Section 3.4`).
- **Edit Camera Badge (`CharacterEditorScreen`):** `32 x 32 dp` circle filled with `accentPink` (`#FF9BDE`), `#000000` camera icon, `2.0 dp` `inkBorder` outline, positioned at bottom-right `(-2, -2)`.

### 7.5 Chat Bubbles (`MessageBubble`)
- **User Bubble (Right-aligned):**
  - Fill: `accentYellow` (`#FFD700`), Text: `#000000`.
  - Border: `2.0 dp` solid `inkBorder`, Shadow: `sMd` `(4, 4)`.
  - Radius: `topLeft: 10, topRight: 10, bottomLeft: 10, bottomRight: 2` (signature brutalist speech tail).
- **Assistant Bubble (Left-aligned, paired with `32 dp` Avatar + `characterName` label):**
  - Fill: `bgSurface` (`#FFFFFF` / `#363A46`), Text: `inkPrimary`.
  - Border: `2.0 dp` solid `#000000`, Shadow: `sMd` `(4, 4)` `#000000`.
  - Radius: `topLeft: 2, topRight: 10, bottomLeft: 10, bottomRight: 10`.
- **System Bubble (Centered):**
  - Fill: `bgSurfaceAlt`, Text: `inkPrimary`, Border: `1.5 dp` `inkBorder`, Radius: `rPill` (`999`), Shadow: none (`sNone`).
- **Streaming Indicators (Brutalist Upgrade):**
  - `_TypingDotsIndicator`: **3 crisp `8 x 8 dp` squares** (`BorderRadius.circular(2)`) with `1.5 dp` `#000000` outline filled with `accentYellow` / `accentBlue` / `accentPink`, stepping in a snappy vertical bounce (`1100 ms`).
  - `_StreamingCursorIndicator`: Solid `8 x 16 dp` vertical block (`rSharp` `0`) in `accentYellow` (with `1.5 dp` `#000000` border on light surface, or `inkPrimary` fill), blinking every `550 ms`.

### 7.6 Navigation, Overlays & Feedback
- **Top `AppBar`:** Solid `bgAppBar`, `elevation: 0`, bottom border `2.5 dp` `inkBorder`. Action icons sit in crisp `40 x 40 dp` bordered boxes (`sSm` shadow) or clean high-contrast `24 dp` filled/bold icons inside `48 x 48 dp` touch targets.
- **Sticky Bottom Action Bar:** Solid `bgAppBar`, top border `2.5 dp` `inkBorder`, `16 dp` padding, `SafeArea(top: false)`, houses full-width Primary CTA button.
- **`SegmentedButton` (Settings Language Selector):** Container `bgSurface` with `2.0 dp` `inkBorder`, `rBrutal` (`10`), `sMd` `(4, 4)` shadow. Selected segment fills with `accentYellow` + `#000000` `w800` text + checkmark; unselected uses `bgSurface` + `inkPrimary`.
- **`AlertDialog` (Delete Character / Reset Chat):** Fill `bgSurface`, Border `2.5 dp` `inkBorder`, Radius `rBrutal` (`10`), Shadow `sLg` `(6, 6)`. Title `w800`, actions use full brutalist `OutlinedButton` (`Cancel`) + `dangerRed` `BrutalButton` (`Delete` / `Reset`).
- **`ModalBottomSheet` (Avatar Picker):** Top corners `16 dp`, bottom `0`, solid `bgSurface`, `2.5 dp` top/side `inkBorder`, custom `44 x 5 dp` solid `inkBorder` drag handle (not translucent grey), `ListTile` items separated by `1.5 dp` `inkBorder` dividers.
- **`PopupMenu`:** Fill `bgSurface`, `2.0 dp` `inkBorder`, Radius `rBrutal` (`10`), `sMd` `(4, 4)` shadow (`elevation: 0`), destructive `Delete` row in `dangerRed` / bold text.
- **`SnackBar`:** Floating (`margin: EdgeInsets.all(16)`), Radius `rBrutal` (`10`), `2.0 dp` `inkBorder`, `sMd` `(4, 4)` shadow. Normal/Success fill = `accentGreen` (`#90EE90`, `#000000` text); Error fill = `dangerRed` (`#FF6961`, `#000000` text).

---

## 8. Screen-by-Screen Blueprints (`char_ai`)

### 8.1 `CharacterListScreen` (Home)
```text
+------------------------------------------+
| char ai                    [👤]  [⚙️]    |  <- bgAppBar, 2.5dp bottom border
+==========================================+
| +--------------------------------------+ |
| | 🔑 Configure API URL...    [Settings]  | |  <- _ApiSetupBanner (accentCoral, 2dp #000, sMd)
| +--------------------------------------+ |
|                                          |
| +--------------------------------------+ |
| | (AB)  Aria Vance  [EN]          [⋮]  | |  <- CharacterCard (#FFF/#363A46, 2dp #000, sMd)
| |       Cyberpunk netrunner who...     | |
| +--------------------------------------+ |
|     12 dp vertical gap                   |
| +--------------------------------------+ |
| | (KR)  Kael Riven  [AUTO]        [⋮]  | |
| |       Tap to start conversation      | |
| +--------------------------------------+ |
|                                          |
|                  +---------------------+ |
|                  | + New Character     | |  <- Extended FAB (#FFD700, 2.5dp, sLg)
|                  +---------------------+ |
+------------------------------------------+
```
- **Empty State:** Centered `88 x 88 dp` circle (`accentPink`, `2.5 dp` border, `sLg` `(6, 6)` shadow, `Icons.forum_rounded`), bold `displayTitle`, concise subtitle (`inkMuted`), and Primary Yellow CTA button (`Create Character`).
- **Error State:** `bgSurface` card with `dangerRed` top strip, error message, and `Retry` Secondary Blue button.

### 8.2 `CharacterEditorScreen` (Create / Edit)
- **Header:** `"Create Character"` / `"Edit Character"` (`appBarTitle`, `2.5 dp` bottom rule).
- **Avatar Hero Block:** Centered `84 dp` diameter `CharacterAvatar` (`2.5 dp` border, `sMd` shadow) + `accentPink` camera badge + live-updating preview name + `Choose Photo` (Secondary button) and optional `Remove` (Danger outline button).
- **Grouped Form Sections:**
  - Section headers (`IDENTITY`, `PERSONA`, `OPENING`) rendered as compact **pill/tag labels** or uppercase `sectionHeader` with a `2.0 dp` underline accent rule (`accentPink` / `accentBlue` / `accentYellow`) for clean chunking.
  - Multi-line fields (`Description`, `Personality`, `Scenario`, `Speaking Style`, `First Message`, `Example Dialogue`) use `14 dp` vertical gaps; `Example Dialogue` uses `monoField` font so `<START>` and `{{char}}:` dialogue formatting read clearly.
- **Sticky Bottom Bar:** Full-width Primary Yellow button (`Create Character` / `Save Changes`), switching to inline loading state while saving.

### 8.3 `ChatScreen` (Streaming Conversation)
```text
+------------------------------------------+
| [←] (AB) Aria Vance      [↻]     [⋮]     |  <- Avatar (36dp, 2dp border) + Status
|          Typing...                       |     Status badge: #90EE90 / #FFD700 pill
+==========================================+
| [! Connection timed out. [Retry][Sett.][x]| <- _ChatErrorBanner (optional, #FF6961)
+------------------------------------------+
|       +------------------------------+   |
|  (AB) | *Adjusts visor.* Ready?      |   |  <- Assistant (bgSurface, 2dp, sMd)
|       +------------------------------+   |
|                                          |
|           +--------------------------+   |
|           | Let's breach the vault.  |   |  <- User (#FFD700, 2dp, sMd, tail BR=2)
|           +--------------------------+   |
|                                          |
|  (AB) +------------------------------+   |
|       | [■] [■] [■]                  |   |  <- Streaming / awaiting first token
|       +------------------------------+   |
+==========================================+
| [ Message Aria Vance...          ] [➤/■] |  <- 2.5dp top border; Send (#FFD700) /
+------------------------------------------+     Stop (#FF6961) 48dp square-brutal btn
```
- **Empty Chat State:** Centered `72 dp` `CharacterAvatar`, bold character name, and prompt card (`Send a message to start...`).
- **Regenerate Button:** Disabled (`disabledBg` / `disabledInk`) while streaming or when no assistant message exists; enabled (`bgSurface` + `2.0 dp` border + `sSm` shadow) when `chatState.canRegenerate` is `true`.

### 8.4 `UserProfileScreen`
- **Top Callout Card:** Solid `accentBlue` (`#89CFF0`) card with `auto_awesome` icon explaining `{{user}}` macro replacement and prompt injection.
- **Fields:** `Name` (single-line) and `Persona Context` (`5–10` lines), `16 dp` spacing.
- **Sticky Bottom Bar:** Full-width Primary Yellow button (`Save Profile`).

### 8.5 `SettingsScreen`
- **Language Card:** `bgSurface` card (`2.0 dp` `#000000` border, `sMd` shadow) housing `SegmentedButton<AppLanguage>` (`English` | `Bahasa Indonesia`).
- **Theme Card:** `bgSurface` card (`2.0 dp` `#000000` border, `sMd` shadow) housing `SegmentedButton<AppThemePreference>` (`System` | `Light` | `Dark`) switching live between Warm Paper and Graphite Ink.
- **AI Token Compression Card:** `bgSurface` card (`2.0 dp` `#000000` border, `sMd` shadow) housing `SegmentedButton<TokenCompressionMode>` (`Off` | `Balanced` | `Max`) plus an `accentPink` mode hint box.
- **Encrypted Storage Notice Card:** Solid `accentGreen` card with `verified_user` icon + `#000000` text.
- **Universal API Fields:** `URL`, masked `API Key` (with `48 dp` visibility toggle), `Model` (`monoField`).
- **Secondary Utility Row (`Wrap`):** `Reset Defaults` (`bgSurface` Secondary button) and `Clear API Key` (`dangerRed` button).
- **Sticky Bottom Bar:** Full-width Primary Yellow button (`Save Settings`).

---

## 9. Flutter (`material_ui`) Implementation Blueprint

Use a `ThemeExtension<BrutalThemeTokens>` in `lib/app/app.dart` (or `lib/core/theme/brutal_theme.dart`) plus one reusable press-physics widget (`BrutalBox` / `BrutalButton`) so all 5 screens inherit the system without duplicating `BoxDecoration` boilerplate.

### 9.1 `BrutalThemeTokens` Skeleton
```dart
import 'package:material_ui/material_ui.dart';

@immutable
class BrutalThemeTokens extends ThemeExtension<BrutalThemeTokens> {
  const BrutalThemeTokens({
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgSurfaceAlt,
    required this.inkPrimary,
    required this.inkMuted,
    required this.inkBorder,
    required this.inkShadow,
    required this.accentYellow,
    required this.accentBlue,
    required this.accentPink,
    required this.accentGreen,
    required this.accentCoral,
    required this.dangerRed,
    required this.onAccentInk,
  });

  final Color bgCanvas;
  final Color bgSurface;
  final Color bgSurfaceAlt;
  final Color inkPrimary;
  final Color inkMuted;
  final Color inkBorder;
  final Color inkShadow;
  final Color accentYellow;
  final Color accentBlue;
  final Color accentPink;
  final Color accentGreen;
  final Color accentCoral;
  final Color dangerRed;
  final Color onAccentInk;

  static const light = BrutalThemeTokens(
    bgCanvas: Color(0xFFF4F4F0),
    bgSurface: Color(0xFFFFFFFF),
    bgSurfaceAlt: Color(0xFFEAEAE2),
    inkPrimary: Color(0xFF0D0D0D),
    inkMuted: Color(0xFF4A4A45),
    inkBorder: Color(0xFF000000),
    inkShadow: Color(0xFF000000),
    accentYellow: Color(0xFFFFD700),
    accentBlue: Color(0xFF89CFF0),
    accentPink: Color(0xFFFF9BDE),
    accentGreen: Color(0xFF90EE90),
    accentCoral: Color(0xFFFF7F50),
    dangerRed: Color(0xFFFF6961),
    onAccentInk: Color(0xFF000000),
  );

  static const dark = BrutalThemeTokens(
    bgCanvas: Color(0xFF24262E),
    bgSurface: Color(0xFF363A46),
    bgSurfaceAlt: Color(0xFF2C2F39),
    inkPrimary: Color(0xFFF4F4F0),
    inkMuted: Color(0xFFC2C5D0),
    inkBorder: Color(0xFF000000),
    inkShadow: Color(0xFF000000),
    accentYellow: Color(0xFFF5CC36),
    accentBlue: Color(0xFF74BCE0),
    accentPink: Color(0xFFF08CCB),
    accentGreen: Color(0xFF7CD986),
    accentCoral: Color(0xFFF07850),
    dangerRed: Color(0xFFF0645C),
    onAccentInk: Color(0xFF000000),
  );

  // Implement copyWith & lerp via Color.lerp(...)
  @override
  BrutalThemeTokens copyWith({Color? bgCanvas}) => this;

  @override
  BrutalThemeTokens lerp(covariant BrutalThemeTokens? other, double t) => this;
}
```

### 9.2 Reusable Press-Physics Container Pattern
```dart
// Tactile Neobrutalist press wrapper: shifts (+dx, +dy) into the shadow on tap-down.
AnimatedContainer(
  duration: MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 85),
  curve: Curves.easeOutCubic,
  transform: Matrix4.translationValues(
    isPressed ? shadowOffset.dx : 0,
    isPressed ? shadowOffset.dy : 0,
    0,
  ),
  decoration: BoxDecoration(
    color: fillColor,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: tokens.inkBorder, width: 2.0),
    boxShadow: isPressed || isDisabled
        ? const <BoxShadow>[]
        : <BoxShadow>[
            BoxShadow(
              color: tokens.inkShadow,
              offset: shadowOffset, // e.g., Offset(4, 4)
              blurRadius: 0,
              spreadRadius: 0,
            ),
          ],
  ),
  child: child,
);
```

### 9.3 `ThemeData` Integration Rules
- Keep `useMaterial3: true` with `scaffoldBackgroundColor: tokens.bgCanvas`, `dividerTheme` (`thickness: 2`, `color: tokens.inkBorder`), `snackBarTheme` (`elevation: 0`, `behavior: SnackBarBehavior.floating`), and `dialogTheme` (`elevation: 0`, `backgroundColor: tokens.bgSurface`, `shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: tokens.inkBorder, width: 2.5))`).
- **Preserve Widget Keys & Semantic Labels:** Existing widget tests rely on keys such as `create_character_fab`, `character_save_button`, `chat_input_field`, `chat_send_button`, `chat_stop_button`, `settings_language_selector`, and `settings_save_button`. Custom Neobrutalist wrapper widgets must forward `key`, `tooltip`, and `Semantics` cleanly.

---

## 10. Pre-Ship QA Checklist

- [ ] **Zero Blurs / Gradients:** Verify `blurRadius == 0` and `elevation == 0` on all Neobrutalist surfaces; zero `LinearGradient` / `RadialGradient`.
- [ ] **Light & Dark Verified:** Test every screen in both `Brightness.light` (`Warm Paper`) and `Brightness.dark` (`Graphite Ink`); confirm pure `#000000` borders/shadows stay crisp on `#24262E`/`#363A46` dark slate and `#000000` ink is enforced on all pastel/vibrant fills.
- [ ] **Touch & Keyboard Ergonomics:** Every clickable icon/button is `>= 48 x 48 dp`; sticky bottom bars and chat composer clear the Android gesture bar and soft keyboard.
- [ ] **Bilingual Overflow Check:** Switch to `Bahasa Indonesia` (`SettingsScreen`) and test at `1.3x` system font scale across all 5 screens without `RenderFlex` overflow.
- [ ] **Static & Test Verification:** Run `dart format`, `flutter analyze`, and `flutter test` after applying theme/widget updates.
