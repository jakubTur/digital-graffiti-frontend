import 'package:flutter/material.dart';
import 'package:frontend/core/widgets/loading_screen.dart';
import 'package:frontend/features/auth/data/datasources/auth_storage.dart';
import 'package:frontend/features/friends/domain/repositories/relation_repository.dart';
import 'package:frontend/features/map/presentation/map_ui.dart';
import 'package:frontend/features/map/presentation/post_view_tree.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/domain/repositories/posts_repository.dart';
import 'package:frontend/features/posts/presentation/post_creation_flow.dart';
import 'package:provider/provider.dart';

import 'display_map.dart';

/// Main screen of the app, containing the map.
class MapScreen extends StatelessWidget {
  const MapScreen({
    super.key,
    required this.postsRepository,
    required this.authStorage,
    required this.postCreationFlow,
    required this.relationRepository,
  });

  final PostsRepository postsRepository;
  final AuthStorage authStorage;
  final PostCreationFlow postCreationFlow;
  final RelationRepository relationRepository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<MapModel>(
        builder: (context, mapModel, child) {
          return Stack(
            children: [
              const DisplayMap(),
              MapUi(authStorage, postCreationFlow),
              PostViewTree(postCreationFlow),
              if (mapModel.isFirstLocation)
                Container(
                  color: Colors.white,
                  child: const LoadingScreen(
                    message: 'Acquiring your location...',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
