import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:ride_sharings/models/location_model.dart';
import 'package:ride_sharings/models/ride_model.dart';
import 'package:ride_sharings/models/user_model.dart';
import 'package:ride_sharings/screens/driver_screen.dart/driver_earning_screen.dart';
import 'package:ride_sharings/screens/driver_screen.dart/driver_notification_screen.dart';
import 'package:ride_sharings/screens/driver_screen.dart/driver_profile_screen.dart';
import 'package:ride_sharings/screens/driver_screen.dart/driver_trip_screen.dart';
import 'package:ride_sharings/services/auth_service.dart';
import 'package:ride_sharings/services/driver_service.dart';
import 'package:ride_sharings/services/location_service.dart';
import 'package:ride_sharings/services/notication_service.dart';
import 'package:ride_sharings/services/ride_service.dart';
import 'package:ride_sharings/widgets/loading_widget.dart';
import 'package:ride_sharings/widgets/error_widget.dart';

class DriverHomeScreen extends StatefulWidget {
  @override
  _DriverHomeScreenState createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> with WidgetsBindingObserver {
  final DriverService _driverService = DriverService();
  final RideService _rideService = RideService();
  final AuthService _authService = AuthService();
  final LocationService _locationService = LocationService();
  final NotificationService _notificationService = NotificationService();
  
  MaplibreMapController? _mapController;
  UserModel? _currentUser;
  
  // Location states
  LocationPoint? _currentLocation;
  bool _isAvailable = false;
  String _vehicleType = 'bike';
  
  // Ride states
  RideModel? _activeRide;
  List<RideModel> _rideRequests = [];
  
  // Map markers
  Symbol? _currentLocationSymbol;
  Symbol? _pickupSymbol;
  Symbol? _destinationSymbol;
  Line? _routeLine;
  
  // UI states
  bool _isInitializing = true;
  bool _hasLocationError = false;
  int _currentIndex = 0;
  bool _isLoading = false ;

  bool _isMounted = false;
  bool _isAppPaused = false;
  
  // Stream subscriptions
  StreamSubscription<List<RideModel>>? _rideRequestsSubscription;
  StreamSubscription<RideModel?>? _activeRideSubscription;
  StreamSubscription<LocationPoint>? _locationSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _notificationsSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isMounted = true;
    print('🚀 DriverHomeScreen initialized');
    _initializeDriver();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    print('📱 App lifecycle state changed: $state');
    switch (state) {
      case AppLifecycleState.resumed:
        _isAppPaused = false;
        print('🔄 App resumed');
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        _isAppPaused = true;
        print('⏸️ App paused');
        break;
      case AppLifecycleState.detached:
        print('🔚 App detached');
        break;
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  void dispose() {
    print('🔚 DriverHomeScreen disposing...');
    WidgetsBinding.instance.removeObserver(this);
    _isMounted = false;
    
    _rideRequestsSubscription?.cancel();
    _activeRideSubscription?.cancel();
    _locationSubscription?.cancel();
    _notificationsSubscription?.cancel();
    
    super.dispose();
  }

  // Safe state update method
  void _safeSetState(VoidCallback fn) {
    if (_isMounted && !_isAppPaused) {
      try {
        if (mounted) {
          setState(fn);
        }
      } catch (e) {
        print('❌ Error in safeSetState: $e');
      }
    }
  }

 /* Future<void> _initializeDriver() async {
    try {
      print('🚀 Initializing driver...');

      _currentUser = await _authService.getCurrentUser();
      await _notificationService.initialize(currentUserId: _currentUser?.uid);
      
      if (_currentUser == null) {
        print('❌ No current user found');
        return;
      }

      print('👤 Current driver: ${_currentUser!.uid}');

      // Set vehicle type from user data
      if (_currentUser!.vehicleInfo != null) {
        _vehicleType = _currentUser!.vehicleInfo!['type'] ?? 'bike';
      }

      // Cleanup any inconsistent driver states
      await _cleanupDriverState();

      // Save FCM token
      String? fcmToken = await _notificationService.getFCMToken();
      if (fcmToken != null) {
        await _notificationService.saveFCMToken(_currentUser!.uid, fcmToken);
      }
      
      // Get current location
      await _getCurrentLocation();
      
      // Start location tracking
      _startLocationTracking();
      
      // Listen for ride requests
      _rideRequestsSubscription = _rideService.getRideRequestsStream(_vehicleType).listen((requests) {
        if (mounted) {
          _safeSetState(() {
            _rideRequests = requests;
          });
        }
      });
      
      // Listen for active rides
      _activeRideSubscription = _rideService.getDriverActiveRideStream(_currentUser!.uid).listen((ride) {
        if (mounted) {
          _safeSetState(() {
            _activeRide = ride;
          });
          
          if (ride != null) {
            _handleRideUpdate(ride);
          }
        }
      });

      // Listen for notifications
      _notificationsSubscription = _notificationService.getUserNotifications(_currentUser!.uid).listen((notifications) {
        _handleNewNotifications(notifications);
      });

      _safeSetState(() {
        _isInitializing = false;
      });

      print('✅ Driver initialized successfully');

    } catch (e, stackTrace) {
      print('❌ Error initializing driver: $e');
      print('📝 Stack trace: $stackTrace');
      _safeSetState(() {
        _isInitializing = false;
        _hasLocationError = true;
      });
    }
  }   */

  Future<void> _initializeDriver() async {
  try {
    print('🚀 Initializing driver...');

    _currentUser = await _authService.getCurrentUser();
    await _notificationService.initialize(currentUserId: _currentUser?.uid);
    
    if (_currentUser == null) {
      print('❌ No current user found');
      return;
    }

    print('👤 Current driver: ${_currentUser!.uid}');

    // Set vehicle type
    if (_currentUser!.vehicleInfo != null) {
      _vehicleType = _currentUser!.vehicleInfo!['type'] ?? 'bike';
    }

    await _cleanupDriverState();

    // Save FCM token
    String? fcmToken = await _notificationService.getFCMToken();
    if (fcmToken != null) {
      await _notificationService.saveFCMToken(_currentUser!.uid, fcmToken);
    }

    // Get location safely
    final location = await _locationService.getCurrentLocationWithFallback();
    if (location != null) {
      _safeSetState(() {
        _currentLocation = location;
      });
    }

    // Start tracking
    _startLocationTracking();

    // Listen for ride requests
    _rideRequestsSubscription = _rideService
        .getRideRequestsStream(_vehicleType)
        .listen((requests) {
      if (mounted) {
        _safeSetState(() => _rideRequests = requests);
      }
    });

    // Listen for active rides
    _activeRideSubscription = _rideService
        .getDriverActiveRideStream(_currentUser!.uid)
        .listen((ride) {
      if (mounted) {
        _safeSetState(() => _activeRide = ride);
        if (ride != null) _handleRideUpdate(ride);
      }
    });

    // 🔄 Optional: Keep Firestore notification updates
    _notificationsSubscription = _notificationService
        .getUserNotifications(_currentUser!.uid)
        .listen((notifications) {
      _handleNewNotifications(notifications);
    });

    _safeSetState(() => _isInitializing = false);

    print('✅ Driver initialized successfully');

  } catch (e, stackTrace) {
    print('❌ Error initializing driver: $e');
    print('📝 Stack trace: $stackTrace');
    _safeSetState(() {
      _isInitializing = false;
      _hasLocationError = true;
    });
  }
}


  // Cleanup driver state on app start
  Future<void> _cleanupDriverState() async {
    try {
      final driverId = _currentUser!.uid;
      
      // Check if driver has active rides but is marked as available
      final activeRide = await _driverService.getDriverActiveRide(driverId);
      final driverLocation = await _driverService.getDriverLocation(driverId);
      
      if (activeRide != null && driverLocation?.isAvailable == true) {
        // Fix inconsistent state - driver has active ride but is marked as available
        await _driverService.updateDriverStatus(
          driverId: driverId,
          location: driverLocation!.location,
          isAvailable: false,
          vehicleType: _vehicleType,
        );
        print('🔄 Fixed inconsistent driver state - marked as unavailable due to active ride');
      }
    } catch (e) {
      print('❌ Error cleaning up driver state: $e');
    }
  }

  // Handle new notifications
  void _handleNewNotifications(List<Map<String, dynamic>> notifications) {
    final unreadNotifications = notifications.where((n) => n['read'] == false).toList();
    
    for (var notification in unreadNotifications) {
      final type = notification['type'] ?? 'general';
      
      // Properly handle the data field type conversion
      Map<String, dynamic> data = {};
      
      if (notification['data'] != null) {
        if (notification['data'] is Map<String, dynamic>) {
          data = notification['data'] as Map<String, dynamic>;
        } else if (notification['data'] is Map<dynamic, dynamic>) {
          // Convert Map<dynamic, dynamic> to Map<String, dynamic>
          final dynamicData = notification['data'] as Map<dynamic, dynamic>;
          data = dynamicData.map<String, dynamic>((key, value) => MapEntry(key.toString(), value));
        }
      }
      
      print('📱 New notification received - Type: $type, ID: ${notification['id']}');
      print('📊 Notification data: $data');
      
      // Mark as read
      if (notification['id'] != null) {
        _notificationService.markAsRead(notification['id']);
      }
      
      // Handle specific notification types
      switch (type) {
        case 'ride_request':
          _handleRideRequestNotification(data);
          break;
        case 'ride_accepted':
          _handleRideAcceptedNotification(data);
          break;
        case 'ride_cancelled':
          _handleRideCancelledNotification(data);
          break;
        case 'ride_started':
          _handleRideStartedNotification(data);
          break;
        case 'ride_completed':
          _handleRideCompletedNotification(data);
          break;
        case 'driver_arrived':
          _handleDriverArrivedNotification(data);
          break;
        case 'payment_success':
          _handlePaymentSuccessNotification(data);
          break;
        case 'payment_failed':
          _handlePaymentFailedNotification(data);
          break;
      }
    }
  }

/*  void _handleRideRequestNotification(Map<String, dynamic> data) {
    final rideId = data['rideId'];
    final vehicleType = data['vehicleType'];
    final fare = data['fare'];
    
    print('🚗 Ride request notification - Ride ID: $rideId');
    
    // Refresh ride requests to get the new request
    if (mounted) {
      _refreshRideRequests();
    }
  }   */

// In DriverHomeScreen - Update ride request handling
void _handleRideRequestNotification(Map<String, dynamic> data) {
  final rideId = data['rideId'];
  final vehicleType = data['vehicleType'];
  final fare = data['fare'];
  final pickupName = data['pickupName'];
  final userName = data['userName'];
  
  print('🚗 Ride request notification - Ride ID: $rideId');
  
  // Show notification to driver
  _showRideRequestAlert(data);
  
  // Refresh ride requests to get the new request
  if (mounted) {
    _refreshRideRequests();
  }
}

void _showRideRequestAlert(Map<String, dynamic> data) {
  final rideId = data['rideId'];
  final vehicleType = data['vehicleType'];
  final fare = data['fare'];
  final pickupName = data['pickupName'];
  final userName = data['userName'];
  final distance = data['distance'];
  
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.notifications_active, color: Colors.orange),
          SizedBox(width: 10),
          Text('New Ride Request!'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Passenger: $userName', style: TextStyle(fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('Pickup: $pickupName'),
          SizedBox(height: 4),
          Text('Vehicle: ${vehicleType.toUpperCase()}'),
          SizedBox(height: 4),
          Text('Distance: ${distance ?? 'N/A'} km'),
          SizedBox(height: 8),
          Text('Fare: ${fare.toString()} Taka', 
               style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
          SizedBox(height: 12),
          Text('Do you want to accept this ride?'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            _rejectRideRequest(data);
          },
          child: Text('Reject', style: TextStyle(color: Colors.red)),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
            _acceptRideFromNotification(data);
          },
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          child: Text('Accept'),
        ),
      ],
    ),
  );
}

void _acceptRideFromNotification(Map<String, dynamic> data) async {
  if (_currentUser == null) return;
  
  try {
    final rideId = data['rideId'];
    
    // Get the full ride details
    final ride = await _rideService.getRide(rideId);
    if (ride == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ride no longer available')),
      );
      return;
    }
    
    await _rideService.assignDriverToRide(rideId, _currentUser!.uid);
    
    // Stop listening to other ride requests
    _rideRequestsSubscription?.cancel();
    
    // Update local state
    _safeSetState(() {
      _isAvailable = false;
      _activeRide = ride;
    });
    
    // Send notification to user
    await _notificationService.sendRideAcceptedNotification(
      ride.rideId, 
      ride.userId, 
      _currentUser?.name ?? 'Driver'
    );
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Ride accepted! Navigating to pickup...')),
    );
    
    // Draw route to pickup and add markers
    _drawRouteToPickup(ride);
    
  } catch (e) {
    print('Error accepting ride from notification: $e');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error accepting ride: $e')),
    );
  }
}

void _rejectRideRequest(Map<String, dynamic> data) {
  final rideId = data['rideId'];
  print('❌ Ride rejected: $rideId');
  
  // Remove from local list if it exists
  if (mounted) {
    _safeSetState(() {
      _rideRequests.removeWhere((r) => r.rideId == rideId);
    });
  }
  
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Ride rejected')),
  );
}

  void _handleRideAcceptedNotification(Map<String, dynamic> data) {
    final rideId = data['rideId'];
    final driverName = data['driverName'];
    
    print('✅ Ride accepted notification - Ride ID: $rideId by $driverName');
    
    // Show success message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ride accepted successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _handleRideStartedNotification(Map<String, dynamic> data) {
    final rideId = data['rideId'];
    final driverName = data['driverName'];
    print('🚀 Ride started notification - Ride ID: $rideId, Driver: $driverName');
    
    // Show notification to driver
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ride started! Safe driving!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _handleRideCompletedNotification(Map<String, dynamic> data) {
    final rideId = data['rideId'];
    final fare = data['fare'];
    final driverName = data['driverName'];
    print('✅ Ride completed notification - Ride ID: $rideId, Fare: $fare, Driver: $driverName');
    
    // Show completion message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ride completed! Fare: $fare Taka'),
        backgroundColor: Colors.green,
      ),
    );
    
    // Clear active ride and go back to available state
    if (mounted) {
      _safeSetState(() {
        _activeRide = null;
        _isAvailable = true;
      });
    }
  }

  void _handleDriverArrivedNotification(Map<String, dynamic> data) {
    final rideId = data['rideId'];
    final driverName = data['driverName'];
    print('🚗 Driver arrived notification - Ride ID: $rideId, Driver: $driverName');
    
    // Show arrival message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Driver $driverName has arrived!'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  void _handlePaymentSuccessNotification(Map<String, dynamic> data) {
    final rideId = data['rideId'];
    final amount = data['amount'];
    print('💰 Payment success notification - Ride ID: $rideId, Amount: $amount');
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment of $amount Taka received successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _handlePaymentFailedNotification(Map<String, dynamic> data) {
    final rideId = data['rideId'];
    final reason = data['reason'];
    print('❌ Payment failed notification - Ride ID: $rideId, Reason: $reason');
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment failed: $reason'),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _handleRideCancelledNotification(Map<String, dynamic> data) {
    final rideId = data['rideId'];
    final cancelledBy = data['cancelledBy'];
    
    print('❌ Ride cancelled notification - Ride ID: $rideId by $cancelledBy');
    
    // Show cancellation message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ride cancelled by $cancelledBy'),
        backgroundColor: Colors.red,
      ),
    );
    
    // Refresh ride status
    if (mounted) {
      _safeSetState(() {
        _activeRide = null;
        _isAvailable = true;
      });
    }
  }

  Future<void> _refreshRideRequests() async {
    try {
      final requests = await _rideService.getAvailableRides(_vehicleType);
      if (mounted) {
        _safeSetState(() {
          _rideRequests = requests;
        });
      }
    } catch (e) {
      print('Error refreshing ride requests: $e');
    }
  }

/*  Future<void> _getCurrentLocation() async {
    try {
      _safeSetState(() {
        _isLoading = true;
        _hasLocationError = false;
      });

      print('📍 Starting location acquisition...');
      
      final location = await _locationService.getCurrentLocation();
      
      if (location != null && _isMounted) {
        print('✅ Location acquired successfully: $location');
        _safeSetState(() {
          _currentLocation = location;
        });

        // Update map
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(location.toMapLibreLatLng(), 15),
        );

        _addCurrentLocationMarker();
        
      } else {
        print('❌ Location acquisition failed, using default location');
        _safeSetState(() {
          _hasLocationError = true;
        });
        _setDefaultLocation();
      }
    } catch (e) {
      print('❌ Error in location acquisition: $e');
      _safeSetState(() {
        _hasLocationError = true;
      });
      _setDefaultLocation();
    } finally {
      if (_isMounted) {
        _safeSetState(() {
          _isLoading = false;
        });
      }
    }
  }   */
Future<void> _getCurrentLocation() async {
  try {
    _safeSetState(() {
      _isLoading = true;
      _hasLocationError = false;
    });

    print('📍 Starting location acquisition...');
    
    final location = await _locationService.getCurrentLocation();
    
    if (location != null && _isMounted) {
      print('✅ Location acquired successfully: $location');
      _safeSetState(() {
        _currentLocation = location;
      });

      // Update driver status if available
      if (_isAvailable && _currentUser != null) {
        await _driverService.updateDriverStatus(
          driverId: _currentUser!.uid,
          location: location,
          isAvailable: true,
          vehicleType: _vehicleType,
        );
      }

      // Update map
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(location.toMapLibreLatLng(), 15),
      );

      _addCurrentLocationMarker();
      
    } else {
      print('❌ Location acquisition failed, using default location');
      _safeSetState(() {
        _hasLocationError = true;
      });
      _setDefaultLocation();
    }
  } catch (e) {
    print('❌ Error in location acquisition: $e');
    _safeSetState(() {
      _hasLocationError = true;
    });
    _setDefaultLocation();
  } finally {
    if (_isMounted) {
      _safeSetState(() {
        _isLoading = false;
      });
    }
  }
}


/*  void _setDefaultLocation() {
    if (!_isMounted) return;
    
    print('🔄 Setting default location (Dhaka)');
    final defaultLocation = _locationService.getDefaultLocation();
    
    _safeSetState(() {
      _currentLocation = defaultLocation;
    });

    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(defaultLocation.toMapLibreLatLng(), 12),
    );
    _addCurrentLocationMarker();
  }   */

void _setDefaultLocation() {
  if (!_isMounted) return;
  
  print('🔄 Setting default location (Dhaka)');
  final defaultLocation = _locationService.getDefaultLocation();
  
  _safeSetState(() {
    _currentLocation = defaultLocation;
  });

  // Update driver status with default location
  if (_isAvailable && _currentUser != null) {
    _driverService.updateDriverStatus(
      driverId: _currentUser!.uid,
      location: defaultLocation,
      isAvailable: true,
      vehicleType: _vehicleType,
    );
  }

  _mapController?.animateCamera(
    CameraUpdate.newLatLngZoom(defaultLocation.toMapLibreLatLng(), 12),
  );
  _addCurrentLocationMarker();
}


  void _startLocationTracking() {
    print('🔄 Starting location tracking...');
    
    _locationSubscription = _locationService.getLocationStream().listen((location) {
      if (mounted) {
        _safeSetState(() {
          _currentLocation = location;
        });
        _updateCurrentLocationMarker();
        
        // Update driver status if available
        if (_isAvailable && _currentUser != null) {
          _driverService.updateDriverStatus(
            driverId: _currentUser!.uid,
            location: location,
            isAvailable: _isAvailable,
            vehicleType: _vehicleType,
          );
        }
        print('📍 Location updated: $location');
      }
    }, onError: (error) {
      print('❌ Location tracking error: $error');
    });
  }

  // MARKER MANAGEMENT
  Future<Uint8List> _createDriverMarker(Color color) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(40, 40);
    
    final paint = Paint()..color = color;
    
    // Draw car icon
    canvas.drawCircle(Offset(size.width/2, size.height/2), 18, paint);
    
    // Draw car body
    final carPaint = Paint()..color = Colors.white;
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(size.width/2, size.height/2),
        width: 20,
        height: 12,
      ),
      carPaint,
    );
    
    // Draw wheels
    final wheelPaint = Paint()..color = Colors.black;
    canvas.drawCircle(Offset(size.width/2 - 8, size.height/2 + 6), 3, wheelPaint);
    canvas.drawCircle(Offset(size.width/2 + 8, size.height/2 + 6), 3, wheelPaint);
    
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  Future<Uint8List> _createColoredMarker(String text, Color color) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(30, 40);
    
    final paint = Paint()..color = color;
    final shadowPaint = Paint()..color = Colors.black.withOpacity(0.3);
    
    canvas.drawCircle(Offset(size.width/2, size.height/2 + 2), 15, shadowPaint);
    canvas.drawCircle(Offset(size.width/2, size.height/2), 15, paint);
    
    final path = Path()
      ..moveTo(size.width/2 - 8, size.height/2 + 10)
      ..lineTo(size.width/2 + 8, size.height/2 + 10)
      ..lineTo(size.width/2, size.height - 5)
      ..close();
    canvas.drawPath(path, paint);
    
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        (size.width - textPainter.width) / 2,
        (size.height/2 - textPainter.height) / 2,
      ),
    );
    
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  Future<void> _loadCustomMarkers() async {
    try {
      final driverBytes = await _createDriverMarker(Colors.blue);
      final pickupBytes = await _createColoredMarker('P', Colors.green);
      final destinationBytes = await _createColoredMarker('D', Colors.red);
      
      _mapController?.addImage('driver-marker', driverBytes);
      _mapController?.addImage('pickup-marker', pickupBytes);
      _mapController?.addImage('destination-marker', destinationBytes);
    } catch (e) {
      print('Error loading markers: $e');
    }
  }

  void _addCurrentLocationMarker() {
    if (_currentLocation == null || _mapController == null) return;
    
    if (_currentLocationSymbol != null) {
      _mapController?.removeSymbol(_currentLocationSymbol!);
    }
    
    _mapController?.addSymbol(
      SymbolOptions(
        geometry: _currentLocation!.toMapLibreLatLng(),
        iconImage: 'driver-marker',
        iconSize: 1.0,
        iconAnchor: 'center',
      ),
    ).then((symbol) {
      _currentLocationSymbol = symbol;
    });
  }

  void _updateCurrentLocationMarker() {
    if (_currentLocation == null || _mapController == null) return;
    
    if (_currentLocationSymbol != null) {
      _mapController?.updateSymbol(
        _currentLocationSymbol!,
        SymbolOptions(
          geometry: _currentLocation!.toMapLibreLatLng(),
        ),
      );
    } else {
      _addCurrentLocationMarker();
    }
  }

  void _addPickupMarker(LocationPoint location) {
    if (_mapController == null) return;
    
    if (_pickupSymbol != null) {
      _mapController?.removeSymbol(_pickupSymbol!);
    }
    
    _mapController?.addSymbol(
      SymbolOptions(
        geometry: location.toMapLibreLatLng(),
        iconImage: 'pickup-marker',
        iconSize: 1.2,
        iconAnchor: 'bottom',
      ),
    ).then((symbol) {
      _pickupSymbol = symbol;
    });
  }

  void _addDestinationMarker(LocationPoint location) {
    if (_mapController == null) return;
    
    if (_destinationSymbol != null) {
      _mapController?.removeSymbol(_destinationSymbol!);
    }
    
    _mapController?.addSymbol(
      SymbolOptions(
        geometry: location.toMapLibreLatLng(),
        iconImage: 'destination-marker',
        iconSize: 1.2,
        iconAnchor: 'bottom',
      ),
    ).then((symbol) {
      _destinationSymbol = symbol;
    });
  }

  // DRIVER AVAILABILITY MANAGEMENT
  Future<void> _toggleAvailability() async {
    if (_currentUser == null) return;
    
    try {
      // Check if driver has active ride
      final activeRide = await _driverService.getDriverActiveRide(_currentUser!.uid);
      
      if (activeRide != null && _isAvailable) {
        // Driver has active ride but trying to go online - show warning
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('You have an active ride. Complete it first.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      
      _safeSetState(() {
        _isAvailable = !_isAvailable;
      });
      
      if (_isAvailable && _currentLocation != null) {
        await _driverService.updateDriverStatus(
          driverId: _currentUser!.uid,
          location: _currentLocation!,
          isAvailable: true,
          vehicleType: _vehicleType,
        );
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('You are now online and available for rides')),
        );
      } else {
        await _driverService.removeDriverAvailability(_currentUser!.uid);
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('You are now offline')),
        );
      }
    } catch (e) {
      print('Error toggling availability: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update availability. Please try again.')),
      );
      // Revert the state change
      _safeSetState(() {
        _isAvailable = !_isAvailable;
      });
    }
  }

  // RIDE MANAGEMENT
  void _acceptRide(RideModel ride) async {
    if (_currentUser == null) return;
    
    try {
      await _rideService.assignDriverToRide(ride.rideId, _currentUser!.uid);
      
      // Stop listening to other ride requests
      _rideRequestsSubscription?.cancel();
      
      // Update local state
      _safeSetState(() {
        _isAvailable = false;
      });
      
      // Send notification to user
      await _notificationService.sendRideAcceptedNotification(
        ride.rideId, 
        ride.userId, 
        _currentUser?.name ?? 'Driver'
      );
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ride accepted! Navigating to pickup...')),
      );
      
      // Draw route to pickup and add markers
      _drawRouteToPickup(ride);
      
    } catch (e) {
      print('Error accepting ride: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error accepting ride: $e')),
      );
    }
  }

  void _drawRouteToPickup(RideModel ride) {
    if (_currentLocation == null) return;
    
    // Add pickup and destination markers
    _addPickupMarker(ride.pickupLocation);
    _addDestinationMarker(ride.destinationLocation);
    
    // Move camera to show both locations
    _mapController?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            _currentLocation!.latitude < ride.pickupLocation.latitude 
                ? _currentLocation!.latitude 
                : ride.pickupLocation.latitude,
            _currentLocation!.longitude < ride.pickupLocation.longitude 
                ? _currentLocation!.longitude 
                : ride.pickupLocation.longitude,
          ),
          northeast: LatLng(
            _currentLocation!.latitude > ride.pickupLocation.latitude 
                ? _currentLocation!.latitude 
                : ride.pickupLocation.latitude,
            _currentLocation!.longitude > ride.pickupLocation.longitude 
                ? _currentLocation!.longitude 
                : ride.pickupLocation.longitude,
          ),
        ),
      ),
    );
  }

  void _startRide(RideModel ride) async {
    try {
      await _rideService.updateRideStatus(ride.rideId, 'ongoing');
      await _notificationService.sendRideStartedNotification(ride.rideId, ride.userId, _currentUser?.name ?? 'Driver');
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ride started! Safe driving!')),
      );
    } catch (e) {
      print('Error starting ride: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error starting ride: $e')),
      );
    }
  }

  void _completeRide(RideModel ride) async {
    try {
      await _rideService.updateRideStatus(ride.rideId, 'completed');
      await _notificationService.sendRideCompletedNotification(ride.rideId, ride.userId, ride.fare, _currentUser?.name ?? 'Driver');
      
      // Clear markers and route
      _clearMarkers();
      
      // Go back to available state
      if (mounted) {
        _safeSetState(() {
          _isAvailable = true;
          _activeRide = null;
        });
      }
      
      // Resume listening to ride requests
      _rideRequestsSubscription = _rideService.getRideRequestsStream(_vehicleType).listen((requests) {
        if (mounted) {
          _safeSetState(() {
            _rideRequests = requests;
          });
        }
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ride completed successfully!')),
      );
    } catch (e) {
      print('Error completing ride: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error completing ride: $e')),
      );
    }
  }

  void _cancelRide(RideModel ride) async {
    try {
      await _rideService.cancelRide(_activeRide!.rideId, cancelledBy: 'driver');
      await _notificationService.sendRideCancelledNotification(
        ride.rideId, 
        ride.userId, 
        'driver',
        _currentUser?.name ?? 'Driver'
      );
      
      if (mounted) {
        _safeSetState(() {
          _isAvailable = true;
          _activeRide = null;
        });
      }
      
      // Resume listening to ride requests
      _rideRequestsSubscription = _rideService.getRideRequestsStream(_vehicleType).listen((requests) {
        if (mounted) {
          _safeSetState(() {
            _rideRequests = requests;
          });
        }
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ride cancelled')),
      );
    } catch (e) {
      print('Error cancelling ride: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error cancelling ride: $e')),
      );
    }
  }

  void _clearMarkers() {
    if (_pickupSymbol != null) {
      _mapController?.removeSymbol(_pickupSymbol!);
      _pickupSymbol = null;
    }
    if (_destinationSymbol != null) {
      _mapController?.removeSymbol(_destinationSymbol!);
      _destinationSymbol = null;
    }
    if (_routeLine != null) {
      _mapController?.removeLine(_routeLine!);
      _routeLine = null;
    }
  }

  void _handleRideUpdate(RideModel ride) {
    switch (ride.status) {
      case 'accepted':
        _showRideAcceptedDialog(ride);
        break;
      case 'ongoing':
        _startRideNavigation(ride);
        break;
      case 'completed':
        _showRideCompletedDialog(ride);
        break;
      case 'cancelled':
        _showRideCancelledDialog();
        break;
    }
  }

  void _showRideAcceptedDialog(RideModel ride) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text('Ride Accepted Successfully!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 50),
            SizedBox(height: 20),
            FutureBuilder<UserModel?>(
              future: _rideService.getUserDetails(ride.userId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return CircularProgressIndicator();
                }
                return Text('Passenger: ${snapshot.data?.name ?? 'User'}',
                     style: TextStyle(fontWeight: FontWeight.bold));
              },
            ),
            SizedBox(height: 10),
            Text('Pickup: ${ride.pickupName}'),
            SizedBox(height: 5),
            Text('Destination: ${ride.destinationName}'),
            SizedBox(height: 10),
            Text('Fare: ${ride.fare.toStringAsFixed(2)} Taka',
                 style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
            SizedBox(height: 20),
            LinearProgressIndicator(),
            SizedBox(height: 10),
            Text('Navigate to pickup location...'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _startRide(ride);
            },
            child: Text('Start Ride', style: TextStyle(color: Colors.green)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _cancelRide(ride);
            },
            child: Text('Cancel Ride', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _startRideNavigation(RideModel ride) {
    _safeSetState(() {
      // Update UI for ongoing ride
    });
  }

  void _showRideCompletedDialog(RideModel ride) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ride Completed!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.celebration, color: Colors.green, size: 50),
            SizedBox(height: 20),
            Text('Great job! Ride completed successfully.'),
            SizedBox(height: 10),
            Text('Earned: ${ride.fare.toStringAsFixed(2)} Taka',
                 style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green)),
            SizedBox(height: 10),
            Text('Thank you for providing a safe ride!'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showRideCancelledDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ride Cancelled'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cancel, color: Colors.red, size: 50),
            SizedBox(height: 20),
            Text('The ride has been cancelled.'),
            SizedBox(height: 10),
            Text('You are now available for new ride requests.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  // UI COMPONENTS
  Widget _buildRideRequestNotification(RideModel ride) {
    return Container(
      margin: EdgeInsets.all(16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.notifications_active, color: Colors.orange),
              SizedBox(width: 10),
              Text(
                'New Ride Request!',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          SizedBox(height: 15),
          _buildRideDetailRow(Icons.person, 'Passenger', 'User ID: ${ride.userId}'),
          _buildRideDetailRow(Icons.location_on, 'Pickup', ride.pickupName),
          _buildRideDetailRow(Icons.flag, 'Destination', ride.destinationName),
          _buildRideDetailRow(Icons.social_distance, 'Distance', '${ride.distance.toStringAsFixed(1)} km'),
          _buildRideDetailRow(Icons.attach_money, 'Fare', '${ride.fare.toStringAsFixed(2)} Taka'),
          SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _rejectRide(ride),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: BorderSide(color: Colors.red),
                  ),
                  child: Text('Reject'),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _acceptRide(ride),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _rejectRide(RideModel ride) {
    if (mounted) {
      _safeSetState(() {
        _rideRequests.removeWhere((r) => r.rideId == ride.rideId);
      });
    }
  }

  Widget _buildRideDetailRow(IconData icon, String title, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey),
          SizedBox(width: 8),
          Text('$title: ', style: TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  Widget _buildActiveRidePanel(RideModel ride) {
    return Container(
      margin: EdgeInsets.all(16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ride.status == 'accepted' ? Icons.timer : Icons.directions_car,
                color: Colors.blue,
              ),
              SizedBox(width: 10),
              Text(
                'Active Ride - ${ride.status.toUpperCase()}',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          SizedBox(height: 15),
          _buildRideDetailRow(Icons.person, 'Passenger', 'User ID: ${ride.userId}'),
          _buildRideDetailRow(Icons.location_on, 'Pickup', ride.pickupName),
          _buildRideDetailRow(Icons.flag, 'Destination', ride.destinationName),
          _buildRideDetailRow(Icons.attach_money, 'Fare', '${ride.fare.toStringAsFixed(2)} Taka'),
          SizedBox(height: 15),
          if (ride.status == 'accepted')
            ElevatedButton(
              onPressed: () => _startRide(ride),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                minimumSize: Size(double.infinity, 50),
              ),
              child: Text('Start Ride'),
            ),
          if (ride.status == 'ongoing')
            ElevatedButton(
              onPressed: () => _completeRide(ride),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                minimumSize: Size(double.infinity, 50),
              ),
              child: Text('Complete Ride'),
            ),
          if (ride.status != 'completed')
            TextButton(
              onPressed: () => _cancelRide(ride),
              child: Text('Cancel Ride', style: TextStyle(color: Colors.red)),
            ),
        ],
      ),
    );
  }

  Widget _buildDriverStatusPanel() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _isAvailable ? Icons.circle : Icons.circle_outlined,
                    color: _isAvailable ? Colors.green : Colors.red,
                    size: 12,
                  ),
                  SizedBox(width: 8),
                  Text(
                    _isAvailable ? 'ONLINE' : 'OFFLINE',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _isAvailable ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4),
              Text('Vehicle: ${_vehicleType.toUpperCase()}'),
              if (_currentLocation != null)
                Text(
                  'Location: ${_currentLocation!.latitude.toStringAsFixed(4)}, ${_currentLocation!.longitude.toStringAsFixed(4)}',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
            ],
          ),
          if (_activeRide != null)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.blue),
              ),
              child: Text(
                'ACTIVE RIDE',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.blue,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // SCREEN BUILDERS
  Widget _buildDriveScreen() {
    if (_isInitializing) {
      return CustomLoadingWidget(message: 'Initializing Driver App...');
    }

    if (_hasLocationError) {
      return CustomErrorWidget(
        message: 'Unable to get your location. Please check permissions.',
        onRetry: _getCurrentLocation,
        icon: Icons.location_off,
      );
    }

    return Stack(
      children: [
        // Map
        MaplibreMap(
          initialCameraPosition: CameraPosition(
            target: _currentLocation != null 
                ? LatLng(_currentLocation!.latitude, _currentLocation!.longitude)
                : LatLng(23.8103, 90.4125),
            zoom: 15,
          ),
          onMapCreated: (controller) {
            _mapController = controller;
            _loadCustomMarkers().then((_) {
              if (_currentLocation != null) {
                _addCurrentLocationMarker();
              }
            });
          },
          styleString: '''
          {
            "version": 8,
            "sources": {
              "osm-tiles": {
                "type": "raster",
                "tiles": ["https://tile.openstreetmap.org/{z}/{x}/{y}.png"],
                "tileSize": 256
              }
            },
            "layers": [
              {
                "id": "osm-tiles",
                "type": "raster",
                "source": "osm-tiles",
                "minzoom": 0,
                "maxzoom": 22
              }
            ]
          }
          ''',
        ),

        // Availability toggle FAB
        Positioned(
          top: 50,
          right: 20,
          child: FloatingActionButton(
            onPressed: _toggleAvailability,
            backgroundColor: _isAvailable ? Colors.green : Colors.red,
            child: Icon(
              _isAvailable ? Icons.directions_car : Icons.directions_car_outlined,
              color: Colors.white,
            ),
            tooltip: _isAvailable ? 'Go Offline' : 'Go Online',
          ),
        ),

        // Ride requests
        if (_rideRequests.isNotEmpty && _activeRide == null)
          Positioned(
            top: 120,
            left: 20,
            right: 20,
            child: _buildRideRequestNotification(_rideRequests.first),
          ),

        // Active ride panel
        if (_activeRide != null)
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: _buildActiveRidePanel(_activeRide!),
          ),

        // Driver status panel
        Positioned(
          bottom: 80,
          left: 20,
          right: 20,
          child: _buildDriverStatusPanel(),
        ),
      ],
    );
  }

  Widget _buildTripsScreen() {
    return DriverTripsScreen(driverId: _currentUser?.uid ?? '');
  }

  Widget _buildEarningsScreen() {
    return DriverEarningsScreen(driverId: _currentUser?.uid ?? '');
  }

  Widget _buildNotificationsScreen() {
    return DriverNotificationsScreen();
  }

  Widget _buildProfileScreen() {
    return DriverProfileScreen(user: _currentUser);
  }

  Widget _buildCurrentScreen() {
    switch (_currentIndex) {
      case 0:
        return _buildDriveScreen();
      case 1:
        return _buildTripsScreen();
      case 2:
        return _buildEarningsScreen();
      case 3:
        return _buildNotificationsScreen();
      case 4:
        return _buildProfileScreen();
      default:
        return _buildDriveScreen();
    }
  }

  Widget _buildBottomNavigationBar() {
    return BottomNavigationBar(
      currentIndex: _currentIndex,
      onTap: (index) {
        _safeSetState(() {
          _currentIndex = index;
        });
      },
      type: BottomNavigationBarType.fixed,
      selectedItemColor: Colors.black,
      unselectedItemColor: Colors.grey,
      showSelectedLabels: true,
      showUnselectedLabels: true,
      items: [
        BottomNavigationBarItem(
          icon: Icon(Icons.directions_car),
          label: 'Drive',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.history),
          label: 'Trips',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.bar_chart),
          label: 'Earnings',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.notifications),
          label: 'Notifications',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person),
          label: 'Profile',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildCurrentScreen(),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }
}