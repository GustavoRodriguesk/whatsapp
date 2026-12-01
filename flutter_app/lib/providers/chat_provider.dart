import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../core/services/smart_polling_service.dart';
import '../models/message_model.dart';
import '../repositories/message_repository.dart';

class ChatProvider extends ChangeNotifier {
  ChatProvider({required this._messageRepository}) {
    _polling = SmartPollingService(
      baseInterval: const Duration(seconds: 2),
      maxBackoffInterval: const Duration(seconds: 12),
      onPoll: _pollNewMessages,
    );
  }

  final MessageRepository _messageRepository;
  late final SmartPollingService _polling;

  int? _activeConversationId;
  int? _currentUserId;
  final Map<int, MessageModel> _messagesById = {};
  List<MessageModel> _orderedMessages = [];
  int _lastMessageId = 0;

  bool _isLoading = false;
  bool _isSending = false;
  String? _errorMessage;

  int? get activeConversationId => _activeConversationId;
  List<MessageModel> get messages => _orderedMessages;
  bool get isLoading => _isLoading;
  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;

  Future<void> openConversation({
    required int conversationId,
    required int currentUserId,
  }) async {
    _polling.stop();
    _activeConversationId = conversationId;
    _currentUserId = currentUserId;
    _messagesById.clear();
    _orderedMessages = [];
    _lastMessageId = 0;
    _errorMessage = null;
    _isLoading = true;
    notifyListeners();

    try {
      final history = await _messageRepository.listMessages(conversationId, limit: 150);
      _mergeMessages(history);

      if (_hasUnreadIncoming(history, currentUserId)) {
        await _messageRepository.markAsRead(conversationId, upToId: _lastMessageId);
      }
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Erro ao carregar mensagens.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }

    if (_activeConversationId == conversationId) {
      _polling.start(immediate: false);
    }
  }

  void closeConversation() {
    _polling.stop();
    _activeConversationId = null;
    _currentUserId = null;
    _messagesById.clear();
    _orderedMessages = [];
    _lastMessageId = 0;
    _errorMessage = null;
  }

  Future<bool> sendMessage(String rawText) async {
    final convId = _activeConversationId;
    final text = rawText.trim();
    if (convId == null || text.isEmpty || _isSending) {
      return false;
    }

    _isSending = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _messageRepository.sendMessage(
        conversationId: convId,
        message: text,
      );
      _mergeMessages([created]);
      _polling.nudge(delay: const Duration(milliseconds: 900));
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Falha ao enviar mensagem.';
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<void> _pollNewMessages() async {
    final convId = _activeConversationId;
    final userId = _currentUserId;
    if (convId == null || userId == null) return;

    final sync = await _messageRepository.syncConversation(
      conversationId: convId,
      afterId: _lastMessageId,
    );

    if (_activeConversationId != convId) return;

    var changed = false;

    if (sync.messages.isNotEmpty) {
      _mergeMessages(sync.messages);
      changed = true;

      if (_hasUnreadIncoming(sync.messages, userId)) {
        await _messageRepository.markAsRead(convId, upToId: _lastMessageId);
      }
    }

    if (sync.statusUpdates.isNotEmpty) {
      for (final entry in sync.statusUpdates.entries) {
        final existing = _messagesById[entry.key];
        if (existing != null && existing.status != entry.value) {
          _messagesById[entry.key] = existing.copyWith(status: entry.value);
          changed = true;
        }
      }
      if (changed) {
        _rebuildSortedList();
      }
    }

    if (sync.latestMessageId > _lastMessageId) {
      _lastMessageId = sync.latestMessageId;
    }

    if (changed) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  void _mergeMessages(List<MessageModel> incoming) {
    for (final msg in incoming) {
      _messagesById[msg.id] = msg;
      if (msg.id > _lastMessageId) {
        _lastMessageId = msg.id;
      }
    }
    _rebuildSortedList();
  }

  void _rebuildSortedList() {
    final list = _messagesById.values.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    _orderedMessages = list;
  }

  bool _hasUnreadIncoming(List<MessageModel> msgs, int currentUserId) {
    return msgs.any((m) => m.senderId != currentUserId);
  }

  @override
  void dispose() {
    _polling.dispose();
    super.dispose();
  }
}
