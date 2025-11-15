import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ride_sharings/models/notification_model.dart';

class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late FlutterLocalNotificationsPlugin _localNotifications;

  // Singleton pattern
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal() {
    _localNotifications = FlutterLocalNotificationsPlugin();
  }

  // Configuration
  static const _maxRetryCount = 3;
  static const _retryDelay = Duration(seconds: 2);
  static const _notificationLimit = 50;

  // Enhanced initialization with local notifications
  Future<void> initialize({String? currentUserId}) async {
    try {
      print('🔔 Initializing Notification Service...');

      // Initialize local notifications
      await _initializeLocalNotifications();

      // Request permissions with detailed settings
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: true,
        criticalAlert: false,
      );

      _logPermissionStatus(settings.authorizationStatus);

      // Setup message handlers
      _setupMessageHandlers();

      // Subscribe to user topic for free push notifications
      if (currentUserId != null) {
        await _subscribeToUserTopic(currentUserId);
      }

      // Get and log token - with better error handling
      try {
        final token = await getFCMToken();
        if (token != null) {
          print('✅ FCM Token obtained: ${token.substring(0, 20)}...');
          if (currentUserId != null) {
            await saveFCMToken(currentUserId, token);
          }
        }
      } catch (e) {
        print('⚠️ FCM token not available (normal on some devices): $e');
      }

      print('🎉 Notification service initialized successfully');
    } catch (e, stackTrace) {
      print('❌ Error initializing notification service: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }

  // Initialize local notifications for foreground display
  Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    
    await _localNotifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _handleNotificationClickFromLocal(response.payload);
      },
    );
  }

  void _setupMessageHandlers() {
    // Foreground messages - FIXED: Now properly handles foreground notifications
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    
    // Notification clicks when app is in background/terminated
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationClick);
    
    // Background messages
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Setup initial message (app opened from terminated state)
    _handleInitialMessage();
  }

  // FIXED: Proper foreground message handling with local notifications
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('📱 Foreground message received:');
    print('   📍 Message ID: ${message.messageId}');
    print('   🎯 Type: ${message.data['type'] ?? 'unknown'}');
    print('   📢 Title: ${message.notification?.title}');
    print('   📝 Body: ${message.notification?.body}');
    print('   📊 Data: ${message.data}');
    
    // Show local notification for foreground messages
    await _showLocalNotification(message);
    
    // Save to in-app notifications using NotificationModel
    await _saveInAppNotification(message);
  }

  // FIXED: Show local notification for foreground messages
  Future<void> _showLocalNotification(RemoteMessage message) async {
    final data = message.data;
    final type = data['type'] ?? 'general';
    
    // Only show local notification for important message types
    if (type == 'ride_request' || type == 'ride_accepted' || type == 'driver_arrived') {
      final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'ride_sharing_channel',
        'Ride Sharing Notifications',
        channelDescription: 'Notifications for ride requests and updates',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('notification'),
        enableVibration: true,
        vibrationPattern: Int64List.fromList(const [0, 500, 1000, 500]),
      );
      
      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      
      final NotificationDetails details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );
      
      await _localNotifications.show(
        DateTime.now().millisecondsSinceEpoch.remainder(100000),
        message.notification?.title ?? 'Ride Sharing',
        message.notification?.body ?? 'New notification',
        details,
        payload: message.data.toString(),
      );
      
      print('📢 Local notification shown for type: $type');
    }
  }

  void _handleNotificationClick(RemoteMessage message) {
    print('👆 Notification clicked:');
    print('   🎯 Type: ${message.data['type'] ?? 'unknown'}');
    print('   🚗 Ride ID: ${message.data['rideId'] ?? 'N/A'}');
    
    // Handle navigation based on notification type
    _handleNotificationNavigation(message.data);
  }

  void _handleNotificationClickFromLocal(String? payload) {
    if (payload != null) {
      try {
        // Parse payload and handle navigation
        final data = Map<String, dynamic>.from(json.decode(payload));
        _handleNotificationNavigation(data);
      } catch (e) {
        print('❌ Error parsing local notification payload: $e');
      }
    }
  }

  @pragma('vm:entry-point')
  static Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
    print('🌙 Handling background message: ${message.messageId}');
    await NotificationService()._processBackgroundMessage(message);
  }

  Future<void> _processBackgroundMessage(RemoteMessage message) async {
    try {
      final data = message.data;
      final type = data['type'] ?? 'unknown';
      
      print('🔄 Processing background message type: $type');
      
      // Save notification to Firestore using NotificationModel
      await _saveInAppNotification(message);
      
      print('✅ Background message processed successfully');
    } catch (e, stackTrace) {
      print('❌ Error processing background message: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }

  Future<void> _handleInitialMessage() async {
    try {
      RemoteMessage? initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        print('📱 App opened from terminated state via notification');
        _handleNotificationClick(initialMessage);
      }
    } catch (e) {
      print('❌ Error handling initial message: $e');
    }
  }

  // Enhanced notification sending with retry logic and fallbacks
  Future<void> sendNotification({
    required String targetUserId,
    required String title,
    required String body,
    required Map<String, dynamic> data,
    int retryCount = _maxRetryCount,
    bool critical = false,
  }) async {
    for (int attempt = 1; attempt <= retryCount; attempt++) {
      try {
        print('📤 Sending notification attempt $attempt/$retryCount to user: $targetUserId');
        
        // 1. Save to in-app notifications (always works) using NotificationModel
        await _saveInAppNotificationDirect(
          userId: targetUserId,
          title: title,
          body: body,
          data: data,
          critical: critical,
        );

        // 2. Subscribe user to topic for future push notifications
        await _subscribeToUserTopic(targetUserId);

        print('✅ Notification delivered successfully to: $targetUserId');
        return; // Success - exit retry loop
      } catch (e, stackTrace) {
        print('❌ Attempt $attempt failed: $e');
        
        if (attempt == retryCount) {
          print('💥 All retry attempts failed for user: $targetUserId');
          // Even if something fails, in-app notification is saved - so partial success
        } else {
          await Future.delayed(_retryDelay * attempt);
        }
      }
    }
  }

  // UPDATED: Save in-app notification using NotificationModel structure
  Future<void> _saveInAppNotification(RemoteMessage message) async {
    try {
      final data = message.data;
      final userId = data['userId'] ?? data['targetUserId'];
      
      if (userId != null) {
        final notificationModel = NotificationModel(
          id: '', // Firestore will generate ID
          userId: userId,
          title: message.notification?.title ?? 'Ride Sharing',
          body: message.notification?.body ?? 'New notification',
          data: data,
          type: data['type'] ?? 'general',
          createdAt: DateTime.now(),
          read: false,
          isSystemNotification: true,
          source: 'push',
          critical: data['critical']?.toString().toLowerCase() == 'true' || false,
          priority: data['critical']?.toString().toLowerCase() == 'true' ? 'high' : 'normal',
          messageId: message.messageId,
        );

        await _firestore.collection('notifications').doc().set(notificationModel.toMap());
        
        print('💾 In-app notification saved for user: $userId');
      }
    } catch (e, stackTrace) {
      print('❌ Error saving in-app notification: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }

  // UPDATED: Save direct in-app notification using NotificationModel structure
  Future<void> _saveInAppNotificationDirect({
    required String userId,
    required String title,
    required String body,
    required Map<String, dynamic> data,
    bool critical = false,
  }) async {
    try {
      final notificationModel = NotificationModel(
        id: '', // Firestore will generate ID
        userId: userId,
        title: title,
        body: body,
        data: data,
        type: data['type'] ?? 'general',
        createdAt: DateTime.now(),
        read: false,
        isSystemNotification: true,
        source: 'direct',
        critical: critical,
        priority: critical ? 'high' : 'normal',
      );

      await _firestore.collection('notifications').doc().set(notificationModel.toMap());
    } catch (e) {
      print('❌ Error saving direct in-app notification: $e');
      rethrow;
    }
  }

  // NEW: Get NotificationModel from Firestore document
  Future<NotificationModel?> getNotificationById(String notificationId) async {
    try {
      final doc = await _firestore.collection('notifications').doc(notificationId).get();
      if (doc.exists) {
        return NotificationModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      print('❌ Error getting notification by ID: $e');
      return null;
    }
  }

  // NEW: Stream of NotificationModel list for real-time updates
  Stream<List<NotificationModel>> getUserNotificationsAsModel(String userId) {
    return _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(_notificationLimit)
        .snapshots()
        .handleError((error) {
          print('❌ Error in notifications stream: $error');
        })
        .map((snapshot) => snapshot.docs
            .map((doc) => NotificationModel.fromFirestore(doc))
            .toList());
  }

  // KEEP EXISTING: Original method for backward compatibility
  Stream<List<Map<String, dynamic>>> getUserNotifications(String userId) {
    return _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(_notificationLimit)
        .snapshots()
        .handleError((error) {
          print('❌ Error in notifications stream: $error');
        })
        .map((snapshot) => snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            ...data,
          };
        }).toList());
  }

  String _getUserTopic(String userId) {
    // Create safe topic name (only alphanumeric and underscores)
    return 'user_${userId.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}';
  }

  void _handleNotificationNavigation(Map<String, dynamic> data) {
    final type = data['type'] ?? 'unknown';
    final rideId = data['rideId'];
    
    print('🧭 Handling navigation for type: $type, rideId: $rideId');
    
    // Use your navigation service here
    switch (type) {
      case 'ride_request':
        _navigateToDriverHome(rideId);
        break;
      case 'ride_accepted':
        _navigateToRideTracking(rideId);
        break;
      case 'ride_started':
        _navigateToRideStarted(rideId);
        break;
      case 'ride_completed':
        _navigateToRideCompleted(rideId, data['fare']);
        break;
      case 'ride_cancelled':
        _navigateToRideCancelled(rideId, data['cancelledBy']);
        break;
      case 'driver_arrived':
        _navigateToDriverArrived(rideId, data['driverName']);
        break;
      case 'payment_success':
        _navigateToPaymentSuccess(rideId, data['amount']);
        break;
      case 'payment_failed':
        _navigateToPaymentFailed(rideId, data['reason']);
        break;
      default:
        _navigateToGenericNotification(data);
        break;
    }
  }

  // Navigation methods - integrate with your app's navigation system
  void _navigateToDriverHome(String? rideId) {
    print('🧭 Navigate to driver home - ride request: $rideId');
    // This should navigate to the ride request screen
  }

  void _navigateToRideTracking(String? rideId) {
    print('🧭 Navigate to ride tracking: $rideId');
  }

  void _navigateToRideStarted(String? rideId) {
    print('🧭 Navigate to ride started: $rideId');
  }

  void _navigateToRideCompleted(String? rideId, String? fare) {
    print('🧭 Navigate to ride completed: $rideId, fare: $fare');
  }

  void _navigateToRideCancelled(String? rideId, String? cancelledBy) {
    print('🧭 Navigate to ride cancelled: $rideId, by: $cancelledBy');
  }

  void _navigateToDriverArrived(String? rideId, String? driverName) {
    print('🧭 Navigate to driver arrived: $rideId, driver: $driverName');
  }

  void _navigateToPaymentSuccess(String? rideId, String? amount) {
    print('🧭 Navigate to payment success: $rideId, amount: $amount');
  }

  void _navigateToPaymentFailed(String? rideId, String? reason) {
    print('🧭 Navigate to payment failed: $rideId, reason: $reason');
  }

  void _navigateToGenericNotification(Map<String, dynamic> data) {
    print('🧭 Navigate to generic notification: $data');
  }

  // Specific notification types for your ride-sharing app
  Future<void> sendRideRequestToDrivers(List<String> driverIds, dynamic ride) async {
    print('📤 Sending ride request to ${driverIds.length} drivers');
    
    // Filter out drivers who are not actually available
    final availableDriverIds = await _filterAvailableDrivers(driverIds);
    
    print('🎯 Filtered to ${availableDriverIds.length} actually available drivers');
    
    for (String driverId in availableDriverIds) {
      await sendNotification(
        targetUserId: driverId,
        title: 'New Ride Request 🚗',
        body: 'New ${ride.vehicleType} ride - ${ride.fare.toStringAsFixed(2)} Taka',
        data: {
          'rideId': ride.rideId,
          'type': 'ride_request',
          'vehicleType': ride.vehicleType,
          'fare': ride.fare.toString(),
          'pickupName': ride.pickupName,
          'distance': ride.distance.toString(),
          'pickupLat': ride.pickupLocation.latitude.toString(),
          'pickupLng': ride.pickupLocation.longitude.toString(),
          'userId': ride.userId,
          'userName': ride.userName,
        },
        critical: true, // Ride requests are critical
      );
    }
  }

  // NEW: Filter to only actually available drivers
  Future<List<String>> _filterAvailableDrivers(List<String> driverIds) async {
    final availableDrivers = <String>[];
    
    for (String driverId in driverIds) {
      try {
        // Check if driver is online and available in driver_locations
        final driverLocationDoc = await _firestore.collection('driver_locations').doc(driverId).get();
        
        if (driverLocationDoc.exists) {
          final data = driverLocationDoc.data() as Map<String, dynamic>;
          final isAvailable = data['isAvailable'] ?? false;
          
          if (isAvailable) {
            // Check if driver has any active rides
            final activeRideQuery = await _firestore
                .collection('rides')
                .where('driverId', isEqualTo: driverId)
                .where('status', whereIn: ['accepted', 'ongoing'])
                .limit(1)
                .get();
            
            if (activeRideQuery.docs.isEmpty) {
              availableDrivers.add(driverId);
            } else {
              print('⚠️ Driver $driverId has active ride - skipping notification');
            }
          } else {
            print('⚠️ Driver $driverId is not available - skipping notification');
          }
        } else {
          print('⚠️ Driver $driverId not found in driver_locations - skipping notification');
        }
      } catch (e) {
        print('❌ Error checking driver availability for $driverId: $e');
      }
    }
    
    return availableDrivers;
  }

  Future<void> sendRideAcceptedNotification(String rideId, String userId, String driverName) async {
    await sendNotification(
      targetUserId: userId,
      title: 'Ride Accepted ✅',
      body: 'Driver $driverName accepted your ride request',
      data: {
        'rideId': rideId,
        'type': 'ride_accepted',
        'driverName': driverName,
      },
      critical: true,
    );
  }

  Future<void> sendRideStartedNotification(String rideId, String userId, String driverName) async {
    await sendNotification(
      targetUserId: userId,
      title: 'Ride Started 🚀',
      body: 'Driver $driverName is on the way to pickup',
      data: {
        'rideId': rideId,
        'type': 'ride_started',
        'driverName': driverName,
      },
    );
  }

  Future<void> sendDriverArrivedNotification(String rideId, String userId, String driverName) async {
    await sendNotification(
      targetUserId: userId,
      title: 'Driver Arrived 🚗',
      body: 'Driver $driverName has arrived at pickup location',
      data: {
        'rideId': rideId,
        'type': 'driver_arrived',
        'driverName': driverName,
      },
      critical: true,
    );
  }

  Future<void> sendRideCompletedNotification(String rideId, String userId, double fare, String driverName) async {
    await sendNotification(
      targetUserId: userId,
      title: 'Ride Completed ✅',
      body: 'Ride with $driverName completed. Fare: ${fare.toStringAsFixed(2)} Taka',
      data: {
        'rideId': rideId,
        'type': 'ride_completed',
        'fare': fare.toString(),
        'driverName': driverName,
      },
    );
  }

  Future<void> sendRideCancelledNotification(String rideId, String userId, String cancelledBy, String reason) async {
    await sendNotification(
      targetUserId: userId,
      title: 'Ride Cancelled ❌',
      body: 'Ride cancelled by $cancelledBy. $reason',
      data: {
        'rideId': rideId,
        'type': 'ride_cancelled',
        'cancelledBy': cancelledBy,
        'reason': reason,
      },
      critical: true,
    );
  }

  // FCM Token Management - FIXED VERSION
  Future<String?> getFCMToken() async {
    try {
      String? token = await _messaging.getToken();
      if (token != null) {
        print('🔑 FCM Token: ${token.substring(0, 20)}...');
        return token;
      } else {
        print('⚠️ FCM Token is null - this is normal on some devices');
        return null;
      }
    } catch (e) {
      print('❌ Error getting FCM token: $e');
      print('📝 This is normal on emulators or devices without Google Play Services');
      return null; // Don't throw, just return null
    }
  }

  Future<void> saveFCMToken(String userId, String token) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        'fcmTokenActive': true,
      });
      print('✅ FCM token saved for user: $userId');
    } catch (e, stackTrace) {
      print('❌ Error saving FCM token: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }

  Future<void> _subscribeToUserTopic(String userId) async {
    try {
      final String topic = _getUserTopic(userId);
      await _messaging.subscribeToTopic(topic);
      print('✅ Subscribed to user topic: $topic');
    } catch (e, stackTrace) {
      print('❌ Error subscribing to user topic: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }

  Future<void> unsubscribeFromUserTopic(String userId) async {
    try {
      final String topic = _getUserTopic(userId);
      await _messaging.unsubscribeFromTopic(topic);
      print('✅ Unsubscribed from user topic: $topic');
    } catch (e, stackTrace) {
      print('❌ Error unsubscribing from user topic: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }

  Stream<int> getUnreadNotificationsCount(String userId) {
    return _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .where('read', isEqualTo: false)
        .snapshots()
        .handleError((error) {
          print('❌ Error in unread count stream: $error');
          return Stream.value(0);
        })
        .map((snapshot) => snapshot.docs.length);
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      await _firestore.collection('notifications').doc(notificationId).update({
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      });
      print('✅ Notification marked as read: $notificationId');
    } catch (e, stackTrace) {
      print('❌ Error marking notification as read: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }

  Future<void> markAllAsRead(String userId) async {
    try {
      final query = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .where('read', isEqualTo: false)
          .get();

      final batch = _firestore.batch();
      for (var doc in query.docs) {
        batch.update(doc.reference, {
          'read': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      
      if (query.docs.isNotEmpty) {
        await batch.commit();
        print('✅ Marked ${query.docs.length} notifications as read');
      }
    } catch (e, stackTrace) {
      print('❌ Error marking all notifications as read: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }

  // Permission Management
  Future<bool> hasNotificationPermission() async {
    try {
      final settings = await _messaging.getNotificationSettings();
      final bool granted = settings.authorizationStatus == AuthorizationStatus.authorized ||
                          settings.authorizationStatus == AuthorizationStatus.provisional;
      print('🔔 Notification permission granted: $granted');
      return granted;
    } catch (e) {
      print('❌ Error checking notification permission: $e');
      return false;
    }
  }

  Future<AuthorizationStatus> requestNotificationPermission() async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: true,
        criticalAlert: false,
      );
      
      _logPermissionStatus(settings.authorizationStatus);
      return settings.authorizationStatus;
    } catch (e) {
      print('❌ Error requesting notification permission: $e');
      return AuthorizationStatus.denied;
    }
  }

  void _logPermissionStatus(AuthorizationStatus status) {
    switch (status) {
      case AuthorizationStatus.authorized:
        print('✅ Notification permission: Authorized');
        break;
      case AuthorizationStatus.denied:
        print('❌ Notification permission: Denied');
        break;
      case AuthorizationStatus.notDetermined:
        print('❓ Notification permission: Not Determined');
        break;
      case AuthorizationStatus.provisional:
        print('⚠️ Notification permission: Provisional');
        break;
    }
  }

  // Utility Methods
  Future<void> cleanupUserData(String userId) async {
    try {
      await unsubscribeFromUserTopic(userId);
      await _firestore.collection('users').doc(userId).update({
        'fcmToken': FieldValue.delete(),
        'fcmTokenActive': false,
      });
      print('✅ Cleaned up notification data for user: $userId');
    } catch (e, stackTrace) {
      print('❌ Error cleaning up user data: $e');
      print('📝 Stack trace: $stackTrace');
    }
  }
}