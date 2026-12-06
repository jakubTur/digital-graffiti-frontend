
import 'package:flutter/material.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/domain/entities/post.dart';

Future<void> handlePostSelection(
  BuildContext context,
  MapModel map,
  Post post,
  ValueChanged<Post> onViewPost,
) async {
  if (map.isPostWithinViewDistance(post)) {
    if (map.navigationTarget?.id == post.id) {
      map.stopNavigation();
    }

    onViewPost(post);
    return;
  }

  if (post.id == null) return;

  final shouldTrack = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Post is too far away'),
        content: const Text(
          'Do you want to track this post?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Yes'),
          ),
        ],
      );
    },
  );

  if (shouldTrack == true && context.mounted) {
    await map.startNavigationTo(post);
  }
}
