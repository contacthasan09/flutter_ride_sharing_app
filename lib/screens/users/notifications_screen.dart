// screens/notifications_screen.dart
import 'package:flutter/material.dart';
import 'package:ride_sharings/models/notification_model.dart';
import 'package:ride_sharings/services/notication_service.dart';
import 'package:ride_sharings/widgets/notification_card.dart';
import 'package:ride_sharings/widgets/notification_ride_dialog.dart';


class NotificationsScreen extends StatefulWidget {
  @override
  _NotificationsScreenState createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
  }

  void _getCurrentUser() {
    // Get current user ID from your auth service
    // For example: _currentUserId = AuthService().currentUser?.uid;
    setState(() {
      _currentUserId = 'Pe1peEhYThXdakPlFfHS0H9xEJt2'; // Replace with actual user ID
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Notifications'),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        actions: [
          if (_currentUserId != null) ...[
            StreamBuilder<int>(
              stream: _notificationService.getUnreadNotificationsCount(_currentUserId!),
              builder: (context, snapshot) {
                final unreadCount = snapshot.data ?? 0;
                if (unreadCount > 0) {
                  return Badge(
                    label: Text('$unreadCount'),
                    child: IconButton(
                      icon: Icon(Icons.mark_email_read),
                      onPressed: _markAllAsRead,
                    ),
                  );
                }
                return IconButton(
                  icon: Icon(Icons.mark_email_read),
                  onPressed: _markAllAsRead,
                );
              },
            ),
          ],
        ],
      ),
      body: _currentUserId == null
          ? Center(child: CircularProgressIndicator())
          : _buildNotificationsList(),
    );
  }

  Widget _buildNotificationsList() {
    return StreamBuilder<List<NotificationModel>>(
      stream: _notificationService.getUserNotificationsAsModel(_currentUserId!),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Error loading notifications'),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        final notifications = snapshot.data ?? [];

        if (notifications.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  'No notifications',
                  style: TextStyle(fontSize: 18, color: Colors.grey),
                ),
                SizedBox(height: 8),
                Text(
                  'Your notifications will appear here',
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          itemCount: notifications.length,
          itemBuilder: (context, index) {
            final notification = notifications[index];
            
            return NotificationCard(
              notification: notification,
              onTap: () => _handleNotificationTap(notification),
              onMarkAsRead: () => _markAsRead(notification.id),
            );
          },
        );
      },
    );
  }

  void _handleNotificationTap(NotificationModel notification) {
    // Mark as read when tapped
    _markAsRead(notification.id);
    
    final type = notification.type;
    
    // Show ride details for ride-related notifications
    if (type.startsWith('ride_')) {
      _showRideDetails(notification);
    } else {
      // Handle other notification types
      _handleGenericNotification(notification);
    }
  }

  void _showRideDetails(NotificationModel notification) {
    showDialog(
      context: context,
      builder: (context) => NotificationRideDialog (notification: notification),
    );
  }

  void _handleGenericNotification(NotificationModel notification) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Notification: ${notification.type}'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _markAsRead(String notificationId) {
    _notificationService.markAsRead(notificationId);
  }

  void _markAllAsRead() {
    if (_currentUserId != null) {
      _notificationService.markAllAsRead(_currentUserId!);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('All notifications marked as read')),
      );
    }
  }
}