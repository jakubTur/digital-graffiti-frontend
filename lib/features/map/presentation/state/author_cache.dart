import 'package:flutter/foundation.dart';
import 'package:frontend/features/auth/data/models/user_response.dart';
import 'package:frontend/features/auth/domain/repositories/user_repository.dart';

/// caches info (avatar, active status) about authors of posts and drawings, keyed by nickname.
class AuthorCache extends ChangeNotifier {
  AuthorCache(this._userRepository);

  final UserRepository _userRepository;

  /// loaded users. null value: loading failed.
  final Map<String, UserResponse?> _users = {};

  /// loads in progress, so they're not duplicated and can be awaited.
  final Map<String, Future<void>> _pending = {};

  bool _isDisposed = false;

  /// returns the cached user, or null if not loaded (yet). starts loading if needed.
  UserResponse? userFor(String nickname) {
    if (!_users.containsKey(nickname)) _load(nickname);
    return _users[nickname];
  }

  String? urlFor(String nickname) => userFor(nickname)?.imageUrl;

  bool isDisabled(String nickname) => userFor(nickname)?.active == false;

  /// waits until all given users are loaded. never throws.
  Future<void> preload(Iterable<String> nicknames) => Future.wait(
    nicknames.where((nickname) => !_users.containsKey(nickname)).map(_load),
  );

  Future<void> _load(String nickname) =>
      _pending.putIfAbsent(nickname, () => _fetch(nickname));

  Future<void> _fetch(String nickname) async {
    try {
      _users[nickname] = await _userRepository.getUserByNickname(nickname);
    } catch (e) {
      debugPrint('Failed to fetch user $nickname: $e');
      _users[nickname] = null;
    } finally {
      _pending.remove(nickname);
    }
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
