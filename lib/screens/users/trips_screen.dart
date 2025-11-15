import 'package:flutter/material.dart';
import 'package:ride_sharings/models/ride_model.dart';
import 'package:ride_sharings/services/ride_service.dart';

class TripsScreen extends StatefulWidget {
  final String userId;

  const TripsScreen({required this.userId});

  @override
  _TripsScreenState createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  final RideService _rideService = RideService();
  List<RideModel> _trips = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    try {
      final trips = await _rideService.getRideHistory(widget.userId);
      setState(() {
        _trips = trips;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading trips: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Your Trips'),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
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
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _trips.length,
                  itemBuilder: (context, index) {
                    final trip = _trips[index];
                    return _buildTripCard(trip);
                  },
                ),
    );
  }

  Widget _buildTripCard(RideModel trip) {
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _getStatusColor(trip.status),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            _getStatusIcon(trip.status),
            color: Colors.white,
            size: 20,
          ),
        ),
        title: Text(
          '${trip.pickupName} → ${trip.destinationName}',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${trip.distance.toStringAsFixed(1)} km • ${trip.duration.toStringAsFixed(0)} min'),
            Text(
              '${trip.fare.toStringAsFixed(2)} Taka • ${trip.formattedStatus}',
              style: TextStyle(
                color: _getStatusColor(trip.status),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        trailing: Text(
          _formatDate(trip.createdAt),
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ),
    );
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

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'completed':
        return Icons.check_circle;
      case 'cancelled':
        return Icons.cancel;
      case 'ongoing':
        return Icons.directions_car;
      case 'accepted':
        return Icons.person;
      default:
        return Icons.pending;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}