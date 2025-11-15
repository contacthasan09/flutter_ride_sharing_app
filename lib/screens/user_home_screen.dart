import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:ride_sharings/models/driver_location_model.dart';
import 'package:ride_sharings/models/location_model.dart';
import 'package:ride_sharings/models/ride_model.dart';
import 'package:ride_sharings/models/user_model.dart';
import 'package:ride_sharings/screens/users/notifications_screen.dart';
import 'package:ride_sharings/screens/users/profile_screen.dart';
import 'package:ride_sharings/screens/users/trips_screen.dart';
import 'package:ride_sharings/services/auth_service.dart';
import 'package:ride_sharings/services/location_service.dart';
import 'package:ride_sharings/services/notication_service.dart';
import 'package:ride_sharings/services/pricing_service.dart';
import 'package:ride_sharings/services/ride_service.dart';
import 'package:ride_sharings/widgets/location_search_dialog.dart';
import 'package:ride_sharings/widgets/ride_details_dialog.dart';
import 'package:ride_sharings/widgets/driver_arrival_dialog.dart';
import 'package:ride_sharings/widgets/loading_widget.dart';
import 'package:ride_sharings/widgets/error_widget.dart';
import 'package:ride_sharings/widgets/fare_breakdown_dialog.dart';
import 'package:ride_sharings/widgets/ride_tracking_dialog.dart';
import 'package:ride_sharings/widgets/cancel_ride_dialog.dart';

class UserHomeScreen extends StatefulWidget {
  @override
  _UserHomeScreenState createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> with WidgetsBindingObserver {
  final RideService _rideService = RideService();
  final AuthService _authService = AuthService();
  final LocationService _locationService = LocationService();
  final NotificationService _notificationService = NotificationService();
  
  MaplibreMapController? _mapController;
  UserModel? _currentUser;
  
  // Location and ride states
  LocationPoint? _currentLocation;
  LocationPoint? _pickupLocation;
  LocationPoint? _destinationLocation;
  String _pickupName = 'Current Location';
  String _destinationName = 'Where to?';
  String _distance = '';
  String _duration = '';
  
  // Ride states
  String _selectedVehicleType = 'bike';
  double _fare = 0.0;
  bool _isRequestingRide = false;
  bool _isCalculatingFare = false;
  RideModel? _activeRide;
  List<DriverLocationModel> _nearbyDrivers = [];
  List<DriverLocationModel> _availableDrivers = [];
  
  // Enhanced pricing
  FareCalculation? _fareCalculation;
  FareEstimate? _fareEstimate;
  
  // Map markers
  Symbol? _pickupSymbol;
  Symbol? _destinationSymbol;
  Symbol? _currentLocationSymbol;
  Map<String, Symbol> _driverSymbols = {};
  Line? _routeLine;
  Line? _driverRouteLine;
  
  // UI states
  bool _isLoading = true;
  bool _hasLocationError = false;
  int _currentIndex = 0;
  
  // Stream subscriptions
  StreamSubscription<RideModel?>? _rideSubscription;
  StreamSubscription<List<DriverLocationModel>>? _driversSubscription;
  StreamSubscription<LocationPoint>? _locationSubscription;
  StreamSubscription<RideModel>? _activeRideSubscription;
  Timer? _driverUpdateTimer;

  // Recent searches
  List<Map<String, dynamic>> _recentSearches = [];

  // State management
  bool _isMounted = false;
  bool _isAppPaused = false;

  // Map state management
  bool _mapInitialized = false;
  bool _mapError = false;
  bool _isControllerDisposed = false;
  bool _isMapReady = false;

  // Operation queue for deferred map operations
  final List<Function()> _pendingMapOperations = [];

  // Driver tracking
  Timer? _driverTrackingTimer;
  LocationPoint? _lastDriverLocation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isMounted = true;
    print('🚀 UserHomeScreen initialized');
    _initializeApp();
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

/*  @override
  void dispose() {
    print('🔚 UserHomeScreen disposing...');
    WidgetsBinding.instance.removeObserver(this);
    _isMounted = false;
    _isControllerDisposed = true;
    
    // Cancel all subscriptions
    _rideSubscription?.cancel();
    _driversSubscription?.cancel();
    _locationSubscription?.cancel();
    _activeRideSubscription?.cancel();
    _driverUpdateTimer?.cancel();
    _driverTrackingTimer?.cancel();
    
    // Clear pending operations
    _pendingMapOperations.clear();
    
    // Safe controller disposal
    if (_mapController != null) {
      try {
        _mapController?.dispose();
        print('✅ Map controller disposed safely');
      } catch (e) {
        print('⚠️ Error disposing map controller: $e');
      }
    }
    
    super.dispose();
  }   */

// In UserHomeScreen - Fix map controller disposal
@override
void dispose() {
  print('🔚 UserHomeScreen disposing...');
  WidgetsBinding.instance.removeObserver(this);
  _isMounted = false;
  
  // Cancel all subscriptions first
  _rideSubscription?.cancel();
  _driversSubscription?.cancel();
  _locationSubscription?.cancel();
  _activeRideSubscription?.cancel();
  _driverUpdateTimer?.cancel();
  _driverTrackingTimer?.cancel();
  
  // Clear pending operations
  _pendingMapOperations.clear();
  
  // Safe controller disposal with error handling
  if (_mapController != null && !_isControllerDisposed) {
    try {
      _isControllerDisposed = true;
      _mapController?.dispose();
      _mapController = null;
      print('✅ Map controller disposed safely');
    } catch (e) {
      print('⚠️ Error disposing map controller: $e');
      // Continue with disposal even if there's an error
    }
  }
  
  super.dispose();
}

// Add this method to safely check controller state
bool get _isMapControllerValid {
  return _mapController != null && 
         !_isControllerDisposed && 
         _mapInitialized &&
         _isMapReady &&
         mounted;
}


  Future<void> _initializeApp() async {
    try {
      print('🚀 Initializing app...');

      // Get current user first
      _currentUser = await _authService.getCurrentUser();
      
      if (_currentUser == null) {
        print('❌ No current user found');
        _safeSetState(() {
          _isLoading = false;
          _hasLocationError = true;
        });
        return;
      }

      print('👤 Current user: ${_currentUser!.uid}');

      // Initialize notification service with current user ID
      try {
        await _notificationService.initialize(currentUserId: _currentUser!.uid);
        print('✅ Notification service initialized');
      } catch (e) {
        print('⚠️ Notification service init failed: $e');
      }

      // Check location status
      final locationStatus = await _locationService.getLocationStatus();
      print('📍 Location Status: $locationStatus');

      if (!locationStatus['can_get_location']) {
        print('⚠️ Location services not available, using default location');
        _setDefaultLocation();
      } else {
        await _getCurrentLocation();
      }

      // Listen for active rides
      _setupRideSubscriptions();

      // Start location updates
      if (locationStatus['can_get_location']) {
        _startLocationUpdates();
      }

      _safeSetState(() {
        _isLoading = false;
      });

      print('✅ App initialized successfully');

    } catch (e, stackTrace) {
      print('❌ Error initializing app: $e');
      print('📝 Stack trace: $stackTrace');
      _safeSetState(() {
        _isLoading = false;
        _hasLocationError = true;
      });
      _setDefaultLocation();
    }
  }

  void _setupRideSubscriptions() {
    // Listen for active rides
    _rideSubscription = _rideService.getActiveRideStream(_currentUser!.uid).listen((ride) {
      if (_isMounted) {
        _safeSetState(() {
          _activeRide = ride;
        });
        
        if (ride != null) {
          _handleRideUpdate(ride);
        } else {
          // No active ride, clear tracking
          _stopDriverTracking();
          _clearDriverRoute();
        }
      }
    }, onError: (error) {
      print('❌ Error in ride subscription: $error');
    });

    // Listen for nearby drivers - FIXED: Added delay to ensure location is available
    Future.delayed(Duration(seconds: 2), () {
      _startNearbyDriversMonitoring();
    });
  }

  void _startNearbyDriversMonitoring() {
    try {
      final userLocation = _currentLocation ?? _locationService.getDefaultLocation();
      print('📍 Starting nearby drivers monitoring from location: $userLocation');
      
      _driversSubscription = _rideService.getNearbyDrivers(
        userLocation,
        _selectedVehicleType,
        5.0, // 5km radius
      ).listen((drivers) {
        if (_isMounted) {
          _safeSetState(() {
            _nearbyDrivers = drivers;
            _availableDrivers = drivers.where((driver) => driver.isAvailable).toList();
          });
          _updateDriverMarkers();
          print('📍 Found ${_availableDrivers.length} available drivers');
        }
      }, onError: (error) {
        print('❌ Error in drivers subscription: $error');
        // Restart monitoring after delay
        Future.delayed(Duration(seconds: 5), () {
          if (_isMounted) {
            _startNearbyDriversMonitoring();
          }
        });
      });
    } catch (e) {
      print('❌ Error starting nearby drivers monitoring: $e');
      // Retry after delay
      Future.delayed(Duration(seconds: 5), () {
        if (_isMounted) {
          _startNearbyDriversMonitoring();
        }
      });
    }
  }

  void _handleRideUpdate(RideModel ride) {
    print('🔄 Ride update: ${ride.status}');
    
    switch (ride.status) {
      case 'requested':
        _handleRideRequested(ride);
        break;
      case 'accepted':
        _handleRideAccepted(ride);
        break;
      case 'ongoing':
        _handleRideStarted(ride);
        break;
      case 'completed':
        _handleRideCompleted(ride);
        break;
      case 'cancelled':
        _handleRideCancelled(ride);
        break;
    }
  }

  void _handleRideRequested(RideModel ride) {
    print('📞 Ride requested - finding drivers');
    _showFindingDriversDialog();
  }

  void _handleRideAccepted(RideModel ride) {
    print('✅ Ride accepted by driver: ${ride.driverId}');
    _showRideAcceptedDialog(ride);
    _startDriverTracking(ride);
  }

  void _handleRideStarted(RideModel ride) {
    print('🚀 Ride started');
    _showRideStartedDialog(ride);
  }

  void _handleRideCompleted(RideModel ride) {
    print('🏁 Ride completed');
    _showRideCompletedDialog(ride);
    _stopDriverTracking();
    _clearDriverRoute();
  }

  void _handleRideCancelled(RideModel ride) {
    print('❌ Ride cancelled');
    _showRideCancelledDialog(ride);
    _stopDriverTracking();
    _clearDriverRoute();
  }

  void _startDriverTracking(RideModel ride) {
    _stopDriverTracking(); // Clear any existing tracking
    
    _activeRideSubscription = _rideService.getRideStream(ride.rideId).listen((updatedRide) {
      if (updatedRide.driverLocation != null && _isMounted) {
        _updateDriverLocation(updatedRide.driverLocation!);
      }
    });

    // Update driver location every 5 seconds
    _driverTrackingTimer = Timer.periodic(Duration(seconds: 5), (timer) {
      if (_activeRide != null && _activeRide!.driverId != null) {
        _updateDriverRoute();
      }
    });
  }

  void _stopDriverTracking() {
    _activeRideSubscription?.cancel();
    _driverTrackingTimer?.cancel();
    _lastDriverLocation = null;
  }

  void _updateDriverLocation(LocationPoint driverLocation) {
    _lastDriverLocation = driverLocation;
    _updateDriverMarker(driverLocation);
    
    // If we have pickup location, draw route from driver to pickup
    if (_pickupLocation != null) {
      _drawDriverRoute(driverLocation, _pickupLocation!);
    }
  }

  void _updateDriverRoute() async {
    if (_activeRide?.driverId == null || _pickupLocation == null) return;
    
    try {
      // In a real app, you'd get the driver's current location from Firestore
      // For now, we'll simulate movement towards pickup
      if (_lastDriverLocation != null) {
        _drawDriverRoute(_lastDriverLocation!, _pickupLocation!);
      }
    } catch (e) {
      print('❌ Error updating driver route: $e');
    }
  }

  void _drawDriverRoute(LocationPoint from, LocationPoint to) async {
    _executeWhenMapReady(() {
      if (!_isMapControllerValid) return;
      
      try {
        if (_driverRouteLine != null) {
          _mapController?.removeLine(_driverRouteLine!);
        }
        
        // Create a simple straight line for demo
        // In production, use OSRM like the main route
        final routePoints = [from.toMapLibreLatLng(), to.toMapLibreLatLng()];
        
        _mapController?.addLine(
          LineOptions(
            geometry: routePoints,
            lineColor: '#00FF00',
            lineWidth: 4.0,
            lineOpacity: 0.7,
          ),
        ).then((line) {
          if (_isMounted) {
            _driverRouteLine = line;
          }
        });
      } catch (e) {
        print('❌ Error drawing driver route: $e');
      }
    });
  }

  void _clearDriverRoute() {
    _executeWhenMapReady(() {
      if (_driverRouteLine != null) {
        _mapController?.removeLine(_driverRouteLine!);
        _driverRouteLine = null;
      }
    });
  }

  // Safe state update method
  void _safeSetState(VoidCallback fn) {
    if (_isMounted && !_isAppPaused) {
      try {
        setState(fn);
      } catch (e) {
        print('❌ Error in safeSetState: $e');
      }
    }
  }

  // Enhanced map controller validation

  // Queue operations if map isn't ready
  void _executeWhenMapReady(Function() operation) {
    if (_isMapControllerValid) {
      try {
        operation();
      } catch (e) {
        print('❌ Error executing map operation: $e');
      }
    } else {
      print('⏳ Queueing map operation - map not ready yet');
      _pendingMapOperations.add(operation);
    }
  }

  // Process queued operations when map becomes ready
  void _processPendingOperations() {
    if (_pendingMapOperations.isNotEmpty && _isMapControllerValid) {
      print('🔄 Processing ${_pendingMapOperations.length} pending map operations');
      for (final operation in _pendingMapOperations.toList()) {
        try {
          operation();
        } catch (e) {
          print('❌ Error executing pending operation: $e');
        }
      }
      _pendingMapOperations.clear();
    }
  }

  void _startLocationUpdates() {
    print('🔄 Starting location updates...');
    
    _locationSubscription = _locationService.getLocationStream(
      distanceFilter: 50,
      interval: Duration(seconds: 30), // Increased interval to reduce timeouts
    ).listen((location) {
      if (_isMounted) {
        _safeSetState(() {
          _currentLocation = location;
        });
        _updateCurrentLocationMarker();
        print('📍 Location updated: $location');
      }
    }, onError: (error) {
      print('❌ Location update error: $error');
      // Don't restart automatically to avoid loops
    });
  }

 /* Future<void> _getCurrentLocation() async {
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
          _pickupLocation = location;
        });

        // Get address for current location
        final address = await _locationService.getAddressFromLocation(location);
        if (address != null && _isMounted) {
          _safeSetState(() {
            _pickupName = address;
          });
          print('✅ Address obtained: $address');
        }

        // Update map
        _safeAnimateCamera(location.toMapLibreLatLng(), 15);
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

  void _setDefaultLocation() {
    if (!_isMounted) return;
    
    print('🔄 Setting default location (Dhaka)');
    final defaultLocation = _locationService.getDefaultLocation();
    
    _safeSetState(() {
      _currentLocation = defaultLocation;
      _pickupLocation = defaultLocation;
      _pickupName = 'Dhaka, Bangladesh';
    });

    _safeAnimateCamera(defaultLocation.toMapLibreLatLng(), 12);
    _addCurrentLocationMarker();
  }  */

  // Safe map operations
  void _safeAnimateCamera(LatLng target, double zoom) {
    _executeWhenMapReady(() {
      try {
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(target, zoom),
        );
        print('✅ Camera animated to: $target, zoom: $zoom');
      } catch (e) {
        print('❌ Error animating camera: $e');
      }
    });
  }  

Future<void> _getCurrentLocation() async {
  try {
    _safeSetState(() {
      _isLoading = true;
      _hasLocationError = false;
    });

    print('📍 Starting location acquisition...');
    
    // Check location permissions first
    bool hasPermission = await _locationService.checkLocationPermission();
    if (!hasPermission) {
      print('❌ Location permission denied');
      _setDefaultLocation();
      return;
    }

    // Get location with timeout
    final location = await _locationService.getCurrentLocation()
        .timeout(const Duration(seconds: 10));
    
    if (location != null && _isMounted) {
      print('✅ Location acquired successfully: $location');
      
      _safeSetState(() {
        _currentLocation = location;
        _pickupLocation = location;
      });

      // Get address for current location
      try {
        final address = await _locationService.getAddressFromLocation(location);
        if (address != null && _isMounted) {
          _safeSetState(() {
            _pickupName = address;
          });
          print('✅ Address obtained: $address');
        }
      } catch (e) {
        print('⚠️ Error getting address: $e');
        _safeSetState(() {
          _pickupName = 'Current Location';
        });
      }

      // Update map with proper camera animation
      _executeWhenMapReady(() {
        try {
          _mapController?.animateCamera(
            CameraUpdate.newLatLngZoom(location.toMapLibreLatLng(), 15),
          );
          print('✅ Camera animated to current location: ${location.toMapLibreLatLng()}');
        } catch (e) {
          print('❌ Error animating camera to current location: $e');
        }
      });
      
      _addCurrentLocationMarker();
      print('📍 Current location marker added');
      
    } else {
      print('❌ Location acquisition failed or null, using default location');
      _setDefaultLocation();
    }
  } on TimeoutException {
    print('⏰ Location acquisition timeout, using default location');
    _setDefaultLocation();
  } catch (e) {
    print('❌ Error in location acquisition: $e');
    _setDefaultLocation();
  } finally {
    if (_isMounted) {
      _safeSetState(() {
        _isLoading = false;
      });
    }
  }
}

void _setDefaultLocation() {
  if (!_isMounted) return;
  
  print('🔄 Setting default location (Dhaka)');
  final defaultLocation = _locationService.getDefaultLocation();
  
  _safeSetState(() {
    _currentLocation = defaultLocation;
    _pickupLocation = defaultLocation;
    _pickupName = 'Dhaka, Bangladesh';
  });

  _executeWhenMapReady(() {
    try {
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(defaultLocation.toMapLibreLatLng(), 12),
      );
      print('✅ Camera animated to default location: ${defaultLocation.toMapLibreLatLng()}');
    } catch (e) {
      print('❌ Error animating camera to default location: $e');
    }
  });
  
  _addCurrentLocationMarker();
}



  // MARKER MANAGEMENT
  Future<Uint8List> _createColoredMarker(String text, Color color) async {
    try {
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
    } catch (e) {
      print('❌ Error creating marker: $e');
      return _createSimpleMarker(color);
    }
  }

  Future<Uint8List> _createDriverMarker() async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = Size(24, 24);
      
      // Car body
      final carPaint = Paint()..color = Colors.blue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(2, 8, 20, 12),
          Radius.circular(4),
        ),
        carPaint,
      );
      
      // Windows
      final windowPaint = Paint()..color = Colors.blue.shade200;
      canvas.drawRect(Rect.fromLTWH(4, 10, 6, 4), windowPaint);
      canvas.drawRect(Rect.fromLTWH(14, 10, 6, 4), windowPaint);
      
      // Wheels
      final wheelPaint = Paint()..color = Colors.black;
      canvas.drawCircle(Offset(8, 20), 3, wheelPaint);
      canvas.drawCircle(Offset(16, 20), 3, wheelPaint);
      
      final picture = recorder.endRecording();
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData!.buffer.asUint8List();
    } catch (e) {
      print('❌ Error creating driver marker: $e');
      return _createSimpleMarker(Colors.blue);
    }
  }

  Future<Uint8List> _createSimpleMarker(Color color) async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = Size(20, 20);
      
      final paint = Paint()..color = color;
      canvas.drawCircle(Offset(size.width/2, size.height/2), 10, paint);
      
      final picture = recorder.endRecording();
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData!.buffer.asUint8List();
    } catch (e) {
      print('❌ Error creating simple marker: $e');
      return Uint8List.fromList([255, 0, 0, 255]);
    }
  }

  Future<void> _loadCustomMarkers() async {
    if (!_isMapControllerValid) return;
    
    try {
      final currentLocationBytes = await _createColoredMarker('Y', Colors.blue);
      final pickupBytes = await _createColoredMarker('P', Colors.green);
      final destinationBytes = await _createColoredMarker('D', Colors.red);
      final driverBytes = await _createDriverMarker();
      
      await _mapController?.addImage('current-location-marker', currentLocationBytes);
      await _mapController?.addImage('pickup-marker', pickupBytes);
      await _mapController?.addImage('destination-marker', destinationBytes);
      await _mapController?.addImage('driver-marker', driverBytes);
      
      print('✅ Custom markers loaded successfully');
      
      _isMapReady = true;
      _processPendingOperations();
      
    } catch (e) {
      print('❌ Error loading markers: $e');
      _safeSetState(() {
        _mapError = true;
      });
    }
  }

  void _addCurrentLocationMarker() {
    _executeWhenMapReady(() {
      if (_currentLocation == null) return;
      
      try {
        if (_currentLocationSymbol != null) {
          _mapController?.removeSymbol(_currentLocationSymbol!);
        }
        
        _mapController?.addSymbol(
          SymbolOptions(
            geometry: _currentLocation!.toMapLibreLatLng(),
            iconImage: 'current-location-marker',
            iconSize: 1.2,
            iconAnchor: 'bottom',
          ),
        ).then((symbol) {
          if (_isMounted) {
            _currentLocationSymbol = symbol;
          }
        });
      } catch (e) {
        print('❌ Error adding current location marker: $e');
      }
    });
  }

  void _updateCurrentLocationMarker() {
    _executeWhenMapReady(() {
      if (_currentLocation == null) return;
      
      try {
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
      } catch (e) {
        print('❌ Error updating current location marker: $e');
      }
    });
  }

  void _addPickupMarker() {
    _executeWhenMapReady(() {
      if (_pickupLocation == null) return;
      
      try {
        if (_pickupSymbol != null) {
          _mapController?.removeSymbol(_pickupSymbol!);
        }
        
        _mapController?.addSymbol(
          SymbolOptions(
            geometry: _pickupLocation!.toMapLibreLatLng(),
            iconImage: 'pickup-marker',
            iconSize: 1.2,
            iconAnchor: 'bottom',
          ),
        ).then((symbol) {
          if (_isMounted) {
            _pickupSymbol = symbol;
            print('✅ Pickup marker added at: $_pickupLocation');
          }
        });
      } catch (e) {
        print('❌ Error adding pickup marker: $e');
      }
    });
  }

  void _addDestinationMarker() {
    _executeWhenMapReady(() {
      if (_destinationLocation == null) return;
      
      try {
        if (_destinationSymbol != null) {
          _mapController?.removeSymbol(_destinationSymbol!);
        }
        
        _mapController?.addSymbol(
          SymbolOptions(
            geometry: _destinationLocation!.toMapLibreLatLng(),
            iconImage: 'destination-marker',
            iconSize: 1.2,
            iconAnchor: 'bottom',
          ),
        ).then((symbol) {
          if (_isMounted) {
            _destinationSymbol = symbol;
            print('✅ Destination marker added at: $_destinationLocation');
          }
        });
      } catch (e) {
        print('❌ Error adding destination marker: $e');
      }
    });
  }

  void _updateDriverMarkers() {
    _executeWhenMapReady(() {
      try {
        // Clear existing driver markers
        _driverSymbols.forEach((id, symbol) {
          _mapController?.removeSymbol(symbol);
        });
        _driverSymbols.clear();

        // Add markers for available drivers
        for (final driver in _availableDrivers) {
          _mapController?.addSymbol(
            SymbolOptions(
              geometry: driver.location.toMapLibreLatLng(),
              iconImage: 'driver-marker',
              iconSize: 1.0,
              iconAnchor: 'center',
            ),
          ).then((symbol) {
            if (_isMounted) {
              _driverSymbols[driver.driverId] = symbol;
            }
          });
        }
        
        print('✅ Updated ${_availableDrivers.length} driver markers');
      } catch (e) {
        print('❌ Error updating driver markers: $e');
      }
    });
  }

  void _updateDriverMarker(LocationPoint location) {
    _executeWhenMapReady(() {
      if (_activeRide?.driverId == null) return;
      
      try {
        final driverId = _activeRide!.driverId!;
        if (_driverSymbols.containsKey(driverId)) {
          _mapController?.updateSymbol(
            _driverSymbols[driverId]!,
            SymbolOptions(
              geometry: location.toMapLibreLatLng(),
            ),
          );
        } else {
          // Add new driver marker
          _mapController?.addSymbol(
            SymbolOptions(
              geometry: location.toMapLibreLatLng(),
              iconImage: 'driver-marker',
              iconSize: 1.0,
              iconAnchor: 'center',
            ),
          ).then((symbol) {
            if (_isMounted) {
              _driverSymbols[driverId] = symbol;
            }
          });
        }
      } catch (e) {
        print('❌ Error updating driver marker: $e');
      }
    });
  }

  // ROUTE MANAGEMENT
  Future<void> _getRoute(LocationPoint from, LocationPoint to) async {
    if (!_isMounted) return;
    
    print('🔄 Calculating route from $from to $to');
    
    final String _osrmUrl = 'http://router.project-osrm.org';
    
    final url = Uri.parse(
      '$_osrmUrl/route/v1/driving/${from.longitude},${from.latitude};${to.longitude},${to.latitude}?overview=full&geometries=geojson'
    );
    
    try {
      final response = await http.get(url).timeout(Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['code'] == 'Ok' && data['routes'] != null && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          await _drawRoute(route);
          _calculateDistanceDuration(route);
          await _calculateEnhancedFare();
        } else {
          print('❌ No valid route found');
          _showRouteError();
        }
      } else {
        print('❌ Route API error: ${response.statusCode}');
        _showRouteError();
      }
    } catch (e) {
      print('❌ Route error: $e');
      _showRouteError();
    }
  }

  void _showRouteError() {
    if (_isMounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to calculate route. Please check your connection.'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _drawRoute(Map<String, dynamic> routeData) async {
    if (!_isMounted) return;
    
    _executeWhenMapReady(() {
      if (!_isMapControllerValid) return;
      
      try {
        if (_routeLine != null) {
          _mapController?.removeLine(_routeLine!);
        }
        
        List<LatLng> routePoints = [];
        
        if (routeData['geometry'] != null && routeData['geometry']['coordinates'] != null) {
          final coordinates = routeData['geometry']['coordinates'] as List<dynamic>;
          
          routePoints = coordinates.map((coord) {
            return LatLng(coord[1] as double, coord[0] as double);
          }).toList();
        }
        
        if (routePoints.isNotEmpty) {
          _mapController?.addLine(
            LineOptions(
              geometry: routePoints,
              lineColor: '#1E90FF',
              lineWidth: 5.0,
              lineOpacity: 0.8,
            ),
          ).then((line) {
            if (_isMounted) {
              _routeLine = line;
              print('✅ Route drawn with ${routePoints.length} points');
            }
          });
        }
      } catch (e) {
        print('❌ Map drawing error: $e');
      }
    });
  }

  void _calculateDistanceDuration(Map<String, dynamic> routeData) {
    try {
      double distance = 0;
      double duration = 0;
      
      if (routeData['distance'] != null) {
        distance = (routeData['distance'] as num).toDouble() / 1000;
        duration = (routeData['duration'] as num).toDouble() / 60;
      }
      
      if (_isMounted) {
        _safeSetState(() {
          _distance = distance > 0 ? '${distance.toStringAsFixed(1)} km' : '';
          _duration = duration > 0 ? '${duration.toStringAsFixed(0)} min' : '';
        });
        print('📏 Distance: $_distance, Duration: $_duration');
      }
    } catch (e) {
      print('❌ Error calculating distance/duration: $e');
    }
  }

  // ENHANCED PRICING METHODS
  Future<void> _calculateEnhancedFare() async {
    if (_pickupLocation == null || _destinationLocation == null || !_isMounted) return;

    try {
      _safeSetState(() {
        _isCalculatingFare = true;
      });

      double distance = 0;
      double duration = 0;
      
      if (_distance.isNotEmpty) {
        distance = double.tryParse(_distance.split(' ')[0]) ?? 0;
      }
      if (_duration.isNotEmpty) {
        duration = double.tryParse(_duration.split(' ')[0]) ?? 0;
      }

      if (distance > 0 && duration > 0) {
        final fareEstimate = await _rideService.getFareEstimate(
          vehicleType: _selectedVehicleType,
          distance: distance,
          duration: duration,
          pickupArea: _pickupName,
        );

        if (_isMounted) {
          _safeSetState(() {
            _fare = fareEstimate.maxFare;
            _fareEstimate = fareEstimate;
          });
        }
      } else {
        _calculateBasicFare();
      }
    } catch (e) {
      print('❌ Error calculating enhanced fare: $e');
      _calculateBasicFare();
    } finally {
      if (_isMounted) {
        _safeSetState(() {
          _isCalculatingFare = false;
        });
      }
    }
  }

  void _calculateBasicFare() {
    try {
      if (_distance.isEmpty || !_isMounted) {
        _safeSetState(() {
          _fare = 0.0;
        });
        return;
      }
      
      double distance = double.tryParse(_distance.split(' ')[0]) ?? 0;
      double duration = _duration.isNotEmpty ? double.tryParse(_duration.split(' ')[0]) ?? 0 : 0;
      
      if (distance > 0) {
        final basicCalculation = _rideService.calculateDetailedFare(
          vehicleType: _selectedVehicleType,
          distance: distance,
          duration: duration,
          rideTime: DateTime.now(),
          pickupArea: _pickupName,
          destinationArea: _destinationName,
        );
        
        basicCalculation.then((calculation) {
          if (_isMounted) {
            _safeSetState(() {
              _fare = calculation.total;
              _fareCalculation = calculation;
            });
          }
        });
      } else {
        _safeSetState(() {
          _fare = 0.0;
        });
      }
    } catch (e) {
      print('❌ Error in basic fare calculation: $e');
      _safeSetState(() {
        _fare = 0.0;
      });
    }
  }

  // LOCATION SEARCH AND SELECTION
  Future<List<dynamic>> _searchAutocomplete(String query) async {
    print('🔍 _searchAutocomplete called with query: "$query"');
    
    if (query.isEmpty) {
      return _recentSearches;
    }
    
    final String _nominatimUrl = 'https://nominatim.openstreetmap.org';
    
    final url = Uri.parse(
      '$_nominatimUrl/search?format=json&q=$query&countrycodes=bd&limit=10&addressdetails=1'
    );
    
    try {
      final response = await http.get(
        url,
        headers: {'User-Agent': 'RideSharingApp/1.0'},
      ).timeout(Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final List<dynamic> results = json.decode(response.body);
        
        final formattedResults = results.map((place) {
          final address = place['address'] as Map<String, dynamic>?;
          String displayName = place['display_name'] ?? 'Unknown location';
          String area = '';
          
          if (address != null) {
            area = address['city'] ?? 
                   address['town'] ?? 
                   address['village'] ?? 
                   address['county'] ?? 
                   address['state'] ?? '';
          }
          
          double lat = 0.0;
          double lon = 0.0;
          
          if (place['lat'] != null) {
            lat = double.tryParse(place['lat'].toString()) ?? 0.0;
          }
          if (place['lon'] != null) {
            lon = double.tryParse(place['lon'].toString()) ?? 0.0;
          }
          
          return {
            'display_name': displayName,
            'name': displayName.split(',').first,
            'address': displayName,
            'area': area,
            'latitude': lat,
            'longitude': lon,
            'lat': lat,
            'lon': lon,
            'type': 'search',
          };
        }).toList();
        
        return formattedResults;
      }
    } catch (e) {
      print('❌ Search error: $e');
    }
    return [];
  }

  void _showSearchDialog(bool isPickup) {
    print('🎯 Showing search dialog for: ${isPickup ? 'Pickup' : 'Destination'}');
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LocationSearchDialog(
        onPlaceSelected: (place) {
          _handlePlaceSelection(place, isPickup);
        },
        searchAutocomplete: _searchAutocomplete,
        recentSearches: _recentSearches,
      ),
    );
  }

  void _handlePlaceSelection(Map<String, dynamic> place, bool isPickup) {
    print('📍 Place selected in dialog callback');
    
    try {
      // Extract coordinates
      double? lat;
      double? lng;
      
      if (place['lat'] != null) {
        lat = double.tryParse(place['lat'].toString());
      } else if (place['latitude'] != null) {
        lat = double.tryParse(place['latitude'].toString());
      }
      
      if (place['lon'] != null) {
        lng = double.tryParse(place['lon'].toString());
      } else if (place['longitude'] != null) {
        lng = double.tryParse(place['longitude'].toString());
      }

      if (lat == null || lng == null) {
        print('❌ Missing or invalid coordinates');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid location data. Please try another location.')),
        );
        return;
      }

      final latLng = LocationPoint(lat, lng);

      // Extract display name
      String placeName = 'Selected Location';
      if (place['display_name'] != null) {
        placeName = place['display_name'].toString();
      } else if (place['name'] != null) {
        placeName = place['name'].toString();
      } else if (place['address'] != null) {
        placeName = place['address'].toString();
      }

      String area = place['area']?.toString() ?? '';
      final displayName = area.isNotEmpty ? '$placeName, $area' : placeName;
      
      if (isPickup) {
        print('🚗 Setting pickup location: $displayName');
        _safeSetState(() {
          _pickupLocation = latLng;
          _pickupName = displayName;
        });
        
        Future.delayed(Duration(milliseconds: 100), () {
          _addPickupMarker();
        });
      } else {
        print('🎯 Setting destination location: $displayName');
        _safeSetState(() {
          _destinationLocation = latLng;
          _destinationName = displayName;
        });
        
        Future.delayed(Duration(milliseconds: 100), () {
          _addDestinationMarker();
        });
      }
      
      // Add to recent searches
      if (place['type'] != 'recent') {
        _addToRecentSearches({
          ...place,
          'latitude': lat,
          'longitude': lng,
          'display_name': placeName,
          'area': area,
          'type': 'searched',
        });
      }
      
      // Calculate route if both locations are set
      if (_pickupLocation != null && _destinationLocation != null) {
        print('🔄 Scheduling route calculation...');
        Future.delayed(Duration(milliseconds: 200), () {
          _getRoute(_pickupLocation!, _destinationLocation!);
        });
      }
      
      // Animate camera to selected location
      print('🗺️ Scheduling camera animation to selected location');
      Future.delayed(Duration(milliseconds: 150), () {
        _safeAnimateCamera(latLng.toMapLibreLatLng(), 15);
      });
      
      print('✅ Successfully processed location selection');
      
    } catch (e) {
      print('❌ ERROR in place selection: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to select location. Please try again.')),
      );
    }
  }

  void _addToRecentSearches(Map<String, dynamic> place) {
    try {
      final recentPlace = {
        'display_name': place['display_name'] ?? 'Unknown Location',
        'name': place['name'] ?? place['display_name'] ?? 'Unknown Location',
        'address': place['address'] ?? '',
        'area': place['area'] ?? '',
        'lat': place['lat'] ?? place['latitude'],
        'lon': place['lon'] ?? place['longitude'],
        'latitude': place['latitude'] ?? place['lat'],
        'longitude': place['longitude'] ?? place['lon'],
        'type': 'recent',
        'added_at': DateTime.now().millisecondsSinceEpoch,
      };
      
      _recentSearches.removeWhere((existing) {
        final existingLat = existing['lat'] ?? existing['latitude'];
        final existingLon = existing['lon'] ?? existing['longitude'];
        final newLat = recentPlace['lat'];
        final newLon = recentPlace['lon'];
        
        return existingLat == newLat && existingLon == newLon;
      });
      
      _recentSearches.insert(0, recentPlace);
      
      if (_recentSearches.length > 10) {
        _recentSearches.removeLast();
      }
      
      print('✅ Recent searches updated. Total: ${_recentSearches.length}');
      
    } catch (e) {
      print('❌ Error adding to recent searches: $e');
    }
  }

  // RIDE MANAGEMENT - COMPLETE IMPLEMENTATION
  void _requestRide() async {
    if (_pickupLocation == null || _destinationLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please select pickup and destination locations')),
      );
      return;
    }
    _showRideDetailsDialog();
  }

  void _showRideDetailsDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => RideDetailsDialog(
        pickupName: _pickupName,
        destinationName: _destinationName,
        vehicleType: _selectedVehicleType,
        distance: _distance,
        duration: _duration,
        fare: _fare,
        surgeMultiplier: _fareCalculation?.breakdown['surge_amount'] != null && _fareCalculation!.breakdown['surge_amount']! > 0
            ? (_fareCalculation!.subtotal / (_fareCalculation!.subtotal - _fareCalculation!.surgeAmount))
            : null,
        onConfirm: _confirmRideRequest,
        onCancel: () => Navigator.pop(context),
        onShowFareBreakdown: _showFareBreakdown,
        hasFareBreakdown: _fareCalculation != null,
      ),
    );
  }

  void _confirmRideRequest() {
    Navigator.pop(context);
    _createRideRequest();
  }

  Future<void> _createRideRequest() async {
    if (_pickupLocation == null || _destinationLocation == null || _currentUser == null) return;

    try {
      _safeSetState(() {
        _isRequestingRide = true;
      });

      print('🚗 Starting ride creation process...');

      // Create ride model with FIXED constructor
      final currentUser = _currentUser!;
      final userId = currentUser.uid;
      final ride = RideModel(
        rideId: 'ride_${DateTime.now().millisecondsSinceEpoch}_$userId',
        userId: userId,
        userName: currentUser.name ?? 'User',
        userPhone: currentUser.phone ?? '',
        pickupLocation: _pickupLocation!,
        destinationLocation: _destinationLocation!,
        pickupName: _pickupName,
        destinationName: _destinationName,
        vehicleType: _selectedVehicleType,
        fare: _fare,
        distance: double.tryParse(_distance.split(' ')[0]) ?? 0,
        duration: double.tryParse(_duration.split(' ')[0]) ?? 0,
        status: 'requested',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      print('📝 Ride model created:');
      print('   - Ride ID: ${ride.rideId}');
      print('   - User: ${ride.userName}');
      print('   - Pickup: ${ride.pickupName}');
      print('   - Destination: ${ride.destinationName}');
      print('   - Vehicle: ${ride.vehicleType}');
      print('   - Fare: ${ride.fare}');

      // Create ride in Firestore
      await _rideService.createRideRequest(ride);
      print('✅ Ride document created in Firestore');

      // Get available drivers and send notifications
      final driverIds = await _rideService.getAvailableDriverIds(_selectedVehicleType);
      print('👥 Found ${driverIds.length} available drivers');

      if (driverIds.isNotEmpty) {
        await _notificationService.sendRideRequestToDrivers(driverIds, ride);
        print('📤 Notifications sent to drivers');
      } else {
        print('⚠️ No available drivers found for notifications');
      }

      print('🎉 Ride request process completed successfully');

    } catch (e, stackTrace) {
      print('❌ Error creating ride request: $e');
      print('📝 Stack trace: $stackTrace');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to request ride. Please try again.')),
      );
    } finally {
      if (_isMounted) {
        _safeSetState(() {
          _isRequestingRide = false;
        });
      }
    }
  }

  void _showFindingDriversDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Finding Drivers'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Searching for nearby ${_selectedVehicleType} drivers...'),
            SizedBox(height: 16),
            Text('Available drivers: ${_availableDrivers.length}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _cancelRideRequest,
            child: Text('Cancel Ride'),
          ),
        ],
      ),
    );
  }

  void _showRideAcceptedDialog(RideModel ride) {
    Navigator.pop(context); // Close finding drivers dialog
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text('Ride Accepted! 🎉'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Your ride has been accepted by a driver.'),
            SizedBox(height: 16),
            FutureBuilder<UserModel?>(
              future: _rideService.getDriverDetails(ride.driverId!),
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data != null) {
                  final driver = snapshot.data!;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: driver.photoUrl != null ? NetworkImage(driver.photoUrl!) : null,
                      child: driver.photoUrl == null ? Icon(Icons.person) : null,
                    ),
                    title: Text(driver.name),
                    subtitle: Text('Rating: ${driver.rating?.toStringAsFixed(1) ?? 'N/A'}'),
                  );
                }
                return CircularProgressIndicator();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
          TextButton(
            onPressed: _showRideTracking,
            child: Text('Track Ride'),
          ),
        ],
      ),
    );
  }

  void _showRideStartedDialog(RideModel ride) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ride Started! 🚗'),
        content: Text('Your driver is on the way to pick you up.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showRideCompletedDialog(RideModel ride) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ride Completed! ✅'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Your ride has been completed successfully.'),
            SizedBox(height: 16),
            Text('Fare: ${ride.fare.toStringAsFixed(2)} Taka'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showRideCancelledDialog(RideModel ride) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ride Cancelled ❌'),
        content: Text(ride.cancellationReason ?? 'The ride has been cancelled.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showRideTracking() {
    Navigator.pop(context); // Close previous dialog
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => RideTrackingDialog(
        ride: _activeRide!,
        onCancelRide: _showCancelRideDialog,
      ),
    );
  }

  void _showCancelRideDialog() {
    showDialog(
      context: context,
      builder: (context) => CancelRideDialog(
        onCancel: _cancelRideRequest,
        onDismiss: () => Navigator.pop(context),
      ),
    );
  }

  Future<void> _cancelRideRequest() async {
    if (_activeRide == null) return;

    try {
      Navigator.pop(context); // Close any open dialogs
      
      await _rideService.cancelRide(
        _activeRide!.rideId,
        reason: 'Cancelled by user',
        cancelledBy: 'user',
      );

      _safeSetState(() {
        _activeRide = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ride cancelled successfully')),
      );

    } catch (e) {
      print('❌ Error cancelling ride: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to cancel ride. Please try again.')),
      );
    }
  }

  void _showFareBreakdown() {
    if (_fareCalculation == null) return;
    showDialog(
      context: context,
      builder: (context) => FareBreakdownDialog(
        fareCalculation: _fareCalculation!,
        vehicleType: _selectedVehicleType,
      ),
    );
  }

  // UI COMPONENTS
  Widget _buildSearchBar() {
    return Container(
      margin: EdgeInsets.fromLTRB(20, 50, 20, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.my_location, color: Colors.green),
            title: Text(
              'Pickup Location',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              _pickupName,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.gps_fixed, color: Colors.blue, size: 20),
                  onPressed: _setPickupToCurrentLocation,
                ),
                if (_pickupLocation != null && _pickupLocation != _currentLocation)
                  IconButton(
                    icon: Icon(Icons.clear, color: Colors.red, size: 20),
                    onPressed: _clearPickupLocation,
                  ),
              ],
            ),
            onTap: () => _showSearchDialog(true),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
          
          Divider(height: 1, indent: 50),
          
          ListTile(
            leading: Icon(Icons.location_on, color: Colors.red),
            title: Text(
              'Destination',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              _destinationName,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.gps_fixed, color: Colors.blue, size: 20),
                  onPressed: _setDestinationToCurrentLocation,
                ),
                if (_destinationLocation != null && _destinationLocation != _currentLocation)
                  IconButton(
                    icon: Icon(Icons.clear, color: Colors.red, size: 20),
                    onPressed: _clearDestinationLocation,
                  ),
              ],
            ),
            onTap: () => _showSearchDialog(false),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleSelection() {
    return Container(
      margin: EdgeInsets.all(16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Choose your ride', 
               style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          SizedBox(height: 12),
          Row(
            children: [
              _buildVehicleOption('bike', 'Bike', Icons.motorcycle, _fareEstimate),
              _buildVehicleOption('cng', 'CNG', Icons.bike_scooter, _fareEstimate),
              _buildVehicleOption('car', 'Car', Icons.directions_car, _fareEstimate),
            ],
          ),
          SizedBox(height: 12),
          if (_fare > 0) 
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Estimated fare: ${_fare.toStringAsFixed(2)} Taka',
                         style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                    if (_fareEstimate != null && _fareEstimate!.minFare != _fareEstimate!.maxFare)
                      Text('Range: ${_fareEstimate!.minFare.toStringAsFixed(0)}-${_fareEstimate!.maxFare.toStringAsFixed(0)} Taka',
                           style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
                if (_fareCalculation != null)
                  TextButton(
                    onPressed: _showFareBreakdown,
                    child: Text('View Breakdown', 
                         style: TextStyle(fontSize: 12, color: Colors.blue)),
                  ),
              ],
            ),
          if (_isCalculatingFare)
            Container(
              margin: EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 8),
                  Text('Calculating fare...', style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVehicleOption(String type, String name, IconData icon, FareEstimate? fareEstimate) {
    bool isSelected = _selectedVehicleType == type;
    double fare = 0.0;
    
    if (fareEstimate != null) {
      switch (type) {
        case 'bike':
          fare = fareEstimate.maxFare;
          break;
        case 'cng':
          fare = fareEstimate.maxFare * 1.4;
          break;
        case 'car':
          fare = fareEstimate.maxFare * 1.8;
          break;
      }
    }

    return Expanded(
      child: GestureDetector(
        onTap: () {
          _safeSetState(() {
            _selectedVehicleType = type;
            _fare = fare;
          });
          if (_pickupLocation != null && _destinationLocation != null) {
            _calculateEnhancedFare();
          }
        },
        child: Container(
          margin: EdgeInsets.all(4),
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? Colors.blue.shade50 : Colors.grey.shade50,
            border: Border.all(
              color: isSelected ? Colors.blue : Colors.transparent,
              width: 2,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? Colors.blue : Colors.grey, size: 24),
              SizedBox(height: 8),
              Text(name, style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? Colors.blue : Colors.black87,
              )),
              SizedBox(height: 4),
              if (fare > 0)
                Text('${fare.toStringAsFixed(0)} Tk', 
                     style: TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRideRequestButton() {
    return Container(
      margin: EdgeInsets.all(16),
      child: ElevatedButton(
        onPressed: (_isRequestingRide || _isCalculatingFare) ? null : _requestRide,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 5,
        ),
        child: _isRequestingRide
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  SizedBox(width: 12),
                  Text('Finding your ride...'),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Request ${_selectedVehicleType.toUpperCase()} Ride',
                       style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  SizedBox(width: 8),
                  Icon(Icons.directions_car),
                ],
              ),
      ),
    );
  }

  Widget _buildActiveRideWidget() {
    if (_activeRide == null) return SizedBox.shrink();

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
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
            Text(
              'Active Ride - ${_activeRide!.status.toUpperCase()}',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('From: ${_activeRide!.pickupName}'),
                      Text('To: ${_activeRide!.destinationName}'),
                      Text('Fare: ${_activeRide!.fare.toStringAsFixed(2)} Taka'),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: _showRideTracking,
                  child: Text('Track Ride'),
                ),
                if (_activeRide!.status == 'requested' || _activeRide!.status == 'accepted')
                  TextButton(
                    onPressed: _showCancelRideDialog,
                    child: Text('Cancel', style: TextStyle(color: Colors.red)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Build the current screen based on bottom navigation index
  Widget _buildCurrentScreen() {
    switch (_currentIndex) {
      case 0: // Home
        return _buildHomeScreen();
      case 1: // Trips
        return TripsScreen(userId: _currentUser?.uid ?? '');
      case 2: // Notifications
        return NotificationsScreen();
      case 3: // Profile
        return ProfileScreen(user: _currentUser);
      default:
        return _buildHomeScreen();
    }
  }

  Widget _buildHomeScreen() {
    return Stack(
      children: [
        // Map with error boundary
        _buildMapWithErrorHandling(),

        _buildSearchBar(),

        if (_destinationLocation != null && _activeRide == null && _currentIndex == 0)
          Positioned(
            bottom: _isRequestingRide ? 100 : 80,
            left: 0,
            right: 0,
            child: _buildVehicleSelection(),
          ),

        if (_destinationLocation != null && _activeRide == null && _currentIndex == 0)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: _buildRideRequestButton(),
          ),

        if (_activeRide != null && _currentIndex == 0)
          _buildActiveRideWidget(),

        if (_currentIndex == 0)
          Positioned(
            bottom: 100,
            right: 20,
            child: FloatingActionButton(
              onPressed: _getCurrentLocation,
              mini: true,
              child: Icon(Icons.my_location, color: Colors.white),
              backgroundColor: Colors.blue,
            ),
          ),
      ],
    );
  }

  Widget _buildMapWithErrorHandling() {
    if (_mapError) {
      return _buildMapErrorWidget();
    }

    return MaplibreMap(
      initialCameraPosition: CameraPosition(
        target: _currentLocation != null 
            ? LatLng(_currentLocation!.latitude, _currentLocation!.longitude)
            : LatLng(23.8103, 90.4125),
        zoom: 14,
      ),
      onMapCreated: (controller) {
        print('🗺️ Map created successfully');
        _mapController = controller;
        _mapInitialized = true;
        _isControllerDisposed = false;
      },
      onStyleLoadedCallback: () {
        print('✅ Map fully loaded and ready');
        _isMapReady = true;
        _processPendingOperations();

        _loadCustomMarkers().then((_) {
          if (_currentLocation != null) {
            _addCurrentLocationMarker();
          }
          if (_pickupLocation != null) {
            _addPickupMarker();
          }
          if (_destinationLocation != null) {
            _addDestinationMarker();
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
      onMapClick: (point, latLng) {
        try {
          _safeSetState(() {
            _destinationLocation = LocationPoint.fromMapLibreLatLng(latLng);
            _destinationName = 'Selected Location';
          });
          
          Future.delayed(Duration(milliseconds: 100), () {
            _addDestinationMarker();
          });
          
          _locationService.getAddressFromLocation(_destinationLocation!).then((address) {
            if (address != null && _isMounted) {
              _safeSetState(() {
                _destinationName = address;
              });
            }
          });
          
          if (_pickupLocation != null) {
            Future.delayed(Duration(milliseconds: 200), () {
              _getRoute(_pickupLocation!, _destinationLocation!);
            });
          }
        } catch (e) {
          print('❌ Error in map click: $e');
        }
      },
    );
  }

  Widget _buildMapErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.map, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            'Map unavailable',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
          SizedBox(height: 8),
          Text(
            'Please check your internet connection',
            style: TextStyle(color: Colors.grey),
          ),
          SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              _safeSetState(() {
                _mapError = false;
                _isMapReady = false;
              });
            },
            child: Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent() {
    if (_isLoading) {
      return CustomLoadingWidget(message: 'Getting your location...');
    }

    return _buildCurrentScreen();
  }

  Widget _buildErrorScreen(dynamic error) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red),
            SizedBox(height: 20),
            Text(
              'Something went wrong',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 10),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => UserHomeScreen()),
                );
              },
              child: Text('Restart App'),
            ),
          ],
        ),
      ),
    );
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
          icon: Icon(Icons.home),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.history),
          label: 'Trips',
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

  // Helper methods for location management
  void _setPickupToCurrentLocation() async {
    if (_currentLocation == null) {
      await _getCurrentLocation();
    }
    
    if (_currentLocation != null) {
      _safeSetState(() {
        _pickupLocation = _currentLocation;
        _pickupName = 'Current Location';
      });
      
      Future.delayed(Duration(milliseconds: 100), () {
        _addPickupMarker();
      });
      
      if (_destinationLocation != null) {
        Future.delayed(Duration(milliseconds: 200), () {
          _getRoute(_pickupLocation!, _destinationLocation!);
        });
      }
    }
  }

  void _setDestinationToCurrentLocation() async {
    if (_currentLocation == null) {
      await _getCurrentLocation();
    }
    
    if (_currentLocation != null) {
      _safeSetState(() {
        _destinationLocation = _currentLocation;
        _destinationName = 'Current Location';
      });
      
      Future.delayed(Duration(milliseconds: 100), () {
        _addDestinationMarker();
      });
      
      if (_pickupLocation != null) {
        Future.delayed(Duration(milliseconds: 200), () {
          _getRoute(_pickupLocation!, _destinationLocation!);
        });
      }
    }
  }

  void _clearPickupLocation() {
    _safeSetState(() {
      _pickupLocation = null;
      _pickupName = 'Current Location';
    });
    
    if (_pickupSymbol != null) {
      _executeWhenMapReady(() {
        _mapController?.removeSymbol(_pickupSymbol!);
        _pickupSymbol = null;
      });
    }
    
    if (_routeLine != null) {
      _executeWhenMapReady(() {
        _mapController?.removeLine(_routeLine!);
        _routeLine = null;
      });
    }
    
    _safeSetState(() {
      _distance = '';
      _duration = '';
      _fare = 0.0;
      _fareCalculation = null;
    });
  }

  void _clearDestinationLocation() {
    _safeSetState(() {
      _destinationLocation = null;
      _destinationName = 'Where to?';
    });
    
    if (_destinationSymbol != null) {
      _executeWhenMapReady(() {
        _mapController?.removeSymbol(_destinationSymbol!);
        _destinationSymbol = null;
      });
    }
    
    if (_routeLine != null) {
      _executeWhenMapReady(() {
        _mapController?.removeLine(_routeLine!);
        _routeLine = null;
      });
    }
    
    _safeSetState(() {
      _distance = '';
      _duration = '';
      _fare = 0.0;
      _fareCalculation = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Builder(
        builder: (context) {
          try {
            return _buildMainContent();
          } catch (e) {
            print('🚨 UI Error caught: $e');
            return _buildErrorScreen(e);
          }
        },
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }
}