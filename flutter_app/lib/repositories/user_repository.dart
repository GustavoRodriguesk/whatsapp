import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/user_model.dart';

class UserRepository {
  UserRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<List<UserModel>> listUsers() async {
    final response = await _apiClient.get(ApiConstants.users);
    final data = response['data'] as Map<String, dynamic>;
    final list = data['users'] as List<dynamic>? ?? [];
    return list
        .map((item) => UserModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<UserModel>> searchUsers(String query) async {
    final response = await _apiClient.get(
      ApiConstants.usersSearch,
      queryParameters: {'q': query},
    );
    final data = response['data'] as Map<String, dynamic>;
    final list = data['users'] as List<dynamic>? ?? [];
    return list
        .map((item) => UserModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<UserModel> updateProfile({
    required String name,
    required String phone,
    String? profilePhoto,
  }) async {
    final response = await _apiClient.put(
      ApiConstants.userProfile,
      body: {
        'name': name,
        'phone': phone,
        'profile_photo': profilePhoto ?? '',
      },
    );
    final data = response['data'] as Map<String, dynamic>;
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }
}
