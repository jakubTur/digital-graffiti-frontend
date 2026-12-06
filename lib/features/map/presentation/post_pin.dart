
import 'package:flutter/material.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/domain/entities/post.dart';
import 'package:provider/provider.dart';
import 'package:frontend/features/map/presentation/post_selection.dart';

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
        handlePostSelection(
          context,
          context.read<MapModel>(),
          post,
          onViewPost,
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
