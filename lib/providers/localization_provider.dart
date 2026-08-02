import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/api_constants.dart';
import '../services/api_service.dart';

class SupportedLanguage {
  const SupportedLanguage({
    required this.code,
    required this.name,
    required this.nativeName,
    required this.rtl,
    this.flag,
  });

  final String code;
  final String name;
  final String nativeName;
  final String? flag;
  final bool rtl;

  factory SupportedLanguage.fromJson(Map<dynamic, dynamic> json) {
    final code = json['code']?.toString() ?? 'en';
    return SupportedLanguage(
      code: code,
      name: json['name']?.toString() ?? code.toUpperCase(),
      nativeName: json['native']?.toString() ??
          json['nativeName']?.toString() ??
          code.toUpperCase(),
      flag: json['flag']?.toString(),
      rtl: json['rtl'] == true || json['rtl']?.toString() == '1',
    );
  }
}

class LocalizationProvider extends ChangeNotifier {
  LocalizationProvider({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;
  String _languageCode = 'en';
  bool _isRtl = false;
  bool _isLoading = false;
  Map<String, dynamic> _translations = const {};
  List<SupportedLanguage> _languages = const [
    SupportedLanguage(
      code: 'en',
      name: 'English',
      nativeName: 'English',
      flag: 'GB',
      rtl: false,
    ),
  ];

  String get languageCode => _languageCode;
  bool get isRtl => _isRtl;
  bool get isLoading => _isLoading;
  List<SupportedLanguage> get languages => _languages;

  SupportedLanguage get currentLanguage => _languages.firstWhere(
        (language) => language.code == _languageCode,
        orElse: () => _languages.first,
      );

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();

    await _loadLanguages();
    await _api.setLanguage(_languageCode);
    await _loadTranslations(_languageCode);

    _isLoading = false;
    notifyListeners();
  }

  Future<void> switchLanguage(String languageCode) async {
    if (languageCode == _languageCode) return;

    _isLoading = true;
    notifyListeners();

    _languageCode = languageCode;
    await _api.setLanguage(languageCode);
    await _loadTranslations(languageCode);

    _isLoading = false;
    notifyListeners();
  }

  String t(
    String key, {
    String? fallback,
    Map<String, String> params = const {},
  }) {
    dynamic value = _translations;
    for (final segment in key.split('.')) {
      if (value is Map && value.containsKey(segment)) {
        value = value[segment];
      } else {
        return _replaceParams(fallback ?? key, params);
      }
    }

    return _replaceParams(value?.toString() ?? fallback ?? key, params);
  }

  Future<void> _loadLanguages() async {
    try {
      final response =
          await _api.get(ApiConstants.languages, includeAuth: false);
      final data = response is Map ? (response['data'] ?? response) : null;
      final rawLanguages = data is Map ? data['languages'] : null;
      if (rawLanguages is List && rawLanguages.isNotEmpty) {
        _languages = rawLanguages
            .whereType<Map>()
            .map(SupportedLanguage.fromJson)
            .toList(growable: false);
      }
      final defaultLanguage = data is Map
          ? (data['default'] ?? data['current'])?.toString()
          : null;
      if (defaultLanguage != null &&
          _languages.any((language) => language.code == defaultLanguage)) {
        _languageCode = defaultLanguage;
      } else if (!_languages.any((language) => language.code == _languageCode)) {
        _languageCode = _languages.first.code;
      }
    } catch (error) {
      debugPrint('Language metadata fallback used: $error');
    }
  }

  Future<void> _loadTranslations(String languageCode) async {
    try {
      final response = await _api.get(
        ApiConstants.translations(languageCode),
        includeAuth: false,
      );
      final data = response is Map ? (response['data'] ?? response) : null;
      final rawTranslations = data is Map ? data['translations'] : null;
      _translations = rawTranslations is Map
          ? Map<String, dynamic>.from(rawTranslations)
          : const {};
      _isRtl = data is Map
          ? data['rtl'] == true || data['rtl']?.toString() == '1'
          : _languages
              .any((language) => language.code == languageCode && language.rtl);
      return;
    } catch (error) {
      debugPrint('Remote translations fallback used for $languageCode: $error');
    }

    await _loadBundledTranslations(languageCode);
  }

  Future<void> _loadBundledTranslations(String languageCode) async {
    try {
      final raw = await rootBundle.loadString('assets/i18n/$languageCode.json');
      _translations = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      final raw = await rootBundle.loadString('assets/i18n/en.json');
      _translations = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    }

    _isRtl = _languages
        .any((language) => language.code == languageCode && language.rtl);
  }

  String _replaceParams(String value, Map<String, String> params) {
    var result = value;
    for (final entry in params.entries) {
      result = result.replaceAll('{${entry.key}}', entry.value);
      result = result.replaceAll('{{${entry.key}}}', entry.value);
    }
    return result;
  }
}
