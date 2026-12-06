import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/location/location_filter.dart';
import 'package:latlong2/latlong.dart';

void main() {
  const distance = Distance(roundResult: false);
  const origin = LatLng(51.1079, 17.0385);
  late DateTime now;
  late LocationFilter filter;

  setUp(() {
    now = DateTime(2026, 12, 6, 12);
    filter = LocationFilter(clock: () => now);
  });

  bool addOneSecondLater(LatLng reading, double accuracy) {
    now = now.add(const Duration(seconds: 1));
    return filter.add(reading, accuracy, now);
  }

  void standStill(int seconds) {
    for (var i = 0; i < seconds; i++) {
      addOneSecondLater(origin, 5);
    }
  }

  test('noisy readings around a fixed point converge close to it', () {
    for (var i = 0; i < 30; i++) {
      addOneSecondLater(distance.offset(origin, 8, i * 135), 10);
    }
    expect(distance(filter.estimate!, origin), lessThan(3));
  });

  test('a far reading with optimistic accuracy is rejected', () {
    standStill(10);
    expect(addOneSecondLater(distance.offset(origin, 80, 90), 10), isFalse);
    expect(distance(filter.estimate!, origin), lessThan(1));
  });

  test('a stale reading is rejected', () {
    standStill(1);
    final staleTimestamp = now.subtract(const Duration(seconds: 60));
    expect(filter.add(origin, 5, staleTimestamp), isFalse);
  });

  test('walking is tracked with little lag', () {
    for (var i = 0; i <= 30; i++) {
      addOneSecondLater(distance.offset(origin, 1.4 * i, 90), 5);
    }
    final walkedTo = distance.offset(origin, 1.4 * 30, 90);
    expect(distance(filter.estimate!, walkedTo), lessThan(3));
  });

  test('repeated far readings re-initialise the filter', () {
    standStill(10);
    final relocated = distance.offset(origin, 500, 0);
    expect(addOneSecondLater(relocated, 5), isFalse);
    expect(addOneSecondLater(relocated, 5), isFalse);
    expect(addOneSecondLater(relocated, 5), isTrue);
    expect(filter.estimate, relocated);
  });
}
