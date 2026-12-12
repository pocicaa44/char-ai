import 'package:flutter_test/flutter_test.dart';

import 'package:char_ai/core/constants/app_constants.dart';
import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/chat/data/prompt_builder.dart';
import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/memory/domain/memory_models.dart';
import 'package:char_ai/features/profile/domain/user_profile_model.dart';
import 'package:char_ai/features/settings/domain/token_compression_mode.dart';

void main() {
  const builder = PromptBuilder();
  final fixedTime = DateTime.utc(2026, 12, 10, 12, 0);

  CharacterModel makeCharacter({
    String id = 'char-1',
    String name = 'Aria',
    String description = '',
    String personality = '',
    String scenario = '',
    String speakingStyle = '',
    String firstMessage = '',
    String exampleDialogue = '',
    String language = AppConstants.defaultCharacterLanguage,
  }) {
    return CharacterModel(
      id: id,
      name: name,
      description: description,
      personality: personality,
      scenario: scenario,
      speakingStyle: speakingStyle,
      firstMessage: firstMessage,
      exampleDialogue: exampleDialogue,
      language: language,
      createdAt: fixedTime,
      updatedAt: fixedTime,
    );
  }

  ChatMessageModel makeMessage({
    required String id,
    required ChatRole role,
    required String content,
    required int sequence,
  }) {
    return ChatMessageModel(
      id: id,
      chatId: 'chat-1',
      role: role,
      content: content,
      createdAt: fixedTime.add(Duration(seconds: sequence)),
      sequence: sequence,
    );
  }

  group('PromptBuilder.replaceMacros', () {
    test('replaces {{char}} and {{user}} case-insensitively', () {
      const template =
          '{{char}} waves at {{user}}, while {{CHAR}} reminds {{USER}} '
          'and {{ChAr}} smiles at {{UsEr}}.';

      final result = builder.replaceMacros(
        template,
        charName: 'Aria',
        userName: 'Dewanto',
      );

      expect(
        result,
        'Aria waves at Dewanto, while Aria reminds Dewanto '
        'and Aria smiles at Dewanto.',
      );
    });

    test('returns empty string unchanged and trims fallback names', () {
      expect(builder.replaceMacros('', charName: 'Aria', userName: 'Alex'), '');
      expect(
        builder.replaceMacros(
          '{{char}} greets {{user}}.',
          charName: '   ',
          userName: '   ',
        ),
        'Character greets ${AppConstants.defaultUserName}.',
      );
    });
  });

  group('PromptBuilder.buildSystemPrompt', () {
    test('includes all populated character sections, user persona, and example dialogue with macros resolved', () {
      final character = makeCharacter(
        name: 'Aria',
        description: '{{char}} is an orbital archivist who guides {{user}}.',
        personality: 'Warm, analytical, fiercely loyal to {{USER}}.',
        speakingStyle: 'Poetic yet crisp, often addressing {{user}} softly.',
        scenario: '{{CHAR}} and {{user}} stand on the observatory deck.',
        exampleDialogue:
            '{{user}}: Are the stars aligned?\n'
            '{{char}}: *checks the astrolabe* For you, {{USER}}, always.',
      );
      final profile = UserProfileModel(
        name: 'Dewanto',
        personaContext: 'A curious starship engineer traveling with {{char}}.',
        updatedAt: fixedTime,
      );

      final prompt = builder.buildSystemPrompt(
        character: character,
        userProfile: profile,
      );

      expect(prompt, contains('[Character Profile]'));
      expect(prompt, contains('Name: Aria'));
      expect(
        prompt,
        contains(
          'Description: Aria is an orbital archivist who guides Dewanto.',
        ),
      );
      expect(
        prompt,
        contains('Personality: Warm, analytical, fiercely loyal to Dewanto.'),
      );
      expect(
        prompt,
        contains(
          'Speaking Style: Poetic yet crisp, often addressing Dewanto softly.',
        ),
      );
      expect(
        prompt,
        contains('Scenario: Aria and Dewanto stand on the observatory deck.'),
      );
      expect(prompt, contains('[User Persona]'));
      expect(prompt, contains('Name: Dewanto'));
      expect(
        prompt,
        contains('Context: A curious starship engineer traveling with Aria.'),
      );
      expect(
        prompt,
        contains(
          '[Example Dialogue]\n'
          '<START>\n'
          'Dewanto: Are the stars aligned?\n'
          'Aria: *checks the astrolabe* For you, Dewanto, always.',
        ),
      );
      expect(prompt, isNot(contains('{{char}}')));
      expect(prompt, isNot(contains('{{CHAR}}')));
      expect(prompt, isNot(contains('{{user}}')));
      expect(prompt, isNot(contains('{{USER}}')));
    });

    test('omits blank and whitespace-only optional fields cleanly', () {
      final character = makeCharacter(
        name: 'Kael',
        description: '   ',
        personality: '\n\t  ',
        speakingStyle: '',
        scenario: ' ',
        exampleDialogue: '   \n  ',
      );

      final prompt = builder.buildSystemPrompt(
        character: character,
        userProfile: null,
      );

      expect(prompt, contains('[Character Profile]\nName: Kael'));
      expect(prompt, isNot(contains('Description:')));
      expect(prompt, isNot(contains('Personality:')));
      expect(prompt, isNot(contains('Speaking Style:')));
      expect(prompt, isNot(contains('Scenario:')));
      expect(prompt, isNot(contains('[User Persona]')));
      expect(prompt, isNot(contains('[Example Dialogue]')));
    });

    test('falls back to AppConstants.defaultUserName when userProfile is null or blank', () {
      final character = makeCharacter(
        name: 'Aria',
        scenario: '{{char}} meets {{user}} at dawn.',
      );

      final promptWithNull = builder.buildSystemPrompt(
        character: character,
        userProfile: null,
      );
      final promptWithBlank = builder.buildSystemPrompt(
        character: character,
        userProfile: UserProfileModel(
          name: '   ',
          personaContext: '  ',
          updatedAt: fixedTime,
        ),
      );

      expect(
        promptWithNull,
        contains(
          'Scenario: Aria meets ${AppConstants.defaultUserName} at dawn.',
        ),
      );
      expect(promptWithNull, isNot(contains('[User Persona]')));
      expect(
        promptWithBlank,
        contains(
          'Scenario: Aria meets ${AppConstants.defaultUserName} at dawn.',
        ),
      );
      expect(promptWithBlank, isNot(contains('[User Persona]')));
    });

    test('preserves existing <START> marker in exampleDialogue without duplicating it', () {
      final characterUpper = makeCharacter(
        name: 'Aria',
        exampleDialogue:
            '<START>\n{{user}}: Hello\n{{char}}: Welcome back, {{user}}.',
      );
      final characterLower = makeCharacter(
        name: 'Aria',
        exampleDialogue:
            '<start>\n{{user}}: Hi\n{{char}}: Good to see you, {{user}}.',
      );

      final promptUpper = builder.buildSystemPrompt(character: characterUpper);
      final promptLower = builder.buildSystemPrompt(character: characterLower);

      expect('<START>'.allMatches(promptUpper).length, equals(1));
      expect(
        promptUpper,
        contains(
          '[Example Dialogue]\n<START>\nUser: Hello\nAria: Welcome back, User.',
        ),
      );
      expect(
        RegExp('<START>', caseSensitive: false).allMatches(promptLower).length,
        equals(1),
      );
    });

    test('includes natural human-like response guidelines and resolves Bahasa Indonesia from character or app language', () {
      final autoChar = makeCharacter(name: 'Rina', language: 'auto');
      final explicitIdChar = makeCharacter(name: 'Rina', language: 'id');
      final explicitEnChar = makeCharacter(name: 'Aria', language: 'en');

      final autoWithIdApp = builder.buildSystemPrompt(
        character: autoChar,
        appLanguage: 'id',
      );
      expect(autoWithIdApp, contains('[Response Guidelines]'));
      expect(autoWithIdApp, contains('layaknya orang sungguhan'));
      expect(autoWithIdApp, contains('[Language]'));
      expect(autoWithIdApp, contains('Bahasa Indonesia'));
      expect(autoWithIdApp, contains('Language: Bahasa Indonesia'));

      final explicitIdWithEnApp = builder.buildSystemPrompt(
        character: explicitIdChar,
        appLanguage: 'en',
      );
      expect(explicitIdWithEnApp, contains('Bahasa Indonesia'));

      final explicitEnWithIdApp = builder.buildSystemPrompt(
        character: explicitEnChar,
        appLanguage: 'id',
      );
      expect(explicitEnWithIdApp, contains('Language: English'));
      expect(explicitEnWithIdApp, contains('idiomatic English'));
    });

    test('includes compact single-turn human rules, inline micro-actions, strict language lock, and stop sequences', () {
      final autoChar = makeCharacter(name: 'Rina', language: 'auto');
      final explicitIdChar = makeCharacter(name: 'Rina', language: 'id');
      final explicitEnChar = makeCharacter(name: 'Aria', language: 'en');
      final profile = UserProfileModel(name: 'Dewanto', updatedAt: fixedTime);

      final autoWithIdApp = builder.buildSystemPrompt(
        character: autoChar,
        userProfile: profile,
        appLanguage: 'id',
      );
      expect(autoWithIdApp, contains('[Response Guidelines]'));
      expect(autoWithIdApp, contains('SINGKAT, PADAT, & KONSISTEN'));
      expect(autoWithIdApp, contains('SATU GILIRAN SAJA'));
      expect(autoWithIdApp, contains('*menghela napas pelan*'));
      expect(autoWithIdApp, contains('*melirik sekilas*'));
      expect(autoWithIdApp, contains('*menyenggol lenganmu pelan*'));
      expect(
        autoWithIdApp,
        contains('DILARANG mencampur dengan Bahasa Inggris'),
      );
      expect(autoWithIdApp, contains('Language: Bahasa Indonesia'));

      final explicitIdWithEnApp = builder.buildSystemPrompt(
        character: explicitIdChar,
        appLanguage: 'en',
      );
      expect(explicitIdWithEnApp, contains('Bahasa Indonesia'));
      expect(explicitIdWithEnApp, contains('SATU GILIRAN SAJA'));

      final explicitEnWithIdApp = builder.buildSystemPrompt(
        character: explicitEnChar,
        appLanguage: 'id',
      );
      expect(explicitEnWithIdApp, contains('Language: English'));
      expect(explicitEnWithIdApp, contains('COMPACT & CONSISTENT'));
      expect(explicitEnWithIdApp, contains('SINGLE TURN ONLY'));
      expect(explicitEnWithIdApp, contains('*sighs softly*'));
      expect(explicitEnWithIdApp, contains('*glances over*'));
      expect(explicitEnWithIdApp, contains('*nudges your arm lightly*'));
      expect(explicitEnWithIdApp, contains('NEVER mix in Bahasa Indonesia'));

      final stops = builder.buildStopSequences(
        character: autoChar,
        userProfile: profile,
      );
      expect(stops, contains('\nDewanto:'));
      expect(stops, contains('\nUser:'));
      expect(stops, contains('\n<START>'));
      expect(stops, contains('\nRina:'));
      expect(stops.length, lessThanOrEqualTo(4));
    });
  });

  group('PromptBuilder.formatFirstMessage', () {
    test('replaces macros case-insensitively and trims whitespace', () {
      final character = makeCharacter(
        name: 'Nova',
        firstMessage: '  *smiles* Hey {{USER}}, I am {{ChAr}}!  ',
      );
      final profile = UserProfileModel(name: 'Sam', updatedAt: fixedTime);

      expect(
        builder.formatFirstMessage(character: character, userProfile: profile),
        '*smiles* Hey Sam, I am Nova!',
      );
    });

    test('uses defaultUserName when profile is null and returns empty for blank greeting', () {
      final character = makeCharacter(
        name: 'Nova',
        firstMessage: 'Welcome, {{user}}.',
      );
      final blankGreetingCharacter = makeCharacter(
        name: 'Nova',
        firstMessage: '   \n\t  ',
      );

      expect(
        builder.formatFirstMessage(character: character),
        'Welcome, ${AppConstants.defaultUserName}.',
      );
      expect(builder.formatFirstMessage(character: blankGreetingCharacter), '');
    });
  });

  group('PromptBuilder.buildMessagesPayload', () {
    test('always places system prompt first and preserves chronological user/assistant history', () {
      final character = makeCharacter(
        name: 'Aria',
        personality: 'Helpful and concise.',
      );
      final profile = UserProfileModel(name: 'Alex', updatedAt: fixedTime);
      final history = <ChatMessageModel>[
        makeMessage(
          id: 'm1',
          role: ChatRole.assistant,
          content: 'Hello Alex!',
          sequence: 1,
        ),
        makeMessage(
          id: 'm2',
          role: ChatRole.user,
          content: 'How are you?',
          sequence: 2,
        ),
        makeMessage(
          id: 'm3',
          role: ChatRole.assistant,
          content: 'Doing great!',
          sequence: 3,
        ),
      ];

      final payload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: history,
      );

      expect(payload, hasLength(4));
      expect(payload.first['role'], 'system');
      expect(
        payload.first['content'],
        builder.buildSystemPrompt(character: character, userProfile: profile),
      );
      expect(payload[1], {'role': 'assistant', 'content': 'Hello Alex!'});
      expect(payload[2], {'role': 'user', 'content': 'How are you?'});
      expect(payload[3], {'role': 'assistant', 'content': 'Doing great!'});
    });

    test('applies maxHistoryMessages sliding window retaining most recent messages', () {
      final character = makeCharacter(name: 'Aria');
      final history = List<ChatMessageModel>.generate(
        6,
        (index) => makeMessage(
          id: 'm$index',
          role: index.isEven ? ChatRole.user : ChatRole.assistant,
          content: 'Turn $index',
          sequence: index + 1,
        ),
      );

      final payload = builder.buildMessagesPayload(
        character: character,
        history: history,
        maxHistoryMessages: 3,
      );

      expect(payload, hasLength(4));
      expect(payload[0]['role'], 'system');
      expect(payload[1]['content'], 'Turn 3');
      expect(payload[2]['content'], 'Turn 4');
      expect(payload[3]['content'], 'Turn 5');

      final systemOnly = builder.buildMessagesPayload(
        character: character,
        history: history,
        maxHistoryMessages: 0,
      );
      expect(systemOnly, hasLength(1));
      expect(systemOnly.single['role'], 'system');
    });

    test(
      'skips empty and whitespace-only history messages before slicing window',
      () {
        final character = makeCharacter(name: 'Aria');
        final history = <ChatMessageModel>[
          makeMessage(
            id: 'm1',
            role: ChatRole.user,
            content: 'First',
            sequence: 1,
          ),
          makeMessage(
            id: 'm2',
            role: ChatRole.assistant,
            content: '   ',
            sequence: 2,
          ),
          makeMessage(
            id: 'm3',
            role: ChatRole.user,
            content: 'Second',
            sequence: 3,
          ),
          makeMessage(
            id: 'm4',
            role: ChatRole.assistant,
            content: '\n\t',
            sequence: 4,
          ),
          makeMessage(
            id: 'm5',
            role: ChatRole.assistant,
            content: 'Third',
            sequence: 5,
          ),
        ];

        final payload = builder.buildMessagesPayload(
          character: character,
          history: history,
          maxHistoryMessages: 2,
        );

        expect(payload, hasLength(3));
        expect(payload[0]['role'], 'system');
        expect(payload[1], {'role': 'user', 'content': 'Second'});
        expect(payload[2], {'role': 'assistant', 'content': 'Third'});
      },
    );

    test('token compression significantly reduces estimated tokens while preserving natural human rules and earlier context', () {
      final character = makeCharacter(
        name: 'Aria',
        description: 'Aria   is   a warm, sharp-witted orbital archivist who keeps track of every deck log   and notices tiny details about {{user}}.',
        personality: 'Playful, grounded, empathetic, never robotic.',
        speakingStyle: 'Casual, expressive, conversational.',
        scenario: 'Late night watch on the quiet observation deck.',
        exampleDialogue:
            '{{user}}: Still awake?\n'
            '{{char}}: *leans on the railing* Barely. You brought coffee, right?\n'
            '{{user}}: Always do.\n'
            '{{char}}: *grins faintly* Good, because the sensors are acting weird again.',
      );
      final profile = UserProfileModel(
        name: 'Dewanto',
        personaContext: 'Night-shift starship engineer.',
        updatedAt: fixedTime,
      );
      final history = List<ChatMessageModel>.generate(
        20,
        (i) => makeMessage(
          id: 'h$i',
          role: i.isEven ? ChatRole.user : ChatRole.assistant,
          content: i.isEven
              ? 'Turn $i: Hey Aria,   can you check sector ${i + 1} telemetry   and tell me what you think?'
              : 'Turn $i: *glances at the monitor* Sector ${i + 1} looks steady enough, just a tiny drift near the outer relay.',
          sequence: i + 1,
        ),
      );

      final offPayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: history,
        compression: TokenCompressionMode.off,
      );
      final balancedPayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: history,
        compression: TokenCompressionMode.balanced,
      );
      final aggressivePayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: history,
        compression: TokenCompressionMode.aggressive,
      );

      final offTokens = builder.estimatePayloadTokens(offPayload);
      final balancedTokens = builder.estimatePayloadTokens(balancedPayload);
      final aggressiveTokens = builder.estimatePayloadTokens(aggressivePayload);

      expect(balancedTokens, lessThan(offTokens));
      expect(aggressiveTokens, lessThan(balancedTokens));

      // Verify natural human response rule is preserved in BOTH compressed modes.
      final balancedSys = balancedPayload.first['content']!;
      final aggressiveSys = aggressivePayload.first['content']!;
      expect(balancedSys, contains('respond like a real'));
      expect(balancedSys, contains('*italic*'));
      expect(balancedSys, contains('[Earlier Context]'));

      expect(aggressiveSys, contains('Sound genuinely human'));
      expect(aggressiveSys, contains('*italic*'));
      expect(aggressiveSys, contains('[Earlier Context]'));
      // Aggressive omits Example Dialogue once assistant turns already establish voice.
      expect(aggressiveSys, isNot(contains('[Example Dialogue]')));

      // Latest user/assistant turn is always preserved verbatim.
      expect(balancedPayload.last['content'], contains('Turn 19:'));
      expect(aggressivePayload.last['content'], contains('Turn 19:'));

      // Verify Bahasa Indonesia compressed prompts keep natural human rules too.
      final idBalancedSys = builder.buildSystemPrompt(
        character: makeCharacter(name: 'Rina', language: 'id'),
        compression: TokenCompressionMode.balanced,
      );
      final idAggressiveSys = builder.buildSystemPrompt(
        character: makeCharacter(name: 'Rina', language: 'id'),
        compression: TokenCompressionMode.aggressive,
      );
      expect(idBalancedSys, contains('layaknya orang sungguhan'));
      expect(idBalancedSys, contains('*miring*'));
      expect(idAggressiveSys, contains('seperti manusia sungguhan'));
      expect(idAggressiveSys, contains('*miring*'));
    });

    test('token compression significantly reduces estimated tokens while preserving natural human rules and earlier context', () {
      final character = makeCharacter(
        name: 'Aria',
        description: 'Aria   is   a warm, sharp-witted orbital archivist who keeps track of every deck log   and notices tiny details about {{user}}.',
        personality: 'Playful, grounded, empathetic, never robotic.',
        speakingStyle: 'Casual, expressive, conversational.',
        scenario: 'Late night watch on the quiet observation deck.',
        exampleDialogue:
            '{{user}}: Still awake?\n'
            '{{char}}: *leans on the railing* Barely. You brought coffee, right?\n'
            '{{user}}: Always do.\n'
            '{{char}}: *grins faintly* Good, because the sensors are acting weird again.',
      );
      final profile = UserProfileModel(
        name: 'Dewanto',
        personaContext: 'Night-shift starship engineer.',
        updatedAt: fixedTime,
      );
      final history = List<ChatMessageModel>.generate(
        20,
        (i) => makeMessage(
          id: 'h$i',
          role: i.isEven ? ChatRole.user : ChatRole.assistant,
          content: i.isEven
              ? 'Turn $i: Hey Aria,   can you check sector ${i + 1} telemetry   and tell me what you think?'
              : 'Turn $i: *glances at the monitor* Sector ${i + 1} looks steady enough, just a tiny drift near the outer relay.',
          sequence: i + 1,
        ),
      );

      final offPayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: history,
        compression: TokenCompressionMode.off,
      );
      final balancedPayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: history,
        compression: TokenCompressionMode.balanced,
      );
      final aggressivePayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: history,
        compression: TokenCompressionMode.aggressive,
      );

      final offTokens = builder.estimatePayloadTokens(offPayload);
      final balancedTokens = builder.estimatePayloadTokens(balancedPayload);
      final aggressiveTokens = builder.estimatePayloadTokens(aggressivePayload);

      expect(balancedTokens, lessThan(offTokens));
      expect(aggressiveTokens, lessThan(balancedTokens));

      // Verify natural human response rule is preserved in BOTH compressed modes.
      final balancedSys = balancedPayload.first['content']!;
      final aggressiveSys = aggressivePayload.first['content']!;
      expect(balancedSys, contains('respond like a real'));
      expect(balancedSys, contains('*italic*'));
      expect(balancedSys, contains('[Earlier Context]'));

      expect(aggressiveSys, contains('Sound genuinely human'));
      expect(aggressiveSys, contains('*italic*'));
      expect(aggressiveSys, contains('[Earlier Context]'));
      // Aggressive omits Example Dialogue once assistant turns already establish voice.
      expect(aggressiveSys, isNot(contains('[Example Dialogue]')));

      // Latest user/assistant turn is always preserved verbatim.
      expect(balancedPayload.last['content'], contains('Turn 19:'));
      expect(aggressivePayload.last['content'], contains('Turn 19:'));

      // Verify Bahasa Indonesia compressed prompts keep natural human rules too.
      final idBalancedSys = builder.buildSystemPrompt(
        character: makeCharacter(name: 'Rina', language: 'id'),
        compression: TokenCompressionMode.balanced,
      );
      final idAggressiveSys = builder.buildSystemPrompt(
        character: makeCharacter(name: 'Rina', language: 'id'),
        compression: TokenCompressionMode.aggressive,
      );
      expect(idBalancedSys, contains('layaknya orang sungguhan'));
      expect(idBalancedSys, contains('*miring*'));
      expect(idAggressiveSys, contains('seperti manusia sungguhan'));
      expect(idAggressiveSys, contains('*miring*'));
    });

    test('injects zero-fluff [Core:], [Summary:], [Memory:] blocks, deduplicates [Earlier Context], and keeps 40-turn chat within token budget', () {
      final character = makeCharacter(
        name: 'Rina',
        description: 'Teman ngobrol santai yang hangat dan jenaka.',
        personality: 'Ramah, ekspresif, suka mendengar cerita {{user}}.',
        speakingStyle: 'Santai pakai aku/kamu.',
        language: 'id',
      );
      final profile = UserProfileModel(name: 'Dewanto', updatedAt: fixedTime);
      final longHistory = List<ChatMessageModel>.generate(
        40,
        (i) => makeMessage(
          id: 'm$i',
          role: i.isEven ? ChatRole.user : ChatRole.assistant,
          content: i == 39
              ? 'Lagi pengen ngopi nih'
              : (i.isEven
                    ? 'Pesan user ke-${i + 1} tentang hari ini.'
                    : '*tersenyum tipis* Balasan Rina ke-${i + 1} yang singkat.'),
          sequence: i + 1,
        ),
      );
      const memory = InjectedMemoryContext(
        coreMemory: 'Dewanto dan Rina akrab mengobrol malam hari soal kerjaan, kopi, dan rencana konser.',
        rollingSummary: 'Tadi membahas cuaca hujan dan kucing Mochi.',
        relevantFacts: <String>['User suka kopi pahit tanpa gula.'],
        lastProcessedSequence: 34,
      );

      final balancedPayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: longHistory,
        compression: TokenCompressionMode.balanced,
        memoryContext: memory,
      );
      final aggressivePayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: longHistory,
        compression: TokenCompressionMode.aggressive,
        memoryContext: memory,
      );

      // Sliding window sizes: 1 system + 8 messages (balanced) / 6 messages (aggressive).
      expect(balancedPayload, hasLength(9));
      expect(aggressivePayload, hasLength(7));

      final sysBalanced = balancedPayload.first['content']!;
      expect(sysBalanced, contains('[Core: Dewanto dan Rina akrab'));
      expect(sysBalanced, contains('[Summary: Tadi membahas cuaca hujan'));
      expect(
        sysBalanced,
        contains('[Memory: User suka kopi pahit tanpa gula.]'),
      );
      // Sequences 1..32 dropped, ALL <= lastProcessedSequence (34) -> no duplicate [Earlier Context]!
      expect(sysBalanced, isNot(contains('[Earlier Context]')));

      // If unsummarized turns drop out of the window (seq 33..34 when cutoff=30),
      // [Earlier Context] bridges ONLY those unsummarized turns.
      final partialMemoryPayload = builder.buildMessagesPayload(
        character: character,
        userProfile: profile,
        history: longHistory,
        compression: TokenCompressionMode.balanced,
        memoryContext: const InjectedMemoryContext(
          coreMemory: 'Core summary.',
          relevantFacts: <String>['User suka kopi pahit.'],
          lastProcessedSequence: 30,
        ),
      );
      expect(
        partialMemoryPayload.first['content'],
        contains('[Earlier Context]'),
      );
      expect(partialMemoryPayload.first['content'], contains('ke-32'));
      expect(partialMemoryPayload.first['content'], isNot(contains('ke-20')));

      // Total token budget stays tightly efficient (~350–600 tokens) even at 40 turns!
      final aggressiveTokens = builder.estimatePayloadTokens(aggressivePayload);
      final balancedTokens = builder.estimatePayloadTokens(balancedPayload);
      expect(aggressiveTokens, lessThanOrEqualTo(600));
      expect(balancedTokens, lessThanOrEqualTo(680));
    });
  });
}
