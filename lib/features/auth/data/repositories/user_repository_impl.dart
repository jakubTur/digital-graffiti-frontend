import 'package:flutter/cupertino.dart';
import 'package:frontend/features/auth/data/models/login_request.dart';
import 'package:frontend/features/auth/data/models/login_response.dart';
import 'package:frontend/features/auth/data/models/user_response.dart';
import 'package:frontend/features/auth/data/models/user_update_request.dart';

import '../../domain/entities/user.dart';
import '../../domain/repositories/user_repository.dart';
import '../datasources/user_remote_ds.dart';
import '../models/credential_request.dart';
import '../models/user_request.dart';

class UserRepositoryImpl implements UserRepository {
  final UserRemoteDataSource remoteDataSource;
  final Map<String, UserResponse> _userCacheByNickname = {};
  final Map<int, UserResponse> _userCacheById = {};

  UserRepositoryImpl(this.remoteDataSource);

  @override
  void clearUserCache() {
    _userCacheByNickname.clear();
    _userCacheById.clear();
  }

  void _cacheUser(UserResponse user, {int? id}) {
    _userCacheByNickname[user.nickname] = user;
    if (id != null) {
      _userCacheById[id] = user;
    }
  }

  void _evictUser({int? id, String? nickname}) {
    if (id != null) {
      final user = _userCacheById.remove(id);
      if (user != null) {
        _userCacheByNickname.remove(user.nickname);
      }
    }
    if (nickname != null) {
      _userCacheByNickname.remove(nickname);
      _userCacheById.removeWhere((_, user) => user.nickname == nickname);
    }
  }

  @override
  Future<void> registerUser(User user) async {
    debugPrint('registerUser');
    final userRequest = UserRequest(nickname: user.nickname, email: user.email);
    final credential = CredentialRequest(
      email: user.email,
      password: user.password,
    );
    await remoteDataSource.postUser(userRequest);
    await remoteDataSource.postCredential(credential);
  }

  @override
  Future<LoginResponse> login(LoginRequest request) async {
    clearUserCache();
    return await remoteDataSource.login(request);
  }

  @override
  Future<void> deleteUser(int id) async {
    _evictUser(id: id);
    await remoteDataSource.deleteUser(id);
  }

  @override
  Future<UserResponse> getUser(int id, {bool forceRefresh = false}) async {
    if (!forceRefresh && _userCacheById.containsKey(id)) {
      return _userCacheById[id]!;
    }
    final user = await remoteDataSource.getUser(id);
    _cacheUser(user, id: id);
    return user;
  }

  @override
  Future<UserResponse> updateUser(int id, UserUpdateRequest request) async {
    final user = await remoteDataSource.updateUser(id, request);
    _evictUser(id: id, nickname: request.nickname);
    return user;
  }

  @override
  Future<UserResponse> getUserByNickname(
    String nickname, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _userCacheByNickname.containsKey(nickname)) {
      return _userCacheByNickname[nickname]!;
    }
    final user = await remoteDataSource.getUserByNickname(nickname);
    _cacheUser(user);
    return user;
  }

  @override
  Future<void> updateEmail(int id, CredentialRequest request) async {
    await remoteDataSource.updateEmail(id, request);
    _evictUser(id: id);
  }

  @override
  Future<void> updatePassword(int id, CredentialRequest request) async {
    await remoteDataSource.updatePassword(id, request);
  }

  @override
  Future<void> uploadProfilePicture(int id, String imagePath) async {
    await remoteDataSource.postProfilePicture(id, imagePath);
    _evictUser(id: id);
  }

  @override
  Future<void> deleteNotification(String notificationId) async {
    return await remoteDataSource.deleteNotification(notificationId);
  }

  @override
  Future<void> report(String reason, String nickname) async {
    return await remoteDataSource.report(reason, nickname);
  }

  @override
  Future<void> resetPassword(String email) async {
    return await remoteDataSource.resetPassword(email);
  }
}
