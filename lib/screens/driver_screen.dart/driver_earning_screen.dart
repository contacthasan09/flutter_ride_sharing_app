import 'package:flutter/material.dart';
import 'package:ride_sharings/services/driver_service.dart';
import 'package:ride_sharings/widgets/loading_widget.dart';
import 'package:ride_sharings/widgets/error_widget.dart';

class DriverEarningsScreen extends StatefulWidget {
  final String driverId;

  const DriverEarningsScreen({Key? key, required this.driverId}) : super(key: key);

  @override
  _DriverEarningsScreenState createState() => _DriverEarningsScreenState();
}

class _DriverEarningsScreenState extends State<DriverEarningsScreen> {
  final DriverService _driverService = DriverService();
  Map<String, dynamic> _earnings = {};
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final [earnings, stats] = await Future.wait([
        _driverService.getDriverEarnings(widget.driverId),
        _driverService.getDriverStats(widget.driverId),
      ]);

      setState(() {
        _earnings = earnings;
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text('Earnings'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? CustomLoadingWidget(message: 'Loading earnings...')
          : _error.isNotEmpty
              ? CustomErrorWidget(
                  message: 'Failed to load earnings',
                  onRetry: _loadData,
                )
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Total Earnings Card
                        Card(
                          elevation: 4,
                          color: Colors.blue,
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Column(
                              children: [
                                Text(
                                  'Total Earnings',
                                  style: TextStyle(color: Colors.white70, fontSize: 16),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  '${_earnings['totalEarnings']?.toStringAsFixed(2) ?? '0.00'} Taka',
                                  style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  '${_earnings['totalRides'] ?? 0} rides completed',
                                  style: TextStyle(color: Colors.white70, fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 24),

                        // Quick Stats
                        Text(
                          'Performance Stats',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 16),
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: NeverScrollableScrollPhysics(),
                          childAspectRatio: 1.3,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          children: [
                            _buildStatCard(
                              'Completed Rides',
                              '${_stats['completedRides'] ?? 0}',
                              Icons.check_circle,
                              Colors.green,
                            ),
                            _buildStatCard(
                              'Cancelled Rides',
                              '${_stats['cancelledRides'] ?? 0}',
                              Icons.cancel,
                              Colors.red,
                            ),
                            _buildStatCard(
                              'Completion Rate',
                              '${((_stats['completionRate'] ?? 0) * 100).toStringAsFixed(1)}%',
                              Icons.trending_up,
                              Colors.blue,
                            ),
                            _buildStatCard(
                              'Average Rating',
                              '${_stats['averageRating']?.toStringAsFixed(1) ?? '0.0'}',
                              Icons.star,
                              Colors.orange,
                            ),
                          ],
                        ),
                        SizedBox(height: 24),

                        // Earnings Breakdown
                        Text(
                          'Earnings Breakdown',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 16),
                        Card(
                          elevation: 2,
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Column(
                              children: [
                                _buildEarningRow('Total Rides', '${_earnings['totalRides'] ?? 0}'),
                                _buildEarningRow('Total Earnings', '${_earnings['totalEarnings']?.toStringAsFixed(2) ?? '0.00'} Taka'),
                                _buildEarningRow('Average per Ride', '${_earnings['averageEarnings']?.toStringAsFixed(2) ?? '0.00'} Taka'),
                              ],
                            ),
                          ),
                        ),

                        // Daily Earnings (if available)
                        if (_earnings['dailyEarnings'] != null && (_earnings['dailyEarnings'] as Map).isNotEmpty) ...[
                          SizedBox(height: 24),
                          Text(
                            'Recent Daily Earnings',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 16),
                          Card(
                            elevation: 2,
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Column(
                                children: (_earnings['dailyEarnings'] as Map<String, dynamic>)
                                    .entries
                                    .take(5)
                                    .map((entry) => _buildDailyEarningRow(entry.key, entry.value))
                                    .toList(),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 24),
            SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEarningRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: FontWeight.w500)),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildDailyEarningRow(String date, dynamic amount) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(date, style: TextStyle(fontSize: 14)),
          Text(
            '${amount.toStringAsFixed(2)} Taka',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
          ),
        ],
      ),
    );
  }
}