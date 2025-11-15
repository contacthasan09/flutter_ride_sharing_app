import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:ride_sharings/models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
//  final GoogleSignIn _googleSignIn = GoogleSignIn();

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  FirebaseAuth get auth => _auth;
  FirebaseFirestore get firestore => _firestore;

  // Enhanced email sign up with better validation
  Future<void> signUp({
    required String email,
    required String phoneNumber,
    required String name,
    required String role,
    required String password,
    Map<String, dynamic>? vehicleInfo,
  }) async {
    try {
      print('=== SIGNUP PROCESS STARTED ===');
      
      // Validate input
      if (email.isEmpty || name.isEmpty || phoneNumber.isEmpty || password.isEmpty) {
        throw Exception('All fields are required');
      }

      if (password.length < 6) {
        throw Exception('Password must be at least 6 characters');
      }

      // Create user with email and password
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      print('✅ User created in Firebase Auth: ${userCredential.user!.uid}');

      // Send email verification
      try {
        await userCredential.user!.sendEmailVerification();
        print('✅ Email verification sent to: $email');
      } catch (e) {
        print('❌ Failed to send verification email: $e');
        throw Exception('Failed to send verification email. Please try again.');
      }

      // Prepare user data
      Map<String, dynamic> userData = {
        'uid': userCredential.user!.uid,
        'email': email.trim(),
        'phoneNumber': phoneNumber,
        'name': name.trim(),
        'role': role,
        'isEmailVerified': false,
        'isApproved': role == 'user', // Auto-approve users, drivers need admin approval
        'createdAt': FieldValue.serverTimestamp(),
        'authProvider': 'email',
        'isOnline': false,
        'totalRides': 0,
      };

      // Add vehicle info for drivers
      if (role == 'driver' && vehicleInfo != null) {
        userData['vehicleInfo'] = vehicleInfo;
      }

      // Save user data to Firestore
      await _firestore.collection('users').doc(userCredential.user!.uid).set(userData);

      print('✅ User data saved to Firestore');
      print('=== SIGNUP PROCESS COMPLETED ===');

    } on FirebaseAuthException catch (e) {
      print('❌ Firebase Auth Error during signup: ${e.code} - ${e.message}');
      
      String errorMessage;
      switch (e.code) {
        case 'email-already-in-use':
          errorMessage = 'An account already exists with this email address.';
          break;
        case 'invalid-email':
          errorMessage = 'The email address is not valid.';
          break;
        case 'operation-not-allowed':
          errorMessage = 'Email/password accounts are not enabled. Please contact support.';
          break;
        case 'weak-password':
          errorMessage = 'The password is too weak. Please use a stronger password.';
          break;
        default:
          errorMessage = 'An unexpected error occurred. Please try again.';
      }
      
      throw Exception(errorMessage);
    } catch (e) {
      print('❌ General error during signup: $e');
      throw Exception('Failed to create account. Please try again.');
    }
  }

  // Enhanced email sign in
  Future<UserCredential> signInWithEmail(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      print('Sign in error: ${e.code} - ${e.message}');
      rethrow;
    }
  }

  // Google Sign In
/*  Future<UserCredential> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw Exception('Google sign in cancelled');
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(credential);
      
      // Check if user exists in Firestore, if not create them
      if (userCredential.user != null) {
        final userDoc = await _firestore.collection('users').doc(userCredential.user!.uid).get();
        if (!userDoc.exists) {
          await _firestore.collection('users').doc(userCredential.user!.uid).set({
            'uid': userCredential.user!.uid,
            'email': userCredential.user!.email,
            'name': userCredential.user!.displayName ?? 'User',
            'phoneNumber': userCredential.user!.phoneNumber ?? '',
            'role': 'user',
            'isEmailVerified': userCredential.user!.emailVerified,
            'isApproved': true,
            'createdAt': FieldValue.serverTimestamp(),
            'authProvider': 'google',
            'isOnline': true,
            'totalRides': 0,
          });
        } else {
          // Update online status
          await _firestore.collection('users').doc(userCredential.user!.uid).update({
            'isOnline': true,
          });
        }
      }

      return userCredential;
    } catch (e) {
      print('Google sign in error: $e');
      rethrow;
    }
  }  */

  // Enhanced login status check
  Future<Map<String, dynamic>> canUserLogin(String uid) async {
    try {
      print('=== CHECKING USER LOGIN STATUS ===');
      
      // Reload user to get latest email verification status
      await _auth.currentUser?.reload();
      User? currentUser = _auth.currentUser;
      
      DocumentSnapshot userDoc = await _firestore.collection('users').doc(uid).get();
      
      if (!userDoc.exists) {
        return {'canLogin': false, 'reason': 'User not found'};
      }

      Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
      bool isEmailVerified = currentUser?.emailVerified ?? false;
      bool isApproved = userData['isApproved'] ?? false;
      String role = userData['role'] ?? 'user';

      // Check email verification
      if (!isEmailVerified) {
        final userCreationTime = userData['createdAt'] as Timestamp?;
        final now = DateTime.now();
        
        if (userCreationTime != null) {
          final timeSinceSignup = now.difference(userCreationTime.toDate());
          if (timeSinceSignup.inSeconds < 120) {
            return {'canLogin': false, 'reason': 'email_not_verified'};
          }
        }
        return {'canLogin': false, 'reason': 'email_not_verified'};
      }

      // Update Firestore with verified status if email is verified
      if (isEmailVerified && (userData['isEmailVerified'] == false || userData['isEmailVerified'] == null)) {
        await _firestore.collection('users').doc(uid).update({
          'isEmailVerified': true,
        });
      }

      // Check driver approval
      if (role == 'driver' && !isApproved) {
        return {'canLogin': false, 'reason': 'admin_approval_pending'};
      }

      // Update online status
      await _firestore.collection('users').doc(uid).update({
        'isOnline': true,
      });

      return {'canLogin': true, 'reason': ''};
      
    } catch (e) {
      print('❌ Error in canUserLogin: $e');
      return {'canLogin': false, 'reason': 'Error checking login status'};
    }
  }

  // Enhanced get current user
  Future<UserModel?> getCurrentUser() async {
    try {
      User? user = _auth.currentUser;
      
      if (user != null) {
        DocumentSnapshot userDoc = await _firestore.collection('users').doc(user.uid).get();
        
        if (userDoc.exists) {
          Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
          return UserModel.fromMap(userData);
        } else {
          // Create fallback user model
          return _createFallbackUserModel(user);
        }
      }
      
      return null;
    } catch (e) {
      print('❌ ERROR in getCurrentUser: $e');
      User? user = _auth.currentUser;
      if (user != null) {
        return _createFallbackUserModel(user);
      }
      return null;
    }
  }

  UserModel _createFallbackUserModel(User user) {
    return UserModel(
      uid: user.uid,
      email: user.email ?? '',
      name: user.displayName ?? 'User',
      phoneNumber: user.phoneNumber ?? '',
      role: 'user',
      isEmailVerified: user.emailVerified,
      isApproved: true,
      authProvider: 'email',
      isOnline: true,
      totalRides: 0,
    );
  }

  // Password reset
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // Resend verification email
  Future<void> resendVerificationEmail() async {
    if (_auth.currentUser != null) {
      await _auth.currentUser!.sendEmailVerification();
    } else {
      throw Exception('No user logged in');
    }
  }

  // Sign out with proper cleanup
  Future<void> signOut() async {
    try {
      // Update user offline status
      final currentUser = await getCurrentUser();
      if (currentUser != null) {
        await _firestore.collection('users').doc(currentUser.uid).update({
          'isOnline': false,
        });
        
        // Remove driver availability if driver
        if (currentUser.isDriver) {
          await _firestore.collection('driver_locations').doc(currentUser.uid).delete();
        }
      }
      
      await _auth.signOut();

    //  await _googleSignIn.signOut();
    
    } catch (e) {
      print('Error signing out: $e');
      throw e;
    }
  }

  // Update user profile
  Future<void> updateUserProfile(UserModel user) async {
    try {
      await _firestore.collection('users').doc(user.uid).update(user.toMap());
    } catch (e) {
      print('Error updating user profile: $e');
      throw e;
    }
  }

  // Update FCM token
  Future<void> updateFCMToken(String userId, String fcmToken) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'fcmToken': fcmToken,
        'fcmTokenUpdatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      print('Error updating FCM token: $e');
    }
  }
}