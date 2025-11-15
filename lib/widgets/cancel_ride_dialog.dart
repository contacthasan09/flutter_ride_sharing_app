// widgets/cancel_ride_dialog.dart
import 'package:flutter/material.dart';

class CancelRideDialog extends StatelessWidget {
  final VoidCallback onCancel;
  final VoidCallback onDismiss;

  const CancelRideDialog({
    Key? key,
    required this.onCancel,
    required this.onDismiss,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.warning, color: Colors.orange),
          SizedBox(width: 12),
          Text('Cancel Ride?'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Are you sure you want to cancel this ride?',
            style: TextStyle(fontSize: 16),
          ),
          SizedBox(height: 8),
          Text(
            'Cancellation fees may apply if the driver has already accepted your request.',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: onDismiss,
          child: Text('Continue Ride', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          onPressed: onCancel,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
          ),
          child: Text('Cancel Ride'),
        ),
      ],
    );
  }
}