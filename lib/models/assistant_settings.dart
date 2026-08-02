import '../config/app_config.dart';

class AssistantSettings {
  const AssistantSettings({
    required this.enabled,
    required this.cartPositionMode,
    required this.assistantName,
    required this.theme,
    required this.wakePhrases,
    required this.greeting,
    required this.wakeWordAvailable,
    required this.deliveryEnabled,
    required this.takeawayEnabled,
    required this.cartEnabled,
    required this.reorderEnabled,
  });

  final bool enabled;
  final String cartPositionMode;
  final String assistantName;
  final String theme;
  final List<String> wakePhrases;
  final Map<String, String> greeting;
  final Map<String, dynamic> wakeWordAvailable;
  final bool deliveryEnabled;
  final bool takeawayEnabled;
  final bool cartEnabled;
  final bool reorderEnabled;

  bool get showVoiceInBottomNav =>
      enabled && cartPositionMode != 'bottom';

  bool get showCartInHeader =>
      cartPositionMode == 'header' ||
      (enabled && cartPositionMode == 'auto');

  factory AssistantSettings.disabled() {
    return AssistantSettings(
      enabled: true,
      cartPositionMode: 'auto',
      assistantName: _defaultAssistantName(),
      theme: 'gemini_dark',
      wakePhrases: _defaultWakePhrases(),
      greeting: const {
        'en': 'How can I help you?',
        'hi': 'Aapki kaise madad kar sakta hu?',
      },
      wakeWordAvailable: const {
        'foreground': true,
        'android_background_opt_in': false,
        'ios_background': false,
      },
      deliveryEnabled: true,
      takeawayEnabled: true,
      cartEnabled: true,
      reorderEnabled: true,
    );
  }

  factory AssistantSettings.fromJson(Map<String, dynamic> json) {
    bool asBool(dynamic value, {bool fallback = false}) {
      if (value is bool) return value;
      if (value is num) return value != 0;
      final normalized = value?.toString().toLowerCase();
      if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
        return true;
      }
      if (normalized == 'false' || normalized == '0' || normalized == 'no') {
        return false;
      }
      return fallback;
    }

    final cartMode = json['cart_position_mode']?.toString() ?? 'auto';
    return AssistantSettings(
      enabled: asBool(json['enabled'], fallback: true),
      cartPositionMode:
          const ['auto', 'header', 'bottom'].contains(cartMode) ? cartMode : 'auto',
      assistantName:
          json['assistant_name']?.toString() ?? _defaultAssistantName(),
      theme: json['theme']?.toString() ?? 'gemini_dark',
      wakePhrases: json['wake_phrases'] is List
          ? (json['wake_phrases'] as List)
              .map((item) => item.toString())
              .where((item) => item.trim().isNotEmpty)
              .toList()
          : _defaultWakePhrases(),
      greeting: json['greeting'] is Map
          ? (json['greeting'] as Map).map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            )
          : const {
              'en': 'How can I help you?',
              'hi': 'Aapki kaise madad kar sakta hu?',
            },
      wakeWordAvailable: json['wake_word_available'] is Map
          ? Map<String, dynamic>.from(json['wake_word_available'] as Map)
          : const {
              'foreground': true,
              'android_background_opt_in': false,
              'ios_background': false,
            },
      deliveryEnabled: asBool(json['delivery_enabled'], fallback: true),
      takeawayEnabled: asBool(json['takeaway_enabled'], fallback: true),
      cartEnabled: asBool(json['cart_enabled'], fallback: true),
      reorderEnabled: asBool(json['reorder_enabled'], fallback: true),
    );
  }

  static String _defaultAssistantName() => '${AppConfig.appName} Assistant';

  static List<String> _defaultWakePhrases() {
    final appName = AppConfig.appName.trim().toLowerCase();
    return [
      if (appName.isNotEmpty && appName != 'app') appName,
      if (appName.isNotEmpty && appName != 'app') 'hey $appName',
      'assistant',
    ];
  }
}
