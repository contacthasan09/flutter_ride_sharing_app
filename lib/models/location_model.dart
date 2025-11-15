import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

class LocationPoint {
  final double latitude;
  final double longitude;

  const LocationPoint(this.latitude, this.longitude);

  LatLng toMapLibreLatLng() => LatLng(latitude, longitude);
  
  static LocationPoint fromMapLibreLatLng(LatLng latLng) => 
      LocationPoint(latLng.latitude, latLng.longitude);

  Map<String, dynamic> toMap() => {
    'latitude': latitude,
    'longitude': longitude,
  };

  factory LocationPoint.fromMap(Map<String, dynamic> map) => 
      LocationPoint(
        map['latitude']?.toDouble() ?? 0.0,
        map['longitude']?.toDouble() ?? 0.0,
      );

  factory LocationPoint.fromPosition(Position position) => 
      LocationPoint(position.latitude, position.longitude);

  double distanceTo(LocationPoint other) {
    return Geolocator.distanceBetween(
      latitude, longitude, other.latitude, other.longitude,
    ) / 1000; // Convert to kilometers
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocationPoint &&
          runtimeType == other.runtimeType &&
          latitude == other.latitude &&
          longitude == other.longitude;

  @override
  int get hashCode => latitude.hashCode ^ longitude.hashCode;

  @override
  String toString() => 'LocationPoint(lat: $latitude, lng: $longitude)';
}