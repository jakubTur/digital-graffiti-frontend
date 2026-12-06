import 'package:flutter/material.dart';
import 'package:frontend/core/widgets/user_avatar.dart';
import 'package:frontend/features/map/presentation/author_relation.dart';
import 'package:frontend/features/map/presentation/pulse_highlight.dart';
import 'package:frontend/features/map/presentation/state/author_cache.dart';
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
    required this.authorRelation,
    this.isHighlighted = false,
    this.isDimmed = false,
    this.hideAvatar = false,
  });

  final Post post;
  final ValueChanged<Post> onViewPost;

  /// decides the border color around the author's avatar.
  final AuthorRelation authorRelation;

  final bool isHighlighted;

  /// if true, the pin is faded and the avatar greyscaled (e.g. for read posts).
  /// the border keeps its color so the author relation stays visible.
  final bool isDimmed;

  /// if true, the default avatar is shown instead of the author's picture (author blocked or disabled).
  final bool hideAvatar;

  static const _greyscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    // always look the author up: that's also what finds out if they're disabled.
    final imageUrl = context.watch<AuthorCache>().urlFor(post.username);
    Widget avatar = UserAvatar(
      imageUrl: hideAvatar ? null : imageUrl,
      size: 40,
    );
    if (isDimmed) {
      avatar = ColorFiltered(colorFilter: _greyscale, child: avatar);
    }
    final borderedAvatar = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: authorRelation.color, width: 3),
      ),
      child: avatar,
    );

    final pin = IconButton(
      tooltip: 'View post',
      onPressed: () {
        try {
          final mapModel = context.read<MapModel>();
          mapModel.stopHighlighting(post);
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
      icon: isHighlighted
          ? PulseHighlight(child: borderedAvatar)
          : borderedAvatar,
    );

    return isDimmed ? Opacity(opacity: 0.5, child: pin) : pin;
  }
}
