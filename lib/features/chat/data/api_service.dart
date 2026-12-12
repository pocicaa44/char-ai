import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/errors/app_exceptions.dart';
import '../../settings/domain/router_settings_model.dart';
import '../domain/sse_models.dart';

/// HTTP client service for OpenAI-compatible manual SSE chat streaming.
class ApiService {
  ApiService({
    http.Client? client,
    http.Client Function()? clientFactory,
    this.connectionTimeout = const Duration(seconds: 30),
  }) : _injectedClient = client,
       _customClientFactory = clientFactory;

  final http.Client? _injectedClient;
  final http.Client Function()? _customClientFactory;

  /// Timeout applied when establishing the streaming HTTP connection.
  final Duration connectionTimeout;

  http.Client? _sharedClient;
  final Set<http.Client> _activeScopedClients = <http.Client>{};
  bool _disposed = false;

  /// Closes any shared or request-scoped HTTP clients owned by this service.
  ///
  /// Does not close an externally injected [http.Client].
  void dispose() {
    _disposed = true;
    final shared = _sharedClient;
    _sharedClient = null;
    shared?.close();

    final clientsToClose = List<http.Client>.of(_activeScopedClients);
    _activeScopedClients.clear();
    for (final client in clientsToClose) {
      client.close();
    }
  }

  /// Normalizes a user-configured API [baseUrl] into the OpenAI-compatible
  /// `/chat/completions` endpoint URI.
  ///
  /// Throws [MissingApiConfigException] if [baseUrl] is blank or does not use
  /// `http` or `https` with a non-empty host.
  Uri buildChatCompletionsUri(String baseUrl) {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) {
      throw const MissingApiConfigException('API Base URL is required.');
    }

    final parsed = Uri.tryParse(trimmed);
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty) {
      throw const MissingApiConfigException(
        'API Base URL must be a valid http:// or https:// URL.',
      );
    }

    final normalizedPath = parsed.path.replaceFirst(RegExp(r'/+$'), '');
    final targetPath =
        normalizedPath.toLowerCase().endsWith('/chat/completions')
        ? normalizedPath
        : '$normalizedPath/chat/completions';

    return parsed.replace(path: targetPath);
  }

  /// Parses the payload following an SSE `data:` prefix.
  ///
  /// - Returns `SseChunk(content: '', isDone: true)` for `[DONE]`.
  /// - Throws [ApiRequestException] if the JSON payload contains an `'error'`.
  /// - Returns `null` for empty, malformed, or metadata-only chunks.
  SseChunk? parseSseDataPayload(String payload) {
    final trimmed = payload.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (trimmed == '[DONE]') {
      return const SseChunk(content: '', isDone: true);
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return null;
    }

    if (decoded is! Map<String, dynamic>) {
      return null;
    }

    final errorObj = decoded['error'];
    if (errorObj != null) {
      throw ApiRequestException(
        message: _extractErrorFromObject(errorObj),
        statusCode: _extractStatusCodeFromError(errorObj),
        responseBody: trimmed,
      );
    }

    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      return null;
    }

    final firstChoice = choices.first;
    if (firstChoice is! Map) {
      return null;
    }

    final finishReason = firstChoice['finish_reason'] is String
        ? firstChoice['finish_reason'] as String
        : null;

    String? content;
    final delta = firstChoice['delta'];
    if (delta is Map && delta['content'] is String) {
      content = delta['content'] as String;
    } else {
      final message = firstChoice['message'];
      if (message is Map && message['content'] is String) {
        content = message['content'] as String;
      }
    }

    if (content == null && finishReason == null) {
      return null;
    }

    return SseChunk(
      content: content ?? '',
      finishReason: finishReason,
      isDone: false,
    );
  }

  /// Decodes a raw UTF-8 SSE [byteStream] into incremental assistant text deltas.
  ///
  /// Handles arbitrary multi-byte UTF-8 splits across chunks, ignores blank
  /// lines, SSE comments (`:` prefix), and non-`data:` fields, stops
  /// immediately upon `[DONE]`, and propagates downstream cancellation
  /// immediately to [byteStream].
  Stream<String> parseSseByteStream(Stream<List<int>> byteStream) {
    late final StreamController<String> controller;
    StreamSubscription<List<int>>? byteSubscription;
    final buffer = StringBuffer();
    var stopped = false;

    void handleLine(String line) {
      if (stopped || controller.isClosed) {
        return;
      }
      if (line.isEmpty || line.startsWith(':')) {
        return;
      }
      if (!line.startsWith('data:')) {
        return;
      }

      var payload = line.substring(5);
      if (payload.startsWith(' ')) {
        payload = payload.substring(1);
      }

      final SseChunk? chunk;
      try {
        chunk = parseSseDataPayload(payload);
      } on ApiRequestException catch (error, stackTrace) {
        stopped = true;
        final sub = byteSubscription;
        byteSubscription = null;
        if (sub != null) {
          unawaited(sub.cancel());
        }
        if (!controller.isClosed) {
          controller.addError(error, stackTrace);
          unawaited(controller.close());
        }
        return;
      }

      if (chunk == null) {
        return;
      }
      if (chunk.isDone) {
        stopped = true;
        final sub = byteSubscription;
        byteSubscription = null;
        if (sub != null) {
          unawaited(sub.cancel());
        }
        if (!controller.isClosed) {
          unawaited(controller.close());
        }
        return;
      }
      if (chunk.content.isNotEmpty) {
        buffer.write(chunk.content);
        controller.add(chunk.content);
      }
    }

    controller = StreamController<String>(
      onListen: () {
        final lineSink = _CallbackLineSink(handleLine);
        final stringSink = const LineSplitter().startChunkedConversion(
          lineSink,
        );
        final byteSink = const Utf8Decoder(
          allowMalformed: true,
        ).startChunkedConversion(stringSink);

        byteSubscription = byteStream.listen(
          (chunk) {
            if (stopped || controller.isClosed) {
              return;
            }
            byteSink.add(chunk);
          },
          onError: (Object error, StackTrace stackTrace) {
            byteSubscription = null;
            if (stopped || controller.isClosed) {
              return;
            }
            stopped = true;
            if (error is ApiRequestException ||
                error is StreamInterruptedException) {
              controller.addError(error, stackTrace);
            } else {
              controller.addError(
                StreamInterruptedException.withDetails(
                  partialContent: buffer.toString(),
                  cause: error,
                ),
                stackTrace,
              );
            }
            unawaited(controller.close());
          },
          onDone: () {
            byteSubscription = null;
            if (!stopped && !controller.isClosed) {
              byteSink.close();
              if (!controller.isClosed) {
                unawaited(controller.close());
              }
            }
          },
          cancelOnError: true,
        );
      },
      onPause: () {
        byteSubscription?.pause();
      },
      onResume: () {
        byteSubscription?.resume();
      },
      onCancel: () {
        stopped = true;
        final sub = byteSubscription;
        byteSubscription = null;
        return sub?.cancel();
      },
    );

    return controller.stream;
  }

  /// Streams incremental text deltas from an OpenAI-compatible
  /// `/chat/completions` endpoint.
  ///
  /// Reuses a keep-alive [http.Client] across consecutive turns to avoid
  /// repeated TLS handshakes on mobile, while immediately aborting and closing
  /// the underlying client on cancellation, timeout, or disposal.
  Stream<String> streamChatCompletion({
    required RouterSettingsModel settings,
    required List<Map<String, String>> messages,
    double? temperature,
    int? maxTokens,
    List<String>? stop,
  }) {
    late final StreamController<String> controller;
    StreamSubscription<String>? upstreamSubscription;
    http.Client? scopedClient;
    var usingSharedClient = false;
    var cancelled = false;

    void closeScopedClient({bool abortShared = false}) {
      final clientToClose = scopedClient;
      if (clientToClose != null) {
        scopedClient = null;
        if (_activeScopedClients.remove(clientToClose)) {
          clientToClose.close();
        }
      }
      if (abortShared && usingSharedClient) {
        usingSharedClient = false;
        final shared = _sharedClient;
        _sharedClient = null;
        shared?.close();
      }
    }

    Future<void> cleanup({bool abortShared = false}) async {
      final sub = upstreamSubscription;
      upstreamSubscription = null;
      try {
        if (sub != null) {
          await sub.cancel();
        }
      } finally {
        closeScopedClient(abortShared: abortShared);
      }
    }

    controller = StreamController<String>(
      onListen: () async {
        if (_disposed) {
          controller.addError(
            const AppException('ApiService has already been disposed.'),
          );
          await controller.close();
          return;
        }

        if (!settings.isConfigured) {
          controller.addError(const MissingApiConfigException());
          await controller.close();
          return;
        }

        final Uri uri;
        try {
          uri = buildChatCompletionsUri(settings.baseUrl);
        } catch (error, stackTrace) {
          controller.addError(error, stackTrace);
          await controller.close();
          return;
        }

        final http.Client activeClient;
        if (_injectedClient != null) {
          activeClient = _injectedClient;
        } else if (_customClientFactory != null) {
          final created = _customClientFactory();
          scopedClient = created;
          _activeScopedClients.add(created);
          activeClient = created;
        } else {
          usingSharedClient = true;
          activeClient = _sharedClient ??= http.Client();
        }

        try {
          final requestBody = <String, dynamic>{
            'model': settings.modelId.trim(),
            'messages': messages,
            'stream': true,
            'temperature': ?temperature,
            'max_tokens': ?maxTokens,
            if (stop != null && stop.isNotEmpty) 'stop': stop,
          };

          final request = http.Request('POST', uri)
            ..headers.addAll(<String, String>{
              'Authorization': 'Bearer ${settings.apiKey.trim()}',
              'Content-Type': 'application/json',
              'Accept': 'text/event-stream',
              'Cache-Control': 'no-cache',
              'Connection': 'keep-alive',
            })
            ..body = jsonEncode(requestBody);

          final response = await activeClient
              .send(request)
              .timeout(connectionTimeout);

          if (cancelled) {
            unawaited(
              response.stream.listen((_) {}, onError: (_, _) {}).cancel(),
            );
            closeScopedClient(abortShared: true);
            return;
          }

          if (response.statusCode < 200 || response.statusCode >= 300) {
            final errorBody = await response.stream.bytesToString();
            if (!cancelled && !controller.isClosed) {
              controller.addError(
                ApiRequestException(
                  statusCode: response.statusCode,
                  message: _extractHttpErrorMessage(
                    errorBody,
                    response.statusCode,
                  ),
                  responseBody: errorBody,
                ),
              );
              await controller.close();
            }
            closeScopedClient();
            return;
          }

          final contentType = (response.headers['content-type'] ?? '')
              .toLowerCase();
          if (contentType.contains('text/html')) {
            final htmlBody = await response.stream.bytesToString();
            if (!cancelled && !controller.isClosed) {
              controller.addError(
                ApiRequestException(
                  statusCode: response.statusCode,
                  message: 'Unexpected HTML response from API endpoint. Verify your URL in Settings.',
                  responseBody: htmlBody,
                ),
              );
              await controller.close();
            }
            closeScopedClient();
            return;
          }

          if (contentType.contains('application/json') &&
              !contentType.contains('text/event-stream')) {
            final rawBody = await response.stream.bytesToString();
            if (!cancelled && !controller.isClosed) {
              final chunk = parseSseDataPayload(rawBody);
              if (chunk != null && chunk.content.isNotEmpty) {
                controller.add(chunk.content);
              } else {
                final topLevelError = _extractUnexpectedJsonError(rawBody);
                if (topLevelError != null) {
                  controller.addError(
                    ApiRequestException(
                      statusCode: response.statusCode,
                      message: topLevelError,
                      responseBody: rawBody,
                    ),
                  );
                }
              }
              await controller.close();
            }
            closeScopedClient();
            return;
          }

          final parsedStream = parseSseByteStream(response.stream);
          upstreamSubscription = parsedStream.listen(
            (delta) {
              if (!cancelled && !controller.isClosed) {
                controller.add(delta);
              }
            },
            onError: (Object error, StackTrace stackTrace) async {
              upstreamSubscription = null;
              if (!cancelled && !controller.isClosed) {
                controller.addError(error, stackTrace);
                await controller.close();
              }
              closeScopedClient();
            },
            onDone: () async {
              upstreamSubscription = null;
              if (!cancelled && !controller.isClosed) {
                await controller.close();
              }
              closeScopedClient();
            },
            cancelOnError: true,
          );
        } on TimeoutException catch (error, stackTrace) {
          if (!cancelled && !controller.isClosed) {
            controller.addError(
              ApiRequestException(
                message:
                    'Connection to API timed out after ${connectionTimeout.inSeconds} seconds.',
                cause: error,
              ),
              stackTrace,
            );
            await controller.close();
          }
          closeScopedClient(abortShared: true);
        } on AppException catch (error, stackTrace) {
          if (!cancelled && !controller.isClosed) {
            controller.addError(error, stackTrace);
            await controller.close();
          }
          closeScopedClient();
        } catch (error, stackTrace) {
          if (!cancelled && !controller.isClosed) {
            controller.addError(
              ApiRequestException(
                message: 'Failed to communicate with API.',
                cause: error,
              ),
              stackTrace,
            );
            await controller.close();
          }
          closeScopedClient(abortShared: true);
        }
      },
      onPause: () {
        upstreamSubscription?.pause();
      },
      onResume: () {
        upstreamSubscription?.resume();
      },
      onCancel: () async {
        cancelled = true;
        await cleanup(abortShared: true);
      },
    );

    return controller.stream;
  }

  /// Executes a single non-streaming OpenAI-compatible `/chat/completions`
  /// request and returns the assistant message text.
  ///
  /// Used by lightweight background tasks such as Long-Term Memory fact
  /// extraction and hierarchical summary compression. Supports [modelOverride]
  /// so background jobs can run on a faster/cheaper tier model without
  /// altering the user's primary chat model.
  Future<String> createChatCompletion({
    required RouterSettingsModel settings,
    required List<Map<String, String>> messages,
    String? modelOverride,
    double? temperature,
    int? maxTokens,
    List<String>? stop,
  }) async {
    if (_disposed) {
      throw const AppException('ApiService has already been disposed.');
    }

    if (!settings.isConfigured) {
      throw const MissingApiConfigException();
    }

    final uri = buildChatCompletionsUri(settings.baseUrl);
    final effectiveModel =
        (modelOverride != null && modelOverride.trim().isNotEmpty)
        ? modelOverride.trim()
        : settings.modelId.trim();

    http.Client? scopedClient;
    var usingSharedClient = false;
    final http.Client activeClient;
    if (_injectedClient != null) {
      activeClient = _injectedClient;
    } else if (_customClientFactory != null) {
      final created = _customClientFactory();
      scopedClient = created;
      _activeScopedClients.add(created);
      activeClient = created;
    } else {
      usingSharedClient = true;
      activeClient = _sharedClient ??= http.Client();
    }

    void closeScopedClient({bool abortShared = false}) {
      final clientToClose = scopedClient;
      if (clientToClose != null) {
        scopedClient = null;
        if (_activeScopedClients.remove(clientToClose)) {
          clientToClose.close();
        }
      }
      if (abortShared && usingSharedClient) {
        usingSharedClient = false;
        final shared = _sharedClient;
        _sharedClient = null;
        shared?.close();
      }
    }

    try {
      final requestBody = <String, dynamic>{
        'model': effectiveModel,
        'messages': messages,
        'stream': false,
        'temperature': ?temperature,
        'max_tokens': ?maxTokens,
        if (stop != null && stop.isNotEmpty) 'stop': stop,
      };

      final request = http.Request('POST', uri)
        ..headers.addAll(<String, String>{
          'Authorization': 'Bearer ${settings.apiKey.trim()}',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Cache-Control': 'no-cache',
          'Connection': 'keep-alive',
        })
        ..body = jsonEncode(requestBody);

      final response = await activeClient
          .send(request)
          .timeout(connectionTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorBody = await response.stream.bytesToString();
        throw ApiRequestException(
          statusCode: response.statusCode,
          message: _extractHttpErrorMessage(errorBody, response.statusCode),
          responseBody: errorBody,
        );
      }

      final contentType = (response.headers['content-type'] ?? '')
          .toLowerCase();
      if (contentType.contains('text/html')) {
        final htmlBody = await response.stream.bytesToString();
        throw ApiRequestException(
          statusCode: response.statusCode,
          message: 'Unexpected HTML response from API endpoint. Verify your URL in Settings.',
          responseBody: htmlBody,
        );
      }

      if (contentType.contains('text/event-stream')) {
        final buffer = StringBuffer();
        await for (final chunk in parseSseByteStream(response.stream)) {
          buffer.write(chunk);
        }
        return buffer.toString().trim();
      }

      final rawBody = await response.stream.bytesToString();
      final chunk = parseSseDataPayload(rawBody);
      if (chunk != null) {
        return chunk.content.trim();
      }

      final topLevelError = _extractUnexpectedJsonError(rawBody);
      if (topLevelError != null) {
        throw ApiRequestException(
          statusCode: response.statusCode,
          message: topLevelError,
          responseBody: rawBody,
        );
      }
      return '';
    } on TimeoutException catch (error) {
      closeScopedClient(abortShared: true);
      throw ApiRequestException(
        message:
            'Connection to API timed out after ${connectionTimeout.inSeconds} seconds.',
        cause: error,
      );
    } on AppException {
      rethrow;
    } catch (error) {
      closeScopedClient(abortShared: true);
      throw ApiRequestException(
        message: 'Failed to communicate with API.',
        cause: error,
      );
    } finally {
      closeScopedClient();
    }
  }

  String? _extractUnexpectedJsonError(String rawBody) {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'] ?? decoded['message'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  String _extractHttpErrorMessage(String responseBody, int statusCode) {
    final trimmed = responseBody.trim();
    if (trimmed.isNotEmpty) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          if (decoded['error'] != null) {
            return _extractErrorFromObject(decoded['error']);
          }
          final topMessage = decoded['message'];
          if (topMessage is String && topMessage.trim().isNotEmpty) {
            return topMessage.trim();
          }
        }
      } on FormatException {
        // Fall back to raw response body excerpt below.
      }

      const maxLength = 240;
      if (trimmed.length <= maxLength) {
        return trimmed;
      }
      return '${trimmed.substring(0, maxLength)}...';
    }

    return 'API request failed with HTTP status $statusCode.';
  }

  String _extractErrorFromObject(Object errorObj) {
    if (errorObj is Map) {
      final message = errorObj['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
      return jsonEncode(errorObj);
    }
    if (errorObj is String && errorObj.trim().isNotEmpty) {
      return errorObj.trim();
    }
    return 'API returned an error.';
  }

  int? _extractStatusCodeFromError(Object errorObj) {
    if (errorObj is Map) {
      final code = errorObj['code'] ?? errorObj['status'];
      if (code is int && code >= 100 && code <= 599) {
        return code;
      }
    }
    return null;
  }
}

class _CallbackLineSink implements Sink<String> {
  _CallbackLineSink(this._onLine);

  final void Function(String line) _onLine;

  @override
  void add(String data) => _onLine(data);

  @override
  void close() {}
}
