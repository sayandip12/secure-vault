import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth/error_codes.dart' as auth_error;
import 'package:shared_preferences/shared_preferences.dart';
import 'encryption_service.dart';

class BiometricService {
  static final BiometricService instance = BiometricService._internal();
  BiometricService._internal();

  final LocalAuthentication _localAuth = LocalAuthentication();

  /// Check if biometric authentication is available
  Future<BiometricAvailability> checkBiometricAvailability() async {
    try {
      final bool canAuthenticate = await _localAuth.canCheckBiometrics;
      final bool isDeviceSupported = await _localAuth.isDeviceSupported();

      if (!isDeviceSupported) {
        return BiometricAvailability.deviceNotSupported;
      }

      if (!canAuthenticate) {
        return BiometricAvailability.notEnrolled;
      }

      final List<BiometricType> availableBiometrics =
          await _localAuth.getAvailableBiometrics();

      if (availableBiometrics.isEmpty) {
        return BiometricAvailability.notEnrolled;
      }

      return BiometricAvailability.available;
    } catch (e) {
      return BiometricAvailability.error;
    }
  }

  /// Get available biometric types
  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _localAuth.getAvailableBiometrics();
    } catch (e) {
      return [];
    }
  }

  /// Authenticate with biometrics
  Future<BiometricResult> authenticate({
    String reason = 'Authenticate to access your vault',
    bool allowFallback = true,
  }) async {
    try {
      final bool authenticated = await _localAuth.authenticate(
        localizedReason: reason,
        options: AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: !allowFallback,
          useErrorDialogs: true,
          sensitiveTransaction: true,
        ),
      );

      return authenticated
          ? BiometricResult.success()
          : BiometricResult.failure('Authentication failed');
    } on PlatformException catch (e) {
      if (e.code == auth_error.notAvailable) {
        return BiometricResult.notAvailable();
      } else if (e.code == auth_error.notEnrolled) {
        return BiometricResult.notEnrolled();
      } else if (e.code == auth_error.lockedOut) {
        return BiometricResult.lockedOut();
      } else if (e.code == auth_error.permanentlyLockedOut) {
        return BiometricResult.permanentlyLockedOut();
      }
      return BiometricResult.failure(e.message ?? 'Authentication error');
    } catch (e) {
      return BiometricResult.failure(e.toString());
    }
  }

  /// Stop any ongoing authentication
  Future<void> cancelAuthentication() async {
    try {
      await _localAuth.stopAuthentication();
    } catch (_) {}
  }
}

enum BiometricAvailability {
  available,
  notEnrolled,
  deviceNotSupported,
  error,
}

class BiometricResult {
  final bool success;
  final BiometricResultType type;
  final String? message;

  BiometricResult._({
    required this.success,
    required this.type,
    this.message,
  });

  factory BiometricResult.success() => BiometricResult._(
        success: true,
        type: BiometricResultType.success,
      );

  factory BiometricResult.failure(String message) => BiometricResult._(
        success: false,
        type: BiometricResultType.failure,
        message: message,
      );

  factory BiometricResult.notAvailable() => BiometricResult._(
        success: false,
        type: BiometricResultType.notAvailable,
        message: 'Biometrics not available on this device',
      );

  factory BiometricResult.notEnrolled() => BiometricResult._(
        success: false,
        type: BiometricResultType.notEnrolled,
        message: 'No biometrics enrolled. Please set up in device settings.',
      );

  factory BiometricResult.lockedOut() => BiometricResult._(
        success: false,
        type: BiometricResultType.lockedOut,
        message: 'Biometrics temporarily locked. Try again later.',
      );

  factory BiometricResult.permanentlyLockedOut() => BiometricResult._(
        success: false,
        type: BiometricResultType.permanentlyLockedOut,
        message: 'Biometrics permanently locked. Use PIN instead.',
      );
}

enum BiometricResultType {
  success,
  failure,
  notAvailable,
  notEnrolled,
  lockedOut,
  permanentlyLockedOut,
}

/// Manages PIN storage and verification
class PinService {
  static final PinService instance = PinService._internal();
  PinService._internal();

  static const String _pinHashKey = 'vault_pin_hash';
  static const String _pinSetKey = 'vault_pin_set';

  /// Set a new PIN
  Future<void> setPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final hashedPin = EncryptionService.instance.hashPin(pin);
    await prefs.setString(_pinHashKey, hashedPin);
    await prefs.setBool(_pinSetKey, true);
  }

  /// Verify a PIN
  Future<bool> verifyPin(String inputPin) async {
    final prefs = await SharedPreferences.getInstance();
    final storedHash = prefs.getString(_pinHashKey);

    if (storedHash == null) return false;

    final inputHash = EncryptionService.instance.hashPin(inputPin);
    return inputHash == storedHash;
  }

  /// Check if a PIN is set
  Future<bool> isPinSet() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_pinSetKey) ?? false;
  }

  /// Clear PIN (use during setup or reset)
  Future<void> clearPin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pinHashKey);
    await prefs.remove(_pinSetKey);
  }
}
