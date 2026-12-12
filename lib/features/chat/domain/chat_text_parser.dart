/// Pure-Dart segment produced by [parseChatTypography] representing plain,
/// italic (`*...*`), bold (`**...**`), or bold-italic (`***...***`) text.
class ChatTextSegment {
  const ChatTextSegment(
    this.text, {
    this.isBold = false,
    this.isItalic = false,
  });

  final String text;
  final bool isBold;
  final bool isItalic;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatTextSegment &&
        other.text == text &&
        other.isBold == isBold &&
        other.isItalic == isItalic;
  }

  @override
  int get hashCode => Object.hash(text, isBold, isItalic);

  @override
  String toString() =>
      'ChatTextSegment("$text", bold: $isBold, italic: $isItalic)';
}

/// Parses lightweight chat emphasis typography cleanly in linear time:
/// - `*text*` -> italic
/// - `**text**` -> bold
/// - `***text***` -> bold + italic
///
/// Unclosed delimiters (for instance mid-stream tokens) or arithmetic asterisks
/// surrounded by whitespace (`2 * 3 = 6`) are preserved verbatim as plain text.
List<ChatTextSegment> parseChatTypography(String input) {
  if (input.isEmpty) {
    return const <ChatTextSegment>[];
  }

  final rawSegments = <ChatTextSegment>[];
  _parseRange(input, 0, input.length, false, false, rawSegments);

  if (rawSegments.isEmpty) {
    return const <ChatTextSegment>[];
  }

  final merged = <ChatTextSegment>[];
  for (final segment in rawSegments) {
    if (segment.text.isEmpty) {
      continue;
    }
    if (merged.isNotEmpty &&
        merged.last.isBold == segment.isBold &&
        merged.last.isItalic == segment.isItalic) {
      merged[merged.length - 1] = ChatTextSegment(
        '${merged.last.text}${segment.text}',
        isBold: segment.isBold,
        isItalic: segment.isItalic,
      );
    } else {
      merged.add(segment);
    }
  }

  return merged;
}

void _parseRange(
  String text,
  int start,
  int end,
  bool isBold,
  bool isItalic,
  List<ChatTextSegment> out,
) {
  var cursor = start;
  final plainBuffer = StringBuffer();

  void flushPlain() {
    if (plainBuffer.isNotEmpty) {
      out.add(
        ChatTextSegment(
          plainBuffer.toString(),
          isBold: isBold,
          isItalic: isItalic,
        ),
      );
      plainBuffer.clear();
    }
  }

  while (cursor < end) {
    if (text.codeUnitAt(cursor) != 0x2A /* '*' */ ) {
      plainBuffer.writeCharCode(text.codeUnitAt(cursor));
      cursor++;
      continue;
    }

    var runLength = 0;
    while (cursor + runLength < end &&
        text.codeUnitAt(cursor + runLength) == 0x2A) {
      runLength++;
    }

    // Attempt longest matching emphasis delimiter first: *** -> ** -> *.
    var matched = false;
    final maxDelim = runLength >= 3 ? 3 : runLength;
    for (var delim = maxDelim; delim >= 1; delim--) {
      if ((delim == 1 && isItalic) ||
          (delim == 2 && isBold) ||
          (delim == 3 && isBold && isItalic)) {
        continue;
      }

      final contentStart = cursor + delim;
      if (contentStart >= end) {
        continue;
      }
      final firstChar = text.codeUnitAt(contentStart);
      if (_isWhitespace(firstChar) || firstChar == 0x2A) {
        continue;
      }

      final closeIndex = _findClosingDelimiter(text, contentStart, end, delim);
      if (closeIndex == -1) {
        continue;
      }

      flushPlain();
      final nextBold = isBold || delim == 2 || delim == 3;
      final nextItalic = isItalic || delim == 1 || delim == 3;
      _parseRange(text, contentStart, closeIndex, nextBold, nextItalic, out);
      cursor = closeIndex + delim;
      matched = true;
      break;
    }

    if (!matched) {
      plainBuffer.write(text.substring(cursor, cursor + runLength));
      cursor += runLength;
    }
  }

  flushPlain();
}

int _findClosingDelimiter(String text, int from, int end, int delim) {
  var i = from;
  while (i <= end - delim) {
    // Do not span across double-newline paragraph breaks.
    if (text.codeUnitAt(i) == 0x0A &&
        i + 1 < end &&
        text.codeUnitAt(i + 1) == 0x0A) {
      return -1;
    }

    if (text.codeUnitAt(i) == 0x2A) {
      var runLength = 0;
      while (i + runLength < end && text.codeUnitAt(i + runLength) == 0x2A) {
        runLength++;
      }

      final prevChar = i > from ? text.codeUnitAt(i - 1) : 0x20;
      final canClose = i > from && !_isWhitespace(prevChar);
      final afterRun = i + runLength;
      final canOpen =
          afterRun < end &&
          !_isWhitespace(text.codeUnitAt(afterRun)) &&
          text.codeUnitAt(afterRun) != 0x2A;

      // Exact delimiter match closes this span if preceded by non-whitespace.
      if (canClose && runLength == delim) {
        return i;
      }

      // Skip over nested emphasis of a different delimiter width
      // (e.g. `**bold**` inside `*italic*` or `*italic*` inside `**bold**`).
      if (canOpen && runLength != delim && (runLength == 1 || runLength == 2)) {
        final nestedClose = _findClosingDelimiter(
          text,
          afterRun,
          end,
          runLength,
        );
        if (nestedClose != -1) {
          i = nestedClose + runLength;
          continue;
        }
      }

      // Combined triple-asterisk close (e.g., `*a **b***` or `**a *b***`).
      if (canClose && runLength == 3 && (delim == 1 || delim == 2)) {
        return i;
      }

      i += runLength;
      continue;
    }

    i++;
  }
  return -1;
}

bool _isWhitespace(int codeUnit) {
  return codeUnit == 0x20 ||
      codeUnit == 0x09 ||
      codeUnit == 0x0A ||
      codeUnit == 0x0D;
}
