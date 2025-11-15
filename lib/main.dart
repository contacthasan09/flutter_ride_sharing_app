// main.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:ride_sharings/firebase_options.dart';
import 'package:ride_sharings/models/user_model.dart';
import 'package:ride_sharings/screens/admin_approval_pending_screen.dart';
import 'package:ride_sharings/screens/driver_screen.dart/driver_home_screen.dart';
import 'package:ride_sharings/screens/email_verification_screen.dart';
import 'services/auth_service.dart';
import 'screens/login_screen.dart';
import 'screens/user_home_screen.dart';
import 'screens/driver_home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  final AuthService _authService = AuthService();

  MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ride Sharing App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: AuthWrapper(authService: _authService),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  final AuthService authService;

  const AuthWrapper({Key? key, required this.authService}) : super(key: key);

  @override
  _AuthWrapperState createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: widget.authService.authStateChanges,
      builder: (context, snapshot) {
        print('=== AUTH STREAM UPDATE ===');
        print('Connection state: ${snapshot.connectionState}');
        print('Has data: ${snapshot.hasData}');
        print('Has error: ${snapshot.hasError}');
        print('User: ${snapshot.data}');
        print('========================');

        // Show loading while checking auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          print('⏳ Waiting for auth state...');
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  Text('Checking authentication...'),
                ],
              ),
            ),
          );
        }

        // If user is not authenticated, show login screen
        if (snapshot.data == null) {
          print('🚪 No user found, showing login screen');
          return EmailLoginScreen();
        }

        // User is authenticated, determine which screen to show
        final user = snapshot.data!;
        print('✅ User authenticated: ${user.email}');
        print('🔑 User UID: ${user.uid}');
        print('📧 Email verified: ${user.emailVerified}');

        // Check if email is verified
        if (!user.emailVerified) {
          print('🔴 Email not verified, showing verification screen');
          return EmailVerificationScreen();
        }

        // User is authenticated and email verified, determine role
        print('🔄 Determining user role...');
        return FutureBuilder<UserModel?>(
          future: widget.authService.getCurrentUser(),
          builder: (context, userSnapshot) {
            print('=== USER DATA FETCH ===');
            print('Connection state: ${userSnapshot.connectionState}');
            print('Has data: ${userSnapshot.hasData}');
            print('User data: ${userSnapshot.data}');
            print('========================');

            if (userSnapshot.connectionState == ConnectionState.waiting) {
              print('⏳ Loading user data...');
              return Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (userSnapshot.hasError) {
              print('❌ Error loading user data: ${userSnapshot.error}');
              // Fallback - show user home screen
              return UserHomeScreen();
            }

            final currentUser = userSnapshot.data;
            print('🎭 Current user role: ${currentUser?.role}');
            print('🚗 Is driver: ${currentUser?.isDriver}');

            // Determine which home screen to show
            if (currentUser?.role == 'driver' || currentUser?.isDriver == true) {
              print('🟢 Navigating to DriverHomeScreen');
              return DriverHomeScreen();
            } else {
              print('🟢 Navigating to UserHomeScreen');
              return UserHomeScreen();
            }
          },
        );
      },
    );
  }
}