class ApiConstants {
  ApiConstants._();

  /// Defina a URL publica da API no Render via --dart-define=API_BASE_URL=https://sua-api.onrender.com
  /// ou alterando o valor padrao abaixo / na tela de Configuracoes do app.
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://whatsapp-cb45.onrender.com',
  );

  /// Namespace opcional para isolar sessoes ao testar duas instancias no mesmo computador.
  static const String sessionNamespace = String.fromEnvironment(
    'SESSION_NAMESPACE',
    defaultValue: 'default',
  );

  static const Duration requestTimeout = Duration(seconds: 15);

  // Endpoints
  static const String health = '/api/health';
  static const String register = '/api/auth/register';
  static const String login = '/api/auth/login';
  static const String logout = '/api/auth/logout';
  static const String me = '/api/auth/me';

  static const String users = '/api/users';
  static const String usersSearch = '/api/users/search';
  static const String userProfile = '/api/users/me';

  static const String conversations = '/api/conversations';

  static const String messages = '/api/messages';
  static const String messagesRead = '/api/messages/read';
  static const String messagesSync = '/api/messages/sync';
}
