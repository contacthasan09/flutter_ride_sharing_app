/* import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';
import 'dart:convert';
import 'package:permission_handler/permission_handler.dart';
import 'package:ride_sharings/widgets/location_search_dialog.dart';
import 'dart:ui' as ui;

import 'package:ride_sharings/widgets/ride_details_dialog.dart';

class RideSharingMap extends StatefulWidget {
  @override
  _RideSharingMapState createState() => _RideSharingMapState();
}

class _RideSharingMapState extends State<RideSharingMap> {
  // OpenStreetMap Configuration - FREE & UNLIMITED
  static const String _osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String _nominatimUrl = 'https://nominatim.openstreetmap.org';
  static const String _osrmUrl = 'http://router.project-osrm.org'; // Public OSRM instance
  
  // For production, self-host OSRM: http://your-server:5000
  // static const String _osrmUrl = 'http://localhost:5000';
  
  // Map Configuration
  static const String mapUrl = 'https://maplibre.org/dev-docs/style-spec/';
  
  // Map Controller
  MaplibreMapController? _mapController;
  
  // Locations
  LatLng? _currentLocation;
  LatLng? _pickupLocation;
  LatLng? _destinationLocation;
  
  // Location Names
  String _pickupName = 'Current Location';
  String _destinationName = 'Where to?';
  
  // Markers
  Symbol? _pickupSymbol;
  Symbol? _destinationSymbol;
  Symbol? _currentLocationSymbol;
  
  // Route
  Line? _routeLine;
  String _distance = '';
  String _duration = '';

  @override
  void initState() {
    super.initState();
    print('🚀 initState called - Using FREE OpenStreetMap services');
    _requestLocationPermission();
  }

  // Request location permission
  Future<void> _requestLocationPermission() async {
    print('📍 Requesting location permission...');
    final status = await Permission.location.request();
    if (status.isGranted) {
      print('✅ Location permission granted');
      _getCurrentLocation();
    } else {
      print('❌ Location permission denied');
      // Set default location (Dhaka) if permission denied
      setState(() {
        _currentLocation = LatLng(23.8103, 90.4125);
        _pickupLocation = _currentLocation;
        _pickupName = 'Dhaka, Bangladesh';
      });
    }
  }

  // Get current location
  Future<void> _getCurrentLocation() async {
    print('📍 Getting current location...');
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('❌ Location services are disabled');
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      
      print('📍 Current location: ${position.latitude}, ${position.longitude}');
      
      setState(() {
        _currentLocation = LatLng(position.latitude, position.longitude);
        _pickupLocation = _currentLocation;
        _pickupName = 'Current Location';
      });
      
      // Move camera to current location
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(_currentLocation!, 15),
      );
      
      // Add current location marker (blue)
      _addCurrentLocationMarker();
      
      // Reverse geocode to get address
      _reverseGeocode(_currentLocation!).then((address) {
        if (address != null) {
          setState(() {
            _pickupName = address;
          });
        }
      });
      
    } catch (e) {
      print('❌ Error getting location: $e');
      // Fallback to default location
      setState(() {
        _currentLocation = LatLng(23.8103, 90.4125);
        _pickupLocation = _currentLocation;
        _pickupName = 'Dhaka, Bangladesh';
      });
    }
  }

  // Set pickup to current location
  void _setPickupToCurrentLocation() async {
    print('📍 Setting pickup to current location...');
    if (_currentLocation == null) {
      await _getCurrentLocation();
    }
    
    if (_currentLocation != null) {
      setState(() {
        _pickupLocation = _currentLocation;
        _pickupName = 'Current Location';
      });
      
      _addPickupMarker();
      
      // If destination is set, recalculate route
      if (_destinationLocation != null) {
        print('🔄 Recalculating route after pickup change');
        _getRoute(_pickupLocation!, _destinationLocation!);
      }
      
      // Move camera to current location
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(_currentLocation!, 15),
      );
    }
  }

  // Set destination to current location
  void _setDestinationToCurrentLocation() async {
    print('📍 Setting destination to current location...');
    if (_currentLocation == null) {
      await _getCurrentLocation();
    }
    
    if (_currentLocation != null) {
      setState(() {
        _destinationLocation = _currentLocation;
        _destinationName = 'Current Location';
      });
      
      _addDestinationMarker(_currentLocation!);
      
      // If pickup is set, recalculate route
      if (_pickupLocation != null) {
        print('🔄 Recalculating route after destination change');
        _getRoute(_pickupLocation!, _destinationLocation!);
      }
      
      // Move camera to current location
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(_currentLocation!, 15),
      );
    }
  }

  // Clear pickup location
  void _clearPickupLocation() {
    print('❌ Clearing pickup location');
    setState(() {
      _pickupLocation = null;
      _pickupName = 'Current Location';
    });
    
    // Remove pickup marker
    if (_pickupSymbol != null) {
      _mapController?.removeSymbol(_pickupSymbol!);
      _pickupSymbol = null;
    }
    
    // Remove route if exists
    if (_routeLine != null) {
      _mapController?.removeLine(_routeLine!);
      _routeLine = null;
    }
    
    setState(() {
      _distance = '';
      _duration = '';
    });
  }

  // Clear destination location
  void _clearDestinationLocation() {
    print('❌ Clearing destination location');
    setState(() {
      _destinationLocation = null;
      _destinationName = 'Where to?';
    });
    
    // Remove destination marker
    if (_destinationSymbol != null) {
      _mapController?.removeSymbol(_destinationSymbol!);
      _destinationSymbol = null;
    }
    
    // Remove route if exists
    if (_routeLine != null) {
      _mapController?.removeLine(_routeLine!);
      _routeLine = null;
    }
    
    setState(() {
      _distance = '';
      _duration = '';
    });
  }

  // Add current location marker (BLUE)
  void _addCurrentLocationMarker() {
    if (_currentLocation == null) return;
    
    print('📍 Adding current location marker at ${_currentLocation!.latitude}, ${_currentLocation!.longitude}');
    
    // Remove existing current location marker
    if (_currentLocationSymbol != null) {
      _mapController?.removeSymbol(_currentLocationSymbol!);
    }
    
    _mapController?.addSymbol(
      SymbolOptions(
        geometry: _currentLocation!,
        iconImage: 'current-location-marker',
        iconSize: 1.2,
        iconAnchor: 'bottom',
      ),
    ).then((symbol) {
      _currentLocationSymbol = symbol;
      print('✅ Current location marker added');
    });
  }

  // Add pickup marker (GREEN)
  void _addPickupMarker() {
    if (_pickupLocation == null) return;
    
    print('📍 Adding pickup marker at ${_pickupLocation!.latitude}, ${_pickupLocation!.longitude}');
    
    // Remove existing pickup marker
    if (_pickupSymbol != null) {
      _mapController?.removeSymbol(_pickupSymbol!);
    }
    
    _mapController?.addSymbol(
      SymbolOptions(
        geometry: _pickupLocation!,
        iconImage: 'pickup-marker',
        iconSize: 1.2,
        iconAnchor: 'bottom',
      ),
    ).then((symbol) {
      _pickupSymbol = symbol;
      print('✅ Pickup marker added');
    });
  }

  // Add destination marker (RED)
  void _addDestinationMarker(LatLng location) {
    print('📍 Adding destination marker at ${location.latitude}, ${location.longitude}');
    
    if (_destinationSymbol != null) {
      _mapController?.removeSymbol(_destinationSymbol!);
    }
    
    _mapController?.addSymbol(
      SymbolOptions(
        geometry: location,
        iconImage: 'destination-marker',
        iconSize: 1.2,
        iconAnchor: 'bottom',
      ),
    ).then((symbol) {
      _destinationSymbol = symbol;
      print('✅ Destination marker added');
    });
  }

  // Create colored marker from text
  Future<Uint8List> _createColoredMarker(String text, Color color) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(30, 40);
    
    // Draw marker shape
    final paint = Paint()..color = color;
    final shadowPaint = Paint()..color = Colors.black.withOpacity(0.3);
    
    // Shadow
    canvas.drawCircle(Offset(size.width/2, size.height/2 + 2), 15, shadowPaint);
    
    // Main marker circle
    canvas.drawCircle(Offset(size.width/2, size.height/2), 15, paint);
    
    // Marker point
    final path = Path()
      ..moveTo(size.width/2 - 8, size.height/2 + 10)
      ..lineTo(size.width/2 + 8, size.height/2 + 10)
      ..lineTo(size.width/2, size.height - 5)
      ..close();
    canvas.drawPath(path, paint);
    
    // Text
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

  // Load custom markers
  Future<void> _loadCustomMarkers() async {
    try {
      print('🎨 Loading custom markers...');
      // Create colored markers
      final currentLocationBytes = await _createColoredMarker('Y', Colors.blue);
      final pickupBytes = await _createColoredMarker('P', Colors.green);
      final destinationBytes = await _createColoredMarker('D', Colors.red);
      
      _mapController?.addImage('current-location-marker', currentLocationBytes);
      _mapController?.addImage('pickup-marker', pickupBytes);
      _mapController?.addImage('destination-marker', destinationBytes);
      print('✅ Custom markers loaded successfully');
    } catch (e) {
      print('❌ Error loading markers: $e');
    }
  }

  // SEARCH AUTOCOMPLETE - Using Nominatim (FREE)
/*  Future<List<dynamic>> _searchAutocomplete(String query) async {
    if (query.isEmpty) return [];
    
    print('🔍 Searching for: $query using Nominatim');
    
    final url = Uri.parse(
      '$_nominatimUrl/search?format=json&q=$query+Bangladesh&countrycodes=bd&limit=10&addressdetails=1'
    );
    
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> results = json.decode(response.body);
        print('✅ Nominatim search found ${results.length} results');
        
        return results.map((place) {
          final address = place['address'] as Map<String, dynamic>?;
          String displayName = place['display_name'] ?? 'Unknown location';
          String area = '';
          
          // Extract area information from address components
          if (address != null) {
            area = address['city'] ?? 
                   address['town'] ?? 
                   address['village'] ?? 
                   address['county'] ?? 
                   address['state'] ?? '';
          }
          
          return {
            'address': displayName,
            'area': area,
            'latitude': double.parse(place['lat']),
            'longitude': double.parse(place['lon']),
            'display_name': displayName,
          };
        }).toList();
      } else {
        print('❌ Nominatim search error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Search error: $e');
    }
    return [];
  }   */





// Enhanced SEARCH AUTOCOMPLETE - Bangladesh Focused
  Future<List<dynamic>> _searchAutocomplete(String query) async {
  if (query.isEmpty) return [];
  
  print('🔍 Searching for: "$query" in Bangladesh');
  
  // Try multiple geocoding services with Bangladesh focus
  List<dynamic> results = await _tryNominatimSearchBD(query);
  
  if (results.isEmpty) {
    results = await _tryPhotonSearchBD(query);
  }
  
  if (results.isEmpty) {
    results = await _tryLocationIqSearchBD(query);
  }
  
  return results;
}

// Method 1: Nominatim with Bangladesh focus
Future<List<dynamic>> _tryNominatimSearchBD(String query) async {
  try {
    final url = Uri.parse(
      'https://nominatim.openstreetmap.org/search?format=json&q=$query+Bangladesh&countrycodes=bd&accept-language=en&limit=10&addressdetails=1'
    );
    
    final response = await http.get(
      url,
      headers: {
        'User-Agent': 'RideSharingApp/1.0',
        'Accept': 'application/json',
      },
    ).timeout(Duration(seconds: 10));
    
    if (response.statusCode == 200) {
      final List<dynamic> results = json.decode(response.body);
      print('✅ Nominatim BD found ${results.length} results');
      
      return _processBangladeshResults(results);
    } else {
      print('❌ Nominatim BD error: ${response.statusCode}');
      return [];
    }
  } catch (e) {
    print('❌ Nominatim BD search failed: $e');
    return [];
  }
}

// Method 2: Photon with Bangladesh focus
Future<List<dynamic>> _tryPhotonSearchBD(String query) async {
  try {
    final url = Uri.parse(
      'https://photon.komoot.io/api/?q=$query+Bangladesh&lang=en&limit=10&osm_tag=place&location_bias=90.356331,23.6850,90.416331,26.6850'
    );
    
    final response = await http.get(url).timeout(Duration(seconds: 10));
    
    if (response.statusCode == 200) {
      final Map<String, dynamic> data = json.decode(response.body);
      final List<dynamic> features = data['features'] ?? [];
      print('✅ Photon BD found ${features.length} results');
      
      // Filter for Bangladesh results
      final bangladeshResults = features.where((feature) {
        final props = feature['properties'] ?? {};
        final country = props['country'] ?? '';
        final countrycode = props['countrycode'] ?? '';
        return country.toLowerCase() == 'bangladesh' || 
               countrycode.toLowerCase() == 'bd' ||
               _isLikelyBangladeshLocation(props);
      }).toList();
      
      print('✅ Filtered to ${bangladeshResults.length} BD locations');
      
      return bangladeshResults.map((feature) {
        final props = feature['properties'] ?? {};
        final geometry = feature['geometry'] ?? {};
        final coordinates = geometry['coordinates'] ?? [0, 0];
        
        return {
          'address': props['name'] ?? props['street'] ?? 'Unknown location',
          'area': _getBangladeshArea(props),
          'latitude': coordinates[1]?.toDouble() ?? 0.0,
          'longitude': coordinates[0]?.toDouble() ?? 0.0,
          'display_name': _buildBangladeshDisplayName(props),
          'source': 'photon',
          'type': _getLocationType(props),
        };
      }).toList();
    }
    return [];
  } catch (e) {
    print('❌ Photon BD search failed: $e');
    return [];
  }
}

// Method 3: LocationIQ with Bangladesh focus
Future<List<dynamic>> _tryLocationIqSearchBD(String query) async {
  try {
    const apiKey = 'YOUR_LOCATIONIQ_API_KEY';
    if (apiKey == 'YOUR_LOCATIONIQ_API_KEY') return [];
    
    final url = Uri.parse(
      'https://us1.locationiq.com/v1/autocomplete.php?key=$apiKey&q=$query+Bangladesh&format=json&limit=10&countrycodes=bd&tag=place:city,place:town,place:village,railway:station'
    );
    
    final response = await http.get(url).timeout(Duration(seconds: 10));
    
    if (response.statusCode == 200) {
      final List<dynamic> results = json.decode(response.body);
      print('✅ LocationIQ BD found ${results.length} results');
      
      return results.map((place) {
        final address = place['address'] ?? {};
        return {
          'address': place['display_name'] ?? 'Unknown location',
          'area': _getBDAreaFromAddress(address),
          'latitude': double.parse(place['lat'] ?? '0'),
          'longitude': double.parse(place['lon'] ?? '0'),
          'display_name': _cleanBangladeshDisplayName(place['display_name'] ?? ''),
          'source': 'locationiq',
          'type': place['type'] ?? 'location',
        };
      }).toList();
    }
    return [];
  } catch (e) {
    print('❌ LocationIQ BD search failed: $e');
    return [];
  }
}

// Helper: Process Bangladesh-specific results
List<dynamic> _processBangladeshResults(List<dynamic> results) {
  return results.map((place) {
    final address = place['address'] as Map<String, dynamic>?;
    String displayName = place['display_name'] ?? 'Unknown location';
    
    // Clean up display name for Bangladesh
    String cleanDisplayName = _cleanBangladeshDisplayName(displayName);
    
    // Extract Bangladesh-specific area information
    String area = _getBangladeshAreaFromAddress(address);
    String locationType = _getBdLocationType(address);
    
    return {
      'address': cleanDisplayName,
      'area': area,
      'latitude': double.parse(place['lat']),
      'longitude': double.parse(place['lon']),
      'display_name': cleanDisplayName,
      'full_address': displayName,
      'source': 'nominatim',
      'type': locationType,
    };
  }).toList();
}

// Helper: Clean Bangladesh display names
String _cleanBangladeshDisplayName(String displayName) {
  // Remove redundant Bangladesh mentions and clean up
  String cleaned = displayName
      .replaceAll(', Bangladesh', '')
      .replaceAll(', BD', '')
      .replaceAll('Bangladesh, ', '');
  
  // Take first 2-3 parts for cleaner display
  List<String> parts = cleaned.split(',');
  if (parts.length > 3) {
    cleaned = parts.take(3).join(', ');
  }
  
  return cleaned.trim();
}

// Helper: Get Bangladesh area from address
String _getBangladeshAreaFromAddress(Map<String, dynamic>? address) {
  if (address == null) return '';
  
  // Bangladesh-specific hierarchy
  return address['city'] ?? 
         address['town'] ?? 
         address['municipality'] ??
         address['suburb'] ??
         address['village'] ?? 
         address['county'] ?? 
         address['state_district'] ??
         'Bangladesh';
}

// Helper: Get Bangladesh area from Photon props
String _getBangladeshArea(Map<String, dynamic> props) {
  return props['city'] ?? 
         props['town'] ?? 
         props['municipality'] ??
         props['suburb'] ??
         props['district'] ??
         props['state'] ?? 
         'Bangladesh';
}

// Helper: Build display name for Bangladesh locations
String _buildBangladeshDisplayName(Map<String, dynamic> props) {
  List<String> parts = [];
  
  // Add primary name
  if (props['name'] != null) parts.add(props['name']);
  
  // Add locality information
  if (props['street'] != null && props['name'] != props['street']) {
    parts.add(props['street']);
  }
  
  // Add city/district
  if (props['city'] != null) {
    parts.add(props['city']);
  } else if (props['district'] != null) {
    parts.add(props['district']);
  }
  
  return parts.isNotEmpty ? parts.join(', ') : 'Location in Bangladesh';
}

// Helper: Get location type for better UI display
String _getLocationType(Map<String, dynamic> props) {
  final osmValue = props['osm_value'] ?? '';
  final osmKey = props['osm_key'] ?? '';
  
  if (osmValue.contains('station') || osmKey == 'railway') return 'station';
  if (osmValue.contains('university') || osmValue.contains('college')) return 'university';
  if (osmValue.contains('hospital') || osmValue.contains('clinic')) return 'hospital';
  if (osmValue.contains('market') || osmValue.contains('mall')) return 'market';
  if (osmValue.contains('hotel')) return 'hotel';
  if (osmValue.contains('restaurant')) return 'restaurant';
  if (osmKey == 'amenity') return 'amenity';
  if (osmKey == 'shop') return 'shop';
  
  return 'location';
}

// Helper: Get Bangladesh location type from address
String _getBdLocationType(Map<String, dynamic>? address) {
  if (address == null) return 'location';
  
  if (address['railway'] != null) return 'station';
  if (address['university'] != null) return 'university';
  if (address['hospital'] != null) return 'hospital';
  if (address['school'] != null) return 'school';
  if (address['mall'] != null) return 'mall';
  if (address['market'] != null) return 'market';
  
  return 'location';
}

// Helper: Check if location is likely in Bangladesh
bool _isLikelyBangladeshLocation(Map<String, dynamic> props) {
  final country = props['country']?.toString().toLowerCase() ?? '';
  final countrycode = props['countrycode']?.toString().toLowerCase() ?? '';
  final state = props['state']?.toString().toLowerCase() ?? '';
  final city = props['city']?.toString().toLowerCase() ?? '';
  
  // Common Bangladesh identifiers
  final bdCities = ['dhaka', 'chittagong', 'sylhet', 'khulna', 'rajshahi', 'barisal', 'rangpur'];
  final bdStates = ['dhaka division', 'chittagong division', 'sylhet division', 'khulna division'];
  
  return country == 'bangladesh' ||
         countrycode == 'bd' ||
         bdCities.any((cityName) => city.contains(cityName)) ||
         bdStates.any((stateName) => state.contains(stateName)) ||
         props['name']?.toString().toLowerCase().contains('bangladesh') == true;
}

// Helper: Get area from LocationIQ address
String _getBDAreaFromAddress(Map<String, dynamic> address) {
  return address['city'] ?? 
         address['town'] ?? 
         address['municipality'] ??
         address['village'] ?? 
         address['county'] ?? 
         address['state'] ?? 
         'Bangladesh';
}




  // GET ROUTE - Using OSRM (FREE) - This is the main routing method
  Future<void> _getRoute(LatLng from, LatLng to) async {
    print('🛣️ Getting route from (${from.latitude},${from.longitude}) to (${to.latitude},${to.longitude}) using OSRM');
    
    final url = Uri.parse(
      '$_osrmUrl/route/v1/driving/${from.longitude},${from.latitude};${to.longitude},${to.latitude}?overview=full&geometries=geojson'
    );
    
    print('📡 Sending route request to OSRM API...');
    print('🔗 URL: $url');
    
    try {
      final response = await http.get(url);
      
      print('📡 OSRM API Response Status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('✅ OSRM route calculation successful');
        
        if (data['code'] == 'Ok' && data['routes'] != null && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          print('📏 Route distance: ${route['distance']} meters');
          print('⏱️ Route time: ${route['duration']} seconds');
          
          _drawRoute(route);
          _calculateDistanceDuration(route);
        } else {
          print('❌ No route found in OSRM response');
          _showRouteError('No route found between these locations');
        }
      } else {
        print('❌ OSRM API error: ${response.statusCode}');
        print('❌ Response body: ${response.body}');
        _showRouteError('Failed to calculate route. Please try again.');
      }
    } catch (e) {
      print('❌ OSRM route error: $e');
      _showRouteError('Network error. Please check your connection.');
    }
  }

  // DRAW ROUTE - Handle OSRM response format
  void _drawRoute(Map<String, dynamic> routeData) {
    print('🎨 Drawing route on map...');
    
    if (_routeLine != null) {
      _mapController?.removeLine(_routeLine!);
      print('🗑️ Removed existing route line');
    }
    
    List<LatLng> routePoints = [];
    
    // OSRM format: geometry contains coordinates in GeoJSON format
    if (routeData['geometry'] != null && routeData['geometry']['coordinates'] != null) {
      final coordinates = routeData['geometry']['coordinates'] as List<dynamic>;
      print('📐 OSRM route has ${coordinates.length} coordinate points');
      
      routePoints = coordinates.map((coord) {
        // OSRM uses [lng, lat] format, we need [lat, lng]
        return LatLng(coord[1] as double, coord[0] as double);
      }).toList();
    }
    
    if (routePoints.isEmpty) {
      print('❌ No route points found in OSRM response');
      return;
    }
    
    print('🖍️ Adding new route line with ${routePoints.length} points');
    
    _mapController?.addLine(
      LineOptions(
        geometry: routePoints,
        lineColor: '#FF0000', // RED color
        lineWidth: 6.0, // Thicker line
        lineOpacity: 0.9,
      ),
    ).then((line) {
      _routeLine = line;
      print('✅ Route line drawn successfully on map');
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Route calculated successfully!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }).catchError((error) {
      print('❌ Error drawing route line: $error');
    });
  }

  // CALCULATE DISTANCE AND DURATION
  void _calculateDistanceDuration(Map<String, dynamic> routeData) {
    double distance = 0;
    double duration = 0;
    
    // OSRM format
    if (routeData['distance'] != null) {
      distance = (routeData['distance'] as num).toDouble() / 1000; // Convert to km
      duration = (routeData['duration'] as num).toDouble() / 60; // Convert to minutes
      print('📏 OSRM - Distance: ${routeData['distance']}m, Duration: ${routeData['duration']}s');
    }
    
    print('📏 Final distance: ${distance.toStringAsFixed(1)} km');
    print('⏱️ Final duration: ${duration.toStringAsFixed(0)} min');
    
    setState(() {
      _distance = distance > 0 ? '${distance.toStringAsFixed(1)} km' : 'Calculating...';
      _duration = duration > 0 ? '${duration.toStringAsFixed(0)} min' : 'Calculating...';
    });
    
    print('✅ UI updated - Distance: $_distance, Duration: $_duration');
  }

  // REVERSE GEOCODING - Using Nominatim (FREE)
  Future<String?> _reverseGeocode(LatLng point) async {
    print('🔄 Reverse geocoding for: ${point.latitude}, ${point.longitude} using Nominatim');
    
    final url = Uri.parse(
      '$_nominatimUrl/reverse?format=json&lat=${point.latitude}&lon=${point.longitude}&zoom=18&addressdetails=1'
    );
    
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final displayName = data['display_name'] as String?;
        
        if (displayName != null) {
          print('✅ Reverse geocode successful: $displayName');
          return displayName;
        }
      } else {
        print('❌ Nominatim reverse geocode error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Reverse geocode error: $e');
    }
    
    return null;
  }

  // Show route error
  void _showRouteError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 3),
      ),
    );
  }

  // Show location search dialog
  void _showSearchDialog(bool isPickup) {
    print('🔍 Showing search dialog for ${isPickup ? 'pickup' : 'destination'}');
    
    showDialog(
      context: context,
      builder: (context) => LocationSearchDialog(
        onPlaceSelected: (place) {
          print('📍 Place selected from search: ${place['display_name']}');
          
          final latLng = LatLng(place['latitude'], place['longitude']);
          final placeName = place['display_name'] ?? 'Selected Location';
          final area = place['area'] ?? '';
          
          if (isPickup) {
            setState(() {
              _pickupLocation = latLng;
              _pickupName = area.isNotEmpty ? '$placeName, $area' : placeName;
            });
            _addPickupMarker();
            print('✅ Pickup location set to: $_pickupName');
          } else {
            setState(() {
              _destinationLocation = latLng;
              _destinationName = area.isNotEmpty ? '$placeName, $area' : placeName;
            });
            _addDestinationMarker(latLng);
            print('✅ Destination location set to: $_destinationName');
          }
          
          // If both locations are set, calculate route
          if (_pickupLocation != null && _destinationLocation != null) {
            print('🔄 Both locations set, calculating route...');
            _getRoute(_pickupLocation!, _destinationLocation!);
          }
          
          // Move camera to selected location
          _mapController?.animateCamera(
            CameraUpdate.newLatLngZoom(latLng, 15),
          );
          
          // AUTO CLOSE: Navigate back automatically after selection
          Navigator.pop(context);
          print('✅ Search dialog closed automatically');
        },
        searchAutocomplete: _searchAutocomplete,
      ),
    );
  }

  // Show ride details dialog
  void _showRideDetailsDialog() {
    print('🚗 Showing RideDetailsDialog...');
    print('📊 Ride Details - Pickup: $_pickupName, Destination: $_destinationName');
    print('📊 Ride Details - Distance: $_distance, Duration: $_duration');
    
    if (_destinationLocation == null) {
      print('❌ Cannot show dialog: Destination location is null');
      return;
    }
    
    if (_distance.isEmpty) {
      print('❌ Cannot show dialog: Distance is empty');
      return;
    }
    
    showDialog(
      context: context,
      builder: (context) {
        print('✅ RideDetailsDialog builder called');
        return RideDetailsDialog(
          pickupName: _pickupName,
          destinationName: _destinationName,
          distance: _distance,
          duration: _duration,
          onConfirm: () {
            // Handle ride confirmation
            print('✅ Ride confirmed!');
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Ride confirmed!')),
            );
          },
        );
      },
    ).then((value) {
      print('✅ RideDetailsDialog closed with value: $value');
    });
  }

  @override
  Widget build(BuildContext context) {
    print('🏗️ Building widget tree...');
    print('📍 Current state - Pickup: $_pickupLocation, Destination: $_destinationLocation');
    print('📍 Current names - Pickup: $_pickupName, Destination: $_destinationName');
    print('📏 Current distance: $_distance, duration: $_duration');
    
    return Scaffold(
      body: Stack(
        children: [
          // Map with OpenStreetMap tiles
          MaplibreMap(
            initialCameraPosition: CameraPosition(
              target: _currentLocation ?? LatLng(23.8103, 90.4125),
              zoom: 12,
            ),
            onMapCreated: (controller) {
              print('🗺️ Map created successfully with OpenStreetMap');
              _mapController = controller;
              _loadCustomMarkers().then((_) {
                print('✅ Custom markers loaded in onMapCreated');
                if (_currentLocation != null) {
                  _addCurrentLocationMarker();
                }
                if (_pickupLocation != null) {
                  _addPickupMarker();
                }
                if (_destinationLocation != null) {
                  _addDestinationMarker(_destinationLocation!);
                }
              });
            },
            styleString: '''
            {
              "version": 8,
              "sources": {
                "osm-tiles": {
                  "type": "raster",
                  "tiles": ["$_osmTileUrl"],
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
              print('🗺️ Map tapped at: ${latLng.latitude}, ${latLng.longitude}');
              // Set destination on map tap
              setState(() {
                _destinationLocation = latLng;
                _destinationName = 'Selected Location';
              });
              _addDestinationMarker(latLng);
              
              // Get address for tapped location
              _reverseGeocode(latLng).then((address) {
                if (address != null) {
                  setState(() {
                    _destinationName = address;
                  });
                }
              });
              
              // If pickup is set, calculate route
              if (_pickupLocation != null) {
                print('🔄 Pickup exists, calculating route from map tap...');
                _getRoute(_pickupLocation!, latLng);
              } else {
                print('ℹ️ No pickup set yet, only setting destination');
              }
            },
          ),
          
          // Top Search Bar
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Container(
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
                children: [
                  // Pickup Location
                  ListTile(
                    leading: Icon(Icons.my_location, color: Colors.green),
                    title: Text(
                      'Pickup Location',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      _pickupName,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Current Location Button
                        IconButton(
                          icon: Icon(Icons.gps_fixed, color: Colors.blue),
                          onPressed: _setPickupToCurrentLocation,
                          tooltip: 'Use Current Location',
                        ),
                        // Clear Button (only show if location is set)
                        if (_pickupLocation != null && _pickupLocation != _currentLocation)
                          IconButton(
                            icon: Icon(Icons.clear, color: Colors.red),
                            onPressed: _clearPickupLocation,
                            tooltip: 'Clear Location',
                          ),
                      ],
                    ),
                    onTap: () => _showSearchDialog(true),
                  ),
                  
                  Divider(height: 1),
                  
                  // Destination Location
                  ListTile(
                    leading: Icon(Icons.location_on, color: Colors.red),
                    title: Text(
                      'Destination',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      _destinationName,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Current Location Button
                        IconButton(
                          icon: Icon(Icons.gps_fixed, color: Colors.blue),
                          onPressed: _setDestinationToCurrentLocation,
                          tooltip: 'Use Current Location',
                        ),
                        // Clear Button (only show if location is set)
                        if (_destinationLocation != null && _destinationLocation != _currentLocation)
                          IconButton(
                            icon: Icon(Icons.clear, color: Colors.red),
                            onPressed: _clearDestinationLocation,
                            tooltip: 'Clear Location',
                          ),
                      ],
                    ),
                    onTap: () => _showSearchDialog(false),
                  ),
                ],
              ),
            ),
          ),
          
          // Bottom Ride Info
          if (_destinationLocation != null)
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: GestureDetector(
                onTap: () {
                  print('👆 Bottom ride info tapped');
                  if (_destinationLocation != null) {
                    _showRideDetailsDialog();
                  }
                },
                child: Container(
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
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ride Information',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'From: $_pickupName',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'To: $_destinationName',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Distance: $_distance'),
                            Text('Duration: $_duration'),
                          ],
                        ),
                        SizedBox(height: 15),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _destinationLocation != null ? Colors.blue : Colors.grey,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _destinationLocation != null ? () {
                              print('🔄 Confirm Ride button pressed');
                              _showRideDetailsDialog();
                            } : null,
                            child: Text('Confirm Ride'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      
      // Current Location FAB - Colorful
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          print('📍 FAB pressed - getting current location');
          _getCurrentLocation();
        },
        child: Icon(Icons.my_location, color: Colors.white),
        backgroundColor: Colors.blue,
        tooltip: 'Current Location',
      ),
    );
  }
}

// Location Search Dialog
/*  class LocationSearchDialog extends StatefulWidget {
  final Function(Map<String, dynamic>) onPlaceSelected;
  final Future<List<dynamic>> Function(String) searchAutocomplete;

  const LocationSearchDialog({
    required this.onPlaceSelected,
    required this.searchAutocomplete,
  });

  @override
  _LocationSearchDialogState createState() => _LocationSearchDialogState();
}

class _LocationSearchDialogState extends State<LocationSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _searchResults = [];
  bool _isSearching = false;

  void _performSearch(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    final results = await widget.searchAutocomplete(query);
    
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Container(
        height: 500,
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back),
                  onPressed: () => Navigator.pop(context),
                ),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search for a location in Bangladesh...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onChanged: _performSearch,
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            Expanded(
              child: _isSearching
                  ? Center(child: CircularProgressIndicator())
                  : _searchResults.isEmpty
                      ? Center(
                          child: Text(
                            _searchController.text.isEmpty
                                ? 'Start typing to search locations in Bangladesh'
                                : 'No results found',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _searchResults.length,
                          itemBuilder: (context, index) {
                            final place = _searchResults[index];
                            return ListTile(
                              leading: Icon(Icons.location_on, color: Colors.blue),
                              title: Text(place['display_name']?.toString() ?? 'Unknown address'),
                              subtitle: Text(place['area']?.toString() ?? ''),
                              onTap: () {
                                widget.onPlaceSelected(place);
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}   */


// Enhanced Location Search Dialog with better UI
/*  class LocationSearchDialog extends StatefulWidget {
  final Function(Map<String, dynamic>) onPlaceSelected;
  final Future<List<dynamic>> Function(String) searchAutocomplete;

  const LocationSearchDialog({
    required this.onPlaceSelected,
    required this.searchAutocomplete,
  });

  @override
  _LocationSearchDialogState createState() => _LocationSearchDialogState();
}

class _LocationSearchDialogState extends State<LocationSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<dynamic> _searchResults = [];
  bool _isSearching = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.requestFocus();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _performSearch(String query) {
    // Cancel previous timer
    _debounceTimer?.cancel();
    
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    // Debounce search to avoid too many API calls
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      setState(() {
        _isSearching = true;
      });

      final results = await widget.searchAutocomplete(query);
      
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    });
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchResults = [];
      _isSearching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      elevation: 10,
      backgroundColor: Colors.white,
      child: Container(
        height: 600,
        padding: const EdgeInsets.all(0),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.blue),
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Back',
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Search Location',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, color: Colors.grey),
                      onPressed: _clearSearch,
                      tooltip: 'Clear search',
                    ),
                ],
              ),
            ),
            
            // Search Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    Icon(Icons.search, color: Colors.grey.shade600),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        decoration: const InputDecoration(
                          hintText: 'Search for places, addresses...',
                          border: InputBorder.none,
                          hintStyle: TextStyle(color: Colors.grey),
                        ),
                        style: const TextStyle(fontSize: 16),
                        onChanged: _performSearch,
                      ),
                    ),
                    if (_isSearching)
                      const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            
            // Search Results
            Expanded(
              child: _buildResultsList(),
            ),
            
            // Footer
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue.shade400, size: 16),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Search for places, addresses, or landmarks',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsList() {
    if (_isSearching) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text(
              'Searching...',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    if (_searchController.text.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.location_on_outlined,
            size: 64,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            'Search for locations',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Enter an address, place name, or landmark',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      );
    }

    if (_searchResults.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 64,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            'No results found',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try different search terms or check spelling',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(0),
      itemCount: _searchResults.length,
      separatorBuilder: (context, index) => Divider(height: 1, color: Colors.grey.shade200),
      itemBuilder: (context, index) {
        final place = _searchResults[index];
        return _buildResultItem(place, index);
      },
    );
  }

  Widget _buildResultItem(Map<String, dynamic> place, int index) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          widget.onPlaceSelected(place);
        },
        splashColor: Colors.blue.shade50,
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.location_on,
                  color: Colors.blue.shade600,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place['display_name']?.toString() ?? 'Unknown location',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (place['area']?.toString().isNotEmpty ?? false) ...[
                      const SizedBox(height: 4),
                      Text(
                        place['area']?.toString() ?? '',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      'Lat: ${place['latitude']?.toStringAsFixed(4)}, Lng: ${place['longitude']?.toStringAsFixed(4)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Colors.grey.shade400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}   */

// Enhanced Location Search Dialog with error handling   
  


  */