// widgets/notification_ride_dialog.dart
import 'package:flutter/material.dart';
import '../models/notification_model.dart';

class NotificationRideDialog extends StatelessWidget {
  final NotificationModel notification;

  const NotificationRideDialog({Key? key, required this.notification}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final data = notification.data;
    final type = notification.type;
    
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 10,
      backgroundColor: Colors.white,
      child: Container(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                _getDialogTitle(type),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
            SizedBox(height: 20),
            
            if (data['pickupName'] != null) 
              _buildLocationRow(Icons.my_location, 'Pickup', data['pickupName']),
            
            if (data['destinationName'] != null) ...[
              SizedBox(height: 16),
              _buildLocationRow(Icons.location_on, 'Destination', data['destinationName']),
            ],
            
            SizedBox(height: 20),
            Divider(height: 1, color: Colors.grey.shade300),
            SizedBox(height: 20),
            
            if (data['vehicleType'] != null)
              _buildDetailRow('Vehicle Type', _getVehicleName(data['vehicleType'])),
            
            if (data['distance'] != null) ...[
              SizedBox(height: 12),
              _buildDetailRow('Distance', '${data['distance']} km'),
            ],
            
            if (data['fare'] != null) ...[
              SizedBox(height: 12),
              _buildDetailRow('Fare', '${data['fare']} Taka'),
            ],
            
            if (data['driverName'] != null) ...[
              SizedBox(height: 12),
              _buildDetailRow('Driver', data['driverName']),
            ],
            
            if (data['userName'] != null) ...[
              SizedBox(height: 12),
              _buildDetailRow('User', data['userName']),
            ],
            
            if (data['status'] != null) ...[
              SizedBox(height: 12),
              _buildDetailRow('Status', data['status']),
            ],
            
            if (data['reason'] != null) ...[
              SizedBox(height: 12),
              _buildDetailRow('Reason', data['reason']),
            ],
            
            SizedBox(height: 24),
            
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey,
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      side: BorderSide(color: Colors.grey),
                    ),
                    child: Text('Close'),
                  ),
                ),
                SizedBox(width: 12),
                if (data['rideId'] != null)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _viewRideDetails(context, data['rideId']),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text('View Ride'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getDialogTitle(String type) {
    switch (type) {
      case 'ride_request':
        return 'Ride Request';
      case 'ride_accepted':
        return 'Ride Accepted';
      case 'ride_started':
        return 'Ride Started';
      case 'ride_completed':
        return 'Ride Completed';
      case 'ride_cancelled':
        return 'Ride Cancelled';
      case 'driver_arrived':
        return 'Driver Arrived';
      default:
        return 'Ride Details';
    }
  }

  Widget _buildLocationRow(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.blue, size: 20),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600,
                ),
              ),
              SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String title, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            color: Colors.grey.shade600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  String _getVehicleName(String type) {
    switch (type) {
      case 'bike': return 'Bike';
      case 'cng': return 'CNG';
      case 'car': return 'Car';
      default: return type;
    }
  }

  void _viewRideDetails(BuildContext context, String rideId) {
    Navigator.of(context).pop();
    // Navigate to ride details screen
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Navigating to ride: $rideId')),
    );
  }
}