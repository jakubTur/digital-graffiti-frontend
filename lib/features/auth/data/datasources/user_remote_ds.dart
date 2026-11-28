import 'package:frontend/features/auth/data/models/login_request.dart';
import 'package:frontend/features/auth/data/models/login_response.dart';
import 'package:frontend/features/auth/data/models/user_response.dart';
import 'package:frontend/features/auth/data/models/user_update_request.dart';

import '../../../../core/network/api_client.dart';
import '../models/credential_request.dart';
import '../models/user_request.dart';

class UserRemoteDataSource {
  final ApiClient api;
  UserRemoteDataSource(this.api);

  Future<void> postUser(UserRequest user) async {
    await api.post('/api/users/register', body: user.toJson());
  }

  Future<void> deleteUser(int id) async {
    await api.delete('/api/users/delete/$id');
  }

  Future<UserResponse> getUser(int id) async {
    final response = await api.get('/api/users/$id');
    return UserResponse.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<UserResponse> getUserByNickname(String nickname) async {
    final response = await api.get('/api/users/nickname/$nickname');
    return UserResponse.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<UserResponse> updateUser(int id, UserUpdateRequest request) async {
    final response = await api.put(
      '/api/users/update/$id',
      body: request.toJson(),
    );
    return UserResponse.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<void> postCredential(CredentialRequest credential) async {
    await api.post('/api/credentials', body: credential.toJson());
  }

  Future<void> updateEmail(int id, CredentialRequest credential) async {
    await api.put('/api/credentials/email/$id', body: credential.toJson());
  }

  Future<void> updatePassword(int id, CredentialRequest credential) async {
    await api.put('/api/credentials/password/$id', body: credential.toJson());
  }

  Future<LoginResponse> login(LoginRequest loginRequest) async {
    final response = await api.post(
      '/auth/login',
      body: loginRequest.toJson(),
      expectedStatusCode: 200,
    );
    return LoginResponse.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<void> postProfilePicture(int userId, String imagePath) async {
    await api.uploadFile(
      '/api/users/$userId/photo',
      filePath: imagePath,
      fileField: 'file',
      expectedStatusCode: 200,
    );
  }

  Future<void> deleteNotification(String notificationId) async {
    await api.delete('/api/users/$notificationId', expectedStatusCode: 204);
  }

  Future<void> report(String reason, String nickname) async {
    await api.post(
        '/api/users/report/$nickname', queryParameters: {'reason': reason},
        body: {},
        expectedStatusCode: 200);
  }
  Future<void> resetPassword(String email) async {
    await api.get('/auth/reset-password/$email');
  }
}
