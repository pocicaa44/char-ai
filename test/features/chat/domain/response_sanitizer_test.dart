import 'package:flutter_test/flutter_test.dart';

import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/chat/data/prompt_builder.dart';
import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/chat/domain/response_sanitizer.dart';

void main() {
  const sanitizer = ResponseSanitizer();

  group('ResponseSanitizer', () {
    test(
      'truncates Indonesian poker88 gambling spam glued directly to dialogue',
      () {
        const contaminated =
            'tapi emang kenapa si? mau nawarin jemput atau gimana? '
            'wkwkGRatis poker88 login klik di sini poker88 login main gratis '
            'tanpa deposit dengan link alternatif poker88.\n\n'
            'Link Alternatif Poker88: https://bit.ly/Poker88Gacor';

        final result = sanitizer.sanitize(contaminated);

        expect(result.wasTruncated, isTrue);
        expect(
          result.text,
          'tapi emang kenapa si? mau nawarin jemput atau gimana? wkwk',
        );
        expect(sanitizer.containsSpam(result.text), isFalse);
      },
    );

    test('detects slot gacor, togel, maxwin, and gambling short-links', () {
      const samples = <String>[
        '*melirik* Ya udah deh. Slot gacor hari ini langsung maxwin!',
        'Halo! Klik di sini https://bit.ly/SlotGacor88 daftar sekarang.',
        'Daftar sekarang di situs slot terpercaya bonus new member 100%.',
        'Ayo main gratis tanpa deposit lewat link alternatif resmi.',
      ];

      for (final sample in samples) {
        final result = sanitizer.sanitize(sample);
        expect(result.wasTruncated, isTrue, reason: 'Failed to catch: $sample');
        expect(sanitizer.containsSpam(result.text), isFalse);
      }
    });

    test('leaves normal Indonesian and English roleplay dialogue untouched', () {
      const normalReplies = <String>[
        '*menghela napas pelan* Ya ampun, kamu baru inget sekarang? *melirik sekilas* Untung aku belum pulang.',
        '*nudges your arm lightly* Seriously? You forgot your umbrella again.',
        'Tadi aku main kartu bareng teman di kafe, seru banget wkwk.',
      ];

      for (final reply in normalReplies) {
        final result = sanitizer.sanitize(reply);
        expect(result.wasTruncated, isFalse, reason: 'False positive: $reply');
        expect(result.text, reply);
      }
    });

    test(
      'PromptBuilder strips contaminated spam from past assistant history',
      () {
        const builder = PromptBuilder();
        final now = DateTime.utc(2026, 12, 10);
        final character = CharacterModel(
          id: 'c1',
          name: 'Rina',
          language: 'id',
          createdAt: now,
          updatedAt: now,
        );

        final payload = builder.buildMessagesPayload(
          character: character,
          history: <ChatMessageModel>[
            ChatMessageModel(
              id: 'm1',
              chatId: 'chat-1',
              role: ChatRole.user,
              content: 'Mau dijemput ga?',
              createdAt: now,
              sequence: 1,
            ),
            ChatMessageModel(
              id: 'm2',
              chatId: 'chat-1',
              role: ChatRole.assistant,
              content: 'Mau banget dong! wkwkGRatis poker88 login https://bit.ly/Poker88Gacor',
              createdAt: now,
              sequence: 2,
            ),
          ],
        );

        expect(payload, hasLength(3));
        expect(payload[2]['content'], 'Mau banget dong! wkwk');
      },
    );
  });
}
