import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../core/services/smart_polling_service.dart';
import '../models/conversation_model.dart';
import '../repositories/conversation_repository.dart';
import '../repositories/message_repository.dart';

class ConversationsProvider extends ChangeNotifier {
  ConversationsProvider({
    required this._conversationRepository,
    required this._messageRepository,
  }) {
    _polling = SmartPollingService(
      baseInterval: const Duration(seconds: 4),
      maxBackoffInterval: const Duration(seconds: 16),
      onPoll: _pollSync,
    );
  }

  final ConversationRepository _conversationRepository;
  final MessageRepository _messageRepository;
  late final SmartPollingService _polling;

  List<ConversationModel> _conversations = [];
  bool _isLoading = false;
  String? _errorMessage;
  int _latestMessageId = 0;

  List<ConversationModel> get conversations => _conversations;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isPollingActive => _polling.isRunning;

  Future<void> loadConversations({bool showLoader = true}) async {
    if (showLoader) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final list = await _conversationRepository.listConversations();
      _setConversationsSorted(list);
      _errorMessage = null;
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Erro ao carregar conversas.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void startPolling() {
    _polling.start(immediate: false);
  }

  void stopPolling() {
    _polling.stop();
  }

  Future<void> _pollSync() async {
    final result = await _messageRepository.syncGlobal(afterId: _latestMessageId);
    if (result.latestMessageId > _latestMessageId) {
      _latestMessageId = result.latestMessageId;
    }
    if (result.conversations != null) {
      _setConversationsSorted(result.conversations!);
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<ConversationModel?> startOrGetConversation(int participantId) async {
    try {
      final conv = await _conversationRepository.startOrGetConversation(participantId);
      final updated = List<ConversationModel>.from(_conversations);
      final existingIndex = updated.indexWhere((c) => c.id == conv.id);
      if (existingIndex >= 0) {
        updated[existingIndex] = conv;
      } else {
        updated.insert(0, conv);
      }
      _setConversationsSorted(updated);
      notifyListeners();
      return conv;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return null;
    } catch (_) {
      _errorMessage = 'Nao foi possivel iniciar a conversa.';
      notifyListeners();
      return null;
    }
  }

  void markConversationReadLocally(int conversationId) {
    final idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx < 0 || _conversations[idx].unreadCount == 0) return;

    final updated = List<ConversationModel>.from(_conversations);
    updated[idx] = updated[idx].copyWith(unreadCount: 0);
    _conversations = updated;
    notifyListeners();
  }

  void _setConversationsSorted(List<ConversationModel> list) {
    final copy = List<ConversationModel>.from(list);
    copy.sort((a, b) => b.lastActivityAt.compareTo(a.lastActivityAt));
    _conversations = copy;

    for (final conv in copy) {
      final lastId = conv.lastMessage?.id ?? 0;
      if (lastId > _latestMessageId) {
        _latestMessageId = lastId;
      }
    }
  }

  void clear() {
    _polling.stop();
    _conversations = [];
    _latestMessageId = 0;
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _polling.dispose();
    super.dispose();
  }
}
