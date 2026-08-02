import 'package:flutter/foundation.dart';

import '../config/api_constants.dart';
import '../models/assistant_settings.dart';
import '../services/api_service.dart';

class AssistantSettingsProvider extends ChangeNotifier {
  AssistantSettingsProvider({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;
  AssistantSettings _settings = AssistantSettings.disabled();
  bool _isLoading = false;

  AssistantSettings get settings => _settings;
  bool get isLoading => _isLoading;
  bool get showVoiceInBottomNav => _settings.showVoiceInBottomNav;
  bool get showCartInHeader => _settings.showCartInHeader;

  Future<void> load() => refresh();

  Future<void> refresh() async {
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _api.get(
        ApiConstants.assistantSettings,
        includeAuth: false,
      );
      final data = response is Map ? response['data'] : null;
      if (data is Map<String, dynamic>) {
        _settings = AssistantSettings.fromJson(data);
      } else if (data is Map) {
        _settings = AssistantSettings.fromJson(Map<String, dynamic>.from(data));
      }
    } catch (error) {
      debugPrint('Assistant settings unavailable: $error');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
