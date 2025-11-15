// widgets/notification_card.dart
import 'package:flutter/material.dart';
import '../models/notification_model.dart';

class NotificationCard extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;
  final VoidCallback onMarkAsRead;

  const NotificationCard({
    Key? key,
    required this.notification,
    required this.onTap,
    required this.onMarkAsRead,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: notification.read ? Colors.white : Colors.blue[50],
      elevation: 1,
      child: ListTile(
        leading: _buildLeadingIcon(),
        title: Text(
          notification.title,
          style: TextStyle(
            fontWeight: notification.read ? FontWeight.normal : FontWeight.bold,
            color: notification.read ? Colors.grey[700] : Colors.black,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              notification.body,
              style: TextStyle(
                color: notification.read ? Colors.grey[600] : Colors.grey[800],
              ),
            ),
            SizedBox(height: 4),
            Text(
              _formatTime(notification.createdAt),
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),
          ],
        ),
        trailing: !notification.read ? _buildUnreadIndicator() : null,
        onTap: onTap,
        onLongPress: !notification.read ? onMarkAsRead : null,
      ),
    );
  }

  Widget _buildLeadingIcon() {
    IconData icon;
    Color color;
    
    switch (notification.type) {
      case 'ride_request':
        icon = Icons.directions_car;
        color = Colors.blue;
        break;
      case 'ride_accepted':
        icon = Icons.check_circle;
        color = Colors.green;
        break;
      case 'ride_started':
        icon = Icons.play_arrow;
        color = Colors.orange;
        break;
      case 'ride_completed':
        icon = Icons.flag;
        color = Colors.green;
        break;
      case 'ride_cancelled':
        icon = Icons.cancel;
        color = Colors.red;
        break;
      case 'driver_arrived':
        icon = Icons.location_on;
        color = Colors.purple;
        break;
      case 'payment_success':
        icon = Icons.payment;
        color = Colors.green;
        break;
      case 'payment_failed':
        icon = Icons.error;
        color = Colors.red;
        break;
      default:
        icon = Icons.notifications;
        color = Colors.grey;
    }

    return Container(
      padding: EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }

  Widget _buildUnreadIndicator() {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: Colors.blue,
        shape: BoxShape.circle,
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${time.day}/${time.month}/${time.year}';
    }
  }
}