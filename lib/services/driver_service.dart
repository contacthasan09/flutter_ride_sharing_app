import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:ride_sharings/models/driver_location_model.dart';
import 'package:ride_sharings/models/location_model.dart';
import 'package:ride_sharings/models/ride_model.dart';

class DriverService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  Timer? _locationUpdateTimer;
  StreamSubscription<Position>? _positionSubscription;

  // Enhanced driver status management
/*  Future<void> updateDriverStatus({
    required String driverId,
    required LocationPoint location,
    required bool isAvailable,
    required String vehicleType,
  }) async {
    try {
      final batch = _firestore.batch();
      
      // Update driver_locations collection
      final locationRef = _firestore.collection('driver_locations').doc(driverId);
      batch.set(locationRef, {
        'driverId': driverId,
        'location': GeoPoint(location.latitude, location.longitude),
        'isAvailable': isAvailable,
        'vehicleType': vehicleType,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Update user status
      final userRef = _firestore.collection('users').doc(driverId);
      batch.update(userRef, {
        'isOnline': isAvailable,
      });

      // If driver has active ride, update ride with driver location
      final activeRide = await getDriverActiveRide(driverId);
      if (activeRide != null && (activeRide.status == 'accepted' || activeRide.status == 'ongoing')) {
        final rideRef = _firestore.collection('rides').doc(activeRide.rideId);
        batch.update(rideRef, {
          'driverLocation': location.toMap(),
          'driverLocationUpdatedAt': FieldValue.serverTimestamp(),
          'driverLocationHistory': FieldValue.arrayUnion([location.toMap()]),
        });
      }

      await batch.commit();
      
      print('✅ Driver status updated - Available: $isAvailable, Location: $location');
    } catch (e) {
      print('❌ Error updating driver status: $e');
      throw Exception('Failed to update driver status. Please try again.');
    }
  }   */

 // In DriverService class - Enhance updateDriverStatus method
Future<void> updateDriverStatus({
  required String driverId,
  required LocationPoint location,
  required bool isAvailable,
  required String vehicleType,
}) async {
  try {
    final batch = _firestore.batch();
    
    // Check if driver has any active rides
    final activeRide = await getDriverActiveRide(driverId);
    final actualAvailability = isAvailable && activeRide == null;
    
    // Update driver_locations collection
    final locationRef = _firestore.collection('driver_locations').doc(driverId);
    batch.set(locationRef, {
      'driverId': driverId,
      'location': GeoPoint(location.latitude, location.longitude),
      'isAvailable': actualAvailability, // This ensures drivers with active rides are marked as unavailable
      'vehicleType': vehicleType,
      'updatedAt': FieldValue.serverTimestamp(),
      'lastStatusUpdate': FieldValue.serverTimestamp(),
    });

    // Update user status
    final userRef = _firestore.collection('users').doc(driverId);
    batch.update(userRef, {
      'isOnline': actualAvailability,
      'lastOnlineUpdate': FieldValue.serverTimestamp(),
    });

    // If driver has active ride, update ride with driver location
    if (activeRide != null && (activeRide.status == 'accepted' || activeRide.status == 'ongoing')) {
      final rideRef = _firestore.collection('rides').doc(activeRide.rideId);
      batch.update(rideRef, {
        'driverLocation': location.toMap(),
        'driverLocationUpdatedAt': FieldValue.serverTimestamp(),
        'driverLocationHistory': FieldValue.arrayUnion([location.toMap()]),
      });
    }

    await batch.commit();
    
    print('✅ Driver status updated - Available: $actualAvailability, Has Active Ride: ${activeRide != null}, Location: $location');
    
  } catch (e) {
    print('❌ Error updating driver status: $e');
    throw Exception('Failed to update driver status. Please try again.');
  }
}

// NEW: Method to automatically update driver availability when ride status changes
Future<void> updateDriverAvailabilityOnRideChange(String driverId) async {
  try {
    final activeRide = await getDriverActiveRide(driverId);
    final isAvailable = activeRide == null;
    
    // Update driver_locations
    await _firestore.collection('driver_locations').doc(driverId).update({
      'isAvailable': isAvailable,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    
    print('🔄 Updated driver $driverId availability to: $isAvailable (Active Ride: ${activeRide != null})');
    
  } catch (e) {
    print('❌ Error updating driver availability on ride change: $e');
  }
}

  Future<void> removeDriverAvailability(String driverId) async {
    try {
      await _firestore.collection('driver_locations').doc(driverId).delete();
      await _firestore.collection('users').doc(driverId).update({
        'isOnline': false,
      });
      print('✅ Driver availability removed');
    } catch (e) {
      print('❌ Error removing driver availability: $e');
      throw Exception('Failed to go offline. Please try again.');
    }
  }

  // FIXED: Enhanced location tracking with proper GeoPoint handling
  void startLocationTracking({
    required String driverId,
    required String vehicleType,
    required Function(LocationPoint) onLocationUpdate,
    required Function(Exception) onError,
  }) {
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
        timeLimit: Duration(seconds: 30), // Timeout after 30 seconds
      ),
    ).listen(
      (Position position) async {
        final location = LocationPoint(position.latitude, position.longitude);
        
        // Call the callback
        onLocationUpdate(location);
        
        try {
          // Update driver status with new location
          final activeRide = await getDriverActiveRide(driverId);
          final isAvailable = activeRide == null;
          
          await updateDriverStatus(
            driverId: driverId,
            location: location,
            isAvailable: isAvailable,
            vehicleType: vehicleType,
          );
        } catch (e) {
          onError(e as Exception);
        }
      },
      onError: (error) {
        print('Location tracking error: $error');
        onError(Exception('Location tracking failed: $error'));
      },
      cancelOnError: false,
    );
  }

  void stopLocationTracking() {
    _positionSubscription?.cancel();
    _locationUpdateTimer?.cancel();
    print('📍 Location tracking stopped');
  }

  // FIXED: Enhanced driver location stream with proper GeoPoint parsing
  Stream<DriverLocationModel?> getDriverLocationStream(String driverId) {
    return _firestore
        .collection('driver_locations')
        .doc(driverId)
        .snapshots()
        .handleError((error) {
          print('❌ Error in driver location stream: $error');
        })
        .map((snapshot) {
          if (snapshot.exists) {
            try {
              final data = snapshot.data() as Map<String, dynamic>;
              return DriverLocationModel.fromMap(data);
            } catch (e) {
              print('❌ Error parsing driver location data: $e');
              return null;
            }
          }
          return null;
        });
  }

  // FIXED: Get nearby drivers with proper GeoPoint handling
  Stream<List<DriverLocationModel>> getNearbyDriversStream(LocationPoint location, double radiusInKm, String vehicleType) {
    // Calculate bounding box for geo query
    final double lat = location.latitude;
    final double lng = location.longitude;
    final double radius = radiusInKm / 111.0; // Approximate conversion to degrees

    final double minLat = lat - radius;
    final double maxLat = lat + radius;
    final double minLng = lng - radius;
    final double maxLng = lng + radius;

    return _firestore
        .collection('driver_locations')
        .where('vehicleType', isEqualTo: vehicleType)
        .where('isAvailable', isEqualTo: true)
        .snapshots()
        .handleError((error) {
          print('❌ Error in nearby drivers stream: $error');
        })
        .map((snapshot) {
          final drivers = <DriverLocationModel>[];
          
          for (var doc in snapshot.docs) {
            try {
              final data = doc.data() as Map<String, dynamic>;
              final driver = DriverLocationModel.fromMap(data);
              
              // Filter by distance
              final driverLocation = LocationPoint(
                (data['location'] as GeoPoint).latitude,
                (data['location'] as GeoPoint).longitude,
              );
              
              final distance = _calculateDistance(location, driverLocation);
              if (distance <= radiusInKm) {
                drivers.add(driver);
              }
            } catch (e) {
              print('❌ Error parsing driver data: $e');
            }
          }
          
          return drivers;
        });
  }

  double _calculateDistance(LocationPoint point1, LocationPoint point2) {
    const double earthRadius = 6371; // Earth's radius in kilometers
    
    final double lat1 = point1.latitude * (3.14159265358979323846 / 180);
    final double lon1 = point1.longitude * (3.14159265358979323846 / 180);
    final double lat2 = point2.latitude * (3.14159265358979323846 / 180);
    final double lon2 = point2.longitude * (3.14159265358979323846 / 180);
    
    final double dLat = lat2 - lat1;
    final double dLon = lon2 - lon1;
    
    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    
    return earthRadius * c;
  }

  // Enhanced ride management
  Future<RideModel?> getDriverActiveRide(String driverId) async {
    try {
      QuerySnapshot querySnapshot = await _firestore
          .collection('rides')
          .where('driverId', isEqualTo: driverId)
          .where('status', whereIn: ['accepted', 'ongoing'])
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        return RideModel.fromMap(querySnapshot.docs.first.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('Error getting driver active ride: $e');
      return null;
    }
  }

  Future<List<RideModel>> getAvailableRides(String vehicleType) async {
    try {
      QuerySnapshot snapshot = await _firestore
          .collection('rides')
          .where('status', isEqualTo: 'requested')
          .where('vehicleType', isEqualTo: vehicleType)
          .orderBy('createdAt', descending: true)
          .limit(10)
          .get();

      return snapshot.docs.map((doc) => RideModel.fromMap(doc.data() as Map<String, dynamic>)).toList();
    } catch (e) {
      print('Error getting available rides: $e');
      return [];
    }
  }

  // Enhanced earnings calculation with date ranges
  Future<Map<String, dynamic>> getDriverEarnings(String driverId, {DateTimeRange? dateRange}) async {
    try {
      Query query = _firestore
          .collection('rides')
          .where('driverId', isEqualTo: driverId)
          .where('status', isEqualTo: 'completed');

      if (dateRange != null) {
        query = query
            .where('completedAt', isGreaterThanOrEqualTo: dateRange.start.millisecondsSinceEpoch)
            .where('completedAt', isLessThanOrEqualTo: dateRange.end.millisecondsSinceEpoch);
      }

      QuerySnapshot snapshot = await query.get();

      double totalEarnings = 0;
      int totalRides = snapshot.docs.length;
      Map<String, double> dailyEarnings = {};

      for (var doc in snapshot.docs) {
        final ride = RideModel.fromMap(doc.data() as Map<String, dynamic>);
        totalEarnings += ride.fare;
        
        // Group by date for daily breakdown
        final date = DateTime.fromMillisecondsSinceEpoch(ride.completedAt!.millisecondsSinceEpoch);
        final dateKey = '${date.year}-${date.month}-${date.day}';
        dailyEarnings[dateKey] = (dailyEarnings[dateKey] ?? 0) + ride.fare;
      }

      return {
        'totalEarnings': totalEarnings,
        'totalRides': totalRides,
        'averageEarnings': totalRides > 0 ? totalEarnings / totalRides : 0,
        'dailyEarnings': dailyEarnings,
      };
    } catch (e) {
      print('Error getting driver earnings: $e');
      return {
        'totalEarnings': 0, 
        'totalRides': 0, 
        'averageEarnings': 0,
        'dailyEarnings': {},
      };
    }
  }

  // Enhanced driver statistics
  Future<Map<String, dynamic>> getDriverStats(String driverId) async {
    try {
      final completedRides = await _firestore
          .collection('rides')
          .where('driverId', isEqualTo: driverId)
          .where('status', isEqualTo: 'completed')
          .get();

      final cancelledRides = await _firestore
          .collection('rides')
          .where('driverId', isEqualTo: driverId)
          .where('status', isEqualTo: 'cancelled')
          .get();

      double totalRating = 0;
      int ratingCount = 0;
      double totalEarnings = 0;

      for (var doc in completedRides.docs) {
        final ride = RideModel.fromMap(doc.data());
        totalEarnings += ride.fare;
        if (ride.userRating != null) {
          totalRating += ride.userRating!;
          ratingCount++;
        }
      }

      final averageRating = ratingCount > 0 ? totalRating / ratingCount : 0;
      final totalRides = completedRides.docs.length + cancelledRides.docs.length;
      final completionRate = totalRides > 0 ? completedRides.docs.length / totalRides : 0;

      return {
        'totalRides': totalRides,
        'completedRides': completedRides.docs.length,
        'cancelledRides': cancelledRides.docs.length,
        'completionRate': completionRate,
        'averageRating': averageRating,
        'ratingCount': ratingCount,
        'totalEarnings': totalEarnings,
        'averageEarningsPerRide': completedRides.docs.length > 0 ? totalEarnings / completedRides.docs.length : 0,
      };
    } catch (e) {
      print('Error getting driver stats: $e');
      return {
        'totalRides': 0,
        'completedRides': 0,
        'cancelledRides': 0,
        'completionRate': 0,
        'averageRating': 0,
        'ratingCount': 0,
        'totalEarnings': 0,
        'averageEarningsPerRide': 0,
      };
    }
  }

  // Get driver's current location
  Future<DriverLocationModel?> getDriverLocation(String driverId) async {
    try {
      DocumentSnapshot locationDoc = await _firestore.collection('driver_locations').doc(driverId).get();
      if (locationDoc.exists) {
        return DriverLocationModel.fromMap(locationDoc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('Error getting driver location: $e');
      return null;
    }
  }

  // Update driver's vehicle type
  Future<void> updateDriverVehicleType(String driverId, String vehicleType) async {
    try {
      await _firestore.collection('users').doc(driverId).update({
        'vehicleInfo.type': vehicleType,
      });
      
      // Also update in driver_locations if exists
      final locationDoc = await _firestore.collection('driver_locations').doc(driverId).get();
      if (locationDoc.exists) {
        await _firestore.collection('driver_locations').doc(driverId).update({
          'vehicleType': vehicleType,
        });
      }
    } catch (e) {
      print('Error updating driver vehicle type: $e');
      throw e;
    }
  }

  // Get online time for driver
  Future<Duration> getDriverOnlineTime(String driverId) async {
    try {
      final driverDoc = await _firestore.collection('users').doc(driverId).get();
      if (driverDoc.exists) {
        final data = driverDoc.data() as Map<String, dynamic>;
        final lastOnlineUpdate = data['lastOnlineUpdate'] as Timestamp?;
        if (lastOnlineUpdate != null) {
          return DateTime.now().difference(lastOnlineUpdate.toDate());
        }
      }
      return Duration.zero;
    } catch (e) {
      print('Error getting driver online time: $e');
      return Duration.zero;
    }
  }

  // In DriverService - Add this method
Future<void> updateDriverLocationWithRetry({
  required String driverId,
  required LocationPoint location,
  bool isAvailable = true,
  required String vehicleType,
  int maxRetries = 3,
}) async {
  for (int attempt = 1; attempt <= maxRetries; attempt++) {
    try {
      await updateDriverStatus(
        driverId: driverId,
        location: location,
        isAvailable: isAvailable,
        vehicleType: vehicleType,
      );
      print('✅ Driver location updated successfully (attempt $attempt)');
      return;
    } catch (e) {
      print('❌ Failed to update driver location (attempt $attempt): $e');
      if (attempt == maxRetries) {
        rethrow;
      }
      await Future.delayed(Duration(seconds: 2));
    }
  }
}


}