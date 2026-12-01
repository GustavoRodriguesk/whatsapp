import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../core/services/server_config_service.dart';
import '../models/user_model.dart';
import '../repositories/auth_repository.dart';
import '../repositories/user_repository.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this._authRepository,
    required this._userRepository,
    required this._serverConfig,
  });

  final AuthRepository _authRepository;
  final UserRepository _userRepository;
  final ServerConfigService _serverConfig;

  UserModel? _currentUser;
  bool _isInitialized = false;
  bool _isLoading = false;
  String? _errorMessage;

  UserModel? get currentUser => _currentUser;
  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _currentUser != null;
  String get apiBaseUrl => _serverConfig.baseUrl;

  Future<void> initialize() async {
    await _serverConfig.load();
    try {
      _currentUser = await _authRepository.restoreSession();
      _errorMessage = null;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _authRepository.clearLocalSession();
      }
      _currentUser = null;
      _errorMessage = e.message;
    } catch (_) {
      _currentUser = null;
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String identifier,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final result = await _authRepository.login(
        identifier: identifier,
        password: password,
        deviceName: defaultTargetPlatform.name,
      );
      _currentUser = result.user;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Erro inesperado ao fazer login.';
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> register({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final result = await _authRepository.register(
        name: name,
        phone: phone,
        email: email,
        password: password,
        deviceName: defaultTargetPlatform.name,
      );
      _currentUser = result.user;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = _formatValidationError(e);
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erro inesperado ao criar conta.';
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updateProfile({
    required String name,
    required String phone,
    String? profilePhoto,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      _currentUser = await _userRepository.updateProfile(
        name: name,
        phone: phone,
        profilePhoto: profilePhoto,
      );
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = _formatValidationError(e);
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erro ao atualizar perfil.';
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    _setLoading(true);
    try {
      await _authRepository.logout();
    } catch (_) {
      await _authRepository.clearLocalSession();
    } finally {
      _currentUser = null;
      _errorMessage = null;
      _setLoading(false);
      notifyListeners();
    }
  }

  Future<void> updateApiBaseUrl(String newUrl) async {
    await _serverConfig.setBaseUrl(newUrl);
    notifyListeners();
  }

  Future<void> resetApiBaseUrl() async {
    await _serverConfig.resetToDefault();
    notifyListeners();
  }

  Future<bool> testApiHealth() async {
    return _authRepository.checkHealth();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  String _formatValidationError(ApiException e) {
    if (e.details.isEmpty) return e.message;
    final firstDetail = e.details.values.first;
    return firstDetail != null ? '$firstDetail' : e.message;
  }
}
