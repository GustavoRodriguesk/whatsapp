import 'package:shared_preferences/shared_preferences.dart';

import '../constants/api_constants.dart';

class ServerConfigService {
  static String get _baseUrlKey => 'verdechat_${ApiConstants.sessionNamespace}_api_base_url';

  String _cachedBaseUrl = _normalizeUrl(ApiConstants.defaultBaseUrl);

  String get baseUrl => _cachedBaseUrl;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_baseUrlKey);
    if (saved != null && saved.trim().isNotEmpty) {
      _cachedBaseUrl = _normalizeUrl(saved);
    }
  }

  Future<void> setBaseUrl(String rawUrl) async {
    final normalized = _normalizeUrl(rawUrl);
    validateUrl(normalized);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, normalized);
    _cachedBaseUrl = normalized;
  }

  Future<void> resetToDefault() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_baseUrlKey);
    _cachedBaseUrl = _normalizeUrl(ApiConstants.defaultBaseUrl);
  }

  static String _normalizeUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static void validateUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError('URL da API invalida. Exemplo: https://sua-api.onrender.com');
    }

    final isLocalHost = uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '10.0.2.2';

    if (uri.scheme != 'https' && !(uri.scheme == 'http' && isLocalHost)) {
      throw ArgumentError(
        'Em producao, a URL da API deve usar HTTPS (ex: https://sua-api.onrender.com).',
      );
    }
  }
}
