import 'package:flutter_test/flutter_test.dart';

import 'package:char_ai/features/memory/domain/memory_models.dart';
import 'package:char_ai/features/memory/domain/memory_retriever.dart';

void main() {
  const retriever = MemoryRetriever();
  final baseTime = DateTime.utc(2026, 12, 11, 12, 0);

  MemoryFactModel makeFact(String id, String content, {int minutesOffset = 0}) {
    return MemoryFactModel(
      id: id,
      chatId: 'chat-1',
      content: content,
      normalizedContent: retriever.normalizeForDedup(content),
      searchTokens: retriever.buildSearchTokens(content),
      createdAt: baseTime.add(Duration(minutes: minutesOffset)),
      updatedAt: baseTime.add(Duration(minutes: minutesOffset)),
    );
  }

  group('MemoryRetriever', () {
    test('selectively retrieves coffee fact for Indonesian nasal query "Lagi pengen ngopi nih"', () {
      final facts = <MemoryFactModel>[
        makeFact('f1', 'User suka kopi pahit tanpa gula.', minutesOffset: 1),
        makeFact(
          'f2',
          'Karakter berjanji menemani user ke konser bulan depan.',
          minutesOffset: 2,
        ),
        makeFact('f3', 'User memiliki kucing bernama Mochi.', minutesOffset: 3),
      ];

      final ranked = retriever.rankFacts(
        queryText: 'Lagi pengen ngopi nih',
        candidates: facts,
        maxResults: 3,
      );

      expect(ranked, hasLength(1));
      expect(ranked.single.id, 'f1');
      expect(ranked.single.content, 'User suka kopi pahit tanpa gula.');
    });

    test('matches Indonesian possessive clitics and English inflections', () {
      final facts = <MemoryFactModel>[
        makeFact('f1', 'User memiliki kucing bernama Mochi.'),
        makeFact('f2', 'User enjoys playing jazz guitar at night.'),
        makeFact('f3', 'User is allergic to peanuts.'),
      ];

      final idMatches = retriever.rankFacts(
        queryText: 'Kucingku lagi tidur di sofa',
        candidates: facts,
      );
      expect(idMatches.map((f) => f.id), <String>['f1']);

      final enMatches = retriever.rankFacts(
        queryText: 'I played my guitars all evening',
        candidates: facts,
      );
      expect(enMatches.map((f) => f.id), <String>['f2']);
    });

    test('caps returned facts at maxResults and filters unrelated noise', () {
      final facts = <MemoryFactModel>[
        makeFact('f1', 'User loves espresso coffee in the morning.'),
        makeFact('f2', 'User buys dark roast coffee beans weekly.'),
        makeFact('f3', 'User works at a small coffee roastery.'),
        makeFact('f4', 'User owns a ceramic coffee pour-over dripper.'),
        makeFact('f5', 'User collects vintage wristwatches.'),
      ];

      final topTwo = retriever.rankFacts(
        queryText: 'Want to make some coffee right now?',
        candidates: facts,
        maxResults: 2,
      );
      expect(topTwo, hasLength(2));
      expect(topTwo.any((f) => f.id == 'f5'), isFalse);

      final unrelated = retriever.rankFacts(
        queryText: 'Hahaha iya deh',
        candidates: facts,
        maxResults: 3,
      );
      expect(unrelated, isEmpty);
    });

    test('sanitizes FTS5 queries against syntax operators and punctuation', () {
      final query = retriever.buildFtsQuery(
        'Lagi pengen "ngopi" (pahit) OR NOT *konser*?!',
      );
      expect(query, isNotEmpty);
      expect(query, isNot(contains('"')));
      expect(query, isNot(contains('(')));
      expect(query, isNot(contains(')')));
      expect(query, contains('kopi*'));
      expect(query, contains('konser*'));

      expect(retriever.buildFtsQuery('   !!! ???   '), isEmpty);
    });

    test('detects exact and near-duplicate facts reliably', () {
      const existing = <String>[
        'User suka kopi pahit tanpa gula.',
        'User memiliki kucing bernama Mochi.',
      ];

      expect(
        retriever.isNearDuplicate(
          '- User suka kopi pahit tanpa gula',
          existing,
        ),
        isTrue,
      );
      expect(
        retriever.isNearDuplicate('User suka kopi pahit tanpa gula!', existing),
        isTrue,
      );
      expect(
        retriever.isNearDuplicate('User punya kucing bernama Mochi.', existing),
        isTrue,
      );
      expect(
        retriever.isNearDuplicate(
          'User berencana liburan ke Kyoto tahun depan.',
          existing,
        ),
        isFalse,
      );
    });
  });
}
