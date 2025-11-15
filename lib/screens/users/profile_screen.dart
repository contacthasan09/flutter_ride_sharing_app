import 'package:flutter/material.dart';
import 'package:ride_sharings/models/user_model.dart';
import 'package:ride_sharings/services/auth_service.dart';

class ProfileScreen extends StatelessWidget {
  final UserModel? user;
  final AuthService _authService = AuthService();

   ProfileScreen({Key? key, this.user}) : super(key: key);

  void _logout(BuildContext context) {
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

  void _showEditProfile(BuildContext context) {
    // Navigate to edit profile screen
    // Navigator.push(context, MaterialPageRoute(builder: (_) => EditProfileScreen()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Edit profile feature coming soon')),
    );
  }

  void _showPaymentMethods(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Payment methods feature coming soon')),
    );
  }

  void _showRideHistory(BuildContext context) {
    // Navigate to ride history
    // Navigator.push(context, MaterialPageRoute(builder: (_) => RideHistoryScreen()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Ride history feature coming soon')),
    );
  }

  void _showHelpSupport(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Help & support feature coming soon')),
    );
  }

  void _showSettings(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Settings feature coming soon')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Profile'),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        actions: [
          IconButton(
            icon: Icon(Icons.edit),
            onPressed: () => _showEditProfile(context),
            tooltip: 'Edit Profile',
          ),
        ],
      ),
      body: user == null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Loading profile...'),
                ],
              ),
            )
          : ListView(
              padding: EdgeInsets.all(16),
              children: [
                _buildProfileHeader(),
                SizedBox(height: 24),
                _buildMenuItems(context),
                SizedBox(height: 24),
                _buildAppInfo(),
              ],
            ),
    );
  }

  Widget _buildProfileHeader() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.blue.shade100,
                  backgroundImage: user!.photoUrl != null 
                      ? NetworkImage(user!.photoUrl!)
                      : null,
                  child: user!.photoUrl == null
                      ? Text(
                          user!.name.substring(0, 1).toUpperCase(),
                          style: TextStyle(fontSize: 32, color: Colors.blue.shade800),
                        )
                      : null,
                ),
                Container(
                  padding: EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(Icons.camera_alt, size: 16, color: Colors.white),
                ),
              ],
            ),
            SizedBox(height: 20),
            Text(
              user!.name,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              user!.email,
              style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            ),
            if (user!.phone != null && user!.phone!.isNotEmpty) ...[
              SizedBox(height: 4),
              Text(
                user!.phone!,
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              ),
            ],
            SizedBox(height: 20),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: user!.role == 'driver' ? Colors.green.shade50 : Colors.blue.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: user!.role == 'driver' ? Colors.green.shade200 : Colors.blue.shade200,
                ),
              ),
              child: Text(
                user!.role == 'driver' ? 'DRIVER' : 'USER',
                style: TextStyle(
                  color: user!.role == 'driver' ? Colors.green.shade800 : Colors.blue.shade800,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem('Trips', '12', Icons.directions_car),
                _buildStatItem('Rating', '4.8', Icons.star),
                _buildStatItem('Member', '1yr', Icons.calendar_today),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Container(
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: Colors.blue),
        ),
        SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildMenuItems(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          _buildMenuItem(
            context,
            Icons.payment,
            'Payment Methods',
            'Add or manage payment options',
            _showPaymentMethods,
          ),
          _buildMenuItem(
            context,
            Icons.history,
            'Ride History',
            'View your past rides',
            _showRideHistory,
          ),
          _buildMenuItem(
            context,
            Icons.help_outline,
            'Help & Support',
            'Get help and contact support',
            _showHelpSupport,
          ),
          _buildMenuItem(
            context,
            Icons.settings,
            'Settings',
            'App and notification settings',
            _showSettings,
          ),
          _buildMenuItem(
            context,
            Icons.logout,
            'Logout',
            'Sign out from your account',
            _logout,
            isLogout: true,
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Function(BuildContext) onTap, {
    bool isLogout = false,
  }) {
    return Column(
      children: [
        ListTile(
          leading: Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isLogout 
                  ? Colors.red.shade50 
                  : Colors.blue.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: isLogout ? Colors.red : Colors.blue,
              size: 20,
            ),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: isLogout ? Colors.red : Colors.black,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          trailing: Icon(
            Icons.arrow_forward_ios,
            size: 16,
            color: Colors.grey.shade400,
          ),
          onTap: () => onTap(context),
        ),
        if (!isLogout) Divider(height: 1, indent: 60),
      ],
    );
  }

  Widget _buildAppInfo() {
    return Container(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Ride Sharing App',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Version 1.0.0',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
          ),
          SizedBox(height: 8),
          Text(
            '© 2024 Ride Sharing. All rights reserved.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade400,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}