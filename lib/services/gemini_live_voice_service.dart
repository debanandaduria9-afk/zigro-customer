import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/api_constants.dart';
import 'api_service.dart';
import 'location_service.dart';

enum GeminiLiveEventType {
  connecting,
  connected,
  listening,
  inputTranscript,
  outputTranscript,
  speaking,
  interrupted,
  turnComplete,
  toolResult,
  reconnecting,
  error,
  closed,
}

class GeminiLiveEvent {
  const GeminiLiveEvent(this.type, {this.text, this.data});

  final GeminiLiveEventType type;
  final String? text;
  final Map<String, dynamic>? data;
}

class GeminiLiveVoiceService {
  GeminiLiveVoiceService({ApiService? api}) : _api = api ?? ApiService();

  static const EventChannel _inputChannel =
      EventChannel('com.example.customer/assistant_pcm_input');
  static const MethodChannel _audioChannel =
      MethodChannel('com.example.customer/assistant_pcm_audio');
  static const MethodChannel _voiceChannel =
      MethodChannel('com.example.customer/assistant_voice');

  final ApiService _api;
  final StreamController<GeminiLiveEvent> _events =
      StreamController<GeminiLiveEvent>.broadcast();
  WebSocket? _socket;
  StreamSubscription<dynamic>? _socketSubscription;
  StreamSubscription<dynamic>? _microphoneSubscription;
  Completer<void>? _setupCompleter;
  String? _sessionUuid;
  String? _model;
  Map<String, dynamic>? _sessionSetup;
  String? _resumptionHandle;
  String _inputTranscript = '';
  String _outputTranscript = '';
  Map<String, dynamic>? _usage;
  Timer? _persistTimer;
  Timer? _usageLimitTimer;
  DateTime? _fallbackDeadline;
  int? _reservedFreeSeconds;
  bool _ready = false;
  bool _setupInProgress = false;
  bool _muted = false;
  bool _disposed = false;
  bool _receivedAudioThisTurn = false;

  Stream<GeminiLiveEvent> get events => _events.stream;
  bool get isConnected => _ready && _socket?.readyState == WebSocket.open;
  String? get model => _model;

  Future<void> connect(String sessionUuid) async {
    if (_disposed) return;
    _sessionUuid = sessionUuid;
    _emit(GeminiLiveEventType.connecting);
    Object? lastError;
    String? requestedModel;

    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        await _connectAttempt(sessionUuid, requestedModel);
        return;
      } catch (error) {
        lastError = error;
        final failedModel = _model;
        if (kDebugMode) {
          debugPrint('Gemini Live attempt ${attempt + 1} failed for $failedModel: $error');
        }
        if (attempt == 0) {
          requestedModel = failedModel;
        } else {
          requestedModel = failedModel == 'gemini-3.1-flash-live-preview'
              ? 'gemini-2.5-flash-native-audio-preview-12-2025'
              : 'gemini-3.1-flash-live-preview';
        }
        if (attempt < 2) {
          await Future<void>.delayed(Duration(seconds: 1 << attempt));
        }
      }
    }

    _setupInProgress = false;
    final failure = lastError ?? StateError('Gemini Live is unavailable.');
    _emit(GeminiLiveEventType.error, text: failure.toString());
    throw failure;
  }

  Future<void> _connectAttempt(String sessionUuid, String? requestedModel) async {
    _setupInProgress = true;
    _setupCompleter = Completer<void>();
    await _closeSocket();

    final response = await _api.post(
      ApiConstants.assistantStreamToken(sessionUuid),
      data: requestedModel == null ? null : {'model': requestedModel},
    );
    final raw = response['data'];
    if (raw is! Map) throw StateError('Gemini Live configuration is missing.');
    final config = Map<String, dynamic>.from(raw);
    _fallbackDeadline = DateTime.tryParse(config['fallback_at']?.toString() ?? '')?.toLocal();
    final usageConfig = config['usage'];
    _reservedFreeSeconds = usageConfig is Map
        ? int.tryParse('${usageConfig['reserved_free_seconds'] ?? ''}')
        : null;
    _scheduleUsageLimit(config['fallback_at']?.toString());
    final token = config['token']?.toString();
    final websocketUrl = config['websocket_url']?.toString();
    if (token == null || token.isEmpty || websocketUrl == null || websocketUrl.isEmpty) {
      throw StateError('Gemini Live token was not issued.');
    }
    final backendModel = config['model']?.toString();
    _model = requestedModel ?? backendModel;
    if (_model == null || _model!.isEmpty) {
      throw StateError('Gemini Live model is missing from session configuration.');
    }
    final rawSetup = config['setup'];
    if (rawSetup is! Map) {
      throw StateError('Gemini Live setup is missing from session configuration.');
    }
    _sessionSetup = Map<String, dynamic>.from(rawSetup);
    if (requestedModel != null) {
      _sessionSetup!['model'] = requestedModel.startsWith('models/')
          ? requestedModel
          : 'models/$requestedModel';
      if (kDebugMode && backendModel != requestedModel) {
        debugPrint(
          'Gemini Live overriding backend model $backendModel with $requestedModel for this unconstrained token.',
        );
      }
    }
    final liveUri = Uri.parse(websocketUrl).replace(
      queryParameters: {
        ...Uri.parse(websocketUrl).queryParameters,
        'access_token': token,
      },
    );
    _socket = await WebSocket.connect(liveUri.toString())
        .timeout(const Duration(seconds: 15));
    _socketSubscription = _socket!.listen(
      _handleServerMessage,
      onError: (Object error, StackTrace stack) => _handleSocketError(error),
      onDone: _handleSocketDone,
      cancelOnError: false,
    );
    if (kDebugMode) {
      debugPrint('Gemini Live sending setup for $_model');
    }
    _socket!.add(jsonEncode({'setup': _sessionSetup}));
    try {
      await _setupCompleter!.future.timeout(
        const Duration(seconds: 25),
        onTimeout: () => throw TimeoutException(
          'Gemini Live WebSocket opened but setup was not accepted.',
        ),
      );
      _setupInProgress = false;
    } catch (_) {
      if (!(_setupCompleter?.isCompleted ?? true)) {
        _setupCompleter!.complete();
      }
      await _closeSocket();
      rethrow;
    }
  }

  Future<void> startListening() async {
    if (!isConnected) throw StateError('Gemini Live is not connected.');
    await _audioChannel.invokeMethod('clearPlayback');
    await _microphoneSubscription?.cancel();
    _microphoneSubscription = _inputChannel.receiveBroadcastStream().listen(
      (dynamic chunk) {
        if (_muted || !isConnected || chunk is! Uint8List) return;
        _send({
          'realtimeInput': {
            'audio': {
              'data': base64Encode(chunk),
              'mimeType': 'audio/pcm;rate=16000',
            },
          },
        });
      },
      onError: (Object error) => _emit(GeminiLiveEventType.error, text: error.toString()),
    );
    await _audioChannel.invokeMethod('startCapture');
    _emit(GeminiLiveEventType.listening);
  }

  Future<void> stopListening() async {
    await _audioChannel.invokeMethod('stopCapture');
    await _microphoneSubscription?.cancel();
    _microphoneSubscription = null;
  }

  void sendText(String text) {
    final value = text.trim();
    if (value.isEmpty || !isConnected) return;
    _send({
      'clientContent': {
        'turns': [
          {
            'role': 'user',
            'parts': [
              {'text': value},
            ],
          }
        ],
        'turnComplete': true,
      },
    });
  }

  Future<void> interrupt() async {
    await _audioChannel.invokeMethod('clearPlayback');
    _emit(GeminiLiveEventType.interrupted);
  }

  Future<void> mute(bool muted) async {
    _muted = muted;
    if (muted) await stopListening();
  }

  Future<void> reconnect() async {
    final session = _sessionUuid;
    if (session == null || _disposed) return;
    _emit(GeminiLiveEventType.reconnecting);
    await connect(session);
  }

  void _handleServerMessage(dynamic raw) {
    final String payload;
    if (raw is String) {
      payload = raw;
    } else if (raw is List<int>) {
      payload = utf8.decode(raw);
    } else {
      if (kDebugMode) {
        debugPrint('Gemini Live ignored unsupported frame type: ${raw.runtimeType}');
      }
      return;
    }
    final decoded = jsonDecode(payload);
    if (decoded is! Map) return;
    final message = Map<String, dynamic>.from(decoded);
    if (kDebugMode) {
      debugPrint('Gemini Live event: ${message.keys.join(', ')}');
    }
    final serverError = message['error'];
    if (serverError is Map) {
      final errorMessage = serverError['message']?.toString() ??
          'Gemini Live rejected the session setup.';
      if (!(_setupCompleter?.isCompleted ?? true)) {
        _setupCompleter!.completeError(StateError(errorMessage));
      }
      _handleSocketError(StateError(errorMessage));
      return;
    }
    if (message.containsKey('setupComplete') ||
        message.containsKey('setup_complete')) {
      _ready = true;
      if (!(_setupCompleter?.isCompleted ?? true)) {
        _setupCompleter!.complete();
      }
      _emit(GeminiLiveEventType.connected, data: {
        'model': _model,
        'fallback_at': _fallbackDeadline?.toIso8601String(),
        'reserved_free_seconds': _reservedFreeSeconds,
      });
    }

    final serverContent = message['serverContent'] ?? message['server_content'];
    if (serverContent is Map) {
      final content = Map<String, dynamic>.from(serverContent);
      final input = _transcriptionText(
        content['inputTranscription'] ?? content['input_transcription'],
      );
      if (input.isNotEmpty) {
        _receivedAudioThisTurn = false;
        _inputTranscript = _mergeTranscript(_inputTranscript, input);
        _emit(GeminiLiveEventType.inputTranscript, text: _inputTranscript);
      }
      final output = _transcriptionText(
        content['outputTranscription'] ?? content['output_transcription'],
      );
      if (output.isNotEmpty) {
        _outputTranscript = _mergeTranscript(_outputTranscript, output);
        _emit(GeminiLiveEventType.outputTranscript, text: _outputTranscript);
      }
      _playModelAudio(content['modelTurn'] ?? content['model_turn']);
      if (content['interrupted'] == true) {
        unawaited(interrupt());
      }
      if (content['turnComplete'] == true || content['turn_complete'] == true) {
        if (!_receivedAudioThisTurn && _outputTranscript.trim().isNotEmpty) {
          unawaited(_voiceChannel.invokeMethod('speak', {
            'text': _outputTranscript.trim(),
            'language': _speechLanguageFor(_outputTranscript),
          }));
        }
        _emit(GeminiLiveEventType.turnComplete);
        _persistTimer?.cancel();
        _persistTimer = Timer(const Duration(seconds: 1), () => unawaited(_persistTurn()));
      }
    }

    final toolCall = message['toolCall'] ?? message['tool_call'];
    if (toolCall is Map) {
      final calls = toolCall['functionCalls'] ?? toolCall['function_calls'];
      if (calls is List) unawaited(_handleToolCalls(calls));
    }
    final resume = message['sessionResumptionUpdate'] ??
        message['session_resumption_update'];
    if (resume is Map &&
        (resume['newHandle'] != null || resume['new_handle'] != null)) {
      _resumptionHandle =
          (resume['newHandle'] ?? resume['new_handle']).toString();
    }
    final usage = message['usageMetadata'] ?? message['usage_metadata'];
    if (usage is Map) _usage = Map<String, dynamic>.from(usage);
    if (message.containsKey('goAway') || message.containsKey('go_away')) {
      unawaited(reconnect());
    }
  }

  String _transcriptionText(dynamic value) {
    if (value is Map) return value['text']?.toString().trim() ?? '';
    return '';
  }

  String _mergeTranscript(String current, String next) {
    final previous = current.trim();
    final addition = next.trim();
    if (previous.isEmpty || addition.startsWith(previous)) return addition;
    if (previous.endsWith(addition)) return previous;
    return '$previous $addition'.trim();
  }

  void _playModelAudio(dynamic modelTurn) {
    if (modelTurn is! Map) return;
    final parts = modelTurn['parts'];
    if (parts is! List) return;
    for (final rawPart in parts) {
      if (rawPart is! Map) continue;
      final inlineData = rawPart['inlineData'] ?? rawPart['inline_data'];
      if (inlineData is Map && inlineData['data'] != null) {
        final bytes = base64Decode(inlineData['data'].toString());
        _receivedAudioThisTurn = true;
        _emit(GeminiLiveEventType.speaking);
        unawaited(_audioChannel.invokeMethod('playChunk', {'bytes': bytes}));
      }
    }
  }

  Future<void> _handleToolCalls(List<dynamic> calls) async {
    final responses = <Map<String, dynamic>>[];
    for (final rawCall in calls) {
      if (rawCall is! Map) continue;
      final call = Map<String, dynamic>.from(rawCall);
      final id = call['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString();
      final name = call['name']?.toString() ?? '';
      var args = call['args'] is Map
          ? Map<String, dynamic>.from(call['args'] as Map)
          : <String, dynamic>{};
      try {
        if (name == 'use_current_location') {
          args = await _currentLocationArguments();
        }
        final response = await _api.post(ApiConstants.assistantLiveTool, data: {
          'session_uuid': _sessionUuid,
          'call_id': id,
          'tool_name': name,
          'arguments': args,
          'idempotency_key': args['idempotency_key'] ?? id,
        });
        final result = response['data'];
        responses.add({'id': id, 'name': name, 'response': _compactToolResponse(name, result)});
        if (result is Map) {
          _emit(GeminiLiveEventType.toolResult, data: Map<String, dynamic>.from(result));
        }
      } catch (error) {
        if (kDebugMode) {
          debugPrint('Gemini Live tool $name failed: $error');
        }
        final fallback = await _fallbackTool(name, args);
        if (fallback != null) {
          responses.add({'id': id, 'name': name, 'response': fallback});
          _emit(GeminiLiveEventType.toolResult, data: fallback);
        } else {
          responses.add({
            'id': id,
            'name': name,
            'response': {
              'ok': false,
              'error': 'The commerce service is temporarily unavailable.',
              'instruction': 'Apologize briefly and ask the user to try that request once more.',
            },
          });
        }
      }
    }
    if (responses.isNotEmpty) {
      _send({
        'toolResponse': {'functionResponses': responses},
      });
    }
  }

  Future<Map<String, dynamic>> _currentLocationArguments() async {
    final location = LocationService();
    final position = await location.getCurrentLocation(requestPermission: true);
    if (position == null) {
      throw StateError('Location permission was denied or current location is unavailable.');
    }
    final address = await location.getAddressFromLatLng(position.latitude, position.longitude);
    if (address == null ||
        (address['address'] ?? '').trim().isEmpty ||
        (address['city'] ?? '').trim().isEmpty ||
        (address['state'] ?? '').trim().isEmpty ||
        (address['pincode'] ?? '').trim().isEmpty) {
      throw StateError('Current location was found, but its complete delivery address could not be verified.');
    }
    return {
      ...address,
      'latitude': position.latitude,
      'longitude': position.longitude,
    };
  }

  Future<Map<String, dynamic>?> _fallbackCommerceTurn(String message) async {
    if (message.trim().isEmpty || _sessionUuid == null) return null;
    try {
      final response = await _api.post(ApiConstants.assistantMessage, data: {
        'session_uuid': _sessionUuid,
        'message': message.trim(),
        'source': 'gemini_live_tool_fallback',
      });
      final result = response['data'];
      if (result is Map) return Map<String, dynamic>.from(result);
    } catch (fallbackError) {
      if (kDebugMode) {
        debugPrint('Gemini Live commerce fallback failed: $fallbackError');
      }
    }
    return null;
  }

  dynamic _compactToolResponse(String name, dynamic raw) {
    if (raw is! Map) return {'ok': true};
    final source = Map<String, dynamic>.from(raw);
    final compact = <String, dynamic>{'ok': source['error'] == null};
    final reply = source['reply']?.toString();
    if (reply != null && reply.isNotEmpty) {
      compact['reply'] = reply.length > 240 ? '${reply.substring(0, 240)}...' : reply;
    }
    for (final key in ['commerce_state', 'requires_confirmation', 'wallet']) {
      if (source[key] != null) compact[key] = source[key];
    }
    final rawList = source['items'] ?? source['restaurants'] ?? source['cards'] ?? source['order_list'] ?? source['orders'];
    if (rawList is List) {
      compact['results'] = rawList.whereType<Map>().take(5).map((item) => {
        for (final key in ['id', 'order_id', 'name', 'restaurant_id', 'restaurant', 'price', 'total', 'status', 'rating', 'is_available'])
          if (item[key] != null) key: item[key],
      }).toList();
    }
    final draft = source['draft'];
    if (draft is Map) {
      compact['draft'] = {
        for (final key in ['id', 'order_type', 'payment_method', 'coupon_code', 'requires_confirmation'])
          if (draft[key] != null) key: draft[key],
        if (draft['restaurant'] is Map) 'restaurant': {
          'id': draft['restaurant']['id'], 'name': draft['restaurant']['name'],
        },
        if (draft['items'] is List) 'items': (draft['items'] as List).whereType<Map>().map((item) => {
          'id': item['id'] ?? item['menu_item_id'], 'name': item['name'], 'quantity': item['quantity'],
        }).toList(),
      };
    }
    final quote = source['quote'];
    if (quote is Map) {
      compact['quote'] = {
        for (final key in ['subtotal', 'delivery_fee', 'tax', 'discount', 'ai_assistant_fee', 'total'])
          if (quote[key] != null) key: quote[key],
      };
    }
    final options = source['payment_options'];
    if (options is List) {
      compact['payment_options'] = options.whereType<Map>().map((option) => {
        'id': option['id'], 'label': option['label'],
      }).toList();
    }
    return compact;
  }

  String _speechLanguageFor(String text) {
    if (RegExp(r'[\u0900-\u097F]').hasMatch(text)) return 'hi-IN';
    if (RegExp(r'[\u0980-\u09FF]').hasMatch(text)) return 'bn-IN';
    if (RegExp(r'[\u0B80-\u0BFF]').hasMatch(text)) return 'ta-IN';
    if (RegExp(r'[\u0C00-\u0C7F]').hasMatch(text)) return 'te-IN';
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(text)) return 'ur-IN';
    return 'en-IN';
  }

  Future<Map<String, dynamic>?> _fallbackTool(
    String name,
    Map<String, dynamic> args,
  ) async {
    try {
      dynamic response;
      final toolArgs = {
        ...args,
        if (_sessionUuid != null) 'session_uuid': _sessionUuid,
      };
      switch (name) {
        case 'commerce_turn':
          return _fallbackCommerceTurn(toolArgs['message']?.toString() ?? '');
        case 'search_menu':
          response = await _api.post(ApiConstants.assistantSearchFood, data: toolArgs);
        case 'search_restaurants':
          response = await _api.post(ApiConstants.assistantSearchRestaurants, data: toolArgs);
        case 'recent_orders':
          response = await _api.get(ApiConstants.assistantRecentOrders);
        case 'order_status':
          response = await _api.get(ApiConstants.assistantOrderStatus);
        default:
          return null;
      }
      final result = response['data'];
      return result is Map ? Map<String, dynamic>.from(result) : null;
    } catch (error) {
      if (kDebugMode) debugPrint('Gemini Live direct tool fallback failed: $error');
      return null;
    }
  }

  Future<void> _persistTurn() async {
    if ((_inputTranscript.isEmpty && _outputTranscript.isEmpty) || _sessionUuid == null) return;
    final input = _inputTranscript;
    final output = _outputTranscript;
    _inputTranscript = '';
    _outputTranscript = '';
    try {
      await _api.post(ApiConstants.assistantLiveTurn, data: {
        'session_uuid': _sessionUuid,
        'input_transcript': input,
        'output_transcript': output,
        'usage': _usage,
        'resumption_handle': _resumptionHandle,
      });
    } catch (_) {
      // A failed transcript write must never interrupt the live conversation.
    }
  }

  void _send(Map<String, dynamic> message) {
    if (_socket?.readyState == WebSocket.open) _socket!.add(jsonEncode(message));
  }

  void _handleSocketError(Object error) {
    _ready = false;
    if (!(_setupCompleter?.isCompleted ?? true)) {
      _setupCompleter!.completeError(error);
    }
    if (!_setupInProgress) {
      _emit(GeminiLiveEventType.error, text: error.toString());
    }
  }

  void _handleSocketDone() {
    _ready = false;
    final code = _socket?.closeCode;
    final reason = _socket?.closeReason;
    final detail = [
      if (code != null) 'code $code',
      if (reason != null && reason.trim().isNotEmpty) reason.trim(),
    ].join(': ');
    final message = detail.isEmpty
        ? 'Gemini Live closed before setup completed.'
        : 'Gemini Live closed before setup completed ($detail).';
    if (kDebugMode) debugPrint(message);
    if (!(_setupCompleter?.isCompleted ?? true)) {
      _setupCompleter!.completeError(StateError(message));
    }
    if (!_disposed && !_setupInProgress) {
      _emit(GeminiLiveEventType.closed, text: message);
    }
  }

  void _emit(GeminiLiveEventType type, {String? text, Map<String, dynamic>? data}) {
    if (!_events.isClosed) _events.add(GeminiLiveEvent(type, text: text, data: data));
  }

  Future<void> _closeSocket() async {
    _ready = false;
    await _socketSubscription?.cancel();
    _socketSubscription = null;
    await _socket?.close();
    _socket = null;
  }

  void _scheduleUsageLimit(String? fallbackAt) {
    _usageLimitTimer?.cancel();
    final deadline = DateTime.tryParse(fallbackAt ?? '')?.toLocal();
    if (deadline == null) return;
    final remaining = deadline.difference(DateTime.now());
    _usageLimitTimer = Timer(remaining.isNegative ? Duration.zero : remaining, () async {
      if (_disposed) return;
      await stopListening();
      await _closeSocket();
      _emit(
        GeminiLiveEventType.closed,
        text: 'Free Gemini minutes ended. AI Assistant fallback is ready.',
      );
    });
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _persistTimer?.cancel();
    _usageLimitTimer?.cancel();
    await stopListening();
    await _closeSocket();
    await _audioChannel.invokeMethod('stopAudio');
    await _events.close();
  }
}
