/// Parsed representation of a single Server-Sent Events (`data:`) payload chunk.
class SseChunk {
  const SseChunk({this.content = '', this.finishReason, this.isDone = false});

  /// Incremental text token/delta extracted from the SSE payload.
  final String content;

  /// Optional OpenAI-compatible `finish_reason` (e.g., `'stop'`, `'length'`).
  final String? finishReason;

  /// True when the server sent the terminal `[DONE]` marker.
  final bool isDone;

  /// True when this chunk carries non-empty text content.
  bool get hasContent => content.isNotEmpty;

  SseChunk copyWith({
    String? content,
    String? finishReason,
    bool clearFinishReason = false,
    bool? isDone,
  }) {
    return SseChunk(
      content: content ?? this.content,
      finishReason: clearFinishReason
          ? null
          : (finishReason ?? this.finishReason),
      isDone: isDone ?? this.isDone,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SseChunk &&
        other.content == content &&
        other.finishReason == finishReason &&
        other.isDone == isDone;
  }

  @override
  int get hashCode => Object.hash(content, finishReason, isDone);

  @override
  String toString() =>
      'SseChunk(contentLength: ${content.length}, finishReason: $finishReason, isDone: $isDone)';
}
