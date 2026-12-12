import 'package:flutter_test/flutter_test.dart';

import 'package:char_ai/features/chat/domain/chat_text_parser.dart';

void main() {
  group('parseChatTypography', () {
    test('parses *italic* for words, phrases, and single letters', () {
      expect(parseChatTypography('*smiles* softly'), const <ChatTextSegment>[
        ChatTextSegment('smiles', isItalic: true),
        ChatTextSegment(' softly'),
      ]);

      expect(parseChatTypography('Letter *a* here'), const <ChatTextSegment>[
        ChatTextSegment('Letter '),
        ChatTextSegment('a', isItalic: true),
        ChatTextSegment(' here'),
      ]);

      expect(
        parseChatTypography('*leans forward slowly* Hello!'),
        const <ChatTextSegment>[
          ChatTextSegment('leans forward slowly', isItalic: true),
          ChatTextSegment(' Hello!'),
        ],
      );
    });

    test('parses **bold** for words, phrases, and single letters', () {
      expect(
        parseChatTypography('This is **really important** now.'),
        const <ChatTextSegment>[
          ChatTextSegment('This is '),
          ChatTextSegment('really important', isBold: true),
          ChatTextSegment(' now.'),
        ],
      );

      expect(parseChatTypography('Grade **A**!'), const <ChatTextSegment>[
        ChatTextSegment('Grade '),
        ChatTextSegment('A', isBold: true),
        ChatTextSegment('!'),
      ]);
    });

    test('parses ***bold italic*** and mixed/nested emphasis', () {
      expect(parseChatTypography('***Wait!***'), const <ChatTextSegment>[
        ChatTextSegment('Wait!', isBold: true, isItalic: true),
      ]);

      expect(
        parseChatTypography('*whispers* Don\'t **ever** go there!'),
        const <ChatTextSegment>[
          ChatTextSegment('whispers', isItalic: true),
          ChatTextSegment(' Don\'t '),
          ChatTextSegment('ever', isBold: true),
          ChatTextSegment(' go there!'),
        ],
      );

      expect(
        parseChatTypography('*she whispered **quietly** to him*'),
        const <ChatTextSegment>[
          ChatTextSegment('she whispered ', isItalic: true),
          ChatTextSegment('quietly', isBold: true, isItalic: true),
          ChatTextSegment(' to him', isItalic: true),
        ],
      );
    });

    test(
      'preserves arithmetic asterisks and unclosed mid-stream tokens verbatim',
      () {
        expect(parseChatTypography('2 * 3 * 4 = 24'), const <ChatTextSegment>[
          ChatTextSegment('2 * 3 * 4 = 24'),
        ]);

        expect(parseChatTypography('*smiles softly'), const <ChatTextSegment>[
          ChatTextSegment('*smiles softly'),
        ]);

        expect(parseChatTypography('**almost done'), const <ChatTextSegment>[
          ChatTextSegment('**almost done'),
        ]);

        expect(parseChatTypography(''), isEmpty);
      },
    );
  });
}
