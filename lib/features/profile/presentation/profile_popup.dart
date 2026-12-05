import 'package:flutter/material.dart';
import 'package:frontend/core/widgets/loading_screen.dart';
import 'package:frontend/features/auth/data/datasources/auth_storage.dart';
import 'package:frontend/features/auth/domain/repositories/user_repository.dart';
import 'package:frontend/features/friends/domain/entities/relation_initiator.dart';
import 'package:frontend/features/friends/domain/entities/relation_status.dart';
import 'package:frontend/features/friends/domain/repositories/relation_repository.dart';
import 'package:frontend/features/map/presentation/map_bottom_popup.dart';
import 'package:frontend/features/posts/domain/repositories/posts_repository.dart';
import 'package:frontend/features/profile/presentation/account_settings.dart';
import 'package:frontend/features/profile/presentation/edit_profile_ui.dart';
import 'package:frontend/features/profile/presentation/profile_ui.dart';

import '../../auth/data/models/user_response.dart';
import '../../friends/data/models/relation_response.dart';
import 'report_form_ui.dart';

class ProfilePopup extends StatefulWidget {
  const ProfilePopup({
    super.key,
    required this.relationRepository,
    required this.userRepository,
    required this.authStorage,
    this.nickname,
    this.showTopButtons = true,
    required this.postsRepository,
  });

  final UserRepository userRepository;
  final PostsRepository postsRepository;
  final RelationRepository relationRepository;
  final AuthStorage authStorage;
  final String? nickname;
  final bool showTopButtons;

  @override
  State<ProfilePopup> createState() => _ProfilePopupState();
}

class _ProfilePopupState extends State<ProfilePopup> {
  bool _showAccountSettings = false;
  bool _showEditProfile = false;
  bool _isLoading = true;
  bool _showReportForm = false;

  String? _nickname;
  String? _bio;
  String? _imageUrl;

  RelationStatus _relationStatus = RelationStatus.none;
  RelationInitiator? _relationInitiator;

  @override
  void initState() {
    super.initState();
    _nickname = widget.nickname;
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    try {
      final userNickname = await widget.authStorage.readNickname();
      final bool isSelf =
          _relationStatus == RelationStatus.self ||
          _nickname == null ||
          _nickname == userNickname;

      if (isSelf) {
        if (userNickname != null) {
          final UserResponse userResponse = await widget.userRepository
              .getUserByNickname(userNickname);
          if (mounted) {
            setState(() {
              _nickname = userResponse.nickname;
              _bio = userResponse.bio;
              _isLoading = false;
              _imageUrl = userResponse.imageUrl;
              _relationStatus = RelationStatus.self;
            });
          }
        }
      } else {
        if (userNickname != null && _nickname != null) {
          final results = await Future.wait([
            widget.relationRepository.getRelationByNicknames(
              userNickname,
              _nickname!,
            ),
            widget.userRepository.getUserByNickname(_nickname!),
          ]);
          final relationResponse = results[0] as RelationResponse;
          final userResponse = results[1] as UserResponse;

          final RelationInitiator initiator =
              relationResponse.senderNickname == userNickname
              ? RelationInitiator.self
              : RelationInitiator.otherUser;
          final RelationStatus status = relationResponse.status;
          if (mounted) {
            setState(() {
              _bio = userResponse.bio;
              _isLoading = false;
              _imageUrl = userResponse.imageUrl;
              _relationInitiator = initiator;
              _relationStatus = status;
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _selectScreen() {
    if (_isLoading) {
      return LoadingScreen();
    }
    if (_showReportForm) {
      return ReportFormUi(
        reasons: const [
          'Inappropriate Profile Picture',
          'Inappropriate Bio',
          'Inappropriate Nickname',
          'Harassment',
          'Spam',
        ],
        repo: widget.userRepository,
        userNickname: _nickname ?? '',
        onReturn: () {
          setState(() {
            _showReportForm = false;
          });
        },
      );
    }

    if (_showAccountSettings) {
      return AccountSettings(
        onBackPressed: () => {
          setState(() {
            _showAccountSettings = false;
          }),
        },
      );
    } else if (_showEditProfile) {
      return EditProfileUi(
        initialNickname: _nickname ?? '',
        initialBio: _bio ?? '',
        initialProfileImageUrl: _imageUrl,
        userRepository: widget.userRepository,
        authStorage: widget.authStorage,
        onSave: (newNickname, newBio, newImage) async {
          if (mounted) {
            setState(() {
              _nickname = newNickname;
            });
            await _loadUserProfile();
            if (mounted) {
              setState(() {
                _showEditProfile = false;
              });
            }
          }
        },
        onBackPressed: () => {
          setState(() {
            _showEditProfile = false;
          }),
        },
      );
    } else {
      return ProfileUi(
        relationRepository: widget.relationRepository,
        relationStatus: _relationStatus,
        postsRepository: widget.postsRepository,
        relationInitiator: _relationInitiator,
        onReportPressed: () {
          setState(() {
            _showReportForm = true;
          });
        },
        onAccountSettingsPressed: () {
          setState(() {
            _showAccountSettings = true;
          });
        },
        onEditProfilePressed: () {
          setState(() {
            _showEditProfile = true;
          });
        },
        nickname: _nickname ?? '',
        bio: _bio ?? '',
        imageUrl: _imageUrl,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MapBottomPopup(
      authStorage: widget.authStorage,
      currentNickname: _nickname,
      isFriendsOpen: false,
      showTopButtons: widget.showTopButtons,
      child: _selectScreen(),
    );
  }
}
