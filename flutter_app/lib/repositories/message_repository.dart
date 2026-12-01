import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';

class ChatSyncResult {
  const ChatSyncResult({
    required this.messages,
    required this.latestMessageId,
    required this.statusUpdates,
    this.conversations,
  });

  final List<MessageModel> messages;
  final int latestMessageId;
  final Map<int, MessageStatus> statusUpdates;
  final List<ConversationModel>? conversations;
}

class MessageRepository {
  MessageRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<List<MessageModel>> listMessages(
    int conversationId, {
    int limit = 100,
    int? beforeId,
  }) async {
    final params = <String, String>{
      'conversation_id': conversationId.toString(),
      'limit': limit.toString(),
    };
    if (beforeId != null && beforeId > 0) {
      params['before_id'] = beforeId.toString();
    }

    final response = await _apiClient.get(
      ApiConstants.messages,
      queryParameters: params,
    );
    final data = response['data'] as Map<String, dynamic>;
    final list = data['messages'] as List<dynamic>? ?? [];
    return list
        .map((item) => MessageModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<MessageModel> sendMessage({
    required int conversationId,
    required String message,
    String messageType = 'text',
  }) async {
    final response = await _apiClient.post(
      ApiConstants.messages,
      body: {
        'conversation_id': conversationId,
        'message': message,
        'message_type': messageType,
      },
    );
    final data = response['data'] as Map<String, dynamic>;
    return MessageModel.fromJson(data['message'] as Map<String, dynamic>);
  }

  Future<int> markAsRead(int conversationId, {int? upToId}) async {
    final response = await _apiClient.post(
      ApiConstants.messagesRead,
      body: {
        'conversation_id': conversationId,
        'up_to_id': ?upToId,
      },
    );
    final data = response['data'] as Map<String, dynamic>;
    return (data['updated_count'] as num? ?? 0).toInt();
  }

  Future<ChatSyncResult> syncConversation({
    required int conversationId,
    required int afterId,
  }) async {
    final response = await _apiClient.get(
      ApiConstants.messagesSync,
      queryParameters: {
        'conversation_id': conversationId.toString(),
        'after_id': afterId.toString(),
      },
    );

    final data = response['data'] as Map<String, dynamic>;
    final rawMessages = data['messages'] as List<dynamic>? ?? [];
    final messages = rawMessages
        .map((item) => MessageModel.fromJson(item as Map<String, dynamic>))
        .toList();

    final rawStatuses = data['status_updates'] as List<dynamic>? ?? [];
    final statusUpdates = <int, MessageStatus>{};
    for (final item in rawStatuses) {
      if (item is Map<String, dynamic>) {
        final id = (item['id'] as num).toInt();
        final status = MessageStatus.fromString(item['status'].toString());
        statusUpdates[id] = status;
      }
    }

    final latestId = (data['latest_message_id'] as num? ?? afterId).toInt();

    return ChatSyncResult(
      messages: messages,
      latestMessageId: latestId,
      statusUpdates: statusUpdates,
    );
  }

  Future<ChatSyncResult> syncGlobal({required int afterId}) async {
    final response = await _apiClient.get(
      ApiConstants.messagesSync,
      queryParameters: {'after_id': afterId.toString()},
    );

    final data = response['data'] as Map<String, dynamic>;
    final rawMessages = data['messages'] as List<dynamic>? ?? [];
    final messages = rawMessages
        .map((item) => MessageModel.fromJson(item as Map<String, dynamic>))
        .toList();

    final rawConvs = data['conversations'] as List<dynamic>? ?? [];
    final conversations = rawConvs
        .map((item) => ConversationModel.fromJson(item as Map<String, dynamic>))
        .toList();

    final latestId = (data['latest_message_id'] as num? ?? afterId).toInt();

    return ChatSyncResult(
      messages: messages,
      latestMessageId: latestId,
      statusUpdates: const {},
      conversations: conversations,
    );
  }
}
