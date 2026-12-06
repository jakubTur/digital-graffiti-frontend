import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:frontend/core/location/location_filter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class UserLocationTracker extends ChangeNotifier {
  final _filter = LocationFilter();

  StreamSubscription<Position>? _subscription;

  bool _isStarted = false;

  bool _isDisposed = false;

  LatLng? get location => _filter.estimate;

  double? get accuracy => _filter.accuracy;

  Future<void> start() async {
    if (_isStarted) return;
    _isStarted = true;

    try {
      await _ensureLocationPermissions();
    } catch (e) {
      debugPrint(e.toString());
      return;
    }
    if (_isDisposed) return;

    _subscription = Geolocator.getPositionStream(
      locationSettings: _locationSettings(),
    ).listen(_onPosition, onError: (Object e) => debugPrint(e.toString()));
    unawaited(_warnIfApproximate());
  }

  void _onPosition(Position position) {
    final changed = _filter.add(
      LatLng(position.latitude, position.longitude),
      position.accuracy,
      position.timestamp,
    );
    if (changed) notifyListeners();
  }

  LocationSettings _locationSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 0,
    );
  }

  Future<void> _warnIfApproximate() async {
    try {
      final status = await Geolocator.getLocationAccuracy();
      if (status == LocationAccuracyStatus.reduced) {
        debugPrint('Precise location is off: positions will be approximate.');
      }
    } catch (e) {
      debugPrint('Could not check location accuracy: $e');
    }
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

  @override
  void dispose() {
    _isDisposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
