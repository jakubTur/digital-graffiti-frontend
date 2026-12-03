
import 'package:flutter/material.dart';
import 'package:frontend/features/map/presentation/map_filter_card.dart';
import 'package:frontend/features/map/presentation/map_ui_button.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/presentation/post_creation_flow.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../auth/data/datasources/auth_storage.dart';

class MapUi extends StatelessWidget {
  const MapUi(this._authStorage, this._postCreationFlow, {super.key});

  final AuthStorage _authStorage;
  final PostCreationFlow _postCreationFlow;

  Future<void> _createPost(BuildContext context, MapModel map) async {
    if (await _postCreationFlow.run(context, map.userLocation)) {
      await map.refreshPosts();
    }
  }

  Future<void> _showProfile(BuildContext context, MapModel map) async {
    final userNickname = await _authStorage.readNickname();
    if (!context.mounted || userNickname == null) return;

    context.pushNamed(
      '/profile',
      pathParameters: {'nickname': userNickname},
    );
  }

  Future<void> _showFriendsList(BuildContext context, MapModel map) async {
    context.push('/friends');
  }

  Future<void> _showNotifications(BuildContext context, MapModel map) async {
    context.push('/notifications');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Consumer<MapModel>(
                      builder: (context, map, child) {
                        final nickname = map.lastViewedProfileNickname;

                        if (nickname == null) {
                          return const SizedBox.shrink();
                        }

                        return Padding(
                          padding: const EdgeInsets.only(left: 12.0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepPurple,
                                foregroundColor: Colors.white,
                                elevation: 4,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                              ),
                              onPressed: () {
                                map.clearProfileReturn();
                                context.pushNamed(
                                  '/profile',
                                  pathParameters: {'nickname': nickname},
                                );
                              },
                              icon: const Icon(
                                Icons.arrow_back,
                                size: 20,
                              ),
                              label: const Text(
                                'Back to profile',
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    children: [
                      Consumer<MapModel>(
                        builder: (context, map, child) {
                          return MapUiButton(
                            onTap: () => _showNotifications(context, map),
                            icon: Icons.mail,
                            heroTag: 'notifications_button',
                          );
                        },
                      ),
                      Consumer<MapModel>(
                        builder: (context, map, child) {
                          return MapUiButton(
                            onTap: () => _showFriendsList(context, map),
                            icon: Icons.people,
                            heroTag: 'friends_button',
                          );
                        },
                      ),
                      Consumer<MapModel>(
                        builder: (context, map, child) {
                          return MapUiButton(
                            onTap: () => _showProfile(context, map),
                            icon: Icons.person,
                            heroTag: 'profile_button',
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),

              const Spacer(),

              Consumer<MapModel>(
                builder: (context, map, child) {
                  final target = map.navigationTarget;

                  if (target == null) {
                    return const SizedBox.shrink();
                  }
                  final distance = map.distanceToNavigationTargetMeters;

                  final status = map.isRouteLoading
                      ? 'Calculating walking route...'
                      : map.routeError ??
                          (map.walkingRoute.length >= 2
                              ? 'Walking route ready'
                              : 'No route available');

                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            if (map.isRouteLoading)
                              const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              const Icon(
                                Icons.directions_walk,
                                color: Colors.blue,
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                        Text(
                                          'Navigating to Post #${target.id}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        if (distance != null)
                                          Text(
                                            distance < 1000
                                                ? '${distance.round()} m away'
                                                : '${(distance / 1000).toStringAsFixed(1)} km away',
                                            style: Theme.of(context).textTheme.titleMedium,
                                          ),
                                        Text(
                                          status,
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Stop navigation',
                              onPressed: map.stopNavigation,
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),

              Consumer<MapModel>(
                builder: (context, map, child) {
                  return MapUiButton(
                    onTap: () => _createPost(context, map),
                    icon: Icons.add_circle,
                    heroTag: 'upload_button',
                  );
                },
              ),

              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Consumer<MapModel>(
                    builder: (context, map, child) {
                      return MapUiButton(
                        onTap: map.toggleFilters,
                        icon: map.filtersVisible
                            ? Icons.close
                            : Icons.filter_list,
                        heroTag: 'filters_button',
                      );
                    },
                  ),
                  const Spacer(),
                  Consumer<MapModel>(
                    builder: (context, map, child) {
                      return MapUiButton(
                        onTap: () => map.returnToUserLocation(),
                        icon: Icons.my_location,
                        heroTag: 'location_button',
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          const MapFilterCard(),
        ],
      ),
    );
  }
}
