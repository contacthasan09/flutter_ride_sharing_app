import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:ride_sharings/models/notification_model.dart';
import 'package:ride_sharings/services/auth_service.dart';
import 'package:ride_sharings/services/notication_service.dart';
import 'package:ride_sharings/widgets/loading_widget.dart';
import 'package:ride_sharings/widgets/error_widget.dart';

class DriverNotificationsScreen extends StatefulWidget {
  @override
  _DriverNotificationsScreenState createState() => _DriverNotificationsScreenState();
}

class _DriverNotificationsScreenState extends State<DriverNotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  final AuthService _authService = AuthService();
  
  List<NotificationModel> _notifications = [];
  bool _isLoading = true;
  String _error = '';
  int _unreadCount = 0;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _initializeUserAndNotifications();
  }

  Future<void> _initializeUserAndNotifications() async {
    try {
      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null) {
        setState(() {
          _error = 'User not logged in';
          _isLoading = false;
        });
        return;
      }

      _currentUserId = currentUser.uid;
      _loadNotifications();
    } catch (e) {
      setState(() {
        _error = 'Failed to initialize: $e';
        _isLoading = false;
      });
    }
  }

  void _loadNotifications() {
    if (_currentUserId == null) return;

    // Listen to notifications stream using NotificationModel
    _notificationService.getUserNotificationsAsModel(_currentUserId!).listen(
      (notifications) {
        if (mounted) {
          setState(() {
            _notifications = notifications;
            _unreadCount = notifications.where((n) => !n.read).length;
            _isLoading = false;
            _error = '';
          });
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _error = 'Failed to load notifications: $error';
            _isLoading = false;
          });
        }
      },
    );
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      await _notificationService.markAsRead(notificationId);
      // The stream will automatically update the UI
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to mark as read: $e')),
      );
    }
  }

  Future<void> _markAllAsRead() async {
    if (_currentUserId == null) return;

    try {
      await _notificationService.markAllAsRead(_currentUserId!);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('All notifications marked as read')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to mark all as read: $e')),
      );
    }
  }

  Future<void> _deleteNotification(String notificationId) async {
    try {
      // Add this method to your NotificationService
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .delete();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Notification deleted')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete notification: $e')),
      );
    }
  }

  Future<void> _clearAllNotifications() async {
    if (_currentUserId == null) return;

    try {
      final query = await FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: _currentUserId)
          .get();

      final batch = FirebaseFirestore.instance.batch();
      for (var doc in query.docs) {
        batch.delete(doc.reference);
      }
      
      await batch.commit();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('All notifications cleared')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to clear notifications: $e')),
      );
    }
  }

  Color _getNotificationColor(String type) {
    switch (type) {
      case 'ride_request':
        return Colors.orange;
      case 'ride_accepted':
        return Colors.green;
      case 'ride_cancelled':
        return Colors.red;
      case 'ride_started':
        return Colors.blue;
      case 'ride_completed':
        return Colors.green;
      case 'driver_arrived':
        return Colors.purple;
      case 'payment_success':
        return Colors.green;
      case 'payment_failed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'ride_request':
        return Icons.directions_car;
      case 'ride_accepted':
        return Icons.check_circle;
      case 'ride_cancelled':
        return Icons.cancel;
      case 'ride_started':
        return Icons.play_arrow;
      case 'ride_completed':
        return Icons.flag;
      case 'driver_arrived':
        return Icons.location_on;
      case 'payment_success':
        return Icons.payment;
      case 'payment_failed':
        return Icons.error;
      default:
        return Icons.notifications;
    }
  }

  String _getTimeAgo(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    if (difference.inDays < 7) return '${difference.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }

  String _getNotificationSubtitle(NotificationModel notification) {
    final data = notification.data;
    switch (notification.type) {
      case 'ride_request':
        return '${data['userName'] ?? 'User'} • ${data['vehicleType'] ?? ''} • ${data['distance'] ?? ''}km';
      case 'ride_accepted':
        return 'Driver: ${data['driverName'] ?? 'Driver'}';
      case 'ride_cancelled':
        return 'By: ${data['cancelledBy'] ?? 'Unknown'} • ${data['reason'] ?? ''}';
      case 'ride_completed':
        return 'Fare: ${data['fare'] ?? ''} Taka';
      case 'payment_success':
        return 'Amount: ${data['amount'] ?? ''} Taka';
      default:
        return notification.body;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text('Notifications'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          if (_unreadCount > 0)
            IconButton(
              icon: Stack(
                children: [
                  Icon(Icons.mark_email_read, size: 24),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        _unreadCount > 99 ? '99+' : _unreadCount.toString(),
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
              onPressed: _markAllAsRead,
              tooltip: 'Mark all as read',
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'mark_all_read':
                  _markAllAsRead();
                  break;
                case 'clear_all':
                  _clearAllNotifications();
                  break;
                case 'refresh':
                  _loadNotifications();
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'refresh',
                child: Row(
                  children: [
                    Icon(Icons.refresh, size: 20),
                    SizedBox(width: 8),
                    Text('Refresh'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'mark_all_read',
                child: Row(
                  children: [
                    Icon(Icons.mark_email_read, size: 20),
                    SizedBox(width: 8),
                    Text('Mark all as read'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'clear_all',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep, size: 20),
                    SizedBox(width: 8),
                    Text('Clear all notifications'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? CustomLoadingWidget(message: 'Loading notifications...')
          : _error.isNotEmpty
              ? CustomErrorWidget(
                  message: _error,
                  onRetry: _loadNotifications,
                )
              : _notifications.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.notifications_off, size: 80, color: Colors.grey[400]),
                          SizedBox(height: 16),
                          Text(
                            'No notifications yet',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Your ride notifications will appear here',
                            style: TextStyle(
                              color: Colors.grey[500],
                            ),
                          ),
                          SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: _loadNotifications,
                            icon: Icon(Icons.refresh),
                            label: Text('Refresh'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () async => _loadNotifications(),
                      child: ListView.separated(
                        padding: EdgeInsets.all(16),
                        itemCount: _notifications.length,
                        separatorBuilder: (context, index) => SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final notification = _notifications[index];
                          final isRead = notification.read;
                          final type = notification.type;
                          final title = notification.title;
                          final subtitle = _getNotificationSubtitle(notification);
                          final timestamp = notification.createdAt;

                          return _buildNotificationCard(notification);
                        },
                      ),
                    ),
    );
  }

  Widget _buildNotificationCard(NotificationModel notification) {
    final isRead = notification.read;
    final type = notification.type;
    final title = notification.title;
    final subtitle = _getNotificationSubtitle(notification);
    final timestamp = notification.createdAt;

    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: EdgeInsets.only(right: 20),
        child: Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        return await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete Notification'),
            content: Text('Are you sure you want to delete this notification?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('Delete', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) {
        _deleteNotification(notification.id);
      },
      child: Card(
        elevation: 2,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: isRead ? Colors.white : Colors.blue[50],
        child: ListTile(
          contentPadding: EdgeInsets.all(16),
          leading: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: _getNotificationColor(type).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _getNotificationIcon(type),
              color: _getNotificationColor(type),
              size: 24,
            ),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
              fontSize: 16,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                ),
              ),
              SizedBox(height: 4),
              Text(
                _getTimeAgo(timestamp),
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
          trailing: !isRead
              ? Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                  ),
                )
              : Icon(Icons.chevron_right, color: Colors.grey),
          onTap: () {
            _handleNotificationTap(notification);
          },
          onLongPress: () {
            _showNotificationOptions(notification);
          },
        ),
      ),
    );
  }

  void _handleNotificationTap(NotificationModel notification) {
    // Mark as read if not already
    if (!notification.read) {
      _markAsRead(notification.id);
    }

    // Handle notification navigation based on type
    final data = notification.data;
    final type = notification.type;

    switch (type) {
      case 'ride_request':
        // Navigate to ride request screen
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Navigating to ride request: ${data['rideId']}')),
        );
        break;
      case 'ride_accepted':
      case 'ride_started':
      case 'driver_arrived':
        // Navigate to active ride tracking
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Navigating to ride tracking: ${data['rideId']}')),
        );
        break;
      case 'ride_completed':
        // Navigate to ride completion screen
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Navigating to ride completion: ${data['rideId']}')),
        );
        break;
      case 'payment_success':
      case 'payment_failed':
        // Navigate to payment details
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Navigating to payment details: ${data['rideId']}')),
        );
        break;
      default:
        // Show notification details
        _showNotificationDetails(notification);
        break;
    }
  }

  void _showNotificationDetails(NotificationModel notification) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(notification.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(notification.body),
              SizedBox(height: 16),
              Text(
                'Type: ${notification.type}',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text('Time: ${_getTimeAgo(notification.createdAt)}'),
              if (notification.data.isNotEmpty) ...[
                SizedBox(height: 16),
                Text('Details:', style: TextStyle(fontWeight: FontWeight.bold)),
                ...notification.data.entries.map(
                  (entry) => Text('${entry.key}: ${entry.value}'),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showNotificationOptions(NotificationModel notification) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Notification Options',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            if (!notification.read)
              ListTile(
                leading: Icon(Icons.mark_email_read, color: Colors.blue),
                title: Text('Mark as read'),
                onTap: () {
                  Navigator.pop(context);
                  _markAsRead(notification.id);
                },
              ),
            ListTile(
              leading: Icon(Icons.delete, color: Colors.red),
              title: Text('Delete notification'),
              onTap: () {
                Navigator.pop(context);
                _deleteNotification(notification.id);
              },
            ),
            ListTile(
              leading: Icon(Icons.share, color: Colors.green),
              title: Text('Share details'),
              onTap: () {
                Navigator.pop(context);
                // Implement share functionality
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Share feature coming soon')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Cancel any subscriptions if needed
    super.dispose();
  }
}