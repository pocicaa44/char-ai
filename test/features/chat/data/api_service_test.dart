import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:char_ai/core/constants/app_constants.dart';
import 'package:char_ai/core/errors/app_exceptions.dart';
import 'package:char_ai/features/chat/data/api_service.dart';
import 'package:char_ai/features/chat/domain/sse_models.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';

import '../../../helpers/fake_http_client.dart';

void main() {
  const validSettings = RouterSettingsModel(
    baseUrl: AppConstants.defaultBaseUrl,
    apiKey: 'test-9router-secret-key',
    modelId: AppConstants.defaultModelId,
  );

  const sampleMessages = <Map<String, String>>[
    {'role': 'system', 'content': 'Stay in character as Aria.'},
    {'role': 'user', 'content': 'Hello!'},
  ];

  group('ApiService.buildChatCompletionsUri', () {
    final service = ApiService();

    test('normalizes default API v1 URL and trailing slashes', () {
      expect(
        service.buildChatCompletionsUri(AppConstants.defaultBaseUrl).toString(),
        'https://api.openai.com/v1/chat/completions',
      );
      expect(
        service
            .buildChatCompletionsUri('https://api.openai.com/v1///')
            .toString(),
        'https://api.openai.com/v1/chat/completions',
      );
      expect(
        service.buildChatCompletionsUri('https://example.com/').toString(),
        'https://example.com/chat/completions',
      );
    });

    test('preserves existing /chat/completions path without duplicating', () {
      expect(
        service
            .buildChatCompletionsUri(
              'https://api.openai.com/v1/chat/completions',
            )
            .toString(),
        'https://api.openai.com/v1/chat/completions',
      );
      expect(
        service
            .buildChatCompletionsUri(
              'https://api.openai.com/v1/chat/completions/',
            )
            .toString(),
        'https://api.openai.com/v1/chat/completions',
      );
    });

    test('supports LAN http:// URLs with custom ports', () {
      expect(
        service
            .buildChatCompletionsUri('http://192.168.1.50:8080/v1')
            .toString(),
        'http://192.168.1.50:8080/v1/chat/completions',
      );
    });

    test('throws MissingApiConfigException for empty or invalid URLs', () {
      for (final invalid in <String>[
        '',
        '   ',
        'not-a-url',
        'ftp://example.com/v1',
        'ws://localhost:8080/v1',
        'https://',
      ]) {
        expect(
          () => service.buildChatCompletionsUri(invalid),
          throwsA(isA<MissingApiConfigException>()),
          reason: 'Expected MissingApiConfigException for "$invalid"',
        );
      }
    });
  });

  group('ApiService.parseSseDataPayload', () {
    final service = ApiService();

    test('parses OpenAI delta content and finish_reason', () {
      final chunk = service.parseSseDataPayload(
        '{"choices":[{"delta":{"content":"Hello"},"finish_reason":null}]}',
      );
      expect(
        chunk,
        const SseChunk(content: 'Hello', finishReason: null, isDone: false),
      );

      final finalChunk = service.parseSseDataPayload(
        '{"choices":[{"delta":{"content":"!"},"finish_reason":"stop"}]}',
      );
      expect(
        finalChunk,
        const SseChunk(content: '!', finishReason: 'stop', isDone: false),
      );

      final finishOnly = service.parseSseDataPayload(
        '{"choices":[{"delta":{},"finish_reason":"stop"}]}',
      );
      expect(
        finishOnly,
        const SseChunk(content: '', finishReason: 'stop', isDone: false),
      );
    });

    test('returns terminal SseChunk for [DONE]', () {
      expect(
        service.parseSseDataPayload('[DONE]'),
        const SseChunk(content: '', isDone: true),
      );
      expect(
        service.parseSseDataPayload('  [DONE]  '),
        const SseChunk(content: '', isDone: true),
      );
    });

    test('falls back to choices[0].message.content', () {
      final chunk = service.parseSseDataPayload(
        '{"choices":[{"message":{"role":"assistant","content":"Full reply"},"finish_reason":"stop"}]}',
      );
      expect(
        chunk,
        const SseChunk(
          content: 'Full reply',
          finishReason: 'stop',
          isDone: false,
        ),
      );
    });

    test('returns null safely for role-only, metadata-only, blank, or malformed JSON', () {
      for (final payload in <String>[
        '',
        '   ',
        '{not valid json',
        '[]',
        '"just a string"',
        '{"id":"meta","choices":[]}',
        '{"choices":[{"delta":{"role":"assistant"},"finish_reason":null}]}',
        '{"choices":["invalid-choice"]}',
      ]) {
        expect(
          service.parseSseDataPayload(payload),
          isNull,
          reason: 'Expected null for payload: $payload',
        );
      }
    });

    test('throws ApiRequestException for inline JSON error objects', () {
      expect(
        () => service.parseSseDataPayload(
          '{"error":{"message":"Upstream rate limit exceeded","code":429}}',
        ),
        throwsA(
          isA<ApiRequestException>()
              .having(
                (e) => e.message,
                'message',
                'Upstream rate limit exceeded',
              )
              .having((e) => e.statusCode, 'statusCode', 429),
        ),
      );

      expect(
        () => service.parseSseDataPayload('{"error":"Bad model combo"}'),
        throwsA(
          isA<ApiRequestException>().having(
            (e) => e.message,
            'message',
            'Bad model combo',
          ),
        ),
      );
    });
  });

  group('ApiService.parseSseByteStream', () {
    final service = ApiService();

    test('decodes lines split across arbitrary chunks including split multi-byte UTF-8 characters', () async {
      // Contains 2-byte UTF-8 ('é'), 4-byte emoji ('🚀'), and 3-byte CJK ('世界').
      final fullSse =
          'data: {"choices":[{"delta":{"content":"Café "}}]}\n\n'
          'data: {"choices":[{"delta":{"content":"🚀 世界"}}]}\n\n'
          'data: [DONE]\n\n';
      final allBytes = utf8.encode(fullSse);

      // Slice into tiny 2-byte chunks so multi-byte UTF-8 code points and JSON
      // lines are guaranteed to split across chunk boundaries.
      final chunks = <List<int>>[];
      for (var i = 0; i < allBytes.length; i += 2) {
        final end = (i + 2 <= allBytes.length) ? i + 2 : allBytes.length;
        chunks.add(allBytes.sublist(i, end));
      }

      final tokens = await service
          .parseSseByteStream(Stream<List<int>>.fromIterable(chunks))
          .toList();

      expect(tokens, <String>['Café ', '🚀 世界']);
      expect(tokens.join(), 'Café 🚀 世界');
    });

    test('handles CRLF, empty lines, comments, non-data fields, optional space after data:, and stops at [DONE]', () async {
      const raw =
          ': keep-alive comment\r\n'
          '\r\n'
          'event: message\r\n'
          'id: evt-1\r\n'
          'retry: 3000\r\n'
          'data: {"choices":[{"delta":{"role":"assistant"}}]}\r\n'
          'data: {"choices":[{"delta":{"content":"Hello"}}]}\r\n'
          '\r\n'
          ': another heartbeat\r\n'
          'data:{"choices":[{"delta":{"content":", world"}}]}\r\n'
          'data: [DONE]\r\n'
          'data: {"choices":[{"delta":{"content":"SHOULD NOT EMIT"}}]}\r\n';

      final tokens = await service
          .parseSseByteStream(Stream<List<int>>.value(utf8.encode(raw)))
          .toList();

      expect(tokens, <String>['Hello', ', world']);
    });

    test('throws StreamInterruptedException with accumulated partialContent on mid-stream error', () async {
      final controller = StreamController<List<int>>();
      final collected = <String>[];
      Object? caughtError;

      final done = Completer<void>();
      service
          .parseSseByteStream(controller.stream)
          .listen(
            collected.add,
            onError: (Object error) {
              caughtError = error;
              if (!done.isCompleted) done.complete();
            },
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
          );

      controller.add(sseDeltaBytes('Partial '));
      controller.add(sseDeltaBytes('reply'));
      controller.addError(StateError('socket closed unexpectedly'));
      await controller.close();
      await done.future;

      expect(collected, <String>['Partial ', 'reply']);
      expect(
        caughtError,
        isA<StreamInterruptedException>()
            .having((e) => e.partialContent, 'partialContent', 'Partial reply')
            .having((e) => e.cause, 'cause', isA<StateError>()),
      );
    });

    test(
      'rethrows ApiRequestException directly for inline SSE error payloads',
      () async {
        final raw = utf8.encode(
          'data: {"choices":[{"delta":{"content":"Start"}}]}\n\n'
          'data: {"error":{"message":"Quota exhausted","code":429}}\n\n',
        );

        final emitted = <String>[];
        Object? caught;
        try {
          await for (final token in service.parseSseByteStream(
            Stream<List<int>>.value(raw),
          )) {
            emitted.add(token);
          }
        } catch (error) {
          caught = error;
        }

        expect(emitted, <String>['Start']);
        expect(
          caught,
          isA<ApiRequestException>()
              .having((e) => e.message, 'message', 'Quota exhausted')
              .having((e) => e.statusCode, 'statusCode', 429),
        );
      },
    );
  });

  group('ApiService.streamChatCompletion', () {
    test('sends expected headers, URL, and JSON payload, streams deltas, and closes scoped client', () async {
      late FakeHttpClient createdClient;
      String? capturedBody;

      final service = ApiService(
        clientFactory: () {
          createdClient = FakeHttpClient((request) async {
            capturedBody = (request as http.Request).body;
            final stream = Stream<List<int>>.fromIterable(<List<int>>[
              sseDeltaBytes('Hello '),
              sseDeltaBytes('world!'),
              sseDoneBytes(),
            ]);
            return http.StreamedResponse(
              stream,
              200,
              headers: const <String, String>{
                'content-type': 'text/event-stream; charset=utf-8',
              },
            );
          });
          return createdClient;
        },
      );

      final tokens = await service
          .streamChatCompletion(
            settings: validSettings,
            messages: sampleMessages,
            temperature: 0.7,
          )
          .toList();

      expect(tokens, <String>['Hello ', 'world!']);
      expect(createdClient.recordedRequests, hasLength(1));

      final req = createdClient.recordedRequests.single;
      expect(req.method, 'POST');
      expect(req.url.toString(), 'https://api.openai.com/v1/chat/completions');
      expect(req.headers['Authorization'], 'Bearer test-9router-secret-key');
      expect(req.headers['Content-Type'], startsWith('application/json'));
      expect(req.headers['Accept'], 'text/event-stream');
      expect(req.headers['Cache-Control'], 'no-cache');

      final decodedBody = jsonDecode(capturedBody!) as Map<String, dynamic>;
      expect(decodedBody['model'], AppConstants.defaultModelId);
      expect(decodedBody['stream'], isTrue);
      expect(decodedBody['temperature'], 0.7);
      expect(decodedBody['messages'], sampleMessages);

      expect(createdClient.isClosed, isTrue);
      expect(createdClient.closeCount, 1);
    });

    test('supports non-streaming application/json fallback response', () async {
      final client = FakeHttpClient((request) async {
        const body =
            '{"choices":[{"message":{"role":"assistant","content":"Non-streamed reply"},"finish_reason":"stop"}]}';
        return http.StreamedResponse(
          Stream<List<int>>.value(utf8.encode(body)),
          200,
          headers: const <String, String>{'content-type': 'application/json'},
        );
      });

      final service = ApiService(client: client);
      final tokens = await service
          .streamChatCompletion(
            settings: validSettings,
            messages: sampleMessages,
          )
          .toList();

      expect(tokens, <String>['Non-streamed reply']);
      // Injected client should remain open for caller ownership.
      expect(client.isClosed, isFalse);
      client.close();
    });

    test('throws MissingApiConfigException when apiKey, baseUrl, or modelId is empty', () async {
      final service = ApiService(
        clientFactory: () => FakeHttpClient((_) async {
          fail('HTTP client should not be invoked when config is invalid');
        }),
      );

      final invalidConfigs = <RouterSettingsModel>[
        validSettings.copyWith(apiKey: '   '),
        validSettings.copyWith(baseUrl: ''),
        validSettings.copyWith(modelId: ''),
        validSettings.copyWith(baseUrl: 'invalid-url'),
      ];

      for (final config in invalidConfigs) {
        await expectLater(
          service.streamChatCompletion(
            settings: config,
            messages: sampleMessages,
          ),
          emitsError(isA<MissingApiConfigException>()),
        );
      }
    });

    test('throws ApiRequestException with parsed server message for HTTP 401, 429, and 500', () async {
      final cases = <({int status, String body, String expectedMessage})>[
        (
          status: 401,
          body: '{"error":{"message":"Invalid 9router API key"}}',
          expectedMessage: 'Invalid 9router API key',
        ),
        (
          status: 429,
          body: '{"message":"Too many requests for combo my-combo"}',
          expectedMessage: 'Too many requests for combo my-combo',
        ),
        (
          status: 500,
          body: 'Internal Gateway Error',
          expectedMessage: 'Internal Gateway Error',
        ),
      ];

      for (final testCase in cases) {
        late FakeHttpClient scopedClient;
        final service = ApiService(
          clientFactory: () {
            scopedClient = FakeHttpClient((request) async {
              return http.StreamedResponse(
                Stream<List<int>>.value(utf8.encode(testCase.body)),
                testCase.status,
              );
            });
            return scopedClient;
          },
        );

        await expectLater(
          service.streamChatCompletion(
            settings: validSettings,
            messages: sampleMessages,
          ),
          emitsError(
            isA<ApiRequestException>()
                .having((e) => e.statusCode, 'statusCode', testCase.status)
                .having((e) => e.message, 'message', testCase.expectedMessage)
                .having((e) => e.responseBody, 'responseBody', testCase.body),
          ),
        );
        expect(scopedClient.isClosed, isTrue);
      }
    });

    test('cancelling subscription mid-stream immediately closes request-scoped http.Client and cancels upstream', () async {
      late FakeHttpClient scopedClient;
      var upstreamCancelled = false;
      final responseBodyController = StreamController<List<int>>(
        onCancel: () {
          upstreamCancelled = true;
        },
      );

      final service = ApiService(
        clientFactory: () {
          scopedClient = FakeHttpClient((request) async {
            return http.StreamedResponse(
              responseBodyController.stream,
              200,
              headers: const <String, String>{
                'content-type': 'text/event-stream',
              },
            );
          });
          return scopedClient;
        },
      );

      final firstChunkReceived = Completer<String>();
      final sub = service
          .streamChatCompletion(
            settings: validSettings,
            messages: sampleMessages,
          )
          .listen((chunk) {
            if (!firstChunkReceived.isCompleted) {
              firstChunkReceived.complete(chunk);
            }
          });

      // Push first SSE delta while leaving the HTTP stream open.
      responseBodyController.add(sseDeltaBytes('Hello'));
      expect(await firstChunkReceived.future, 'Hello');
      expect(scopedClient.isClosed, isFalse);

      // Cancel mid-stream and verify immediate cleanup with no leaks.
      await sub.cancel();

      expect(upstreamCancelled, isTrue);
      expect(scopedClient.isClosed, isTrue);
      expect(scopedClient.closeCount, 1);

      await responseBodyController.close();
    });

    test(
      'dispose() closes active scoped clients and rejects subsequent calls',
      () async {
        late FakeHttpClient scopedClient;
        final responseBodyController = StreamController<List<int>>();

        final service = ApiService(
          clientFactory: () {
            scopedClient = FakeHttpClient((request) async {
              return http.StreamedResponse(
                responseBodyController.stream,
                200,
                headers: const <String, String>{
                  'content-type': 'text/event-stream',
                },
              );
            });
            return scopedClient;
          },
        );

        final firstChunk = Completer<String>();
        final sub = service
            .streamChatCompletion(
              settings: validSettings,
              messages: sampleMessages,
            )
            .listen((chunk) {
              if (!firstChunk.isCompleted) firstChunk.complete(chunk);
            }, onError: (_) {});

        responseBodyController.add(sseDeltaBytes('Active'));
        expect(await firstChunk.future, 'Active');
        expect(scopedClient.isClosed, isFalse);

        service.dispose();
        expect(scopedClient.isClosed, isTrue);
        expect(scopedClient.closeCount, 1);

        await sub.cancel();
        expect(scopedClient.closeCount, 1);
        await responseBodyController.close();

        await expectLater(
          service.streamChatCompletion(
            settings: validSettings,
            messages: sampleMessages,
          ),
          emitsError(isA<AppException>()),
        );
      },
    );

    test('throws ApiRequestException on unexpected HTTP 200 text/html or non-chat JSON error payload', () async {
      late FakeHttpClient htmlClient;
      final htmlService = ApiService(
        clientFactory: () {
          htmlClient = FakeHttpClient((request) async {
            return http.StreamedResponse(
              Stream<List<int>>.value(
                utf8.encode('<html><body>Tunnel offline</body></html>'),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'text/html; charset=utf-8',
              },
            );
          });
          return htmlClient;
        },
      );

      await expectLater(
        htmlService.streamChatCompletion(
          settings: validSettings,
          messages: sampleMessages,
        ),
        emitsError(
          isA<ApiRequestException>()
              .having((e) => e.statusCode, 'statusCode', 200)
              .having(
                (e) => e.message,
                'message',
                contains('Unexpected HTML response'),
              ),
        ),
      );
      expect(htmlClient.isClosed, isTrue);
      expect(htmlClient.closeCount, 1);

      late FakeHttpClient jsonErrClient;
      final jsonErrService = ApiService(
        clientFactory: () {
          jsonErrClient = FakeHttpClient((request) async {
            return http.StreamedResponse(
              Stream<List<int>>.value(
                utf8.encode('{"detail":"Model combo my-combo unavailable"}'),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json',
              },
            );
          });
          return jsonErrClient;
        },
      );

      await expectLater(
        jsonErrService.streamChatCompletion(
          settings: validSettings,
          messages: sampleMessages,
        ),
        emitsError(
          isA<ApiRequestException>().having(
            (e) => e.message,
            'message',
            'Model combo my-combo unavailable',
          ),
        ),
      );
      expect(jsonErrClient.isClosed, isTrue);
      expect(jsonErrClient.closeCount, 1);
    });

    test(
      'includes max_tokens, temperature, and stop sequences when provided',
      () async {
        Map<String, dynamic>? capturedBody;
        final fakeClient = FakeHttpClient((request) async {
          final httpReq = request as http.Request;
          capturedBody = jsonDecode(httpReq.body) as Map<String, dynamic>;
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable(<List<int>>[
              sseDeltaBytes('Halo!'),
              sseDoneBytes(),
            ]),
            200,
            headers: const <String, String>{
              'content-type': 'text/event-stream',
            },
          );
        });

        final service = ApiService(client: fakeClient);
        final chunks = await service
            .streamChatCompletion(
              settings: validSettings,
              messages: sampleMessages,
              temperature: AppConstants.defaultTemperature,
              maxTokens: AppConstants.defaultMaxResponseTokens,
              stop: const <String>['\nUser:', '\n<START>'],
            )
            .toList();

        expect(chunks.join(), 'Halo!');
        expect(capturedBody?['temperature'], AppConstants.defaultTemperature);
        expect(
          capturedBody?['max_tokens'],
          AppConstants.defaultMaxResponseTokens,
        );
        expect(capturedBody?['stop'], const <String>['\nUser:', '\n<START>']);
      },
    );
  });

  group('ApiService.createChatCompletion', () {
    test('sends stream:false with modelOverride and returns trimmed assistant content', () async {
      late FakeHttpClient scopedClient;
      Map<String, dynamic>? capturedBody;

      final service = ApiService(
        clientFactory: () {
          scopedClient = FakeHttpClient((request) async {
            capturedBody = jsonDecode(
              (request as http.Request).body,
            ) as Map<String, dynamic>;
            const body =
                '{"choices":[{"message":{"role":"assistant","content":"  FACTS:\\n- User likes black coffee.  "},"finish_reason":"stop"}]}';
            return http.StreamedResponse(
              Stream<List<int>>.value(utf8.encode(body)),
              200,
              headers: const <String, String>{
                'content-type': 'application/json',
              },
            );
          });
          return scopedClient;
        },
      );

      final result = await service.createChatCompletion(
        settings: validSettings,
        messages: sampleMessages,
        modelOverride: 'gemini-2.5-flash',
        temperature: 0.2,
        maxTokens: 150,
      );

      expect(result, 'FACTS:\n- User likes black coffee.');
      expect(capturedBody?['stream'], isFalse);
      expect(capturedBody?['model'], 'gemini-2.5-flash');
      expect(capturedBody?['temperature'], 0.2);
      expect(capturedBody?['max_tokens'], 150);
      expect(scopedClient.isClosed, isTrue);
    });

    test('collects SSE fallback if upstream streams despite stream:false and throws on HTTP error', () async {
      final sseService = ApiService(
        clientFactory: () => FakeHttpClient((_) async {
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable(<List<int>>[
              sseDeltaBytes('NONE'),
              sseDoneBytes(),
            ]),
            200,
            headers: const <String, String>{
              'content-type': 'text/event-stream',
            },
          );
        }),
      );

      expect(
        await sseService.createChatCompletion(
          settings: validSettings,
          messages: sampleMessages,
        ),
        'NONE',
      );

      final errorService = ApiService(
        clientFactory: () => FakeHttpClient((_) async {
          return http.StreamedResponse(
            Stream<List<int>>.value(
              utf8.encode('{"error":{"message":"Quota exceeded"}}'),
            ),
            429,
          );
        }),
      );

      await expectLater(
        () => errorService.createChatCompletion(
          settings: validSettings,
          messages: sampleMessages,
        ),
        throwsA(
          isA<ApiRequestException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.message, 'message', 'Quota exceeded'),
        ),
      );
    });
  });
}
