enum MessageStatus {
  sent,
  delivered,
  read;

  static MessageStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'read':
        return MessageStatus.read;
      case 'delivered':
        return MessageStatus.delivered;
      default:
        return MessageStatus.sent;
    }
  }
}

class MessageModel {
  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    this.senderName,
    required this.message,
    required this.messageType,
    required this.status,
    required this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int conversationId;
  final int senderId;
  final String? senderName;
  final String message;
  final String messageType;
  final MessageStatus status;
  final DateTime createdAt;
  final DateTime? updatedAt;

  MessageModel copyWith({
    MessageStatus? status,
    DateTime? updatedAt,
  }) {
    return MessageModel(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      message: message,
      messageType: messageType,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory MessageModel.fromJson(Map<String, dynamic> json, {int? fallbackConversationId}) {
    return MessageModel(
      id: (json['id'] as num).toInt(),
      conversationId: json['conversation_id'] != null
          ? (json['conversation_id'] as num).toInt()
          : (fallbackConversationId ?? 0),
      senderId: (json['sender_id'] as num).toInt(),
      senderName: json['sender_name']?.toString(),
      message: (json['message'] ?? '').toString(),
      messageType: (json['message_type'] ?? 'text').toString(),
      status: MessageStatus.fromString((json['status'] ?? 'sent').toString()),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString())?.toLocal() ??
          DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())?.toLocal()
          : null,
    );
  }
}
