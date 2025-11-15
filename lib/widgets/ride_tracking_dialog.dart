// ride_tracking_dialog.dart
import 'package:flutter/material.dart';
import 'package:ride_sharings/models/ride_model.dart';
import 'package:ride_sharings/models/user_model.dart';
import 'package:ride_sharings/services/ride_service.dart';

class RideTrackingDialog extends StatefulWidget {
  final RideModel ride;
  final VoidCallback onCancelRide;

  const RideTrackingDialog({
    Key? key,
    required this.ride,
    required this.onCancelRide,
  }) : super(key: key);

  @override
  _RideTrackingDialogState createState() => _RideTrackingDialogState();
}

class _RideTrackingDialogState extends State<RideTrackingDialog> {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          SizedBox(height: 16),
          Text(
            'Tracking Your Ride',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 16),
          _buildStatusIndicator(),
          SizedBox(height: 24),
          _buildRideInfo(),
          SizedBox(height: 24),
          _buildDriverInfo(),
          Spacer(),
          _buildActionButtons(),
        ],
      ),
    );
  }

  Widget _buildStatusIndicator() {
    final status = widget.ride.status;
    Color statusColor = Colors.blue;
    String statusText = 'Requested';
    IconData statusIcon = Icons.schedule;

    switch (status) {
      case 'accepted':
        statusColor = Colors.green;
        statusText = 'Accepted';
        statusIcon = Icons.check_circle;
        break;
      case 'ongoing':
        statusColor = Colors.orange;
        statusText = 'On the way';
        statusIcon = Icons.directions_car;
        break;
      case 'completed':
        statusColor = Colors.green;
        statusText = 'Completed';
        statusIcon = Icons.flag;
        break;
      case 'cancelled':
        statusColor = Colors.red;
        statusText = 'Cancelled';
        statusIcon = Icons.cancel;
        break;
    }

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor),
      ),
      child: Row(
        children: [
          Icon(statusIcon, color: statusColor),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusText,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                    fontSize: 16,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  _getStatusDescription(status),
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getStatusDescription(String status) {
    switch (status) {
      case 'requested':
        return 'Looking for nearby drivers...';
      case 'accepted':
        return 'Driver is on the way to pickup location';
      case 'ongoing':
        return 'Enjoy your ride!';
      case 'completed':
        return 'Ride completed successfully';
      case 'cancelled':
        return 'Ride has been cancelled';
      default:
        return 'Unknown status';
    }
  }

  Widget _buildRideInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ride Information',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 12),
        _buildInfoRow('From', widget.ride.pickupName),
        _buildInfoRow('To', widget.ride.destinationName),
        _buildInfoRow('Vehicle', widget.ride.vehicleType.toUpperCase()),
        _buildInfoRow('Fare', '${widget.ride.fare.toStringAsFixed(2)} Taka'),
        if (widget.ride.distance > 0)
          _buildInfoRow('Distance', '${widget.ride.distance.toStringAsFixed(1)} km'),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.grey.shade600),
          ),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverInfo() {
    if (widget.ride.driverId == null) {
      return Container();
    }

    return FutureBuilder<UserModel?>(
      future: RideService().getDriverDetails(widget.ride.driverId!),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Container();
        }

        final driver = snapshot.data!;
        return Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundImage: driver.photoUrl != null 
                    ? NetworkImage(driver.photoUrl!)
                    : null,
                child: driver.photoUrl == null 
                    ? Icon(Icons.person, size: 25)
                    : null,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      driver.name,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.star, color: Colors.amber, size: 16),
                        SizedBox(width: 4),
                        Text(
                          driver.rating?.toStringAsFixed(1) ?? 'N/A',
                          style: TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.phone, color: Colors.green),
                onPressed: () {
                  // Implement call functionality
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        if (widget.ride.status == 'requested' || widget.ride.status == 'accepted')
          Expanded(
            child: OutlinedButton(
              onPressed: widget.onCancelRide,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: BorderSide(color: Colors.red),
                padding: EdgeInsets.symmetric(vertical: 16),
              ),
              child: Text('Cancel Ride'),
            ),
          ),
        if (widget.ride.status == 'requested' || widget.ride.status == 'accepted')
          SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(vertical: 16),
            ),
            child: Text('Close'),
          ),
        ),
      ],
    );
  }
}