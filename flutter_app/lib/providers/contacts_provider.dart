import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/user_model.dart';
import '../repositories/user_repository.dart';

class ContactsProvider extends ChangeNotifier {
  ContactsProvider({required this._userRepository});

  final UserRepository _userRepository;

  List<UserModel> _users = [];
  bool _isLoading = false;
  String? _errorMessage;
  int _searchTicket = 0;

  List<UserModel> get users => _users;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadAll() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _users = await _userRepository.listUsers();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Nao foi possivel carregar os contatos.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return loadAll();
    }

    final ticket = ++_searchTicket;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await _userRepository.searchUsers(trimmed);
      if (ticket == _searchTicket) {
        _users = results;
      }
    } on ApiException catch (e) {
      if (ticket == _searchTicket) {
        _errorMessage = e.message;
      }
    } catch (_) {
      if (ticket == _searchTicket) {
        _errorMessage = 'Erro ao pesquisar contatos.';
      }
    } finally {
      if (ticket == _searchTicket) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void clear() {
    _users = [];
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }
}
