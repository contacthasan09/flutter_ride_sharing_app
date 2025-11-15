import 'package:flutter/material.dart';
import 'package:ride_sharings/models/ride_model.dart';
import 'package:ride_sharings/models/user_model.dart';
import 'package:ride_sharings/services/auth_service.dart';
import 'package:ride_sharings/services/ride_service.dart';
import 'package:ride_sharings/widgets/loading_widget.dart';
import 'package:ride_sharings/widgets/error_widget.dart';

class UserProfileScreen extends StatefulWidget {
  @override
  _UserProfileScreenState createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final AuthService _authService = AuthService();
  final RideService _rideService = RideService();
  
  UserModel? _currentUser;
  List<RideModel> _rideHistory = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final user = await _authService.getCurrentUser();
      if (user != null) {
        final rides = await _rideService.getRideHistory(user.uid);
        setState(() {
          _currentUser = user;
          _rideHistory = rides;
          _isLoading = false;
        });
      } else {
        setState(() {
          _hasError = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading user data: $e');
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  void _logout() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Logout'),
        content: Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _authService.signOut();
              // Navigation will be handled by auth stream
            },
            child: Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return CustomLoadingWidget(message: 'Loading profile...');
    }

    if (_hasError || _currentUser == null) {
      return CustomErrorWidget(
        message: 'Failed to load profile',
        onRetry: _loadUserData,
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text('Profile'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.settings),
            onPressed: () {
              // Navigate to settings
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            // Profile Header
            Card(
              elevation: 4,
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundColor: Colors.blue,
                      child: Icon(Icons.person, size: 50, color: Colors.white),
                    ),
                    SizedBox(height: 16),
                    Text(
                      _currentUser!.name,
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 8),
                    Text(
                      _currentUser!.email,
                      style: TextStyle(color: Colors.grey[600], fontSize: 16),
                    ),
                    SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildProfileStat(_rideHistory.length.toString(), 'Total Rides'),
                        _buildProfileStat('4.8', 'Rating'),
                        _buildProfileStat('98%', 'Completion'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 24),

            // Recent Trips
            Card(
              elevation: 2,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recent Trips',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 16),
                    if (_rideHistory.isEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          children: [
                            Icon(Icons.history, size: 64, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'No trips yet',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    else
                      Column(
                        children: _rideHistory.take(5).map((ride) => _buildTripItem(ride)).toList(),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 24),

            // Menu Items
            Card(
              elevation: 2,
              child: Column(
                children: [
                  _buildProfileMenuItem(
                    Icons.person_outline,
                    'Edit Profile',
                    'Update your personal information',
                    Icons.chevron_right,
                    () {
                      // Navigate to edit profile
                    },
                  ),
                  Divider(height: 1),
                  _buildProfileMenuItem(
                    Icons.payment,
                    'Payment Methods',
                    'Manage your payment options',
                    Icons.chevron_right,
                    () {
                      // Navigate to payment methods
                    },
                  ),
                  Divider(height: 1),
                  _buildProfileMenuItem(
                    Icons.help_outline,
                    'Help & Support',
                    'Get help and contact support',
                    Icons.chevron_right,
                    () {
                      // Navigate to help
                    },
                  ),
                  Divider(height: 1),
                  _buildProfileMenuItem(
                    Icons.privacy_tip_outlined,
                    'Privacy Policy',
                    'Read our privacy policy',
                    Icons.chevron_right,
                    () {
                      // Navigate to privacy policy
                    },
                  ),
                  Divider(height: 1),
                  _buildProfileMenuItem(
                    Icons.info_outline,
                    'About',
                    'Learn more about our app',
                    Icons.chevron_right,
                    () {
                      // Navigate to about
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: 24),

            // Logout Button
            Container(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _logout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout, size: 20),
                    SizedBox(width: 8),
                    Text('Logout', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileStat(String value, String label) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        SizedBox(height: 4),
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      ],
    );
  }

  Widget _buildTripItem(RideModel ride) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: Colors.blue[50],
        child: Icon(Icons.directions_car, color: Colors.blue),
      ),
      title: Text('${ride.pickupName} to ${ride.destinationName}'),
      subtitle: Text('${ride.createdAt.toString().substring(0, 16)}'),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('${ride.fare.toStringAsFixed(2)} Taka', 
               style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
          SizedBox(height: 4),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: _getStatusColor(ride.status),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              ride.status.toUpperCase(),
              style: TextStyle(fontSize: 10, color: Colors.white),
            ),
          ),
        ],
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

  Widget _buildProfileMenuItem(IconData icon, String title, String subtitle, IconData trailingIcon, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(subtitle, style: TextStyle(fontSize: 12)),
      trailing: Icon(trailingIcon, color: Colors.grey),
      onTap: onTap,
    );
  }
}