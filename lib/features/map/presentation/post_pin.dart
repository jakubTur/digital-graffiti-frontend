import 'package:flutter/material.dart';
import 'package:frontend/core/widgets/user_avatar.dart';
import 'package:frontend/features/map/presentation/state/author_avatar_cache.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/domain/entities/post.dart';
import 'package:provider/provider.dart';

/// custom mini-widget describing a post's pin.
/// it can be clicked on to trigger a callback (which will be used for displaying the post)
class PostPin extends StatelessWidget {
  const PostPin({
    super.key,
    required this.post,
    required this.onViewPost,
    this.isSelected = false,
  });

  final Post post;
  final ValueChanged<Post> onViewPost;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'View post',
      onPressed: () {
        try {
          final mapModel = context.read<MapModel>();
          if (!mapModel.isPostWithinViewDistance(post)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'You must be within 10 meters to open this post.',
                ),
                duration: Duration(seconds: 2),
              ),
            );
            return;
          }
        } catch (_) {}
        onViewPost(post);
      },
      iconSize: 46,
      padding: EdgeInsets.zero,
      icon: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
        ),
        child: UserAvatar(
          imageUrl: context.watch<AuthorAvatarCache>().urlFor(post.username),
          size: 40,
        ),
      ),
    );
  }
}
