import 'package:flutter/material.dart';
import 'package:frontend/features/map/presentation/map_ui_button.dart';
import 'package:frontend/features/map/presentation/state/map_model.dart';
import 'package:frontend/features/posts/presentation/post_creation_flow.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../auth/data/datasources/auth_storage.dart';

/// UI containing buttons that display above the map.
/// stateless now that we have a separate class for post creation flow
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
    context.pushNamed('/profile', pathParameters: {'nickname': userNickname});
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
                  Consumer<MapModel>(
                    builder: (context, map, child) {
                      final nickname = map.lastViewedProfileNickname;
                      if (nickname == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(left: 12.0),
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
                          icon: const Icon(Icons.arrow_back, size: 20),
                          label: Text(
                            'Profile: $nickname',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      );
                    },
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
          Consumer<MapModel>(
            builder: (context, map, child) {
              if (!map.filtersVisible) return const SizedBox.shrink();
              return Positioned(
                left: 10,
                bottom: 100,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 280,
                    maxHeight: MediaQuery.of(context).size.height * 0.6,
                  ),
                  child: Card(
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Filter posts',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 20),
                                  onPressed: map.toggleFilters,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Post age',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            DropdownButton<PostAgeFilter>(
                              isExpanded: true,
                              value: map.ageFilter,
                              items: const [
                                DropdownMenuItem(
                                  value: PostAgeFilter.all,
                                  child: Text('All posts'),
                                ),
                                DropdownMenuItem(
                                  value: PostAgeFilter.today,
                                  child: Text('Today'),
                                ),
                                DropdownMenuItem(
                                  value: PostAgeFilter.lastWeek,
                                  child: Text('Last 7 days'),
                                ),
                                DropdownMenuItem(
                                  value: PostAgeFilter.lastMonth,
                                  child: Text('Last 30 days'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  map.setAgeFilter(value);
                                }
                              },
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Post author',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            DropdownButton<PostAuthorFilter>(
                              isExpanded: true,
                              value: map.authorFilter,
                              items: const [
                                DropdownMenuItem(
                                  value: PostAuthorFilter.all,
                                  child: Text('Everyone'),
                                ),
                                DropdownMenuItem(
                                  value: PostAuthorFilter.friends,
                                  child: Text('Friends'),
                                ),
                                DropdownMenuItem(
                                  value: PostAuthorFilter.strangers,
                                  child: Text('Strangers'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  map.setAuthorFilter(value);
                                }
                              },
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Read status',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            DropdownButton<PostReadFilter>(
                              isExpanded: true,
                              value: map.readFilter,
                              items: const [
                                DropdownMenuItem(
                                  value: PostReadFilter.all,
                                  child: Text('All posts'),
                                ),
                                DropdownMenuItem(
                                  value: PostReadFilter.read,
                                  child: Text('Read'),
                                ),
                                DropdownMenuItem(
                                  value: PostReadFilter.unread,
                                  child: Text('Unread'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  map.setReadFilter(value);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
