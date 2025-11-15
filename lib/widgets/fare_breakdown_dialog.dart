import 'package:flutter/material.dart';
import 'package:ride_sharings/services/pricing_service.dart';

class FareBreakdownDialog extends StatelessWidget {
  final FareCalculation fareCalculation;
  final String vehicleType;

  const FareBreakdownDialog({
    required this.fareCalculation,
    required this.vehicleType,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Fare Breakdown',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            SizedBox(height: 16),
            _buildBreakdownList(),
            SizedBox(height: 20),
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade100),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Amount',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade800,
                    ),
                  ),
                  Text(
                    '${fareCalculation.total.toStringAsFixed(2)} ${fareCalculation.currency}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade800,
                    ),
                  ),
                ],
              ),
            ),
            if (fareCalculation.surgeAmount > 0) ...[
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bolt, color: Colors.orange, size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Surge pricing is in effect due to high demand',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownList() {
    final items = [
      _BreakdownItem('Base Fare', fareCalculation.baseFare),
      _BreakdownItem('Distance Fare', fareCalculation.distanceFare),
      _BreakdownItem('Time Fare', fareCalculation.timeFare),
    ];

    // Add conditional items
    if (fareCalculation.peakSurcharge > 0) {
      items.add(_BreakdownItem('Peak Hour Surcharge', fareCalculation.peakSurcharge));
    }

    if (fareCalculation.lateNightSurcharge > 0) {
      items.add(_BreakdownItem('Late Night Surcharge', fareCalculation.lateNightSurcharge));
    }

    if (fareCalculation.waitingFee > 0) {
      items.add(_BreakdownItem('Waiting Fee', fareCalculation.waitingFee));
    }

    if (fareCalculation.surgeAmount > 0) {
      items.add(_BreakdownItem('Surge Pricing', fareCalculation.surgeAmount));
    }

    if (fareCalculation.tollAmount > 0) {
      items.add(_BreakdownItem('Toll Fees', fareCalculation.tollAmount));
    }

    // Add fees
    items.addAll([
      _BreakdownItem('Booking Fee', fareCalculation.bookingFee),
      _BreakdownItem('Service Fee', fareCalculation.serviceFee),
    ]);

    return Column(
      children: items.map((item) => _buildBreakdownRow(item)).toList(),
    );
  }

  Widget _buildBreakdownRow(_BreakdownItem item) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            item.label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
          Text(
            '${item.amount.toStringAsFixed(2)} ${fareCalculation.currency}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownItem {
  final String label;
  final double amount;

  _BreakdownItem(this.label, this.amount);
}