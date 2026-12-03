import 'package:flutter/foundation.dart';
import 'package:frontend/features/auth/domain/repositories/user_repository.dart';

class AuthorAvatarCache extends ChangeNotifier {
  AuthorAvatarCache(this._userRepository);

  final UserRepository _userRepository;
  final Map<String, String?> _urls = {};
  final Set<String> _loading = {};
  bool _isDisposed = false;

  String? urlFor(String nickname) {
    if (!_urls.containsKey(nickname)) _load(nickname);
    return _urls[nickname];
  }

  Future<void> _load(String nickname) async {
    if (!_loading.add(nickname)) return;
    try {
      final user = await _userRepository.getUserByNickname(nickname);
      _urls[nickname] = user.imageUrl;
    } catch (e) {
      debugPrint('Failed to fetch avatar of $nickname: $e');
      _urls[nickname] = null;
    } finally {
      _loading.remove(nickname);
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
