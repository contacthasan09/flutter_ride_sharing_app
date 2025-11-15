import 'package:ride_sharings/models/location_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RideModel {
  final String rideId;
  final String userId;
  final String userName;
  final String userPhone;
  final String? driverId; 
  final String? driverName;
  final String? driverPhone;
  final String pickupName;
  final String destinationName;
  final LocationPoint pickupLocation;
  final LocationPoint destinationLocation;
  final LocationPoint? driverLocation;
  final DateTime? driverLocationUpdatedAt;
  final List<LocationPoint> driverLocationHistory;
  final String vehicleType;
  final double distance;
  final double duration;
  final double fare;
  final String status; // requested, accepted, ongoing, completed, cancelled
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? acceptedAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final String paymentMethod;
  final bool paymentCompleted;
  final String? cancellationReason;
  final String? cancelledBy; // 'user' or 'driver'
  final double? userRating;
  final double? driverRating;
  final String? userFeedback;
  final String? driverFeedback;
  // Enhanced pricing fields
  final Map<String, dynamic>? fareBreakdown;
  final double? surgeMultiplier;
  final double? cancellationFee;
  final Map<String, dynamic>? additionalData;
  // Real-time tracking fields
  final double? estimatedArrivalTime;
  final String? polylinePoints;
  final String? driverVehicleNumber;
  final String? driverVehicleModel;
  final String? driverPhotoUrl;

  RideModel({
    required this.rideId,
    required this.userId,
    required this.userName,
    required this.userPhone,
    this.driverId,
    this.driverName,
    this.driverPhone,
    required this.pickupName,
    required this.destinationName,
    required this.pickupLocation,
    required this.destinationLocation,
    this.driverLocation,
    this.driverLocationUpdatedAt,
    this.driverLocationHistory = const [],
    required this.vehicleType,
    required this.distance,
    required this.duration,
    required this.fare,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.acceptedAt,
    this.startedAt,
    this.completedAt,
    this.cancelledAt,
    this.paymentMethod = 'cash',
    this.paymentCompleted = false,
    this.cancellationReason,
    this.cancelledBy,
    this.userRating,
    this.driverRating,
    this.userFeedback,
    this.driverFeedback,
    this.fareBreakdown,
    this.surgeMultiplier,
    this.cancellationFee,
    this.additionalData,
    this.estimatedArrivalTime,
    this.polylinePoints,
    this.driverVehicleNumber,
    this.driverVehicleModel,
    this.driverPhotoUrl,
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'rideId': rideId,
      'userId': userId,
      'userName': userName,
      'userPhone': userPhone,
      'driverId': driverId,
      'driverName': driverName,
      'driverPhone': driverPhone,
      'pickupName': pickupName,
      'destinationName': destinationName,
      'pickupLocation': pickupLocation.toMap(),
      'destinationLocation': destinationLocation.toMap(),
      'driverLocation': driverLocation?.toMap(),
      'driverLocationUpdatedAt': driverLocationUpdatedAt?.millisecondsSinceEpoch,
      'driverLocationHistory': driverLocationHistory.map((loc) => loc.toMap()).toList(),
      'vehicleType': vehicleType,
      'distance': distance,
      'duration': duration,
      'fare': fare,
      'status': status,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
      'acceptedAt': acceptedAt?.millisecondsSinceEpoch,
      'startedAt': startedAt?.millisecondsSinceEpoch,
      'completedAt': completedAt?.millisecondsSinceEpoch,
      'cancelledAt': cancelledAt?.millisecondsSinceEpoch,
      'paymentMethod': paymentMethod,
      'paymentCompleted': paymentCompleted,
      'cancellationReason': cancellationReason,
      'cancelledBy': cancelledBy,
      'userRating': userRating,
      'driverRating': driverRating,
      'userFeedback': userFeedback,
      'driverFeedback': driverFeedback,
      'fareBreakdown': fareBreakdown,
      'surgeMultiplier': surgeMultiplier,
      'cancellationFee': cancellationFee,
      'additionalData': additionalData,
      'estimatedArrivalTime': estimatedArrivalTime,
      'polylinePoints': polylinePoints,
      'driverVehicleNumber': driverVehicleNumber,
      'driverVehicleModel': driverVehicleModel,
      'driverPhotoUrl': driverPhotoUrl,
    };
    
    // Remove null values
    map.removeWhere((key, value) => value == null);
    return map;
  }

  factory RideModel.fromMap(Map<String, dynamic> map) {
    // Handle location data - both GeoPoint and Map formats
    LocationPoint parseLocation(dynamic locationData) {
      if (locationData is GeoPoint) {
        return LocationPoint(locationData.latitude, locationData.longitude);
      } else if (locationData is Map) {
        return LocationPoint.fromMap(Map<String, dynamic>.from(locationData));
      } else {
        throw Exception('Invalid location data format');
      }
    }

    LocationPoint? parseOptionalLocation(dynamic locationData) {
      if (locationData == null) return null;
      if (locationData is GeoPoint) {
        return LocationPoint(locationData.latitude, locationData.longitude);
      } else if (locationData is Map) {
        return LocationPoint.fromMap(Map<String, dynamic>.from(locationData));
      }
      return null;
    }

    List<LocationPoint> parseLocationHistory(dynamic historyData) {
      if (historyData == null) return [];
      if (historyData is List) {
        return historyData.map((loc) => parseLocation(loc)).toList();
      }
      return [];
    }

    return RideModel(
      rideId: map['rideId'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? 'User',
      userPhone: map['userPhone'] ?? '',
      driverId: map['driverId'],
      driverName: map['driverName'],
      driverPhone: map['driverPhone'],
      pickupName: map['pickupName'] ?? '',
      destinationName: map['destinationName'] ?? '',
      pickupLocation: parseLocation(map['pickupLocation']),
      destinationLocation: parseLocation(map['destinationLocation']),
      driverLocation: parseOptionalLocation(map['driverLocation']),
      driverLocationUpdatedAt: map['driverLocationUpdatedAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['driverLocationUpdatedAt'])
          : null,
      driverLocationHistory: parseLocationHistory(map['driverLocationHistory']),
      vehicleType: map['vehicleType'] ?? 'bike',
      distance: _parseDouble(map['distance']) ?? 0.0,
      duration: _parseDouble(map['duration']) ?? 0.0,
      fare: _parseDouble(map['fare']) ?? 0.0,
      status: map['status'] ?? 'requested',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] ?? DateTime.now().millisecondsSinceEpoch),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] ?? DateTime.now().millisecondsSinceEpoch),
      acceptedAt: map['acceptedAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['acceptedAt'])
          : null,
      startedAt: map['startedAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['startedAt'])
          : null,
      completedAt: map['completedAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['completedAt'])
          : null,
      cancelledAt: map['cancelledAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['cancelledAt'])
          : null,
      paymentMethod: map['paymentMethod'] ?? 'cash',
      paymentCompleted: map['paymentCompleted'] ?? false,
      cancellationReason: map['cancellationReason'],
      cancelledBy: map['cancelledBy'],
      userRating: _parseDouble(map['userRating']),
      driverRating: _parseDouble(map['driverRating']),
      userFeedback: map['userFeedback'],
      driverFeedback: map['driverFeedback'],
      fareBreakdown: map['fareBreakdown'] != null 
          ? Map<String, dynamic>.from(map['fareBreakdown'])
          : null,
      surgeMultiplier: _parseDouble(map['surgeMultiplier']),
      cancellationFee: _parseDouble(map['cancellationFee']),
      additionalData: map['additionalData'] != null
          ? Map<String, dynamic>.from(map['additionalData'])
          : null,
      estimatedArrivalTime: _parseDouble(map['estimatedArrivalTime']),
      polylinePoints: map['polylinePoints'],
      driverVehicleNumber: map['driverVehicleNumber'],
      driverVehicleModel: map['driverVehicleModel'],
      driverPhotoUrl: map['driverPhotoUrl'],
    );
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  RideModel copyWith({
    String? rideId,
    String? userId,
    String? userName,
    String? userPhone,
    String? driverId,
    String? driverName,
    String? driverPhone,
    String? pickupName,
    String? destinationName,
    LocationPoint? pickupLocation,
    LocationPoint? destinationLocation,
    LocationPoint? driverLocation,
    DateTime? driverLocationUpdatedAt,
    List<LocationPoint>? driverLocationHistory,
    String? vehicleType,
    double? distance,
    double? duration,
    double? fare,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? acceptedAt,
    DateTime? startedAt,
    DateTime? completedAt,
    DateTime? cancelledAt,
    String? paymentMethod,
    bool? paymentCompleted,
    String? cancellationReason,
    String? cancelledBy,
    double? userRating,
    double? driverRating,
    String? userFeedback,
    String? driverFeedback,
    Map<String, dynamic>? fareBreakdown,
    double? surgeMultiplier,
    double? cancellationFee,
    Map<String, dynamic>? additionalData,
    double? estimatedArrivalTime,
    String? polylinePoints,
    String? driverVehicleNumber,
    String? driverVehicleModel,
    String? driverPhotoUrl,
  }) {
    return RideModel(
      rideId: rideId ?? this.rideId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userPhone: userPhone ?? this.userPhone,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      driverPhone: driverPhone ?? this.driverPhone,
      pickupName: pickupName ?? this.pickupName,
      destinationName: destinationName ?? this.destinationName,
      pickupLocation: pickupLocation ?? this.pickupLocation,
      destinationLocation: destinationLocation ?? this.destinationLocation,
      driverLocation: driverLocation ?? this.driverLocation,
      driverLocationUpdatedAt: driverLocationUpdatedAt ?? this.driverLocationUpdatedAt,
      driverLocationHistory: driverLocationHistory ?? this.driverLocationHistory,
      vehicleType: vehicleType ?? this.vehicleType,
      distance: distance ?? this.distance,
      duration: duration ?? this.duration,
      fare: fare ?? this.fare,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      acceptedAt: acceptedAt ?? this.acceptedAt,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentCompleted: paymentCompleted ?? this.paymentCompleted,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      cancelledBy: cancelledBy ?? this.cancelledBy,
      userRating: userRating ?? this.userRating,
      driverRating: driverRating ?? this.driverRating,
      userFeedback: userFeedback ?? this.userFeedback,
      driverFeedback: driverFeedback ?? this.driverFeedback,
      fareBreakdown: fareBreakdown ?? this.fareBreakdown,
      surgeMultiplier: surgeMultiplier ?? this.surgeMultiplier,
      cancellationFee: cancellationFee ?? this.cancellationFee,
      additionalData: additionalData ?? this.additionalData,
      estimatedArrivalTime: estimatedArrivalTime ?? this.estimatedArrivalTime,
      polylinePoints: polylinePoints ?? this.polylinePoints,
      driverVehicleNumber: driverVehicleNumber ?? this.driverVehicleNumber,
      driverVehicleModel: driverVehicleModel ?? this.driverVehicleModel,
      driverPhotoUrl: driverPhotoUrl ?? this.driverPhotoUrl,
    );
  }

  // Helper methods for ride status
  bool get isActive => status == 'requested' || status == 'accepted' || status == 'ongoing';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';
  bool get isRequested => status == 'requested';
  bool get isAccepted => status == 'accepted';
  bool get isOngoing => status == 'ongoing';
  bool get hasDriver => driverId != null && driverId!.isNotEmpty;

  // Helper methods for pricing information
  double get baseFare => _getFareComponent('base_fare');
  double get distanceFare => _getFareComponent('distance_fare');
  double get timeFare => _getFareComponent('time_fare');
  double get surgeAmount => _getFareComponent('surge_amount');
  double get serviceFee => _getFareComponent('service_fee');
  double get bookingFee => _getFareComponent('booking_fee');
  double get totalWithoutSurge => fare - surgeAmount;

  double _getFareComponent(String component) {
    if (fareBreakdown != null && fareBreakdown!.containsKey(component)) {
      final value = fareBreakdown![component];
      return _parseDouble(value) ?? 0.0;
    }
    return 0.0;
  }

  // Helper method to check if surge pricing is applied
  bool get hasSurgePricing => (surgeMultiplier ?? 1.0) > 1.0;

  // Helper method to get formatted status
  String get formattedStatus {
    switch (status) {
      case 'requested':
        return 'Looking for driver';
      case 'accepted':
        return 'Driver on the way';
      case 'ongoing':
        return 'Trip in progress';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

  // Helper method to get status color
  String get statusColor {
    switch (status) {
      case 'requested':
        return '#FFA500'; // Orange
      case 'accepted':
        return '#008000'; // Green
      case 'ongoing':
        return '#0000FF'; // Blue
      case 'completed':
        return '#808080'; // Gray
      case 'cancelled':
        return '#FF0000'; // Red
      default:
        return '#000000'; // Black
    }
  }

  // Helper method to get ride duration in minutes
  int? get rideDurationInMinutes {
    if (startedAt != null && completedAt != null) {
      return completedAt!.difference(startedAt!).inMinutes;
    }
    return null;
  }

  // Helper method to get waiting time in minutes
  int? get waitingTimeInMinutes {
    if (createdAt != null && acceptedAt != null) {
      return acceptedAt!.difference(createdAt).inMinutes;
    }
    return null;
  }

  // Helper method to check if ride can be rated
  bool get canBeRated => isCompleted && userRating == null;

  // Helper method to check if cancellation fee applies
  bool get hasCancellationFee => cancellationFee != null && cancellationFee! > 0;

  // Helper method to get estimated arrival time
  String? get formattedEstimatedArrival {
    if (estimatedArrivalTime != null) {
      final minutes = estimatedArrivalTime!.round();
      if (minutes <= 1) return 'Arriving now';
      return '${minutes} min';
    }
    return null;
  }

  // Helper method to get vehicle icon
  String get vehicleIcon {
    switch (vehicleType) {
      case 'bike':
        return '🏍️';
      case 'cng':
        return '🛺';
      case 'car':
        return '🚗';
      default:
        return '🚗';
    }
  }

  // Helper method to get vehicle display name
  String get vehicleDisplayName {
    switch (vehicleType) {
      case 'bike':
        return 'Motorcycle';
      case 'cng':
        return 'CNG Auto';
      case 'car':
        return 'Car';
      default:
        return vehicleType;
    }
  }

  // Helper method to check if payment is pending
  bool get isPaymentPending => isCompleted && !paymentCompleted;

  // Helper method to get cancellation info
  String get cancellationInfo {
    if (!isCancelled) return '';
    final by = cancelledBy == 'user' ? 'You' : 'Driver';
    final reason = cancellationReason ?? 'No reason provided';
    return 'Cancelled by $by: $reason';
  }

  // Helper method to get formatted fare
  String get formattedFare => '${fare.toStringAsFixed(2)} Taka';

  // Helper method to get formatted distance
  String get formattedDistance => '${distance.toStringAsFixed(1)} km';

  // Helper method to get formatted duration
  String get formattedDuration => '${duration.toStringAsFixed(0)} min';

  // Helper method to check if driver location is recent (within 2 minutes)
  bool get isDriverLocationRecent {
    if (driverLocationUpdatedAt == null) return false;
    final now = DateTime.now();
    return now.difference(driverLocationUpdatedAt!).inMinutes <= 2;
  }

  // Helper method to get ride progress percentage (0-100)
  double get progressPercentage {
    switch (status) {
      case 'requested':
        return 0.2;
      case 'accepted':
        return 0.4;
      case 'ongoing':
        return 0.7;
      case 'completed':
        return 1.0;
      case 'cancelled':
        return 0.0;
      default:
        return 0.0;
    }
  }

  // Helper method to check if ride can be cancelled
  bool get canBeCancelled => isRequested || isAccepted;

  // Helper method to check if ride is in progress
  bool get isInProgress => isAccepted || isOngoing;

  // Helper method to get driver info for display
  String get driverInfo {
    if (driverName == null) return 'Driver not assigned';
    return '$driverName • ${driverVehicleModel ?? vehicleDisplayName}';
  }

  // Helper method to create a new ride request
  factory RideModel.createRequest({
    required String rideId,
    required String userId,
    required String userName,
    required String userPhone,
    required String pickupName,
    required String destinationName,
    required LocationPoint pickupLocation,
    required LocationPoint destinationLocation,
    required String vehicleType,
    required double distance,
    required double duration,
    required double fare,
  }) {
    return RideModel(
      rideId: rideId,
      userId: userId,
      userName: userName,
      userPhone: userPhone,
      pickupName: pickupName,
      destinationName: destinationName,
      pickupLocation: pickupLocation,
      destinationLocation: destinationLocation,
      vehicleType: vehicleType,
      distance: distance,
      duration: duration,
      fare: fare,
      status: 'requested',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  // Convert to simplified map for notifications
  Map<String, dynamic> toNotificationMap() {
    return {
      'rideId': rideId,
      'userId': userId,
      'userName': userName,
      'pickupName': pickupName,
      'destinationName': destinationName,
      'vehicleType': vehicleType,
      'fare': fare,
      'distance': distance,
      'pickupLocation': pickupLocation.toMap(),
      'status': status,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }

  @override
  String toString() {
    return 'RideModel(rideId: $rideId, status: $status, fare: $fare, vehicleType: $vehicleType, user: $userName, driver: $driverName)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RideModel && other.rideId == rideId;
  }

  @override
  int get hashCode => rideId.hashCode;
}