import 'dart:math';

import 'package:latlong2/latlong.dart';

class LocationFilter {
  LocationFilter({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const double _assumedSpeed = 3;
  static const double _maxPlausibleSpeed = 10;
  static const Duration _maxReadingAge = Duration(seconds: 10);
  static const int _rejectionsBeforeReset = 3;

  final DateTime Function() _clock;
  final Distance _distance = const Distance();

  LatLng? _estimate;
  double _variance = 0;
  double? _accuracy;
  DateTime? _lastTimestamp;
  int _rejections = 0;

  LatLng? get estimate => _estimate;

  double? get accuracy => _accuracy;

  bool add(LatLng reading, double accuracy, DateTime timestamp) {
    if (_isOutlier(reading, accuracy, timestamp)) {
      _rejections++;
      if (_rejections < _rejectionsBeforeReset) return false;
      _estimate = null;
    }
    _rejections = 0;

    final clampedAccuracy = max(accuracy, 1.0);
    final readingVariance = clampedAccuracy * clampedAccuracy;
    final estimate = _estimate;
    if (estimate == null) {
      _estimate = reading;
      _variance = readingVariance;
    } else {
      final predictedVariance = _variance +
          _secondsSinceLastReading(timestamp) * _assumedSpeed * _assumedSpeed;
      final gain = predictedVariance / (predictedVariance + readingVariance);
      _estimate = LatLng(
        estimate.latitude + gain * (reading.latitude - estimate.latitude),
        estimate.longitude + gain * (reading.longitude - estimate.longitude),
      );
      _variance = (1 - gain) * predictedVariance;
    }
    _accuracy = accuracy;
    _lastTimestamp = timestamp;
    return true;
  }

  bool _isOutlier(LatLng reading, double accuracy, DateTime timestamp) {
    if (_clock().difference(timestamp) > _maxReadingAge) return true;
    final estimate = _estimate;
    if (estimate == null) return false;
    final plausibleDistance =
        _maxPlausibleSpeed * _secondsSinceLastReading(timestamp) +
        2 * accuracy +
        sqrt(_variance);
    return _distance(estimate, reading) > plausibleDistance;
  }

  double _secondsSinceLastReading(DateTime timestamp) =>
      max(0, timestamp.difference(_lastTimestamp!).inMilliseconds) / 1000;
}
