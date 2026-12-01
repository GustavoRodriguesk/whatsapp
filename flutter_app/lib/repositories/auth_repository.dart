import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../core/services/secure_storage_service.dart';
import '../models/user_model.dart';

class AuthResult {
  const AuthResult({required this.user, required this.token});

  final UserModel user;
  final String token;
}

class AuthRepository {
  AuthRepository({
    required this._apiClient,
    required this._secureStorage,
  });

  final ApiClient _apiClient;
  final SecureStorageService _secureStorage;

  Future<AuthResult> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    String? deviceName,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.register,
      authenticated: false,
      body: {
        'name': name,
        'phone': phone,
        'email': email,
        'password': password,
        'device_name': ?deviceName,
      },
    );

    final data = response['data'] as Map<String, dynamic>;
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    final token = data['token'].toString();

    await _secureStorage.saveToken(token);
    _apiClient.setToken(token);

    return AuthResult(user: user, token: token);
  }

  Future<AuthResult> login({
    required String identifier,
    required String password,
    String? deviceName,
  }) async {
    final response = await _apiClient.post(
      ApiConstants.login,
      authenticated: false,
      body: {
        'identifier': identifier,
        'password': password,
        'device_name': ?deviceName,
      },
    );

    final data = response['data'] as Map<String, dynamic>;
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    final token = data['token'].toString();

    await _secureStorage.saveToken(token);
    _apiClient.setToken(token);

    return AuthResult(user: user, token: token);
  }

  Future<UserModel?> restoreSession() async {
    final token = await _secureStorage.readToken();
    if (token == null || token.isEmpty) {
      return null;
    }
    _apiClient.setToken(token);

    final response = await _apiClient.get(ApiConstants.me);
    final data = response['data'] as Map<String, dynamic>;
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<void> clearLocalSession() async {
    _apiClient.setToken(null);
    await _secureStorage.deleteToken();
  }

  Future<void> logout() async {
    try {
      await _apiClient.post(ApiConstants.logout);
    } finally {
      await clearLocalSession();
    }
  }

  Future<bool> checkHealth() async {
    final response = await _apiClient.get(
      ApiConstants.health,
      authenticated: false,
    );
    final data = response['data'] as Map<String, dynamic>?;
    return data?['db_connected'] == true;
  }
}
