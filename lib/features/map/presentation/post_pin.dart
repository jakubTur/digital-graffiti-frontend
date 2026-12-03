
import 'package:flutter/material.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/domain/entities/post.dart';
import 'package:provider/provider.dart';

/// Marker for a graffiti post on the map.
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
      tooltip: 'Post options',
      onPressed: () {
        final mapModel = context.read<MapModel>();

        final canView =
            mapModel.isPostWithinViewDistance(post);

        showModalBottomSheet<void>(
          context: context,
          builder: (sheetContext) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text('Post #${post.id}'),
                    subtitle: Text('By ${post.username}'),
                  ),

                  const Divider(),

                  // SCRUM-150: Select navigation destination.
                  ListTile(
                    leading: const Icon(
                      Icons.directions_walk,
                      color: Colors.blue,
                    ),
                    title: const Text('Track post'),
                    subtitle: const Text(
                      'Show walking route to this post',
                    ),
                    enabled: post.id != null,
                    onTap: post.id == null
                        ? null
                        : () {
                            Navigator.of(sheetContext).pop();
                            mapModel.startNavigationTo(post);
                          },
                  ),

                  // Viewing still requires being within 10 meters.
                  ListTile(
                    leading: const Icon(
                      Icons.visibility,
                    ),
                    title: const Text('View post'),
                    subtitle: Text(
                      canView
                          ? 'Open graffiti'
                          : 'Move within 10 meters to view',
                    ),
                    enabled: canView,
                    onTap: canView
                        ? () {
                            Navigator.of(sheetContext).pop();
                            onViewPost(post);
                          }
                        : null,
                  ),

                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        );
      },
      icon: isSelected
          ? const Icon(
              Icons.location_pin,
              color: Colors.amber,
              size: 40,
            )
          : const Icon(
              Icons.location_pin,
              color: Colors.green,
              size: 40,
            ),
    );
  }
}
