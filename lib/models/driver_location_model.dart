import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ride_sharings/models/location_model.dart';

class DriverLocationModel {
  final String driverId;
  final LocationPoint location;
  final bool isAvailable;
  final String vehicleType;
  final DateTime updatedAt;
  final String? currentRideId;

  DriverLocationModel({
    required this.driverId,
    required this.location,
    required this.isAvailable,
    required this.vehicleType,
    required this.updatedAt,
    this.currentRideId,
  });

  Map<String, dynamic> toMap() {
    return {
      'driverId': driverId,
      'location': GeoPoint(location.latitude, location.longitude),
      'isAvailable': isAvailable,
      'vehicleType': vehicleType,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
      'currentRideId': currentRideId,
    };
  }

  factory DriverLocationModel.fromMap(Map<String, dynamic> map) {
    LocationPoint locationPoint;
    
    // Handle both GeoPoint and Map formats
    if (map['location'] is GeoPoint) {
      final geoPoint = map['location'] as GeoPoint;
      locationPoint = LocationPoint(geoPoint.latitude, geoPoint.longitude);
    } else if (map['location'] is Map) {
      final locationMap = Map<String, dynamic>.from(map['location'] as Map);
      locationPoint = LocationPoint.fromMap(locationMap);
    } else {
      // Fallback to default location
      locationPoint = LocationPoint(23.8103, 90.4125);
    }

        // Handle Timestamp and int formats for updatedAt
    DateTime updatedAt;
    if (map['updatedAt'] is Timestamp) {
      updatedAt = (map['updatedAt'] as Timestamp).toDate();
    } else if (map['updatedAt'] is int) {
      updatedAt = DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int);
    } else {
      updatedAt = DateTime.now();
    }


    return DriverLocationModel(
      driverId: map['driverId'] ?? '',
      location: locationPoint,
      isAvailable: map['isAvailable'] ?? false,
      vehicleType: map['vehicleType'] ?? 'bike',
    //  updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] ?? DateTime.now().millisecondsSinceEpoch),
          updatedAt: updatedAt,

      currentRideId: map['currentRideId'],
    );
  }

  DriverLocationModel copyWith({
    String? driverId,
    LocationPoint? location,
    bool? isAvailable,
    String? vehicleType,
    DateTime? updatedAt,
    String? currentRideId,
  }) {
    return DriverLocationModel(
      driverId: driverId ?? this.driverId,
      location: location ?? this.location,
      isAvailable: isAvailable ?? this.isAvailable,
      vehicleType: vehicleType ?? this.vehicleType,
      updatedAt: updatedAt ?? this.updatedAt,
      currentRideId: currentRideId ?? this.currentRideId,
    );
  }

  @override
  String toString() {
    return 'DriverLocationModel(driverId: $driverId, isAvailable: $isAvailable, vehicleType: $vehicleType)';
  }
}