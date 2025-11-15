import 'package:flutter/material.dart';

class RideDetailsDialog extends StatelessWidget {
  final String pickupName;
  final String destinationName;
  final String vehicleType;
  final String distance;
  final String duration;
  final double fare;
  final double? surgeMultiplier;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback? onShowFareBreakdown;
  final bool hasFareBreakdown;

  const RideDetailsDialog({
    required this.pickupName,
    required this.destinationName,
    required this.vehicleType,
    required this.distance,
    required this.duration,
    required this.fare,
    required this.onConfirm,
    required this.onCancel,
    this.surgeMultiplier,
    this.onShowFareBreakdown,
    this.hasFareBreakdown = false,
  });

  @override
  Widget build(BuildContext context) {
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
                'Confirm Your Ride',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
            SizedBox(height: 20),
            
            _buildLocationRow(Icons.my_location, 'Pickup', pickupName),
            SizedBox(height: 16),
            _buildLocationRow(Icons.location_on, 'Destination', destinationName),
            SizedBox(height: 20),
            
            Divider(height: 1, color: Colors.grey.shade300),
            SizedBox(height: 20),
            
            _buildDetailRow('Vehicle Type', _getVehicleName(vehicleType)),
            SizedBox(height: 12),
            _buildDetailRow('Distance', distance.isNotEmpty ? distance : 'Calculating...'),
            SizedBox(height: 12),
            _buildDetailRow('Estimated Time', duration.isNotEmpty ? duration : 'Calculating...'),
            SizedBox(height: 20),
            
            // Surge pricing indicator
            if (surgeMultiplier != null && surgeMultiplier! > 1.0) ...[
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade100),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bolt, color: Colors.orange, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Surge Pricing Active',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade800,
                            ),
                          ),
                          Text(
                            '${surgeMultiplier!.toStringAsFixed(1)}x due to high demand',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16),
            ],
            
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade100),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Fare',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade800,
                        ),
                      ),
                      Text(
                        '${fare.toStringAsFixed(2)} Taka',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade800,
                        ),
                      ),
                    ],
                  ),
                  if (hasFareBreakdown && onShowFareBreakdown != null) ...[
                    SizedBox(height: 8),
                    Divider(height: 1, color: Colors.green.shade200),
                    SizedBox(height: 8),
                    TextButton(
                      onPressed: onShowFareBreakdown,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.green.shade800,
                        padding: EdgeInsets.zero,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('View fare breakdown'),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_ios, size: 12),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: 24),
            
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey,
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      side: BorderSide(color: Colors.grey),
                    ),
                    child: Text('Cancel'),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text('Confirm Ride'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
}