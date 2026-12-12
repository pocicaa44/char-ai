import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Controllable in-memory [http.BaseClient] for unit and widget tests.
class FakeHttpClient extends http.BaseClient {
  FakeHttpClient(this._handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  _handler;

  final List<http.BaseRequest> recordedRequests = <http.BaseRequest>[];
  bool isClosed = false;
  int closeCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    recordedRequests.add(request);
    return _handler(request);
  }

  @override
  void close() {
    isClosed = true;
    closeCount++;
    super.close();
  }
}

/// Encodes an OpenAI-compatible SSE `data:` frame for a text delta.
List<int> sseDeltaBytes(String content, {String? finishReason}) {
  final payload = jsonEncode(<String, dynamic>{
    'id': 'chatcmpl-test',
    'object': 'chat.completion.chunk',
    'choices': <Map<String, dynamic>>[
      <String, dynamic>{
        'index': 0,
        'delta': <String, dynamic>{'content': content},
        'finish_reason': finishReason,
      },
    ],
  });
  return utf8.encode('data: $payload\n\n');
}

/// Encodes the terminal SSE `[DONE]` frame.
List<int> sseDoneBytes() => utf8.encode('data: [DONE]\n\n');
