import 'package:flutter_test/flutter_test.dart';

import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/memory/domain/memory_prompt_templates.dart';

void main() {
  const templates = MemoryPromptTemplates();
  final fixedTime = DateTime.utc(2026, 12, 11, 12, 0);

  ChatMessageModel msg(int seq, ChatRole role, String content) {
    return ChatMessageModel(
      id: 'm$seq',
      chatId: 'chat-1',
      role: role,
      content: content,
      createdAt: fixedTime.add(Duration(seconds: seq)),
      sequence: seq,
    );
  }

  group('MemoryPromptTemplates', () {
    test('builds Indonesian and English extraction prompts referencing participants and NONE rule', () {
      final messages = <ChatMessageModel>[
        msg(1, ChatRole.user, 'Aku suka banget kopi pahit tanpa gula.'),
        msg(
          2,
          ChatRole.assistant,
          '*tersenyum* Catet, kopi hitam tanpa gula ya!',
        ),
      ];

      final idPayload = templates.buildExtractionMessages(
        messages: messages,
        charName: 'Rina',
        userName: 'Dewanto',
        languageCode: 'id',
      );
      expect(idPayload, hasLength(2));
      expect(idPayload.last['content'], contains('NONE'));
      expect(idPayload.last['content'], contains('maksimal 10 kata'));
      expect(
        idPayload.last['content'],
        contains('Dewanto: Aku suka banget kopi pahit tanpa gula.'),
      );
      expect(
        idPayload.last['content'],
        contains('Rina: *tersenyum* Catet, kopi hitam tanpa gula ya!'),
      );

      final enPayload = templates.buildExtractionMessages(
        messages: messages,
        charName: 'Aria',
        userName: 'Alex',
        languageCode: 'en',
      );
      expect(enPayload.last['content'], contains('max 10 words'));
      expect(enPayload.last['content'], contains('NONE'));
      expect(enPayload.last['content'], contains('Alex:'));
      expect(enPayload.last['content'], contains('Aria:'));
    });

    test('parses structured FACTS and SUMMARY output cleanly', () {
      const raw = '''
<think>Analyzing conversation for permanent facts...</think>
FACTS:
- User suka kopi pahit tanpa gula.
- User memiliki kucing bernama Mochi.
SUMMARY:
Dewanto dan Rina mengobrol tentang kebiasaan minum kopi pagi dan kucing peliharaan Dewanto bernama Mochi.
''';

      final parsed = templates.parseExtractionResponse(raw);
      expect(parsed.facts, <String>[
        'User suka kopi pahit tanpa gula.',
        'User memiliki kucing bernama Mochi.',
      ]);
      expect(
        parsed.rollingSummary,
        'Dewanto dan Rina mengobrol tentang kebiasaan minum kopi pagi dan kucing peliharaan Dewanto bernama Mochi.',
      );
    });

    test('handles NONE under FACTS while still preserving SUMMARY, and pure NONE output', () {
      const noFactsWithSummary = '''
FACTS:
NONE
SUMMARY:
They exchanged brief morning greetings and talked about the rainy weather.
''';

      final parsed = templates.parseExtractionResponse(noFactsWithSummary);
      expect(parsed.facts, isEmpty);
      expect(
        parsed.rollingSummary,
        'They exchanged brief morning greetings and talked about the rainy weather.',
      );

      expect(templates.parseExtractionResponse('NONE').isEmpty, isTrue);
      expect(templates.parseExtractionResponse('  none.  ').isEmpty, isTrue);
    });

    test('falls back to raw bullet list when headings are omitted and enforces batch cap', () {
      const bulletOnly = '''
- Fact one about coffee
- Fact two about Mochi the cat
- Fact three about concert next month
- Fact four about software engineering
- Fact five about night shift
- Fact six about jazz music
- Fact seven should be capped
''';

      final parsed = templates.parseExtractionResponse(bulletOnly);
      expect(parsed.facts, hasLength(6));
      expect(parsed.facts.first, 'Fact one about coffee');
      expect(parsed.rollingSummary, isEmpty);
    });

    test('builds hierarchical Core Memory compression prompt and caps output at <= 600 chars', () {
      final messages = templates.buildCoreCompressionMessages(
        existingCoreMemory:
            'Dewanto and Rina became close friends during night shifts.',
        rollingSummaries: const <String>[
          'They planned to visit a jazz concert next month.',
          'Dewanto adopted a white cat named Mochi.',
          'Rina learned Dewanto drinks black coffee without sugar.',
          'They agreed to meet at the rooftop cafe on Friday.',
        ],
        charName: 'Rina',
        userName: 'Dewanto',
        languageCode: 'en',
      );
      expect(messages.last['content'], contains('Maximum 150 tokens'));
      expect(messages.last['content'], contains('Previous Core Memory:'));
      expect(messages.last['content'], contains('4. They agreed to meet'));

      final oversized =
          'Core Memory: ${'Dewanto and Rina share memories together. ' * 30}';
      final parsed = templates.parseCoreCompressionResponse(oversized);
      expect(parsed.startsWith('Core Memory:'), isFalse);
      expect(parsed.length, lessThanOrEqualTo(600));
    });
  });
}
