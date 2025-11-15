import 'dart:math';
import 'package:ride_sharings/models/location_model.dart';

class PricingService {
  // Comprehensive fare structure
  static const Map<String, double> _baseFares = {
    'bike': 20.0,  // Increased base fare
    'cng': 35.0,
    'car': 50.0,
  };

  static const Map<String, double> _distanceRates = {
    'bike': 15.0,  // per km
    'cng': 22.0,   // per km  
    'car': 30.0,   // per km
  };

  static const Map<String, double> _timeRates = {
    'bike': 2.5,   // per minute
    'cng': 4.0,    // per minute
    'car': 6.0,    // per minute
  };

  static const Map<String, double> _minFares = {
    'bike': 50.0,
    'cng': 80.0,
    'car': 120.0,
  };

  static const Map<String, double> _maxFares = {
    'bike': 500.0,
    'cng': 800.0,
    'car': 1200.0,
  };

  // Additional fees
  static const double _bookingFee = 10.0;
  static const double _serviceFeeRate = 0.10; // 10% service fee
  static const double _peakHourSurcharge = 0.20; // 20% during peak hours
  static const double _lateNightSurcharge = 0.15; // 15% late night
  static const double _waitingFeePerMinute = 5.0; // After 3 minutes waiting

  // Peak hours (7-10 AM, 5-8 PM)
  static final List<DurationRange> _peakHours = [
    DurationRange(start: Duration(hours: 7), end: Duration(hours: 10)),
    DurationRange(start: Duration(hours: 17), end: Duration(hours: 20)),
  ];

  // Late night hours (10 PM - 5 AM)
  static final DurationRange _lateNightHours = DurationRange(
    start: Duration(hours: 22),
    end: Duration(hours: 5),
  );

  // Enhanced pricing calculation
  static FareCalculation calculateFare({
    required String vehicleType,
    required double distance, // in kilometers
    required double duration, // in minutes
    required DateTime rideTime,
    int waitingTime = 0, // in minutes
    double surgeMultiplier = 1.0,
    bool hasTolls = false,
    double tollAmount = 0.0,
    String paymentMethod = 'cash',
  }) {
    // Validate inputs
    if (distance <= 0 || duration <= 0) {
      throw ArgumentError('Distance and duration must be positive');
    }

    if (!_baseFares.containsKey(vehicleType)) {
      throw ArgumentError('Invalid vehicle type: $vehicleType');
    }

    // Get base rates
    final baseFare = _baseFares[vehicleType]!;
    final distanceRate = _distanceRates[vehicleType]!;
    final timeRate = _timeRates[vehicleType]!;
    final minFare = _minFares[vehicleType]!;

    // Calculate base components
    final distanceFare = distance * distanceRate;
    final timeFare = duration * timeRate;

    // Calculate surcharges
    final peakSurcharge = _calculatePeakHourSurcharge(rideTime, baseFare + distanceFare + timeFare);
    final lateNightSurcharge = _calculateLateNightSurcharge(rideTime, baseFare + distanceFare + timeFare);
    final waitingFee = _calculateWaitingFee(waitingTime);

    // Calculate subtotal
    double subtotal = baseFare + distanceFare + timeFare + peakSurcharge + lateNightSurcharge + waitingFee;

    // Apply surge pricing
    final surgeAmount = _calculateSurgeAmount(subtotal, surgeMultiplier);
    subtotal += surgeAmount;

    // Add tolls if any
    if (hasTolls) {
      subtotal += tollAmount;
    }

    // Calculate additional fees
    final bookingFee = _bookingFee;
    final serviceFee = subtotal * _serviceFeeRate;

    // Calculate total
    double total = subtotal + bookingFee + serviceFee;

    // Apply minimum and maximum fare limits
    total = max(total, minFare);
    total = min(total, _maxFares[vehicleType]!);

    // Round to nearest 5 Taka for cash payments
    if (paymentMethod == 'cash') {
      total = (total / 5).ceil() * 5.0;
    }

    return FareCalculation(
      baseFare: baseFare,
      distanceFare: distanceFare,
      timeFare: timeFare,
      peakSurcharge: peakSurcharge,
      lateNightSurcharge: lateNightSurcharge,
      waitingFee: waitingFee,
      surgeAmount: surgeAmount,
      bookingFee: bookingFee,
      serviceFee: serviceFee,
      tollAmount: tollAmount,
      subtotal: subtotal,
      total: total,
      currency: 'BDT',
      breakdown: _generateBreakdown(
        baseFare,
        distanceFare,
        timeFare,
        peakSurcharge,
        lateNightSurcharge,
        waitingFee,
        surgeAmount,
        bookingFee,
        serviceFee,
        tollAmount,
        subtotal,
        total,
      ),
    );
  }

  // Calculate peak hour surcharge
  static double _calculatePeakHourSurcharge(DateTime rideTime, double baseAmount) {
    final timeOfDay = Duration(
      hours: rideTime.hour,
      minutes: rideTime.minute,
    );

    for (final peakHour in _peakHours) {
      if (_isTimeInRange(timeOfDay, peakHour)) {
        return baseAmount * _peakHourSurcharge;
      }
    }

    return 0.0;
  }

  // Calculate late night surcharge
  static double _calculateLateNightSurcharge(DateTime rideTime, double baseAmount) {
    final timeOfDay = Duration(
      hours: rideTime.hour,
      minutes: rideTime.minute,
    );

    if (_isTimeInRange(timeOfDay, _lateNightHours)) {
      return baseAmount * _lateNightSurcharge;
    }

    return 0.0;
  }

  // Calculate waiting fee (free for first 3 minutes)
  static double _calculateWaitingFee(int waitingTime) {
    if (waitingTime <= 3) return 0.0;
    return (waitingTime - 3) * _waitingFeePerMinute;
  }

  // Calculate surge amount
  static double _calculateSurgeAmount(double baseAmount, double surgeMultiplier) {
    if (surgeMultiplier <= 1.0) return 0.0;
    return baseAmount * (surgeMultiplier - 1.0);
  }

  // Check if time is within range
  static bool _isTimeInRange(Duration time, DurationRange range) {
    if (range.start <= range.end) {
      return time >= range.start && time <= range.end;
    } else {
      // Handle overnight ranges (e.g., 10 PM to 5 AM)
      return time >= range.start || time <= range.end;
    }
  }

  // Generate detailed breakdown
  static Map<String, double> _generateBreakdown(
    double baseFare,
    double distanceFare,
    double timeFare,
    double peakSurcharge,
    double lateNightSurcharge,
    double waitingFee,
    double surgeAmount,
    double bookingFee,
    double serviceFee,
    double tollAmount,
    double subtotal,
    double total,
  ) {
    return {
      'base_fare': baseFare,
      'distance_fare': distanceFare,
      'time_fare': timeFare,
      'peak_surcharge': peakSurcharge,
      'late_night_surcharge': lateNightSurcharge,
      'waiting_fee': waitingFee,
      'surge_amount': surgeAmount,
      'booking_fee': bookingFee,
      'service_fee': serviceFee,
      'toll_amount': tollAmount,
      'subtotal': subtotal,
      'total': total,
    };
  }

  // Calculate surge multiplier based on demand and supply
  static double calculateSurgeMultiplier({
    required int availableDrivers,
    required int rideRequests,
    required DateTime time,
    required String area,
  }) {
    if (availableDrivers == 0) return 2.5; // Maximum surge when no drivers

    double demandRatio = rideRequests / max(availableDrivers, 1);
    
    // Base surge calculation
    double surge = 1.0;
    
    if (demandRatio > 3.0) {
      surge = 2.0;
    } else if (demandRatio > 2.0) {
      surge = 1.7;
    } else if (demandRatio > 1.5) {
      surge = 1.4;
    } else if (demandRatio > 1.2) {
      surge = 1.2;
    } else if (demandRatio > 1.0) {
      surge = 1.1;
    }

    // Apply time-based adjustments
    surge = _applyTimeBasedSurge(surge, time);
    
    // Apply area-based adjustments (premium areas might have higher base rates)
    surge = _applyAreaBasedSurge(surge, area);

    return surge.clamp(1.0, 3.0); // Cap surge between 1.0x and 3.0x
  }

  static double _applyTimeBasedSurge(double surge, DateTime time) {
    final hour = time.hour;
    
    // Friday evening and weekend surges
    if (time.weekday == DateTime.friday && hour >= 17 && hour <= 22) {
      surge *= 1.2;
    } else if (time.weekday == DateTime.saturday || time.weekday == DateTime.sunday) {
      if (hour >= 12 && hour <= 18) {
        surge *= 1.15;
      }
    }

    // Holiday season surge (December)
    if (time.month == 12) {
      surge *= 1.1;
    }

    return surge;
  }

  static double _applyAreaBasedSurge(double surge, String area) {
    // Premium areas might have higher base pricing
    final premiumAreas = ['Gulshan', 'Banani', 'Baridhara', 'Dhanmondi Lake'];
    final commercialAreas = ['Motijheel', 'Kawran Bazar', 'Farmgate'];
    
    if (premiumAreas.any((premiumArea) => area.toLowerCase().contains(premiumArea.toLowerCase()))) {
      surge *= 1.1;
    } else if (commercialAreas.any((commercialArea) => area.toLowerCase().contains(commercialArea.toLowerCase()))) {
      surge *= 1.05;
    }
    
    return surge;
  }

  // Estimate fare for display before booking
  static FareEstimate estimateFare({
    required String vehicleType,
    required double distance,
    required double duration,
    required DateTime estimatedTime,
  }) {
    final minFare = calculateFare(
      vehicleType: vehicleType,
      distance: distance,
      duration: duration,
      rideTime: estimatedTime,
      surgeMultiplier: 1.0, // Minimum surge
    );

    final maxFare = calculateFare(
      vehicleType: vehicleType,
      distance: distance,
      duration: duration,
      rideTime: estimatedTime,
      surgeMultiplier: 1.5, // Typical maximum surge
    );

    return FareEstimate(
      minFare: minFare.total,
      maxFare: maxFare.total,
      currency: 'BDT',
      vehicleType: vehicleType,
      estimatedDuration: duration,
      estimatedDistance: distance,
    );
  }

  // Calculate cancellation fees
  static double calculateCancellationFee({
    required String vehicleType,
    required Duration timeSinceAcceptance,
    required String cancelledBy,
  }) {
    if (cancelledBy == 'driver') return 0.0; // No fee if driver cancels

    // No fee if cancelled within 2 minutes of acceptance
    if (timeSinceAcceptance.inMinutes <= 2) return 0.0;

    // Partial fee after 2 minutes
    if (timeSinceAcceptance.inMinutes <= 5) {
      return _minFares[vehicleType]! * 0.25; // 25% of minimum fare
    }

    // Full minimum fare after 5 minutes
    return _minFares[vehicleType]! * 0.5; // 50% of minimum fare
  }
}

// Supporting data classes
class FareCalculation {
  final double baseFare;
  final double distanceFare;
  final double timeFare;
  final double peakSurcharge;
  final double lateNightSurcharge;
  final double waitingFee;
  final double surgeAmount;
  final double bookingFee;
  final double serviceFee;
  final double tollAmount;
  final double subtotal;
  final double total;
  final String currency;
  final Map<String, double> breakdown;

  FareCalculation({
    required this.baseFare,
    required this.distanceFare,
    required this.timeFare,
    required this.peakSurcharge,
    required this.lateNightSurcharge,
    required this.waitingFee,
    required this.surgeAmount,
    required this.bookingFee,
    required this.serviceFee,
    required this.tollAmount,
    required this.subtotal,
    required this.total,
    required this.currency,
    required this.breakdown,
  });

  @override
  String toString() {
    return 'FareCalculation(total: $total $currency)';
  }
}

class FareEstimate {
  final double minFare;
  final double maxFare;
  final String currency;
  final String vehicleType;
  final double estimatedDuration;
  final double estimatedDistance;

  FareEstimate({
    required this.minFare,
    required this.maxFare,
    required this.currency,
    required this.vehicleType,
    required this.estimatedDuration,
    required this.estimatedDistance,
  });

  @override
  String toString() {
    return 'FareEstimate($minFare - $maxFare $currency)';
  }
}

class DurationRange {
  final Duration start;
  final Duration end;

  DurationRange({required this.start, required this.end});
}