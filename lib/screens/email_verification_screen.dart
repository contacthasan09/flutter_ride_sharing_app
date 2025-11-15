// screens/email_verification_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ride_sharings/main.dart';
import 'package:ride_sharings/screens/login_screen.dart';
import 'package:ride_sharings/services/auth_service.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final AuthService _authService = AuthService();
  bool _isLoading = false;
  bool _isResending = false;
  Timer? _verificationTimer;

  @override
  void initState() {
    super.initState();
    _startVerificationCheck();
  }

  @override
  void dispose() {
    _verificationTimer?.cancel();
    super.dispose();
  }

  void _startVerificationCheck() {
    // Check every 5 seconds if email is verified
    _verificationTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      await _checkEmailVerification();
    });
  }

// In EmailVerificationScreen - Update _checkEmailVerification method
Future<void> _checkEmailVerification() async {
  try {
    print('🔍 Checking email verification status...');
    
    // Reload user to get latest email verification status
    await _authService.auth.currentUser?.reload();
    final user = _authService.auth.currentUser;
    
    print('📧 User email: ${user?.email}');
    print('✅ Email verified: ${user?.emailVerified}');
    
    if (user != null && user.emailVerified) {
      print('🎉 Email verified! Updating Firestore...');
      
      // Update Firestore with verified status
      await _authService.firestore.collection('users').doc(user.uid).update({
        'isEmailVerified': true,
      });
      
      print('📝 Firestore updated successfully');
      
      // Stop the timer
      _verificationTimer?.cancel();
      
      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Email verified successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Force a sign-out and sign-in to refresh the auth state
        await _authService.signOut();
        
        // Sign back in to refresh the token
        // Note: You might need to store credentials temporarily for this
        // Or simply navigate to login and let user login again
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => EmailLoginScreen()),
            (route) => false,
          );
        }
      }
    } else {
      print('⏳ Email not verified yet...');
    }
  } catch (e) {
    print('❌ Error checking verification: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error checking verification: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

  Future<void> _resendVerificationEmail() async {
    setState(() {
      _isResending = true;
    });

    try {
      print('📤 Resending verification email...');
      await _authService.resendVerificationEmail();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Verification email sent! Check your inbox.'),
            backgroundColor: Colors.green,
          ),
        );
      }
      print('✅ Verification email resent successfully');
    } catch (e) {
      print('❌ Failed to resend verification email: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send verification email: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isResending = false;
      });
    }
  }

  Future<void> _signOut() async {
    setState(() {
      _isLoading = true;
    });

    try {
      print('🚪 Signing out...');
      await _authService.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) =>  EmailLoginScreen()),
          (route) => false,
        );
      }
      print('✅ Signed out successfully');
    } catch (e) {
      print('❌ Error signing out: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error signing out: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Add debug method to check current status
  Future<void> _debugStatus() async {
    try {
      final user = _authService.auth.currentUser;
      print('=== DEBUG INFO ===');
      print('User: ${user?.email}');
      print('UID: ${user?.uid}');
      print('Email Verified: ${user?.emailVerified}');
      
      if (user != null) {
        final userDoc = await _authService.firestore.collection('users').doc(user.uid).get();
        if (userDoc.exists) {
          print('Firestore Data: ${userDoc.data()}');
        }
      }
      print('==================');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Check console for debug info')),
        );
      }
    } catch (e) {
      print('Debug error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Email Verification Required'),
        automaticallyImplyLeading: false,
        actions: [
          // Debug button - remove in production
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: _debugStatus,
            tooltip: 'Debug Info',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.email_outlined,
              size: 80,
              color: Colors.orange,
            ),
            const SizedBox(height: 20),
            const Text(
              'Verify Your Email Address',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            const Text(
              'We\'ve sent a verification link to your email address. '
              'Please click the link in the email to verify your account and continue.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 10),
            const Text(
              'This screen will automatically update once your email is verified.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.blue),
            ),
            const SizedBox(height: 30),
            
            // Check Verification Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _checkEmailVerification,
                icon: const Icon(Icons.refresh),
                label: const Text('Check Verification Status'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 15),
            
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : _signOut,
                    child: _isLoading 
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Sign Out'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isResending ? null : _resendVerificationEmail,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                    ),
                    child: _isResending
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Resend Email'),
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 10),
            
            // Troubleshooting tips
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Not receiving the email?',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text('• Check your spam folder'),
                  Text('• Ensure you entered the correct email address'),
                  Text('• Wait a few minutes and try again'),
                  SizedBox(height: 8),
                  Text(
                    'After verifying your email, the app will automatically continue.',
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Colors.green,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}