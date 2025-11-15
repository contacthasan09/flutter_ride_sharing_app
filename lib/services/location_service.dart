import 'dart:async';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:ride_sharings/models/location_model.dart';

class LocationService {
  // Enhanced permission checking
  Future<bool> checkLocationPermission() async {
    try {
      final status = await Permission.location.status;
      return status.isGranted;
    } catch (e) {
      print('Error checking location permission: $e');
      return false;
    }
  }

  Future<bool> requestLocationPermission() async {
    try {
      final status = await Permission.location.request();
      
      if (status.isGranted) {
        print('✅ Location permission granted');
        return true;
      } else if (status.isPermanentlyDenied) {
        print('❌ Location permission permanently denied');
        return false;
      } else {
        print('❌ Location permission denied');
        return false;
      }
    } catch (e) {
      print('Error requesting location permission: $e');
      return false;
    }
  }

  // Enhanced current location with multiple fallbacks
  Future<LocationPoint?> getCurrentLocation({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      print('📍 Getting current location...');

      // Check permission
      final hasPermission = await checkLocationPermission();
      if (!hasPermission) {
        print('⚠️ No location permission, requesting...');
        final granted = await requestLocationPermission();
        if (!granted) {
          print('❌ Location permission denied by user');
          return null;
        }
      }

      // Check if location services are enabled
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('❌ Location services are disabled');
        // Try to enable location services
        try {
          await Geolocator.openLocationSettings();
        } catch (e) {
          print('⚠️ Cannot open location settings: $e');
        }
        return null;
      }

      print('🔄 Getting precise location...');

      // Try to get precise location first
      try {
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        ).timeout(timeout, onTimeout: () {
          print('⚠️ Precise location timeout, trying low accuracy...');
          throw TimeoutException('Precise location timeout');
        });

        print('✅ Precise location obtained: ${position.latitude}, ${position.longitude}');
        return LocationPoint(position.latitude, position.longitude);
      } on TimeoutException {
        // Fallback to low accuracy
        print('🔄 Trying low accuracy location...');
        try {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.low,
          ).timeout(Duration(seconds: 5));

          print('✅ Low accuracy location obtained: ${position.latitude}, ${position.longitude}');
          return LocationPoint(position.latitude, position.longitude);
        } on TimeoutException {
          print('⚠️ Low accuracy location also timeout');
        }
      }

      // Final fallback: last known location
      print('🔄 Trying last known location...');
      Position? lastPosition = await Geolocator.getLastKnownPosition();
      if (lastPosition != null) {
        print('✅ Last known location obtained: ${lastPosition.latitude}, ${lastPosition.longitude}');
        return LocationPoint(lastPosition.latitude, lastPosition.longitude);
      }

      print('❌ All location methods failed');
      return null;

    } on PermissionDeniedException catch (e) {
      print('❌ Location permission denied: $e');
      return null;
    } on LocationServiceDisabledException catch (e) {
      print('❌ Location service disabled: $e');
      return null;
    } catch (e) {
      print('❌ Error getting current location: $e');
      return null;
    }
  }

  // Enhanced reverse geocoding with multiple providers
  Future<String?> getAddressFromLocation(LocationPoint location) async {
    try {
      print('🔄 Getting address for location: ${location.latitude}, ${location.longitude}');
      
      List<Placemark> placemarks = await placemarkFromCoordinates(
        location.latitude,
        location.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark placemark = placemarks.first;
        
        // Build address string
        List<String> addressParts = [];
        if (placemark.street != null && placemark.street!.isNotEmpty) {
          addressParts.add(placemark.street!);
        }
        if (placemark.locality != null && placemark.locality!.isNotEmpty) {
          addressParts.add(placemark.locality!);
        }
        if (placemark.administrativeArea != null && placemark.administrativeArea!.isNotEmpty) {
          addressParts.add(placemark.administrativeArea!);
        }
        if (placemark.country != null && placemark.country!.isNotEmpty) {
          addressParts.add(placemark.country!);
        }

        final address = addressParts.isNotEmpty ? addressParts.join(', ') : 'Unknown Location';
        print('✅ Address obtained: $address');
        return address;
      }
      
      print('⚠️ No address found for location');
      return 'Unknown Location';
    } catch (e) {
      print('❌ Error getting address: $e');
      return 'Unknown Location';
    }
  }

  // Enhanced location stream with better error handling
  Stream<LocationPoint> getLocationStream({
    double distanceFilter = 20, // Increased to reduce battery usage
    Duration interval = const Duration(seconds: 10), // Increased interval
  }) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.medium, // Reduced accuracy for better performance
        distanceFilter: distanceFilter.toInt(),
      ),
    ).handleError((error) {
      print('❌ Location stream error: $error');
      // Don't throw the error, just log it
    }).map((position) {
      print('📍 Location update: ${position.latitude}, ${position.longitude}');
      return LocationPoint(position.latitude, position.longitude);
    }).timeout(Duration(seconds: 30), onTimeout: (sink) {
      print('⚠️ Location stream timeout - restarting...');
      sink.addError(TimeoutException('Location stream timeout'));
    });
  }

  // Calculate distance between two points in kilometers
  double calculateDistance(LocationPoint point1, LocationPoint point2) {
    return Geolocator.distanceBetween(
      point1.latitude,
      point1.longitude,
      point2.latitude,
      point2.longitude,
    ) / 1000; // Convert to kilometers
  }

  // Check if two points are within a certain distance
  bool isWithinDistance(LocationPoint point1, LocationPoint point2, double maxDistanceKm) {
    final distance = calculateDistance(point1, point2);
    return distance <= maxDistanceKm;
  }

  // Get last known location with fallback
  Future<LocationPoint?> getLastKnownLocation() async {
    try {
      Position? position = await Geolocator.getLastKnownPosition();
      if (position != null) {
        print('✅ Last known location: ${position.latitude}, ${position.longitude}');
        return LocationPoint(position.latitude, position.longitude);
      }
      print('⚠️ No last known location available');
      return null;
    } catch (e) {
      print('❌ Error getting last known location: $e');
      return null;
    }
  }

  // Calculate ETA based on distance and average speed
  Duration calculateETA(double distanceKm, double averageSpeedKmh) {
    if (averageSpeedKmh <= 0) return Duration(minutes: 30); // Default fallback
    
    double hours = distanceKm / averageSpeedKmh;
    int totalMinutes = (hours * 60).round();
    
    return Duration(minutes: totalMinutes.clamp(5, 180)); // Clamp between 5 min and 3 hours
  }

  // Check if location is valid (within reasonable bounds)
  bool isValidLocation(LocationPoint location) {
    return location.latitude >= -90 && 
           location.latitude <= 90 && 
           location.longitude >= -180 && 
           location.longitude <= 180;
  }

  // Get default location (Dhaka, Bangladesh)
  LocationPoint getDefaultLocation() {
    return LocationPoint(23.8103, 90.4125);
  }

  // Check location service status
  Future<Map<String, dynamic>> getLocationStatus() async {
    try {
      final permissionStatus = await Permission.location.status;
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      final lastKnownLocation = await getLastKnownLocation();

      return {
        'permission_granted': permissionStatus.isGranted,
        'service_enabled': serviceEnabled,
        'last_known_location': lastKnownLocation != null,
        'can_get_location': permissionStatus.isGranted && serviceEnabled,
      };
    } catch (e) {
      print('Error getting location status: $e');
      return {
        'permission_granted': false,
        'service_enabled': false,
        'last_known_location': false,
        'can_get_location': false,
      };
    }
  }

  // In LocationService - Add this method for better location handling
Future<LocationPoint?> getCurrentLocationWithFallback() async {
  try {
    final status = await getLocationStatus();
    
    if (!status['can_get_location']) {
      print('⚠️ Location services not available, using default location');
      return getDefaultLocation();
    }
    
    final location = await getCurrentLocation();
    
    if (location == null) {
      print('⚠️ Current location is null, using default location');
      return getDefaultLocation();
    }
    
    // Validate location coordinates (basic sanity check)
    if (location.latitude == 0.0 && location.longitude == 0.0) {
      print('⚠️ Invalid location coordinates (0,0), using default location');
      return getDefaultLocation();
    }
    
    return location;
  } catch (e) {
    print('❌ Error getting current location: $e');
    return getDefaultLocation();
  }
}
}