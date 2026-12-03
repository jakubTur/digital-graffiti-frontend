import 'dart:async';
import 'dart:collection';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:frontend/features/auth/data/datasources/auth_storage.dart';
import 'package:frontend/features/friends/domain/entities/relation_status.dart';
import 'package:frontend/features/friends/domain/repositories/relation_repository.dart';
import 'package:frontend/features/posts/domain/entities/drawing.dart';
import 'package:frontend/features/posts/domain/entities/post.dart';
import 'package:frontend/features/posts/domain/repositories/posts_repository.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:frontend/features/map/presentation/data/walking_route_service.dart';

/// Data class storing state local to map (user location and posts) pulled from backend.
/// Made with help of state management tutorial: https://docs.flutter.dev/data-and-backend/state-mgmt/simple
///
///
///
enum PostAgeFilter { all, today, lastWeek, lastMonth }

enum PostAuthorFilter { all, friends, strangers }

enum PostReadFilter { all, read, unread }

class MapModel extends ChangeNotifier {
  MapModel({required this._postsRepository, required this._authStorage});

  static const double postSearchRadius = 50;

  static const double maxPostViewDistance = 10.0;

  static const Duration postPollInterval = Duration(seconds: 10);

  final PostsRepository _postsRepository;

  final AuthStorage _authStorage;

  final _mapController = MapController();

  TickerProvider? vsync;

  MapController get mapController => _mapController;

  LatLng _userLocation = LatLng(0, 0);
  bool _isFirstLocation = true;

  LatLng? _focusedLocation;
  bool _isTrackingUserLocation = true;



  
  int? _selectedPostId;

  int? get selectedPostId => _selectedPostId;

  bool isPostSelected(Post post) =>
      post.id != null && post.id == _selectedPostId;



  
  Post? _navigationTarget;

  Post? get navigationTarget => _navigationTarget;

  double? get distanceToNavigationTargetMeters {
    final target = _navigationTarget;

    if (target == null || _isFirstLocation) {
      return null;
    }

    return Geolocator.distanceBetween(
      _userLocation.latitude,
      _userLocation.longitude,
      target.latitude,
      target.longitude,
    );
  }


  List<LatLng> _walkingRoute = const [];

  List<LatLng> get walkingRoute => _walkingRoute;

  final WalkingRouteService _walkingRouteService =
      WalkingRouteService();

  int _routeRequestId = 0;
  LatLng? _lastRouteOrigin;
  DateTime? _lastRouteRequestAt;

  bool _isRouteLoading = false;
  String? _routeError;

  bool get isRouteLoading => _isRouteLoading;
  String? get routeError => _routeError;

  
  Future<void> startNavigationTo(
    Post post, {
    LatLng? fromLocation,
  }) async {
    final postId = post.id;

    if (_isDisposed || postId == null) return;

    final requestId = ++_routeRequestId;
    final sameTarget = _navigationTarget?.id == postId;

    _navigationTarget = post;
    _selectedPostId = postId;

    if (!sameTarget) {
      _walkingRoute = const [];
    }

    _routeError = null;
    _isRouteLoading = true;

    notifyListeners();

    if (_isFirstLocation && fromLocation == null) {
      _routeError = 'GPS location is not available yet';
      _isRouteLoading = false;
      notifyListeners();
      return;
    }

    final routeStart = fromLocation ?? _userLocation;

    _lastRouteOrigin = routeStart;
    _lastRouteRequestAt = DateTime.now();

    try {
      final points = await _walkingRouteService.getWalkingRoute(
        start: routeStart,
        destination: LatLng(
          post.latitude,
          post.longitude,
        ),
      );

      if (_isDisposed || requestId != _routeRequestId) {
        return;
      }

      setWalkingRoute(postId, points);
    } catch (error) {
      if (_isDisposed || requestId != _routeRequestId) {
        return;
      }

      _routeError = 'Walking route could not be calculated';
      debugPrint('Walking route request failed: $error');
    } finally {
      if (!_isDisposed && requestId == _routeRequestId) {
        _isRouteLoading = false;
        notifyListeners();
      }
    }
  }


  void setWalkingRoute(int postId, List<LatLng> points) {
    if (_isDisposed || _navigationTarget?.id != postId) {
      return;
    }

    _walkingRoute = List<LatLng>.unmodifiable(points);
    notifyListeners();
  }

  void stopNavigation() {
    if (_navigationTarget == null) return;

    ++_routeRequestId;

    final targetId = _navigationTarget?.id;

    _navigationTarget = null;
    _walkingRoute = const [];
    _lastRouteOrigin = null;
    _lastRouteRequestAt = null;
    _routeError = null;
    _isRouteLoading = false;

    if (_selectedPostId == targetId) {
      _selectedPostId = null;
    }

    notifyListeners();
  }





  String? _lastViewedProfileNickname;

  List<Post> _posts = const [];

  PostAgeFilter _ageFilter = PostAgeFilter.all;

  PostAuthorFilter _authorFilter = PostAuthorFilter.all;

  Set<int> _readPostIds = {};
  final Set<int> _markingReadPostIds = {};

  PostReadFilter _readFilter = PostReadFilter.all;

  PostReadFilter get readFilter => _readFilter;

  bool isPostRead(Post post) =>
      post.id != null && _readPostIds.contains(post.id);

  void setReadFilter(PostReadFilter value) {
    _readFilter = value;
    notifyListeners();
  }

  Set<String> _friendNicknames = {};
  String? _loggedInNickname;

  PostAuthorFilter get authorFilter => _authorFilter;
  bool _filtersVisible = false;

  PostAgeFilter get ageFilter => _ageFilter;
  bool get filtersVisible => _filtersVisible;

  /// which post is currently being viewed.
  /// this is slightly messy coupling with MapUi, but it's not a massive issue,
  /// and keeping it here allows for easier routing during post viewing.
  Post? _postToView;

  /// all drawings made on the currently viewed post.
  List<Drawing>? _drawingsOnPostToView;

  /// current username. used to check which drawings should be displayed as green.
  /// TODO (if needed): change this to work on user ID instead.
  String? _currentUsername;

  /// Used to keep track of the user's location
  StreamSubscription<Position>? _positionSubscription;

  /// Periodically fetches nearby posts. Started once the user's location is known.
  Timer? _postPollTimer;

  /// Prevents a slow fetch from overlapping with the next one.
  bool _isFetchingPosts = false;

  /// Network calls can finish after the model is disposed.
  bool _isDisposed = false;

  /// Active animation controller for map movement
  AnimationController? _activeAnimationController;

  /// Active animation controller for location movement
  AnimationController? _locationAnimationController;

  /// Getter for user location
  LatLng get userLocation => _userLocation;

  /// Getter for current camera focus location (either focused post or user location)
  LatLng get currentFocusLocation => _focusedLocation ?? _userLocation;

  /// Getter for whether camera is currently tracking user location
  bool get isTrackingUserLocation => _isTrackingUserLocation;

  /// Getter for nickname of the profile to return to
  String? get lastViewedProfileNickname => _lastViewedProfileNickname;

  /// Getter for posts
  UnmodifiableListView<Post> get posts => UnmodifiableListView(_posts);

  bool get isFetchingPosts => _isFetchingPosts;

  List<Post> get visiblePosts {
    final now = DateTime.now();

    final DateTime? cutoff = switch (_ageFilter) {
      PostAgeFilter.all => null,
      PostAgeFilter.today => DateTime(now.year, now.month, now.day),
      PostAgeFilter.lastWeek => now.subtract(const Duration(days: 7)),
      PostAgeFilter.lastMonth => now.subtract(const Duration(days: 30)),
    };

    return _posts.where((post) {
      // Filter by age.
      if (cutoff != null && post.postedAt.toLocal().isBefore(cutoff)) {
        return false;
      }

      // Filter by read status.
      final read = isPostRead(post);

      if (_readFilter == PostReadFilter.read && !read) {
        return false;
      }

      if (_readFilter == PostReadFilter.unread && read) {
        return false;
      }

      // Filter by author.
      switch (_authorFilter) {
        case PostAuthorFilter.all:
          return true;

        case PostAuthorFilter.friends:
          return _friendNicknames.contains(post.username);

        case PostAuthorFilter.strangers:
          if (_loggedInNickname == null) return false;

          return post.username != _loggedInNickname &&
              !_friendNicknames.contains(post.username);
      }
    }).toList();
  }

  Post? get postToView => _postToView;

  List<Drawing>? get drawingsOnPostToView => _drawingsOnPostToView;

  /// getter for username.
  String? get currentUsername => _currentUsername;

  /// Checks if user is within 10 meters of the given post
  bool isPostWithinViewDistance(Post post) {
    final distance = Geolocator.distanceBetween(
      _userLocation.latitude,
      _userLocation.longitude,
      post.latitude,
      post.longitude,
    );
    return distance <= maxPostViewDistance;
  }

  /// post viewing handler.
  void requestPostView(Post post) async {
    if (post.id == null) {
      log("Can't view post because its ID is null!");
      return;
    }
    _selectedPostId = post.id;
    if (!isPostWithinViewDistance(post)) {
      debugPrint('Cannot open post ${post.id}: user is farther than 10 meters');
      notifyListeners();
      return;
    }
    List<Drawing> drawings;
    try {
      drawings = await _postsRepository.getDrawingsByPostId(post.id!);
    } catch (e) {
      // still show the post, just without drawings.
      debugPrint('Failed to fetch drawings for post ${post.id}: $e');
      drawings = const [];
    }
    final username = await _authStorage.readNickname();
    _drawingsOnPostToView = drawings;
    _currentUsername = username;
    _postToView = post;
    notifyListeners();
    unawaited(_markPostAsRead(post.id!));
  }

  /// Called when selecting a post from a profile.
  /// Moves map to post location, fetches posts around it, and sets return profile nickname.
  Future<void> focusOnPostFromProfile(Post post, String profileNickname) async {
    _lastViewedProfileNickname = profileNickname;
    _isTrackingUserLocation = false;
    _focusedLocation = LatLng(post.latitude, post.longitude);
    _selectedPostId = post.id;

    moveMap(_focusedLocation!, 19.4, 0.0);

    _isFetchingPosts = true;
    notifyListeners();
    try {
      _posts = await _postsRepository.getPostsByRadius(
        post.latitude,
        post.longitude,
        postSearchRadius,
      );
    } catch (e) {
      debugPrint('Failed to fetch posts around post location: $e');
    } finally {
      _isFetchingPosts = false;
      notifyListeners();
    }

    if (isPostWithinViewDistance(post)) {
      requestPostView(post);
    }
  }

  /// Focuses the map on a post by its ID (e.g. from a notification).
  Future<void> focusOnPostById(int postId) async {
    Post? targetPost;
    for (final p in _posts) {
      if (p.id == postId) {
        targetPost = p;
        break;
      }
    }

    if (targetPost == null) {
      try {
        targetPost = await _postsRepository.getPost(postId);
      } catch (e) {
        debugPrint('Failed to fetch posts to locate post $postId: $e');
      }
    }

    if (targetPost == null) {
      debugPrint('Post $postId not found');
      return;
    }

    _isTrackingUserLocation = false;
    _focusedLocation = LatLng(targetPost.latitude, targetPost.longitude);
    _selectedPostId = targetPost.id;

    moveMap(_focusedLocation!, 19.4, 0.0);

    _isFetchingPosts = true;
    notifyListeners();
    try {
      _posts = await _postsRepository.getPostsByRadius(
        targetPost.latitude,
        targetPost.longitude,
        postSearchRadius,
      );
    } catch (e) {
      debugPrint('Failed to fetch posts around post location: $e');
    } finally {
      _isFetchingPosts = false;
      notifyListeners();
    }

    if (isPostWithinViewDistance(targetPost)) {
      requestPostView(targetPost);
    }
  }

  /// Returns camera focus back to user location and resumes tracking user movement
  void returnToUserLocation() {
    _isTrackingUserLocation = true;
    _focusedLocation = null;
    _lastViewedProfileNickname = null;
    _selectedPostId = null;
    moveMap(_userLocation, 19.4, 0.0);
    unawaited(refreshPosts());
  }

  /// Clears profile return shortcut
  void clearProfileReturn() {
    _lastViewedProfileNickname = null;
    _selectedPostId = null;
    notifyListeners();
  }

  /// post viewing callback.
  void clearPostToView() {
    if (_postToView == null) return;
    _postToView = null;
    _drawingsOnPostToView = null;
    notifyListeners();
  }

  Future<void> deleteDrawing(Drawing drawing) async {
    if (drawing.parent_id == -1) {
      await _postsRepository.deletePost(drawing.post_id);
      _posts = _posts.where((post) => post.id != drawing.post_id).toList();
      clearPostToView();
    } else {
      await _postsRepository.deleteDrawing(drawing.id!);
      requestPostView(_postToView!);
    }
  }

  /// Replaces stored posts with those currently near currentFocusLocation.
  Future<void> refreshPosts() async {
    if (_isFetchingPosts || _isFirstLocation) return;

    _isFetchingPosts = true;
    notifyListeners();
    try {
      final target = currentFocusLocation;
      _posts = await _postsRepository.getPostsByRadius(
        target.latitude,
        target.longitude,
        postSearchRadius,
      );
    } catch (e) {
      debugPrint('Failed to fetch posts: $e');
    } finally {
      _isFetchingPosts = false;
      notifyListeners();
    }
  }

  void _startPostPolling() {
    unawaited(loadReadPostIds());
    unawaited(refreshPosts());

    _postPollTimer = Timer.periodic(
      postPollInterval,
      (_) => unawaited(refreshPosts()),
    );
  }

  /// Call to start updating the user's location
  void startUserLocationUpdates() async {
    if (_positionSubscription != null) {
      return;
    }

    try {
      await _ensureLocationPermissions();
      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 1,
            ),
          ).listen((Position position) {
            LatLng coordinates = LatLng(position.latitude, position.longitude);

            final target = _navigationTarget;
            final lastOrigin = _lastRouteOrigin;
            final lastRequest = _lastRouteRequestAt;

            if (target != null &&
                lastOrigin != null &&
                lastRequest != null &&
                !_isRouteLoading &&
                DateTime.now().difference(lastRequest) >=
                    const Duration(seconds: 30) &&
                Geolocator.distanceBetween(
                      coordinates.latitude,
                      coordinates.longitude,
                      lastOrigin.latitude,
                      lastOrigin.longitude,
                    ) >=
                    25) {
              unawaited(
                startNavigationTo(
                  target,
                  fromLocation: coordinates,
                ),
              );
            }

            if (_isFirstLocation) {
              _userLocation = coordinates;
              _isFirstLocation = false;
              recenterMap(coordinates, 19.4, 0.0);
              notifyListeners();
              _startPostPolling();
            } else {
              _animateUserLocation(coordinates);
              if (_isTrackingUserLocation) {
                moveMap(
                  coordinates,
                  _mapController.camera.zoom,
                  _mapController.camera.rotation,
                );
              }
            }

            debugPrint(
              "New location: ${position.latitude} ${position.longitude}",
            );
          });
    } catch (e) {
      debugPrint(e.toString());
      return;
    }
  }

  void _animateUserLocation(LatLng targetLocation) {
    if (vsync == null) {
      _userLocation = targetLocation;
      notifyListeners();
      return;
    }
    _locationAnimationController?.dispose();
    _locationAnimationController = null;

    final startLocation = _userLocation;
    final latTween = Tween<double>(
      begin: startLocation.latitude,
      end: targetLocation.latitude,
    );
    final lngTween = Tween<double>(
      begin: startLocation.longitude,
      end: targetLocation.longitude,
    );

    final controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: vsync!,
    );
    _locationAnimationController = controller;

    final animation = CurvedAnimation(
      parent: controller,
      curve: Curves.fastOutSlowIn,
    );

    controller.addListener(() {
      _userLocation = LatLng(
        latTween.evaluate(animation),
        lngTween.evaluate(animation),
      );
      notifyListeners();
    });

    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        controller.dispose();
        if (_locationAnimationController == controller) {
          _locationAnimationController = null;
        }
      }
    });

    controller.forward();
  }

  /// Function to move the map to coordinates, change zoom and rotation
  void recenterMap(LatLng center, [double zoom = 19.4, double degree = 0.0]) {
    _mapController.moveAndRotate(center, zoom, degree);
    notifyListeners();
  }

  /// Function to move the map to coordinates smoothly
  void moveMap(LatLng center, double zoom, double rotation) {
    if (vsync == null) {
      _mapController.move(center, zoom);
      return;
    }
    _activeAnimationController?.dispose();
    _activeAnimationController = null;

    final camera = _mapController.camera;
    final latTween = Tween<double>(
      begin: camera.center.latitude,
      end: center.latitude,
    );
    final lngTween = Tween<double>(
      begin: camera.center.longitude,
      end: center.longitude,
    );
    final zoomTween = Tween<double>(begin: camera.zoom, end: zoom);

    final rotationTween = Tween<double>(begin: camera.rotation, end: rotation);

    final controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: vsync!,
    );
    _activeAnimationController = controller;

    final animation = CurvedAnimation(
      parent: controller,
      curve: Curves.fastOutSlowIn,
    );

    controller.addListener(() {
      _mapController.moveAndRotate(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
        rotationTween.evaluate(animation),
      );
    });

    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        controller.dispose();
        if (_activeAnimationController == controller) {
          _activeAnimationController = null;
        }
      }
    });

    controller.forward();
  }

  /// Checks the location permissions, throws an exception if unavailable
  /// CODE PASTED FROM GEOLOCATOR TUTORIAL: https://pub.dev/packages/geolocator
  Future<void> _ensureLocationPermissions() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error(
        'Location permissions are permanently denied, we cannot request permissions.',
      );
    }
  }

  /// Stop listening to location updates
  void stopLocationUpdates() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    stopLocationUpdates();
    _postPollTimer?.cancel();
    _activeAnimationController?.dispose();
    _locationAnimationController?.dispose();
    super.dispose();
  }

  void toggleFilters() {
    _filtersVisible = !_filtersVisible;
    notifyListeners();
  }

  void setAgeFilter(PostAgeFilter value) {
    _ageFilter = value;
    notifyListeners();
  }

  void setAuthorFilter(PostAuthorFilter value) {
    _authorFilter = value;
    notifyListeners();
  }

  void setFriendNicknames({
    required Set<String> friendNicknames,
    required String currentNickname,
  }) {
    _friendNicknames = friendNicknames;
    _loggedInNickname = currentNickname;
    notifyListeners();
  }

  Future<void> loadFriends(RelationRepository relationRepository) async {
    final userId = await _authStorage.readId();
    final nickname = await _authStorage.readNickname();

    if (userId == null || nickname == null) {
      return;
    }

    try {
      final relations = await relationRepository.getRelations(
        userId,
        RelationStatus.accepted,
      );

      final friendNicknames = relations
          .map((relation) {
            if (relation.senderNickname == nickname) {
              return relation.receiverNickname;
            }

            return relation.senderNickname;
          })
          .where((name) => name.isNotEmpty)
          .toSet();

      if (_isDisposed) return;

      setFriendNicknames(
        friendNicknames: friendNicknames,
        currentNickname: nickname,
      );
    } catch (e) {
      debugPrint('Failed to load friends: $e');
    }
  }

  Future<void> loadReadPostIds() async {
    try {
      final ids = await _postsRepository.getReadPostIds();

      if (_isDisposed) return;

      _readPostIds.addAll(ids);
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to load read posts: $e');
    }
  }

  Future<void> _markPostAsRead(int postId) async {
    if (_readPostIds.contains(postId) || _markingReadPostIds.contains(postId)) {
      return;
    }

    _markingReadPostIds.add(postId);

    try {
      await _postsRepository.markPostAsRead(postId);

      if (_isDisposed) return;

      _readPostIds.add(postId);
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to mark post $postId as read: $e');
    } finally {
      _markingReadPostIds.remove(postId);
    }
  }
}
