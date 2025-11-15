import 'package:flutter/material.dart';
import 'package:ride_sharings/models/ride_model.dart';
import 'package:ride_sharings/services/ride_service.dart';
import 'package:ride_sharings/widgets/loading_widget.dart';
import 'package:ride_sharings/widgets/error_widget.dart';

class DriverTripsScreen extends StatefulWidget {
  final String driverId;

  const DriverTripsScreen({Key? key, required this.driverId}) : super(key: key);

  @override
  _DriverTripsScreenState createState() => _DriverTripsScreenState();
}

class _DriverTripsScreenState extends State<DriverTripsScreen> {
  final RideService _rideService = RideService();
  List<RideModel> _trips = [];
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    try {
      final trips = await _rideService.getDriverRideHistory(widget.driverId);
      setState(() {
        _trips = trips;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'ongoing':
        return Colors.orange;
      case 'accepted':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text('My Trips'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: _isLoading
          ? CustomLoadingWidget(message: 'Loading trips...')
          : _error.isNotEmpty
              ? CustomErrorWidget(
                  message: 'Failed to load trips',
                  onRetry: _loadTrips,
                )
              : _trips.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.history, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text(
                            'No trips yet',
                            style: TextStyle(fontSize: 18, color: Colors.grey),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Your completed trips will appear here',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadTrips,
                      child: ListView.builder(
                        padding: EdgeInsets.all(16),
                        itemCount: _trips.length,
                        itemBuilder: (context, index) {
                          final trip = _trips[index];
                          return Card(
                            margin: EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.blue[50],
                                child: Icon(Icons.directions_car, color: Colors.blue),
                              ),
                              title: Text(
                                '${trip.pickupName} to ${trip.destinationName}',
                                style: TextStyle(fontWeight: FontWeight.w500),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(height: 4),
                                  Text(
                                    _formatDate(trip.createdAt),
                                    style: TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                  if (trip.completedAt != null)
                                    Text(
                                      'Completed: ${_formatDate(trip.completedAt!)}',
                                      style: TextStyle(fontSize: 12, color: Colors.green),
                                    ),
                                ],
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${trip.fare.toStringAsFixed(2)} Taka',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _getStatusColor(trip.status),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      trip.status.toUpperCase(),
                                      style: TextStyle(fontSize: 10, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () {
                                // Show trip details
                                _showTripDetails(trip);
                              },
                            ),
                          );
                        },
                      ),
                    ),
    );
  }

  void _showTripDetails(RideModel trip) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Trip Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Status', trip.status.toUpperCase(), _getStatusColor(trip.status)),
              _buildDetailRow('Pickup', trip.pickupName, Colors.black),
              _buildDetailRow('Destination', trip.destinationName, Colors.black),
              _buildDetailRow('Distance', '${trip.distance.toStringAsFixed(1)} km', Colors.black),
              _buildDetailRow('Duration', '${trip.duration.toStringAsFixed(0)} min', Colors.black),
              _buildDetailRow('Fare', '${trip.fare.toStringAsFixed(2)} Taka', Colors.green),
              _buildDetailRow('Created', _formatDate(trip.createdAt), Colors.black),
              if (trip.completedAt != null)
                _buildDetailRow('Completed', _formatDate(trip.completedAt!), Colors.green),
              if (trip.cancellationReason != null)
                _buildDetailRow('Cancellation Reason', trip.cancellationReason!, Colors.red),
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

  Widget _buildDetailRow(String label, String value, Color color) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 14, color: color),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}