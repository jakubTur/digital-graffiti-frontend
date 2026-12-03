
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class WalkingRouteService {
  Future<List<LatLng>> getWalkingRoute({
    required LatLng start,
    required LatLng destination,
  }) async {
    final url = Uri.https(
      'valhalla1.openstreetmap.de',
      '/route',
    );

    final response = await http
        .post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'X-Client-Id': 'digital-graffiti-frontend',
          },
          body: jsonEncode({
            'locations': [
              {
                'lat': start.latitude,
                'lon': start.longitude,
              },
              {
                'lat': destination.latitude,
                'lon': destination.longitude,
              },
            ],
            'costing': 'pedestrian',
            'format': 'osrm',
            'shape_format': 'geojson',
            'directions_type': 'none',
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to calculate walking route: ${response.statusCode}',
      );
    }

    final data = jsonDecode(response.body);

    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid routing response');
    }

    final routes = data['routes'];

    if (routes is! List || routes.isEmpty) {
      throw const FormatException('No walking route found');
    }

    final route = routes.first;

    if (route is! Map<String, dynamic>) {
      throw const FormatException('Invalid route');
    }

    final geometry = route['geometry'];

    if (geometry is! Map<String, dynamic> ||
        geometry['type'] != 'LineString') {
      throw const FormatException('Invalid route geometry');
    }

    final coordinates = geometry['coordinates'];

    if (coordinates is! List || coordinates.length < 2) {
      throw const FormatException('Invalid route coordinates');
    }

    return coordinates.map<LatLng>((point) {
      if (point is! List ||
          point.length < 2 ||
          point[0] is! num ||
          point[1] is! num) {
        throw const FormatException('Invalid route point');
      }

      return LatLng(
        (point[1] as num).toDouble(),
        (point[0] as num).toDouble(),
      );
    }).toList(growable: false);
  }
}
