import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../chat/domain/chat_models.dart';
import '../../domain/memory_models.dart';

/// Reactive snapshot of a chat's Core Memory, Rolling Summaries, and Fact Book.
final chatMemorySnapshotProvider = StreamProvider.autoDispose
    .family<ChatMemorySnapshot, String>((ref, chatId) {
      return ref.watch(memoryRepositoryProvider).watchSnapshot(chatId);
    });

/// Reactive message list for computing live unprocessed message progress on
/// the Memory Inspector screen.
final memoryChatMessagesProvider = StreamProvider.autoDispose
    .family<List<ChatMessageModel>, String>((ref, chatId) {
      return ref.watch(chatRepositoryProvider).watchMessages(chatId);
    });
