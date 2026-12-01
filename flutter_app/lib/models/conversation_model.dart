import 'message_model.dart';
import 'user_model.dart';

class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.otherUser,
    required this.unreadCount,
    required this.createdAt,
    required this.updatedAt,
    this.lastMessage,
  });

  final int id;
  final UserModel otherUser;
  final int unreadCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final MessageModel? lastMessage;

  DateTime get lastActivityAt => lastMessage?.createdAt ?? updatedAt;

  ConversationModel copyWith({
    int? unreadCount,
    MessageModel? lastMessage,
    DateTime? updatedAt,
  }) {
    return ConversationModel(
      id: id,
      otherUser: otherUser,
      unreadCount: unreadCount ?? this.unreadCount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastMessage: lastMessage ?? this.lastMessage,
    );
  }

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final convId = (json['id'] as num).toInt();
    final otherJson = json['other_user'] as Map<String, dynamic>;
    final lastMsgJson = json['last_message'] as Map<String, dynamic>?;

    return ConversationModel(
      id: convId,
      otherUser: UserModel.fromJson(otherJson),
      unreadCount: (json['unread_count'] as num? ?? 0).toInt(),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString())?.toLocal() ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString())?.toLocal() ??
          DateTime.now(),
      lastMessage: lastMsgJson != null
          ? MessageModel.fromJson(lastMsgJson, fallbackConversationId: convId)
          : null,
    );
  }
}
