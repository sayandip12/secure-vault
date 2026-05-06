import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'key_service.dart';

/// Handles all authentication:
///   • Google Sign-In (primary method — OAuth2)
///   • Email OTP (6-digit, stored in Firestore, 10-min expiry)
///   • Sign-Out with local key/session cleanup
class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  bool get isLoggedIn => _auth.currentUser != null;
  String? get uid => _auth.currentUser?.uid;
  String? get userEmail => _auth.currentUser?.email;
  String? get displayName => _auth.currentUser?.displayName;
  String? get photoUrl => _auth.currentUser?.photoURL;

  AuthService() {
    _auth.authStateChanges().listen((_) => notifyListeners());
  }

  // ─── GOOGLE SIGN-IN ───────────────────────────────────────────────────────

  /// Signs in with Google. Returns an [AuthResult] with success/error.
  Future<AuthResult> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return AuthResult.cancelled();

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCred =
          await _auth.signInWithCredential(credential);

      if (userCred.user != null) {
        await _createOrUpdateProfile(userCred.user!);
      }

      return AuthResult.success(userCred.user);
    } on FirebaseAuthException catch (e) {
      return AuthResult.error(_authErrorMessage(e.code));
    } catch (e) {
      return AuthResult.error('Sign in failed: ${e.toString()}');
    }
  }

  // ─── EMAIL OTP ─────────────────────────────────────────────────────────────

  /// Generates a 6-digit OTP, stores it in Firestore with 10-minute expiry.
  /// In production, send this code via a transactional email service.
  ///
  /// For the Play Store version, you'd send via Firebase Extensions (Trigger Email)
  /// or a Cloud Function calling SendGrid/Mailgun. Here we store it for demo/testing.
  Future<OtpSendResult> sendOtp(String email) async {
    try {
      final otp = _generateOtp();
      final expiry = DateTime.now().add(const Duration(minutes: 10));

      await _db.collection('otp_verifications').doc(email).set({
        'otp': otp,
        'expiresAt': Timestamp.fromDate(expiry),
        'verified': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      debugPrint('🔑 OTP for $email: $otp'); // Remove in production!
      return OtpSendResult.success(otp, email);
    } catch (e) {
      return OtpSendResult.error('Failed to send OTP: $e');
    }
  }

  /// Verifies the OTP entered by the user. Returns true if correct and not expired.
  Future<OtpVerifyResult> verifyOtp(String email, String inputOtp) async {
    try {
      final doc =
          await _db.collection('otp_verifications').doc(email).get();

      if (!doc.exists) {
        return OtpVerifyResult.error('No OTP found. Please request again.');
      }

      final data = doc.data()!;
      final storedOtp = data['otp'] as String;
      final expiry = (data['expiresAt'] as Timestamp).toDate();
      final alreadyVerified = data['verified'] as bool? ?? false;

      if (alreadyVerified) {
        return OtpVerifyResult.error('OTP already used. Please request a new one.');
      }

      if (DateTime.now().isAfter(expiry)) {
        return OtpVerifyResult.error('OTP expired. Please request again.');
      }

      if (inputOtp.trim() != storedOtp) {
        return OtpVerifyResult.error('Incorrect OTP. Please try again.');
      }

      // Mark as used
      await _db
          .collection('otp_verifications')
          .doc(email)
          .update({'verified': true});

      return OtpVerifyResult.success();
    } catch (e) {
      return OtpVerifyResult.error('Verification failed: $e');
    }
  }

  // ─── PROFILE ──────────────────────────────────────────────────────────────

  Future<void> _createOrUpdateProfile(User user) async {
    final docRef = _db.collection('users').doc(user.uid);
    final doc = await docRef.get();

    if (!doc.exists) {
      await docRef.set({
        'uid': user.uid,
        'email': user.email,
        'displayName': user.displayName,
        'photoURL': user.photoURL,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),
        'storageUsed': 0,
        'fileCount': 0,
      });
    } else {
      await docRef.update({
        'lastLoginAt': FieldValue.serverTimestamp(),
        'email': user.email,
        'displayName': user.displayName,
        'photoURL': user.photoURL,
      });
    }
  }

  // ─── SIGN OUT ─────────────────────────────────────────────────────────────

  Future<void> signOut() async {
    try {
      await KeyService.instance.clearLocalKey();
      await _googleSignIn.signOut();
      await _auth.signOut();

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('vault_unlocked');
      await prefs.remove('last_unlock_time');

      notifyListeners();
    } catch (e) {
      debugPrint('Sign out error: $e');
    }
  }

  // ─── HELPERS ──────────────────────────────────────────────────────────────

  String _generateOtp() {
    final rng = Random.secure();
    return (100000 + rng.nextInt(900000)).toString();
  }

  String _authErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'invalid-email':
        return 'Invalid email address.';
      case 'weak-password':
        return 'Password is too weak.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Try again later.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }
}

// ─── RESULT TYPES ───────────────────────────────────────────────────────────

class AuthResult {
  final bool success;
  final User? user;
  final String? error;
  final bool cancelled;

  AuthResult._({
    required this.success,
    this.user,
    this.error,
    this.cancelled = false,
  });

  factory AuthResult.success(User? user) =>
      AuthResult._(success: true, user: user);
  factory AuthResult.error(String error) =>
      AuthResult._(success: false, error: error);
  factory AuthResult.cancelled() =>
      AuthResult._(success: false, cancelled: true);
}

class OtpSendResult {
  final bool success;
  final String? otp; // Only used for dev testing
  final String? email;
  final String? error;

  OtpSendResult._({required this.success, this.otp, this.email, this.error});
  factory OtpSendResult.success(String otp, String email) =>
      OtpSendResult._(success: true, otp: otp, email: email);
  factory OtpSendResult.error(String error) =>
      OtpSendResult._(success: false, error: error);
}

class OtpVerifyResult {
  final bool success;
  final String? error;

  OtpVerifyResult._({required this.success, this.error});
  factory OtpVerifyResult.success() => OtpVerifyResult._(success: true);
  factory OtpVerifyResult.error(String error) =>
      OtpVerifyResult._(success: false, error: error);
}
