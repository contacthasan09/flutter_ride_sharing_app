import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String phoneNumber;
  final String role; // 'user' or 'driver'
  final bool isEmailVerified;
  final bool isApproved;
  final String authProvider;
  final Timestamp? createdAt;
  final String? fcmToken;
  final int? fcmTokenUpdatedAt;
  final bool isOnline;
  final double? rating;
  final int totalRides;
  final Map<String, dynamic>? vehicleInfo;
  final String? photoUrl;

    // Add phone getter for compatibility
  String get phone => phoneNumber;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    required this.phoneNumber,
    required this.role,
    required this.isEmailVerified,
    required this.isApproved,
    required this.authProvider,
    this.createdAt,
    this.fcmToken,
    this.fcmTokenUpdatedAt,
    this.isOnline = false,
    this.rating,
    this.totalRides = 0,
    this.vehicleInfo,
    this.photoUrl,
  });

  factory UserModel.fromMap(Map<String, dynamic> data) {
    try {
      return UserModel(
        uid: _parseString(data['uid']),
        email: _parseString(data['email']),
        name: _parseString(data['name']),
        phoneNumber: _parseString(data['phoneNumber']),
        role: _parseString(data['role'], defaultValue: 'user'),
        isEmailVerified: data['isEmailVerified'] == true,
        isApproved: data['isApproved'] == true,
        authProvider: _parseString(data['authProvider'], defaultValue: 'email'),
        createdAt: data['createdAt'] is Timestamp ? data['createdAt'] : null,
        fcmToken: _parseString(data['fcmToken']),
        fcmTokenUpdatedAt: data['fcmTokenUpdatedAt'] is int ? data['fcmTokenUpdatedAt'] as int : null,
        isOnline: data['isOnline'] == true,
        rating: data['rating']?.toDouble(),
        totalRides: data['totalRides'] ?? 0,
        vehicleInfo: data['vehicleInfo'] != null 
            ? Map<String, dynamic>.from(data['vehicleInfo'])
            : null,
        photoUrl: _parseString(data['photoUrl']),
      );
    } catch (e) {
      print('❌ Error parsing UserModel: $e');
      rethrow;
    }
  }

  static String _parseString(dynamic value, {String defaultValue = ''}) {
    if (value == null) return defaultValue;
    if (value is String) return value;
    return value.toString();
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'uid': uid,
      'email': email,
      'name': name,
      'phoneNumber': phoneNumber,
      'role': role,
      'isEmailVerified': isEmailVerified,
      'isApproved': isApproved,
      'authProvider': authProvider,
      'isOnline': isOnline,
      'totalRides': totalRides,
    };

    if (createdAt != null) map['createdAt'] = createdAt;
    if (fcmToken != null) map['fcmToken'] = fcmToken;
    if (fcmTokenUpdatedAt != null) map['fcmTokenUpdatedAt'] = fcmTokenUpdatedAt;
    if (rating != null) map['rating'] = rating;
    if (vehicleInfo != null) map['vehicleInfo'] = vehicleInfo;
    if (photoUrl != null) map['photoUrl'] = photoUrl;

    return map;
  }

  UserModel copyWith({
    String? uid,
    String? email,
    String? name,
    String? phoneNumber,
    String? role,
    bool? isEmailVerified,
    bool? isApproved,
    String? authProvider,
    Timestamp? createdAt,
    String? fcmToken,
    int? fcmTokenUpdatedAt,
    bool? isOnline,
    double? rating,
    int? totalRides,
    Map<String, dynamic>? vehicleInfo,
    String? photoUrl,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      isApproved: isApproved ?? this.isApproved,
      authProvider: authProvider ?? this.authProvider,
      createdAt: createdAt ?? this.createdAt,
      fcmToken: fcmToken ?? this.fcmToken,
      fcmTokenUpdatedAt: fcmTokenUpdatedAt ?? this.fcmTokenUpdatedAt,
      isOnline: isOnline ?? this.isOnline,
      rating: rating ?? this.rating,
      totalRides: totalRides ?? this.totalRides,
      vehicleInfo: vehicleInfo ?? this.vehicleInfo,
      photoUrl: photoUrl ?? this.photoUrl,
    );
  }

  bool get isDriver => role == 'driver';
  bool get isUser => role == 'user';

  @override
  String toString() {
    return 'UserModel(uid: $uid, email: $email, name: $name, role: $role, isOnline: $isOnline)';
  }
}