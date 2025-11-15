import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ride_sharings/models/driver_location_model.dart';
import 'package:ride_sharings/models/location_model.dart';
import 'package:ride_sharings/models/ride_model.dart';
import 'package:ride_sharings/models/user_model.dart';
import 'package:ride_sharings/services/pricing_service.dart';

class RideService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Enhanced fare calculation with all factors
  Future<FareCalculation> calculateDetailedFare({
    required String vehicleType,
    required double distance,
    required double duration,
    required DateTime rideTime,
    required String pickupArea,
    required String destinationArea,
    int waitingTime = 0,
    bool hasTolls = false,
    double tollAmount = 0.0,
    String paymentMethod = 'cash',
  }) async {
    try {
      // Calculate surge multiplier based on current demand
      final surgeMultiplier = await _calculateCurrentSurgeMultiplier(
        vehicleType: vehicleType,
        pickupArea: pickupArea,
        rideTime: rideTime,
      );

      return PricingService.calculateFare(
        vehicleType: vehicleType,
        distance: distance,
        duration: duration,
        rideTime: rideTime,
        waitingTime: waitingTime,
        surgeMultiplier: surgeMultiplier,
        hasTolls: hasTolls,
        tollAmount: tollAmount,
        paymentMethod: paymentMethod,
      );
    } catch (e) {
      print('Error calculating detailed fare: $e');
      // Fallback to basic calculation
      return _calculateBasicFare(vehicleType, distance, duration);
    }
  }

  // Get fare estimate for display
  Future<FareEstimate> getFareEstimate({
    required String vehicleType,
    required double distance,
    required double duration,
    required String pickupArea,
  }) async {
    final estimatedTime = DateTime.now();
    
    final surgeMultiplier = await _calculateCurrentSurgeMultiplier(
      vehicleType: vehicleType,
      pickupArea: pickupArea,
      rideTime: estimatedTime,
    );

    return PricingService.estimateFare(
      vehicleType: vehicleType,
      distance: distance,
      duration: duration,
      estimatedTime: estimatedTime,
    );
  }

  // Calculate current surge multiplier
  Future<double> _calculateCurrentSurgeMultiplier({
    required String vehicleType,
    required String pickupArea,
    required DateTime rideTime,
  }) async {
    try {
      final availableDrivers = await _getAvailableDriversCount(vehicleType, pickupArea);
      final activeRequests = await _getActiveRideRequestsCount(vehicleType, pickupArea);

      return PricingService.calculateSurgeMultiplier(
        availableDrivers: availableDrivers,
        rideRequests: activeRequests,
        time: rideTime,
        area: pickupArea,
      );
    } catch (e) {
      print('Error calculating surge multiplier: $e');
      return 1.0; // Default no surge
    }
  }

  Future<int> _getAvailableDriversCount(String vehicleType, String area) async {
    try {
      final snapshot = await _firestore
          .collection('driver_locations')
          .where('isAvailable', isEqualTo: true)
          .where('vehicleType', isEqualTo: vehicleType)
          .get();
      
      // In production, you'd filter by area using geoqueries
      return snapshot.docs.length;
    } catch (e) {
      return 0;
    }
  }

  Future<int> _getActiveRideRequestsCount(String vehicleType, String area) async {
    try {
      final snapshot = await _firestore
          .collection('rides')
          .where('status', isEqualTo: 'requested')
          .where('vehicleType', isEqualTo: vehicleType)
          .where('createdAt', isGreaterThan: DateTime.now().subtract(Duration(minutes: 5)).millisecondsSinceEpoch)
          .get();
      
      return snapshot.docs.length;
    } catch (e) {
      return 0;
    }
  }

  // Fallback basic fare calculation
  FareCalculation _calculateBasicFare(String vehicleType, double distance, double duration) {
    return PricingService.calculateFare(
      vehicleType: vehicleType,
      distance: distance,
      duration: duration,
      rideTime: DateTime.now(),
      surgeMultiplier: 1.0,
    );
  }

  // Enhanced ride creation with detailed pricing
  Future<void> createRideRequest(RideModel ride) async {
    try {
      // Calculate detailed fare
      final fareCalculation = await calculateDetailedFare(
        vehicleType: ride.vehicleType,
        distance: ride.distance,
        duration: ride.duration,
        rideTime: ride.createdAt,
        pickupArea: ride.pickupName,
        destinationArea: ride.destinationName,
      );

      // Update ride with detailed fare information
      final updatedRide = ride.copyWith(
        fare: fareCalculation.total,
        surgeMultiplier: fareCalculation.breakdown['surge_amount']! > 0 ? 
            (fareCalculation.subtotal / (fareCalculation.subtotal - fareCalculation.surgeAmount)) : 1.0,
        fareBreakdown: fareCalculation.breakdown,
        additionalData: {
          'fare_calculation': {
            'base_fare': fareCalculation.baseFare,
            'distance_fare': fareCalculation.distanceFare,
            'time_fare': fareCalculation.timeFare,
            'peak_surcharge': fareCalculation.peakSurcharge,
            'late_night_surcharge': fareCalculation.lateNightSurcharge,
            'waiting_fee': fareCalculation.waitingFee,
            'surge_amount': fareCalculation.surgeAmount,
            'booking_fee': fareCalculation.bookingFee,
            'service_fee': fareCalculation.serviceFee,
            'toll_amount': fareCalculation.tollAmount,
            'subtotal': fareCalculation.subtotal,
          },
          'calculated_at': DateTime.now().millisecondsSinceEpoch,
        },
      );

      await _firestore.collection('rides').doc(ride.rideId).set(updatedRide.toMap());
      
      print('✅ Ride request created with detailed pricing: ${fareCalculation.total} BDT');

    } catch (e) {
      print('❌ Error creating ride request: $e');
      throw Exception('Failed to create ride request. Please try again.');
    }
  }

  // Enhanced ride assignment with transaction
  Future<void> assignDriverToRide(String rideId, String driverId) async {
    try {
      await _firestore.runTransaction((transaction) async {
        // Get ride document
        final rideRef = _firestore.collection('rides').doc(rideId);
        final rideDoc = await transaction.get(rideRef);
        
        if (!rideDoc.exists) {
          throw Exception('Ride not found');
        }

        final rideData = rideDoc.data() as Map<String, dynamic>;
        if (rideData['status'] != 'requested') {
          throw Exception('Ride is no longer available');
        }

        // Update ride
        transaction.update(rideRef, {
          'driverId': driverId,
          'status': 'accepted',
          'acceptedAt': DateTime.now().millisecondsSinceEpoch,
        });

        // Update driver location to mark as busy
        final driverLocationRef = _firestore.collection('driver_locations').doc(driverId);
        transaction.update(driverLocationRef, {
          'isAvailable': false,
          'currentRideId': rideId,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Update driver user status
        final driverRef = _firestore.collection('users').doc(driverId);
        transaction.update(driverRef, {
          'isOnline': true, // Keep online but not available for new rides
        });
      });
      
      print('✅ Driver $driverId assigned to ride $rideId');
    } catch (e) {
      print('❌ Error assigning driver: $e');
      throw Exception('Failed to assign driver. Please try again.');
    }
  }

  // Enhanced ride status updates
  Future<void> updateRideStatus(String rideId, String status, {String? reason}) async {
    try {
      Map<String, dynamic> updateData = {'status': status};
      
      switch (status) {
        case 'ongoing':
          updateData['startedAt'] = DateTime.now().millisecondsSinceEpoch;
          break;
        case 'completed':
          updateData['completedAt'] = DateTime.now().millisecondsSinceEpoch;
          updateData['paymentCompleted'] = true;
          break;
        case 'cancelled':
          updateData['cancelledAt'] = DateTime.now().millisecondsSinceEpoch;
          if (reason != null) {
            updateData['cancellationReason'] = reason;
          }
          break;
      }

      await _firestore.collection('rides').doc(rideId).update(updateData);
      
      // If ride is completed or cancelled, make driver available again
      if (status == 'completed' || status == 'cancelled') {
        final rideDoc = await _firestore.collection('rides').doc(rideId).get();
        final rideData = rideDoc.data();
        if (rideData != null && rideData['driverId'] != null) {
          await _makeDriverAvailable(rideData['driverId'] as String);
        }
      }
      
      print('✅ Ride $rideId status updated to: $status');
    } catch (e) {
      print('❌ Error updating ride status: $e');
      throw Exception('Failed to update ride status. Please try again.');
    }
  }

  Future<void> _makeDriverAvailable(String driverId) async {
    try {
      final driverLocation = await _firestore.collection('driver_locations').doc(driverId).get();
      if (driverLocation.exists) {
        await _firestore.collection('driver_locations').doc(driverId).update({
          'isAvailable': true,
          'currentRideId': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      print('Error making driver available: $e');
    }
  }

  // Enhanced ride cancellation with cancellation fee
  Future<void> cancelRide(String rideId, {String? reason, String? cancelledBy}) async {
    try {
      // Calculate cancellation fee if applicable
      final cancellationFee = await calculateCancellationFee(
        rideId: rideId,
        cancelledBy: cancelledBy ?? 'user',
      );

      Map<String, dynamic> updateData = {
        'status': 'cancelled',
        'cancelledAt': DateTime.now().millisecondsSinceEpoch,
        'cancellationReason': reason ?? 'User cancelled',
      };

      if (cancellationFee > 0) {
        updateData['cancellationFee'] = cancellationFee;
        updateData['paymentCompleted'] = true; // Mark as paid if cancellation fee applied
      }

      await _firestore.collection('rides').doc(rideId).update(updateData);

      // Make driver available if ride was accepted
      final rideDoc = await _firestore.collection('rides').doc(rideId).get();
      final rideData = rideDoc.data();
      if (rideData != null && rideData['driverId'] != null && rideData['status'] == 'accepted') {
        await _makeDriverAvailable(rideData['driverId'] as String);
      }
      
      print('✅ Ride $rideId cancelled by: $cancelledBy, Fee: $cancellationFee BDT');
    } catch (e) {
      print('❌ Error cancelling ride: $e');
      throw Exception('Failed to cancel ride. Please try again.');
    }
  }

  // Calculate cancellation fee
  Future<double> calculateCancellationFee({
    required String rideId,
    required String cancelledBy,
  }) async {
    try {
      final rideDoc = await _firestore.collection('rides').doc(rideId).get();
      if (!rideDoc.exists) return 0.0;

      final rideData = rideDoc.data() as Map<String, dynamic>;
      final vehicleType = rideData['vehicleType'] ?? 'bike';
      final acceptedAt = rideData['acceptedAt'];
      
      if (acceptedAt == null) return 0.0; // No fee if not accepted

      final acceptanceTime = DateTime.fromMillisecondsSinceEpoch(acceptedAt);
      final timeSinceAcceptance = DateTime.now().difference(acceptanceTime);

      return PricingService.calculateCancellationFee(
        vehicleType: vehicleType,
        timeSinceAcceptance: timeSinceAcceptance,
        cancelledBy: cancelledBy,
      );
    } catch (e) {
      print('Error calculating cancellation fee: $e');
      return 0.0;
    }
  }

  // Real-time streams with error handling
  Stream<RideModel?> getActiveRideStream(String userId) {
    return _firestore
        .collection('rides')
        .where('userId', isEqualTo: userId)
        .where('status', whereIn: ['requested', 'accepted', 'ongoing'])
        .snapshots()
        .handleError((error) {
          print('Error in active ride stream: $error');
        })
        .map((snapshot) {
          if (snapshot.docs.isNotEmpty) {
            return RideModel.fromMap(snapshot.docs.first.data());
          }
          return null;
        });
  }

  Stream<RideModel?> getDriverActiveRideStream(String driverId) {
    return _firestore
        .collection('rides')
        .where('driverId', isEqualTo: driverId)
        .where('status', whereIn: ['accepted', 'ongoing'])
        .snapshots()
        .handleError((error) {
          print('Error in driver active ride stream: $error');
        })
        .map((snapshot) {
          if (snapshot.docs.isNotEmpty) {
            return RideModel.fromMap(snapshot.docs.first.data());
          }
          return null;
        });
  }

  Stream<List<RideModel>> getRideRequestsStream(String vehicleType) {
    return _firestore
        .collection('rides')
        .where('status', isEqualTo: 'requested')
        .where('vehicleType', isEqualTo: vehicleType)
        .orderBy('createdAt', descending: false) // Oldest first
        .snapshots()
        .handleError((error) {
          print('Error in ride requests stream: $error');
        })
        .map((snapshot) {
          return snapshot.docs.map((doc) => RideModel.fromMap(doc.data())).toList();
        });
  }

  Stream<RideModel> getRideStream(String rideId) {
    return _firestore
        .collection('rides')
        .doc(rideId)
        .snapshots()
        .handleError((error) {
          print('Error in ride stream: $error');
        })
        .map((snapshot) {
          if (snapshot.exists) {
            return RideModel.fromMap(snapshot.data()!);
          }
          throw Exception('Ride not found');
        });
  }

  // Enhanced driver location management
  Future<void> updateDriverLocationForRide(String rideId, LocationPoint location) async {
    try {
      await _firestore.collection('rides').doc(rideId).update({
        'driverLocation': location.toMap(),
        'driverLocationUpdatedAt': DateTime.now().millisecondsSinceEpoch,
        'driverLocationHistory': FieldValue.arrayUnion([location.toMap()]),
      });
    } catch (e) {
      print('Error updating driver location: $e');
      throw e;
    }
  }

  // Nearby drivers with distance calculation
/*  Stream<List<DriverLocationModel>> getNearbyDrivers(
    LocationPoint userLocation, 
    String vehicleType, 
    double radiusInKm
  ) {
    return _firestore
        .collection('driver_locations')
        .where('isAvailable', isEqualTo: true)
        .where('vehicleType', isEqualTo: vehicleType)
        .snapshots()
        .handleError((error) {
          print('Error in nearby drivers stream: $error');
        })
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final driver = DriverLocationModel.fromMap(doc.data());
            // Calculate distance from user (simplified - in production use GeoFirestore)
            final distance = userLocation.distanceTo(driver.location);
            if (distance <= radiusInKm) {
              return driver;
            }
            return null;
          }).where((driver) => driver != null).cast<DriverLocationModel>().toList();
        });
  }  */

// Enhanced nearby drivers with proper GeoPoint handling
Stream<List<DriverLocationModel>> getNearbyDrivers(
  LocationPoint userLocation, 
  String vehicleType, 
  double radiusInKm
) {
  return _firestore
      .collection('driver_locations')
      .where('isAvailable', isEqualTo: true)
      .where('vehicleType', isEqualTo: vehicleType)
      .snapshots()
      .handleError((error) {
        print('❌ Error in nearby drivers stream: $error');
      })
      .map((snapshot) {
        final drivers = <DriverLocationModel>[];
        
        for (final doc in snapshot.docs) {
          try {
            final driverData = doc.data() as Map<String, dynamic>;
            final driver = DriverLocationModel.fromMap(driverData);
            
            // Calculate distance from user
            final distance = userLocation.distanceTo(driver.location);
            if (distance <= radiusInKm) {
              drivers.add(driver);
            }
          } catch (e) {
            print('❌ Error parsing driver data: $e');
            // Continue with other drivers
          }
        }
        
        print('📍 Found ${drivers.length} nearby drivers within ${radiusInKm}km');
        return drivers;
      });
}

  // User and driver details with caching
  Future<UserModel?> getDriverDetails(String driverId) async {
    try {
      DocumentSnapshot driverDoc = await _firestore.collection('users').doc(driverId).get();
      if (driverDoc.exists) {
        return UserModel.fromMap(driverDoc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('Error getting driver details: $e');
      return null;
    }
  }

  Future<UserModel?> getUserDetails(String userId) async {
    try {
      DocumentSnapshot userDoc = await _firestore.collection('users').doc(userId).get();
      if (userDoc.exists) {
        return UserModel.fromMap(userDoc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('Error getting user details: $e');
      return null;
    }
  }

  // Ride history with pagination
  Future<List<RideModel>> getRideHistory(String userId, {int limit = 20, DocumentSnapshot? lastDoc}) async {
    try {
      Query query = _firestore
          .collection('rides')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(limit);

      if (lastDoc != null) {
        query = query.startAfterDocument(lastDoc);
      }

      QuerySnapshot snapshot = await query.get();

      return snapshot.docs.map((doc) => RideModel.fromMap(doc.data() as Map<String, dynamic>)).toList();
    } catch (e) {
      print('Error getting ride history: $e');
      return [];
    }
  }

  Future<List<RideModel>> getDriverRideHistory(String driverId, {int limit = 20, DocumentSnapshot? lastDoc}) async {
    try {
      Query query = _firestore
          .collection('rides')
          .where('driverId', isEqualTo: driverId)
          .orderBy('createdAt', descending: true)
          .limit(limit);

      if (lastDoc != null) {
        query = query.startAfterDocument(lastDoc);
      }

      QuerySnapshot snapshot = await query.get();

      return snapshot.docs.map((doc) => RideModel.fromMap(doc.data() as Map<String, dynamic>)).toList();
    } catch (e) {
      print('Error getting driver ride history: $e');
      return [];
    }
  }

  // Rating system
  Future<void> rateRide(String rideId, double userRating, String userFeedback) async {
    try {
      await _firestore.collection('rides').doc(rideId).update({
        'userRating': userRating,
        'userFeedback': userFeedback,
      });

      // Update driver's average rating
      final rideDoc = await _firestore.collection('rides').doc(rideId).get();
      final rideData = rideDoc.data();
      if (rideData != null && rideData['driverId'] != null) {
        await _updateDriverRating(rideData['driverId'] as String);
      }
    } catch (e) {
      print('Error rating ride: $e');
      throw e;
    }
  }

  Future<void> _updateDriverRating(String driverId) async {
    try {
      final completedRides = await _firestore
          .collection('rides')
          .where('driverId', isEqualTo: driverId)
          .where('status', isEqualTo: 'completed')
          .get();

      double totalRating = 0;
      int ratingCount = 0;

      for (var doc in completedRides.docs) {
        final ride = RideModel.fromMap(doc.data());
        if (ride.userRating != null) {
          totalRating += ride.userRating!;
          ratingCount++;
        }
      }

      final averageRating = ratingCount > 0 ? totalRating / ratingCount : 0;

      await _firestore.collection('users').doc(driverId).update({
        'rating': averageRating,
      });
    } catch (e) {
      print('Error updating driver rating: $e');
    }
  }

  // Get ride by ID with error handling
  Future<RideModel?> getRideById(String rideId) async {
    try {
      DocumentSnapshot rideDoc = await _firestore.collection('rides').doc(rideId).get();
      if (rideDoc.exists) {
        return RideModel.fromMap(rideDoc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      print('Error getting ride: $e');
      return null;
    }
  }

  // Get detailed fare breakdown for a ride
  Future<Map<String, dynamic>?> getFareBreakdown(String rideId) async {
    try {
      final rideDoc = await _firestore.collection('rides').doc(rideId).get();
      if (rideDoc.exists) {
        final rideData = rideDoc.data() as Map<String, dynamic>;
        return {
          'fare': rideData['fare'],
          'surgeMultiplier': rideData['surgeMultiplier'],
          'fareBreakdown': rideData['fareBreakdown'],
          'additionalData': rideData['additionalData'],
        };
      }
      return null;
    } catch (e) {
      print('Error getting fare breakdown: $e');
      return null;
    }
  }

  // Add this method to your existing RideService class
/*  Future<List<String>> getAvailableDriverIds(String vehicleType) async {
  try {
    final snapshot = await _firestore
        .collection('driver_locations')
        .where('isAvailable', isEqualTo: true)
        .where('vehicleType', isEqualTo: vehicleType)
        .get();
    
    final driverIds = snapshot.docs.map((doc) => doc.id).toList();
    print('👥 Found ${driverIds.length} available drivers for $vehicleType');
    return driverIds;
  } catch (e) {
    print('❌ Error getting available driver IDs: $e');
    return [];
  }
}   */

// In RideService class - Update getAvailableDriverIds method
Future<List<String>> getAvailableDriverIds(String vehicleType) async {
  try {
    print('🔍 Getting available drivers for vehicle type: $vehicleType');
    
    // Get drivers who are online and available
    final driverLocationsSnapshot = await _firestore
        .collection('driver_locations')
        .where('vehicleType', isEqualTo: vehicleType)
        .where('isAvailable', isEqualTo: true)
        .get();

    final availableDriverIds = <String>[];
    
    for (var doc in driverLocationsSnapshot.docs) {
      final driverId = doc.id;
      
      // Double-check if driver has any active rides
      final activeRideQuery = await _firestore
          .collection('rides')
          .where('driverId', isEqualTo: driverId)
          .where('status', whereIn: ['accepted', 'ongoing'])
          .limit(1)
          .get();
      
      if (activeRideQuery.docs.isEmpty) {
        availableDriverIds.add(driverId);
        print('✅ Driver $driverId is available for rides');
      } else {
        print('⚠️ Driver $driverId has active ride - excluding from available list');
      }
    }
    
    print('🎯 Found ${availableDriverIds.length} truly available drivers');
    return availableDriverIds;
    
  } catch (e) {
    print('❌ Error getting available driver IDs: $e');
    return [];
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

    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return RideModel.fromMap(data);
    }).toList();
  } catch (e) {
    print('❌ Error getting available rides: $e');
    return [];
  }
}

// Add to your RideService class
Future<RideModel?> getRide(String rideId) async {
  try {
    print('🔍 Getting ride details for: $rideId');
    
    final doc = await _firestore.collection('rides').doc(rideId).get();
    
    if (doc.exists) {
      final data = doc.data() as Map<String, dynamic>;
      
      // Convert Firestore data to RideModel
      return RideModel(
        rideId: doc.id,
        userId: data['userId'] ?? '',
        userName: data['userName'] ?? 'User',
        userPhone: data['userPhone'] ?? '',
        pickupLocation: LocationPoint(
          (data['pickupLocation']?['latitude'] ?? data['pickupLat'] ?? 0).toDouble(),
          (data['pickupLocation']?['longitude'] ?? data['pickupLng'] ?? 0).toDouble(),
        ),
        destinationLocation: LocationPoint(
          (data['destinationLocation']?['latitude'] ?? data['destinationLat'] ?? 0).toDouble(),
          (data['destinationLocation']?['longitude'] ?? data['destinationLng'] ?? 0).toDouble(),
        ),
        pickupName: data['pickupName'] ?? 'Unknown Location',
        destinationName: data['destinationName'] ?? 'Unknown Destination',
        vehicleType: data['vehicleType'] ?? 'bike',
        fare: (data['fare'] ?? 0).toDouble(),
        distance: (data['distance'] ?? 0).toDouble(),
        duration: (data['duration'] ?? 0).toDouble(),
        status: data['status'] ?? 'requested',
        driverId: data['driverId'],
        driverLocation: data['driverLocation'] != null ? LocationPoint(
          data['driverLocation']['latitude'].toDouble(),
          data['driverLocation']['longitude'].toDouble(),
        ) : null,
        createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
        cancelledAt: (data['cancelledAt'] as Timestamp?)?.toDate(),
        cancellationReason: data['cancellationReason'],
        cancelledBy: data['cancelledBy'],
        userRating: (data['userRating'] ?? 0).toDouble(),
        driverRating: (data['driverRating'] ?? 0).toDouble(),
       // paymentStatus: data['paymentStatus'] ?? 'pending',
        paymentMethod: data['paymentMethod'],
      );
    }
    
    print('⚠️ Ride not found: $rideId');
    return null;
  } catch (e, stackTrace) {
    print('❌ Error getting ride $rideId: $e');
    print('📝 Stack trace: $stackTrace');
    return null;
  }
}


}