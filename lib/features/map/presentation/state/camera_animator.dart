import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

// custom animator for map screen.
class CameraAnimator {
  static const double defaultZoom = 19.4;

  static const Duration followDuration = Duration(seconds: 1);

  static const Duration _moveDuration = Duration(milliseconds: 1200);

  final mapController = MapController();

  TickerProvider? _vsync;

  AnimationController? _moveController;

  AnimationController? _followController;

  LatLngTween? _followTween;

  void attach(TickerProvider vsync) {
    if (_vsync != vsync) {
      detach();
      _vsync = vsync;
    }
  }

  void detach() {
    _moveController?.dispose();
    _moveController = null;
    _followController?.dispose();
    _followController = null;
    _vsync = null;
  }

  void jumpTo(LatLng center) =>
      mapController.moveAndRotate(center, defaultZoom, 0);

  void moveTo(LatLng center, {double zoom = defaultZoom, double rotation = 0}) {
    final vsync = _vsync;
    if (vsync == null) {
      mapController.move(center, zoom);
      return;
    }
    _followController?.stop();
    _moveController?.dispose();

    final camera = mapController.camera;
    final centerTween = LatLngTween(begin: camera.center, end: center);
    final zoomTween = Tween<double>(begin: camera.zoom, end: zoom);
    final rotationTween = Tween<double>(begin: camera.rotation, end: rotation);

    final controller = AnimationController(
      duration: _moveDuration,
      vsync: vsync,
    );
    _moveController = controller;

    final animation = CurvedAnimation(
      parent: controller,
      curve: Curves.fastOutSlowIn,
    );

    controller.addListener(() {
      mapController.moveAndRotate(
        centerTween.evaluate(animation),
        zoomTween.evaluate(animation),
        rotationTween.evaluate(animation),
      );
    });

    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        controller.dispose();
        if (_moveController == controller) {
          _moveController = null;
        }
      }
    });

    controller.forward();
  }

  void follow(LatLng center) {
    final vsync = _vsync;
    if (vsync == null || _moveController != null) return;

    _followTween = LatLngTween(begin: mapController.camera.center, end: center);
    _followController ??= AnimationController(
      duration: followDuration,
      vsync: vsync,
    )..addListener(_onFollowTick);
    _followController!.forward(from: 0);
  }

  void _onFollowTick() => mapController.move(
    _followTween!.evaluate(_followController!),
    mapController.camera.zoom,
  );
}
