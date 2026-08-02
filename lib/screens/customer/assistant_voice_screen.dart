import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../config/api_constants.dart';
import '../../models/menu_item.dart';
import '../../providers/assistant_settings_provider.dart';
import '../../services/api_service.dart';
import '../../services/assistant_order_payment_service.dart';
import '../../services/gemini_live_voice_service.dart';
import '../../widgets/customer/menu_item_card.dart';
import '../../widgets/customer/restaurant_card.dart';

const _assistantInk = Color(0xFF172033);
const _assistantMuted = Color(0xFF667085);
const _assistantSurface = Color(0xFFFFFFFF);
const _assistantSoft = Color(0xFFF3F6FC);
const _assistantBorder = Color(0xFFE3E8F1);
const _assistantBlue = Color(0xFF1A73E8);

enum AssistantVoiceState {
  idle,
  permissionRequired,
  connecting,
  listening,
  understanding,
  findingStores,
  checkingAvailability,
  preparingRecommendation,
  speaking,
  confirmationRequired,
  error,
}

class AssistantVoiceScreen extends StatefulWidget {
  const AssistantVoiceScreen({super.key, this.serviceType = 'food'});

  final String serviceType;

  @override
  State<AssistantVoiceScreen> createState() => _AssistantVoiceScreenState();
}

class _AssistantVoiceScreenState extends State<AssistantVoiceScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const MethodChannel _assistantVoiceChannel =
      MethodChannel('com.example.customer/assistant_voice');
  final ApiService _api = ApiService();
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _textController = TextEditingController();
  final GeminiLiveVoiceService _liveVoice = GeminiLiveVoiceService();
  final AssistantOrderPaymentService _paymentService = AssistantOrderPaymentService();
  StreamSubscription<GeminiLiveEvent>? _liveEventSubscription;
  late final AnimationController _orbController;
  late final AnimationController _waveController;

  AssistantVoiceState _state = AssistantVoiceState.idle;
  String? _sessionUuid;
  String _subtitle = 'Tap the orb and speak naturally.';
  String _assistantReply = 'I can help with takeaway, delivery, coupons, and reorders.';
  String _language = 'Auto';
  String _detectedLanguage = 'en';
  String? _error;
  bool _muted = false;
  bool _speechReady = false;
  bool _speechDispatched = false;
  String _pendingSpeech = '';
  bool _liveBridgeReady = false;
  String? _liveFailureReason;
  List<Map<String, dynamic>> _cards = [];
  List<Map<String, dynamic>> _orderList = [];
  List<Map<String, dynamic>> _paymentOptions = [];
  List<Map<String, dynamic>> _addressOptions = [];
  List<String> _suggestedReplies = [];
  String _mode = 'conversation';
  String _commerceState = 'idle';
  Map<String, dynamic>? _draft;
  Map<String, dynamic>? _quote;
  Map<String, dynamic>? _clarification;
  Map<String, dynamic>? _tracking;
  double? _confidence;
  String? _activeSlot;
  bool _requiresConfirmation = false;
  bool _errorPopupVisible = false;
  Timer? _freeMinutesTimer;
  DateTime? _freeMinutesDeadline;
  Duration _remainingFreeTime = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _liveEventSubscription = _liveVoice.events.listen(_handleLiveEvent);
    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..repeat(reverse: true);
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
    unawaited(_connect());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_liveEventSubscription?.cancel());
    unawaited(_liveVoice.dispose());
    _orbController.dispose();
    _waveController.dispose();
    _speech.cancel();
    _paymentService.dispose();
    _freeMinutesTimer?.cancel();
    _textController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(_liveVoice.stopListening());
    } else if (state == AppLifecycleState.resumed &&
        !_liveBridgeReady &&
        _sessionUuid != null) {
      unawaited(_connectLive());
    }
  }

  Future<void> _connect() async {
    final assistantName = context.read<AssistantSettingsProvider>().settings.assistantName;
    setState(() {
      _state = AssistantVoiceState.connecting;
      _subtitle = 'Starting $assistantName...';
    });

    try {
      final session = await _api.post(ApiConstants.assistantSessionStart, data: {
        'source': 'customer_app',
        'service_type': widget.serviceType,
      });
      final data = session['data'] as Map?;
      _sessionUuid = data?['session_uuid']?.toString();

      if (_sessionUuid != null) {
        await _connectLive();
      }

      if (!mounted) return;
      setState(() {
        _state = AssistantVoiceState.idle;
        _subtitle = _liveBridgeReady
            ? '$assistantName is ready.'
            : 'AI Assistant is ready.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _state = AssistantVoiceState.error;
        _error = null;
        _subtitle = 'Assistant is not available right now.';
      });
      _showErrorPopup(error);
    }
  }

  Future<void> _connectLive() async {
    final session = _sessionUuid;
    if (session == null) return;
    try {
      _liveFailureReason = null;
      await _liveVoice.connect(session);
    } catch (error) {
      _liveBridgeReady = false;
      _liveFailureReason = 'Gemini Live is unavailable. AI Assistant fallback is ready.';
      debugPrint('Gemini Live bridge unavailable: $error');
      _showErrorPopup(
        error,
        message: 'Gemini Live is unavailable right now. The AI Assistant fallback is ready.',
      );
    }
  }

  String _friendlyError(Object? error) {
    final value = error?.toString().toLowerCase() ?? '';
    if (value.contains('free gemini minutes') || value.contains('minutes are exhausted')) {
      return 'Your free Gemini minutes are finished. You can continue with the AI Assistant fallback.';
    }
    if (value.contains('microphone') || value.contains('permission')) {
      return 'Microphone permission is required. Please allow microphone access and try again.';
    }
    if (value.contains('payment')) {
      return 'Payment could not be completed. Please retry or choose another payment method.';
    }
    if (value.contains('location')) {
      return 'Your location could not be verified. Please retry or select a saved address.';
    }
    if (value.contains('network') || value.contains('socket') || value.contains('timeout') ||
        value.contains('http') || value.contains('connection') || value.contains('service')) {
      return 'The assistant could not connect right now. Please check your internet connection and try again.';
    }
    return 'Something went wrong while processing your request. Please try again.';
  }

  void _showErrorPopup(Object? error, {String? message}) {
    debugPrint('Assistant technical error: $error');
    if (!mounted || _errorPopupVisible) return;
    final displayMessage = message ?? _friendlyError(error);
    _errorPopupVisible = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _errorPopupVisible = false;
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Assistant needs attention'),
          content: Text(displayMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      _errorPopupVisible = false;
    });
  }

  void _handleLiveEvent(GeminiLiveEvent event) {
    if (!mounted) return;
    final assistantName = context.read<AssistantSettingsProvider>().settings.assistantName;
    switch (event.type) {
      case GeminiLiveEventType.connecting:
      case GeminiLiveEventType.reconnecting:
        setState(() {
          _state = AssistantVoiceState.connecting;
          _subtitle = 'Connecting to $assistantName...';
        });
      case GeminiLiveEventType.connected:
        _startFreeMinutesTimer(event.data?['fallback_at']?.toString());
        setState(() {
          _liveBridgeReady = true;
          _state = AssistantVoiceState.idle;
          _subtitle = '$assistantName is ready. Tap the orb to begin.';
          _error = null;
        });
      case GeminiLiveEventType.listening:
        setState(() {
          _state = AssistantVoiceState.listening;
          _subtitle = 'Listening...';
          _error = null;
        });
      case GeminiLiveEventType.inputTranscript:
        setState(() => _subtitle = event.text ?? _subtitle);
      case GeminiLiveEventType.outputTranscript:
        setState(() {
          _assistantReply = event.text ?? _assistantReply;
          _state = AssistantVoiceState.speaking;
        });
      case GeminiLiveEventType.speaking:
        setState(() => _state = AssistantVoiceState.speaking);
      case GeminiLiveEventType.interrupted:
        setState(() {
          _state = AssistantVoiceState.listening;
          _subtitle = 'Listening...';
        });
      case GeminiLiveEventType.turnComplete:
        setState(() {
          if (_state != AssistantVoiceState.confirmationRequired) {
            _state = AssistantVoiceState.listening;
          }
        });
      case GeminiLiveEventType.toolResult:
        final data = event.data;
        setState(() {
          _applyCommercePayload(data);
          final cards = data?['cards'] ?? data?['items'] ?? data?['restaurants'];
          if (cards is List) {
            _cards = cards
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList();
          }
          final reply = data?['reply']?.toString();
          if (reply != null && reply.isNotEmpty) _assistantReply = reply;
        });
      case GeminiLiveEventType.error:
      case GeminiLiveEventType.closed:
        _freeMinutesTimer?.cancel();
        _freeMinutesDeadline = null;
        _remainingFreeTime = Duration.zero;
        final displayError = _friendlyError(event.text);
        setState(() {
          _liveBridgeReady = false;
          _state = AssistantVoiceState.idle;
          _error = null;
          _liveFailureReason = displayError;
          _subtitle = 'AI Assistant is ready. Tap the orb to continue.';
        });
        _showErrorPopup(event.text, message: displayError);
    }
  }

  Future<void> _initializeSpeech() async {
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      setState(() {
        _state = AssistantVoiceState.permissionRequired;
        _subtitle = 'Microphone permission is required for voice assistant.';
      });
      return;
    }

    _speechReady = await _speech.initialize(
      onStatus: (status) {
        if (!mounted) return;
        if (status == 'done' || status == 'notListening') {
          if (!_speechDispatched && _pendingSpeech.isNotEmpty) {
            unawaited(_dispatchRecognizedSpeech(_pendingSpeech));
            return;
          }
          setState(() {
            if (_state == AssistantVoiceState.listening) {
              _state = AssistantVoiceState.idle;
            }
          });
        }
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          _state = AssistantVoiceState.error;
          _error = null;
        });
        _showErrorPopup(error.errorMsg);
      },
    );
  }

  void _startFreeMinutesTimer(String? fallbackAt) {
    _freeMinutesTimer?.cancel();
    _freeMinutesDeadline = DateTime.tryParse(fallbackAt ?? '')?.toLocal();
    void update() {
      final deadline = _freeMinutesDeadline;
      if (!mounted || deadline == null) return;
      final remaining = deadline.difference(DateTime.now());
      setState(() => _remainingFreeTime = remaining.isNegative ? Duration.zero : remaining);
      if (remaining.isNegative || remaining == Duration.zero) {
        _freeMinutesTimer?.cancel();
      }
    }
    update();
    if (_freeMinutesDeadline != null && _remainingFreeTime > Duration.zero) {
      _freeMinutesTimer = Timer.periodic(const Duration(seconds: 1), (_) => update());
    }
  }

  String get _freeMinutesLabel {
    final totalSeconds = _remainingFreeTime.inSeconds.clamp(0, 359999);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _startListening() async {
    if (_state == AssistantVoiceState.listening) {
      if (_liveBridgeReady) {
        await _liveVoice.stopListening();
      } else {
        await _speech.stop();
      }
      setState(() => _state = AssistantVoiceState.idle);
      return;
    }

    if (_liveBridgeReady) {
      final mic = await Permission.microphone.request();
      if (!mic.isGranted) {
        setState(() {
          _state = AssistantVoiceState.permissionRequired;
          _subtitle = 'Microphone permission is required for live conversation.';
        });
        return;
      }
      try {
        await _liveVoice.startListening();
      } catch (error) {
        setState(() {
          _liveBridgeReady = false;
          _error = null;
          _subtitle = 'Starting AI Assistant...';
        });
        _showErrorPopup(error);
      }
      if (_liveBridgeReady) return;
    }

    if (!_speechReady) {
      await _initializeSpeech();
      if (!_speechReady) return;
    }

    try {
      await _assistantVoiceChannel.invokeMethod('stop');
      await _speech.cancel();
    } catch (error) {
      debugPrint('Voice input preparation failed: $error');
    }

    _pendingSpeech = '';
    _speechDispatched = false;

    setState(() {
      _state = AssistantVoiceState.listening;
      _subtitle = 'Listening...';
      _error = null;
    });

    await _speech.listen(
      listenFor: const Duration(seconds: 45),
      pauseFor: const Duration(seconds: 3),
      localeId: _language == 'Auto'
          ? null
          : (_language.toLowerCase().startsWith('hi') ? 'hi_IN' : 'en_IN'),
      partialResults: true,
      cancelOnError: false,
      listenMode: ListenMode.dictation,
      onResult: _handleSpeechResult,
    );

    if (!_speech.isListening && mounted) {
      setState(() {
        _state = AssistantVoiceState.error;
        _error = null;
      });
      _showErrorPopup('Speech recognition did not start. Microphone service unavailable.');
    }
  }

  void _handleSpeechResult(SpeechRecognitionResult result) {
    final words = result.recognizedWords.trim();
    if (words.isNotEmpty) {
      _pendingSpeech = words;
    }
    setState(() {
      _subtitle = words.isEmpty ? 'Listening...' : words;
    });

    if (result.finalResult && words.isNotEmpty) {
      unawaited(_dispatchRecognizedSpeech(words));
    }
  }

  Future<void> _dispatchRecognizedSpeech(String words) async {
    if (_speechDispatched || words.trim().isEmpty) return;
    _speechDispatched = true;
    _pendingSpeech = '';
    try {
      await _speech.stop();
    } catch (error) {
      debugPrint('Speech stop before assistant reply failed: $error');
    }

    await _sendMessage(words.trim());
  }

  Future<void> _sendMessage(String message) async {
    FocusScope.of(context).unfocus();
    if (_liveBridgeReady) {
      setState(() {
        _state = AssistantVoiceState.understanding;
        _subtitle = message;
        _error = null;
      });
      _liveVoice.sendText(message);
      return;
    }
    setState(() {
      _state = AssistantVoiceState.understanding;
      _subtitle = message;
      _assistantReply = 'Let me think about that...';
      _cards = [];
      _error = null;
    });

    try {
      final response = await _api.post(ApiConstants.assistantMessage, data: {
        'session_uuid': _sessionUuid,
        'message': message,
        'language': _language == 'Auto' ? null : _language,
        'source': 'voice',
        'service_type': widget.serviceType,
      });
      final data = response['data'] as Map?;
      final cards = data?['cards'];

      if (!mounted) return;
      final speechText =
          data?['speech_text']?.toString() ?? data?['reply']?.toString();
      setState(() {
        _applyCommercePayload(data);
        _assistantReply = speechText ??
            'I checked live data, but I need a little more detail.';
        _cards = cards is List
            ? cards.whereType<Map>().map((item) {
                return Map<String, dynamic>.from(item);
              }).toList()
            : [];
      });
      unawaited(_speakAssistantReply(speechText));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _state = AssistantVoiceState.error;
        _error = null;
        _assistantReply = 'I could not complete that request.';
      });
      _showErrorPopup(error);
    }
  }

  Future<void> _speakAssistantReply(String? text) async {
    if (_muted || text == null || text.trim().isEmpty) return;
    try {
      if (mounted) {
        setState(() => _state = AssistantVoiceState.speaking);
      }
      await _assistantVoiceChannel.invokeMethod('speak', {
        'text': text,
        'language': _language == 'Auto' ? _detectedLanguage : _language,
      });
    } catch (error) {
      debugPrint('Assistant TTS unavailable: $error');
    }
  }

  Widget _buildAppResultCard(Map<String, dynamic> card) {
    if (card['card_type'] == 'restaurant') {
      return RestaurantCard(
        restaurant: card,
        onTap: () => unawaited(_sendMessage('I choose ${card['name']}')),
      );
    }

    try {
      final item = MenuItem.fromJson(card);
      final draftItems = _draft?['items'];
      var quantity = 0;
      if (draftItems is List) {
        for (final raw in draftItems.whereType<Map>()) {
          if ((raw['menu_item_id'] ?? raw['id']).toString() == item.id.toString()) {
            quantity = int.tryParse(raw['quantity']?.toString() ?? '') ?? 0;
            break;
          }
        }
      }
      return MenuItemCard(
        item: item,
        quantity: quantity,
        orderingEnabled: false,
        onTap: () => unawaited(_sendMessage('I choose ${item.name}')),
      );
    } catch (_) {
      return _RecommendationCard(card);
    }
  }

  void _applyCommercePayload(Map? data) {
    final responseLanguage = data?['language']?.toString().trim();
    if (responseLanguage != null && responseLanguage.isNotEmpty) {
      _detectedLanguage = responseLanguage;
    }
    _commerceState = data?['commerce_state']?.toString() ?? 'idle';
    _mode = data?['mode']?.toString() ?? _mode;
    _requiresConfirmation = data?['requires_confirmation'] == true;
    _confidence = double.tryParse(data?['confidence']?.toString() ?? '');
    _activeSlot = data?['active_slot']?.toString();
    final draft = data?['draft'];
    final quote = data?['quote'];
    final clarification = data?['clarification'];
    final tracking = data?['tracking'];
    final orderList = data?['order_list'];
    final paymentOptions = data?['payment_options'];
    final addressOptions = data?['address_options'];
    final suggestedReplies = data?['suggested_replies'];
    final resultCards = data?['cards'] ?? data?['items'] ?? data?['restaurants'];
    if (resultCards is List) {
      _cards = resultCards
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    _draft = draft is Map ? Map<String, dynamic>.from(draft) : null;
    _quote = quote is Map ? Map<String, dynamic>.from(quote) : null;
    _clarification = clarification is Map
        ? Map<String, dynamic>.from(clarification)
        : null;
    _tracking = tracking is Map ? Map<String, dynamic>.from(tracking) : null;
    _orderList = orderList is List
        ? orderList
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : [];
    _paymentOptions = paymentOptions is List
        ? paymentOptions
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : [];
    _addressOptions = addressOptions is List
        ? addressOptions
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : [];
    _suggestedReplies = suggestedReplies is List
        ? suggestedReplies.map((item) => item.toString()).toList()
        : [];
    final language = data?['language']?.toString();
    if (language != null && language.isNotEmpty) {
      _language = language;
    }
    _state = _voiceStateForCommerce(_commerceState, _requiresConfirmation);
  }

  AssistantVoiceState _voiceStateForCommerce(
    String commerceState,
    bool requiresConfirmation,
  ) {
    if (requiresConfirmation || commerceState == 'awaiting_confirmation') {
      return AssistantVoiceState.confirmationRequired;
    }
    return switch (commerceState) {
      'searching_items' => AssistantVoiceState.findingStores,
      'restaurant_selection' => AssistantVoiceState.findingStores,
      'menu_selection' => AssistantVoiceState.checkingAvailability,
      'checking_availability' => AssistantVoiceState.checkingAvailability,
      'availability_check' => AssistantVoiceState.checkingAvailability,
      'cart_building' || 'coupon_selection' || 'payment_selection' =>
        AssistantVoiceState.preparingRecommendation,
      'building_draft' || 'quoting_order' =>
        AssistantVoiceState.preparingRecommendation,
      'clarification_required' => AssistantVoiceState.speaking,
      'failed' || 'handoff_required' => AssistantVoiceState.error,
      'order_placed' => AssistantVoiceState.speaking,
      _ => AssistantVoiceState.speaking,
    };
  }

  Future<void> _confirmDraft() async {
    final draftId = _draft?['id'];
    if (_sessionUuid == null || draftId is! num) return;
    final normalizedDraftId = draftId.toInt();
    setState(() {
      _state = AssistantVoiceState.understanding;
      _assistantReply = 'Placing your confirmed voice order...';
      _error = null;
    });

    try {
      final response = await _api.post(ApiConstants.assistantOrderConfirm, data: {
        'session_uuid': _sessionUuid,
        'draft_id': normalizedDraftId,
        'confirmation_phrase': 'confirm',
        'idempotency_key': 'voice-${_sessionUuid!}-$normalizedDraftId',
      });
      if (!mounted) return;
      final success = response['success'] == true;
      final responseData = response['data'];
      final order = responseData is Map && responseData['order'] is Map
          ? Map<String, dynamic>.from(responseData['order'] as Map)
          : responseData is Map
              ? Map<String, dynamic>.from(responseData)
              : <String, dynamic>{};
      final orderId = int.tryParse('${order['id'] ?? responseData?['order_id'] ?? ''}');
      final paymentMethod = order['payment_method']?.toString() ?? _draft?['payment_method']?.toString();
      var paymentSucceeded = success;
      if (success && orderId != null && ['razorpay', 'stripe', 'cashfree'].contains(paymentMethod)) {
        setState(() => _assistantReply = 'Opening secure $paymentMethod payment...');
        paymentSucceeded = await _paymentService.pay(orderId: orderId, provider: paymentMethod!);
      }
      if (!mounted) return;
      setState(() {
        _state = paymentSucceeded ? AssistantVoiceState.speaking : AssistantVoiceState.error;
        _commerceState = paymentSucceeded ? 'order_placed' : 'failed';
        _requiresConfirmation = false;
        _assistantReply = paymentSucceeded
            ? 'Payment confirmed. Opening your order tracking...'
            : (success
                ? 'Order was created, but payment was not completed. Please retry payment from your order.'
                : (response['message']?.toString() ?? 'I could not place the order.'));
      });
      unawaited(_speakAssistantReply(_assistantReply));
      if (paymentSucceeded && orderId != null && mounted) {
        Navigator.pushReplacementNamed(context, '/order/track', arguments: orderId);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _state = AssistantVoiceState.error;
        _error = null;
        _assistantReply = 'I could not place the order.';
      });
      _showErrorPopup(error);
    }
  }

  Future<void> _cancelDraft() async {
    final draftId = _draft?['id'];
    if (draftId is! num) return;
    try {
      final response =
          await _api.post(ApiConstants.assistantDraftCancel(draftId.toInt()));
      final data = response['data'] as Map?;
      if (!mounted) return;
      setState(() {
        _applyCommercePayload(data);
        _assistantReply = data?['reply']?.toString() ??
            'I cancelled the voice order draft.';
        _draft = null;
        _quote = null;
        _cards = [];
        _requiresConfirmation = false;
        _clarification = null;
        _tracking = null;
      });
      unawaited(_speakAssistantReply(_assistantReply));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _state = AssistantVoiceState.error;
        _error = null;
      });
      _showErrorPopup(error);
    }
  }

  String get _stateLabel {
    return switch (_state) {
      AssistantVoiceState.idle => 'Ready',
      AssistantVoiceState.permissionRequired => 'Permission needed',
      AssistantVoiceState.connecting => 'Connecting',
      AssistantVoiceState.listening => 'Listening',
      AssistantVoiceState.understanding => 'Understanding',
      AssistantVoiceState.findingStores => 'Finding nearby stores',
      AssistantVoiceState.checkingAvailability => 'Checking availability',
      AssistantVoiceState.preparingRecommendation => 'Preparing recommendation',
      AssistantVoiceState.speaking => 'Speaking',
      AssistantVoiceState.confirmationRequired => 'Confirmation required',
      AssistantVoiceState.error => 'Needs attention',
    };
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AssistantSettingsProvider>().settings;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FD),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFF5F8FE), Color(0xFFEEF4FF)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _AssistantTopBar(
                title: settings.assistantName,
                language: _language,
                muted: _muted,
                onClose: () => Navigator.pop(context),
                onMute: _toggleMute,
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  children: [
                    const SizedBox(height: 10),
                    Center(
                      child: _AssistantOrb(
                        animation: _orbController,
                        state: _state,
                        onTap: _startListening,
                      ),
                    ),
                    const SizedBox(height: 26),
                    Center(
                      child: _Waveform(
                        animation: _waveController,
                        active: _state == AssistantVoiceState.listening ||
                            _state == AssistantVoiceState.speaking,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _stateLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _assistantInk,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (_freeMinutesDeadline != null) ...[
                      const SizedBox(height: 10),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF2FF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBCD3F7)),
                          ),
                          child: Text(
                            'Free Gemini time  $_freeMinutesLabel',
                            style: const TextStyle(
                              color: _assistantBlue,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      _subtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _assistantMuted,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (_clarification != null) ...[
                      const SizedBox(height: 12),
                      _ClarificationCard(
                        clarification: _clarification!,
                        onChoose: (value) => unawaited(_sendMessage(value)),
                      ),
                    ],
                    if (_addressOptions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _AddressOptionPanel(
                        options: _addressOptions,
                        onChoose: (value) => unawaited(_sendMessage(value)),
                      ),
                    ],
                    if (_tracking != null) ...[
                      const SizedBox(height: 12),
                      _TrackingCard(tracking: _tracking!),
                    ],
                    const SizedBox(height: 12),
                    _AssistantReplyCard(reply: _assistantReply, error: null),
                    if (_suggestedReplies.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _SuggestedReplyChips(
                        replies: _suggestedReplies,
                        onChoose: (value) => unawaited(_sendMessage(value)),
                      ),
                    ],
                    if (_paymentOptions.isNotEmpty && _draft != null) ...[
                      const SizedBox(height: 12),
                      _PaymentOptionChips(
                        options: _paymentOptions,
                        onChoose: (value) => unawaited(_sendMessage(value)),
                      ),
                    ],
                    if (_orderList.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _OrderListPanel(
                        orders: _orderList,
                        onChoose: (value) => unawaited(_sendMessage(value)),
                      ),
                    ],
                    _CommerceDraftCard(
                      draft: _draft,
                      quote: _quote,
                      requiresConfirmation: _requiresConfirmation,
                      onConfirm: _confirmDraft,
                      onCancel: _cancelDraft,
                    ),
                    if (_cards.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      ..._cards.map(_buildAppResultCard),
                    ],
                  ],
                ),
              ),
              _KeyboardFallback(
                controller: _textController,
                onSend: () {
                  final text = _textController.text.trim();
                  if (text.isEmpty) return;
                  _textController.clear();
                  unawaited(_sendMessage(text));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleMute() async {
    setState(() => _muted = !_muted);
    await _liveVoice.mute(_muted);
    if (_muted) {
      try {
        await _assistantVoiceChannel.invokeMethod('stop');
      } catch (error) {
        debugPrint('Assistant TTS stop unavailable: $error');
      }
    }
  }

}

class _AssistantTopBar extends StatelessWidget {
  const _AssistantTopBar({
    required this.title,
    required this.language,
    required this.muted,
    required this.onClose,
    required this.onMute,
  });

  final String title;
  final String language;
  final bool muted;
  final VoidCallback onClose;
  final VoidCallback onMute;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: _assistantInk),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _assistantInk,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: _assistantSoft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _assistantBorder),
            ),
            child: Text(
              language,
              style: const TextStyle(
                color: _assistantBlue,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            onPressed: onMute,
            icon: Icon(
              muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              color: _assistantInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantOrb extends StatelessWidget {
  const _AssistantOrb({
    required this.animation,
    required this.state,
    required this.onTap,
  });

  final Animation<double> animation;
  final AssistantVoiceState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = state == AssistantVoiceState.listening ||
        state == AssistantVoiceState.speaking ||
        state == AssistantVoiceState.understanding;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final pulse = 0.5 + animation.value * 0.5;
        return GestureDetector(
          onTap: onTap,
          child: Container(
            width: 176,
            height: 176,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF56CCF2).withOpacity(active ? 0.30 + pulse * 0.20 : 0.14),
                  blurRadius: active ? 54 + pulse * 24 : 34,
                  spreadRadius: active ? 8 + pulse * 10 : 2,
                ),
                BoxShadow(
                  color: const Color(0xFFB14CFF).withOpacity(active ? 0.24 : 0.12),
                  blurRadius: 70,
                  spreadRadius: 6,
                ),
              ],
              gradient: const SweepGradient(
                colors: [
                  Color(0xFF56CCF2),
                  Color(0xFF7C4DFF),
                  Color(0xFFFF5FA2),
                  Color(0xFF56CCF2),
                ],
              ),
            ),
            child: Center(
              child: Container(
                width: 122,
                height: 122,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child: Icon(
                  state == AssistantVoiceState.listening
                      ? Icons.stop_rounded
                      : Icons.mic_rounded,
                  color: _assistantBlue,
                  size: 44,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Waveform extends StatelessWidget {
  const _Waveform({required this.animation, required this.active});

  final Animation<double> animation;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(9, (index) {
            final phase = animation.value * math.pi * 2 + index * 0.55;
            final height = active ? 16 + (math.sin(phase).abs() * 28) : 12.0;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 5,
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: _assistantBlue.withOpacity(active ? 0.82 : 0.24),
                borderRadius: BorderRadius.circular(99),
              ),
            );
          }),
        );
      },
    );
  }
}

class _AssistantReplyCard extends StatelessWidget {
  const _AssistantReplyCard({required this.reply, required this.error});

  final String reply;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _assistantSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _assistantBorder),
        boxShadow: [BoxShadow(color: const Color(0xFF2D5B9F).withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Text(
        error ?? reply,
        style: TextStyle(
          color: error == null ? _assistantInk : const Color(0xFFB42318),
          fontSize: 15,
          height: 1.38,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StateTimeline extends StatelessWidget {
  const _StateTimeline({
    required this.mode,
    required this.commerceState,
    required this.activeSlot,
    required this.confidence,
  });

  final String mode;
  final String commerceState;
  final String? activeSlot;
  final double? confidence;

  @override
  Widget build(BuildContext context) {
    final steps = const [
      'intent',
      'restaurant',
      'menu',
      'cart',
      'coupon',
      'payment',
      'confirm',
      'tracking',
    ];
    final activeIndex = switch (commerceState) {
      'intent_detected' => 0,
      'restaurant_selection' => 1,
      'menu_selection' || 'clarification_required' => 2,
      'cart_building' => 3,
      'coupon_selection' => 4,
      'payment_selection' => 5,
      'confirmation_required' || 'placing_order' => 6,
      'order_placed' || 'tracking' => 7,
      _ => 0,
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(steps.length, (index) {
              final active = index <= activeIndex;
              return Expanded(
                child: Container(
                  height: 5,
                  margin: EdgeInsets.only(right: index == steps.length - 1 ? 0 : 4),
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFF56CCF2)
                        : Colors.white.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$mode - ${commerceState.replaceAll('_', ' ')}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              if (activeSlot != null)
                Text(
                  activeSlot!,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.66),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              if (kDebugMode && confidence != null) ...[
                const SizedBox(width: 8),
                Text(
                  '${(confidence! * 100).round()}%',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.66),
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ClarificationCard extends StatelessWidget {
  const _ClarificationCard({
    required this.clarification,
    required this.onChoose,
  });

  final Map<String, dynamic> clarification;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final options = clarification['options'] is List
        ? (clarification['options'] as List)
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : <Map<String, dynamic>>[];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBCD3F7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            clarification['question']?.toString() ?? 'I need one more detail.',
            style: const TextStyle(
              color: _assistantInk,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
          if (options.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: options.map((option) {
                final label = option['label']?.toString() ?? 'Option';
                return ActionChip(
                  label: Text(label),
                  onPressed: () => onChoose(label),
                  backgroundColor: Colors.white,
                  labelStyle: const TextStyle(
                    color: Color(0xFF111827),
                    fontWeight: FontWeight.w900,
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({required this.tracking});

  final Map<String, dynamic> tracking;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _assistantSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _assistantBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.route_rounded, color: _assistantBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tracking order ${tracking['order_id'] ?? ''}',
              style: const TextStyle(
                color: _assistantInk,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard(this.data);

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final isRestaurant = data['card_type'] == 'restaurant';
    final restaurant =
        data['restaurant'] is Map ? data['restaurant'] as Map : const {};
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _assistantSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _assistantBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFFFE9DD),
              borderRadius: BorderRadius.circular(8),
            ),
            child:
                const Icon(Icons.restaurant_rounded, color: Color(0xFFFF6B00)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['name']?.toString() ?? 'Available item',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _assistantInk,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  isRestaurant
                      ? '${data['delivery_time'] ?? '--'} min  |  Rating ${data['rating'] ?? '--'}'
                      : restaurant['name']?.toString() ?? 'Store',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _assistantMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                isRestaurant
                    ? (data['is_open_now'] == true ? 'Open' : 'Closed')
                    : 'Rs ${data['price'] ?? '--'}',
                style: const TextStyle(
                  color: _assistantInk,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _assistantSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _assistantBorder),
                ),
                child: Text(
                  isRestaurant ? 'Store' : 'Menu item',
                  style: TextStyle(
                    color: _assistantBlue,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SuggestedReplyChips extends StatelessWidget {
  const _SuggestedReplyChips({
    required this.replies,
    required this.onChoose,
  });

  final List<String> replies;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: replies.take(6).map((reply) {
        return ActionChip(
          avatar: const Icon(Icons.graphic_eq_rounded, size: 17),
          label: Text(reply),
          onPressed: () => onChoose(reply),
          backgroundColor: Colors.white.withOpacity(0.92),
          labelStyle: const TextStyle(
            color: Color(0xFF111827),
            fontWeight: FontWeight.w900,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        );
      }).toList(),
    );
  }
}

class _AddressOptionPanel extends StatelessWidget {
  const _AddressOptionPanel({required this.options, required this.onChoose});

  final List<Map<String, dynamic>> options;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _assistantSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _assistantBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Delivery location',
            style: TextStyle(color: _assistantInk, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          ...options.map((option) {
            final current = option['action'] == 'request_location_permission';
            final label = option['label']?.toString() ?? 'Address';
            final detail = option['address']?.toString();
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                current ? Icons.my_location_rounded : Icons.location_on_outlined,
                color: _assistantBlue,
              ),
              title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: detail == null ? null : Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => onChoose(current ? 'Use my current location' : label),
            );
          }),
        ],
      ),
    );
  }
}

class _PaymentOptionChips extends StatelessWidget {
  const _PaymentOptionChips({
    required this.options,
    required this.onChoose,
  });

  final List<Map<String, dynamic>> options;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _assistantSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _assistantBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Payment mode',
            style: TextStyle(
              color: _assistantInk,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((option) {
              final label = option['label']?.toString() ?? 'Payment';
              final voice = option['voice']?.toString() ?? label;
              return ChoiceChip(
                label: Text(label),
                selected: false,
                onSelected: (_) => onChoose(voice),
                backgroundColor: _assistantSoft,
                labelStyle: const TextStyle(
                  color: _assistantInk,
                  fontWeight: FontWeight.w800,
                ),
                side: const BorderSide(color: _assistantBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _OrderListPanel extends StatelessWidget {
  const _OrderListPanel({
    required this.orders,
    required this.onChoose,
  });

  final List<Map<String, dynamic>> orders;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _assistantSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _assistantBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent orders',
            style: TextStyle(
              color: _assistantInk,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),
          ...orders.asMap().entries.map((entry) {
            final index = entry.key;
            final order = entry.value;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _assistantSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _assistantBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF56CCF2).withOpacity(0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: _assistantBlue,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order['restaurant']?.toString() ??
                              order['order_number']?.toString() ??
                              'Order',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _assistantInk,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${order['status_label'] ?? order['status'] ?? 'Status'} - Rs ${order['total'] ?? '--'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _assistantMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Track',
                    onPressed: () => onChoose('${index + 1}'),
                    icon: const Icon(Icons.route_rounded, color: _assistantBlue),
                  ),
                  IconButton(
                    tooltip: 'Repeat',
                    onPressed: () => onChoose('repeat ${index + 1}'),
                    icon: const Icon(Icons.refresh_rounded, color: _assistantBlue),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CommerceDraftCard extends StatelessWidget {
  const _CommerceDraftCard({
    required this.draft,
    required this.quote,
    required this.requiresConfirmation,
    required this.onConfirm,
    required this.onCancel,
  });

  final Map<String, dynamic>? draft;
  final Map<String, dynamic>? quote;
  final bool requiresConfirmation;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    if (draft == null) return const SizedBox.shrink();

    final restaurant = draft!['restaurant'] is Map
        ? Map<String, dynamic>.from(draft!['restaurant'] as Map)
        : const <String, dynamic>{};
    final items = draft!['items'] is List
        ? (draft!['items'] as List)
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : <Map<String, dynamic>>[];
    final address = draft!['address'] is Map
        ? Map<String, dynamic>.from(draft!['address'] as Map)
        : null;
    final fulfillment = quote?['fulfillment'] is Map
        ? Map<String, dynamic>.from(quote!['fulfillment'] as Map)
        : const <String, dynamic>{};
    final total = quote?['total'];
    final subtotal = quote?['subtotal'];
    final tax = quote?['tax'];
    final deliveryFee = quote?['delivery_fee'];
    final aiAssistantFee = quote?['ai_assistant_fee'];
    final eta = fulfillment['pickup_ready_label'] ??
        fulfillment['eta_label'] ??
        fulfillment['delivery_minutes'];

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: _assistantSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _assistantBorder),
        boxShadow: [BoxShadow(color: const Color(0xFF2D5B9F).withOpacity(0.10), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2FF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBCD3F7)),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFF56CCF2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        restaurant['name']?.toString() ?? 'Voice order draft',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _assistantInk,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        requiresConfirmation
                            ? 'Ready for your voice confirmation'
                            : 'I am preparing this with live data',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _assistantMuted,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (total != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Rs $total',
                      style: const TextStyle(
                        color: _assistantBlue,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              children: items.map((item) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _assistantSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _assistantBorder),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF56CCF2).withOpacity(0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${item['quantity'] ?? 1}x',
                          style: const TextStyle(
                            color: _assistantBlue,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item['name']?.toString() ?? 'Item',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _assistantInk,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      Text(
                        'Rs ${item['price'] ?? '--'}',
                        style: TextStyle(
                          color: _assistantMuted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _DraftPill(
                  icon: draft!['order_type'] == 'takeaway'
                      ? Icons.storefront_rounded
                      : Icons.local_shipping_rounded,
                  text: draft!['order_type'] == 'takeaway'
                      ? 'Takeaway'
                      : 'Delivery${address == null ? '' : ' to ${address['label'] ?? 'saved address'}'}',
                ),
                if (eta != null)
                  _DraftPill(
                    icon: Icons.schedule_rounded,
                    text: '$eta',
                  ),
                _DraftPill(
                  icon: Icons.payments_rounded,
                  text: '${draft!['payment_method'] ?? 'cod'}',
                ),
                if (draft!['coupon_code'] != null)
                  _DraftPill(
                    icon: Icons.local_offer_rounded,
                    text: '${draft!['coupon_code']}',
                  ),
              ],
            ),
          ),
          if (subtotal != null || deliveryFee != null || tax != null || aiAssistantFee != null)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _assistantSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _assistantBorder),
              ),
              child: Column(
                children: [
                  if (subtotal != null)
                    _PriceLine(label: 'Subtotal', value: 'Rs $subtotal'),
                  if (deliveryFee != null)
                    _PriceLine(label: 'Delivery', value: 'Rs $deliveryFee'),
                  if (tax != null) _PriceLine(label: 'Taxes', value: 'Rs $tax'),
                  if (aiAssistantFee != null && '$aiAssistantFee' != '0' && '$aiAssistantFee' != '0.0')
                    _PriceLine(label: 'AI assistant', value: 'Rs $aiAssistantFee'),
                ],
              ),
            ),
          if (requiresConfirmation) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _assistantInk,
                        side: const BorderSide(color: _assistantBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Change'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onConfirm,
                      style: FilledButton.styleFrom(
                        backgroundColor: _assistantBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Confirm'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DraftPill extends StatelessWidget {
  const _DraftPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _assistantSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _assistantBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _assistantBlue, size: 15),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: _assistantInk,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: _assistantMuted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: _assistantInk,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _DraftMetaLine extends StatelessWidget {
  const _DraftMetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, color: _assistantBlue, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: _assistantMuted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyboardFallback extends StatelessWidget {
  const _KeyboardFallback({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 3,
              style: const TextStyle(color: _assistantInk),
              decoration: InputDecoration(
                hintText: 'Type instead...',
                hintStyle: const TextStyle(color: _assistantMuted),
                filled: true,
                fillColor: _assistantSurface,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: _assistantBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: _assistantBlue),
                ),
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            onPressed: onSend,
            style: IconButton.styleFrom(
              backgroundColor: _assistantBlue,
              foregroundColor: Colors.white,
              fixedSize: const Size(50, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        ],
      ),
    );
  }
}
