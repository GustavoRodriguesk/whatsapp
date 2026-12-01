import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/conversation_model.dart';

class ConversationRepository {
  ConversationRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<List<ConversationModel>> listConversations() async {
    final response = await _apiClient.get(ApiConstants.conversations);
    final data = response['data'] as Map<String, dynamic>;
    final list = data['conversations'] as List<dynamic>? ?? [];
    return list
        .map((item) => ConversationModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<ConversationModel> startOrGetConversation(int participantId) async {
    final response = await _apiClient.post(
      ApiConstants.conversations,
      body: {'participant_id': participantId},
    );
    final data = response['data'] as Map<String, dynamic>;
    return ConversationModel.fromJson(
      data['conversation'] as Map<String, dynamic>,
    );
  }
}
