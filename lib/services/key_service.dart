import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart' as pc;
import 'encryption_service.dart';

/// Manages per-user vault encryption keys, recovery keys, and key restoration.
///
/// SECURITY MODEL:
/// - Each user gets a 256-bit random MASTER KEY (shown as 8 groups of 4 HEX chars)
/// - The master key is derived into an AES-256 key via PBKDF2-SHA256
/// - The master key is NEVER sent to the server
/// - A VERIFICATION HASH (SHA-256 of master key + uid) is stored in Firestore
///   so we can confirm a user entered the right recovery key on reinstall
/// - The locally-derived AES key lives in Android Keystore via flutter_secure_storage
class KeyService {
  static final KeyService instance = KeyService._internal();
  KeyService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _localKeyStorageKey = 'vault_user_aes_key_v2';
  static const _keyVerificationCollection = 'vault_key_registry';

  // ─── RECOVERY KEY ────────────────────────────────────────────────────────

  /// Generates a new random 32-byte master key, formatted as human-readable
  /// groups: ABCD-EFGH-1234-5678-ABCD-EFGH-1234-5678 (8 groups × 4 hex = 64 chars)
  String generateMasterKey() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    // Format as XXXX-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX
    return List.generate(8, (i) => hex.substring(i * 8, i * 8 + 8))
        .join('-')
        .toUpperCase();
  }

  /// Derives an AES-256 key from the master key + uid using PBKDF2-SHA256.
  Uint8List deriveAesKey(String masterKey, String uid) {
    final clean = masterKey.replaceAll('-', '').toLowerCase();
    final keyBytes = Uint8List.fromList(utf8.encode(clean));
    final saltBytes = Uint8List.fromList(utf8.encode(uid));

    final pbkdf2 = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA256Digest(), 64));
    pbkdf2.init(pc.Pbkdf2Parameters(saltBytes, 100000, 32));
    return pbkdf2.process(keyBytes);
  }

  // ─── KEY SETUP (first time / fresh install) ───────────────────────────────

  /// Called once when a user sets up their vault for the first time.
  /// - Derives AES key and stores it locally in Keystore
  /// - Stores a verification hash in Firestore (not the key itself!)
  Future<void> setupUserKey(String masterKey, String uid) async {
    final aesKey = deriveAesKey(masterKey, uid);

    // Store derived key locally (hardware-backed on Android)
    await _secure.write(
      key: _localKeyStorageKey,
      value: base64Encode(aesKey),
    );

    // Initialize the encryption service with this user's key
    await EncryptionService.instance.initializeWithKey(aesKey);

    // Store verification hash in Firestore — NEVER the key itself
    final verificationHash = _computeVerificationHash(masterKey, uid);
    await _db.collection(_keyVerificationCollection).doc(uid).set({
      'verificationHash': verificationHash,
      'createdAt': FieldValue.serverTimestamp(),
      'keyVersion': 2,
      'algorithm': 'PBKDF2-SHA256-100k',
    }, SetOptions(merge: true));
  }

  // ─── KEY RESTORATION (after reinstall) ───────────────────────────────────

  /// Validates a user-entered recovery key against the Firestore hash.
  /// Returns true if the key is correct.
  Future<bool> verifyRecoveryKey(String masterKey, String uid) async {
    try {
      final doc = await _db
          .collection(_keyVerificationCollection)
          .doc(uid)
          .get();

      if (!doc.exists) return false;

      final storedHash = doc.data()?['verificationHash'] as String?;
      if (storedHash == null) return false;

      final inputHash = _computeVerificationHash(masterKey, uid);
      return inputHash == storedHash;
    } catch (e) {
      debugPrint('Key verification error: $e');
      return false;
    }
  }

  /// Called after verifying recovery key — re-derives and stores locally.
  Future<void> restoreFromRecoveryKey(String masterKey, String uid) async {
    final aesKey = deriveAesKey(masterKey, uid);
    await _secure.write(
      key: _localKeyStorageKey,
      value: base64Encode(aesKey),
    );
    await EncryptionService.instance.initializeWithKey(aesKey);
  }

  // ─── LOCAL KEY LOADING (on app launch) ───────────────────────────────────

  /// Loads the locally stored AES key (if present) and initializes encryption.
  /// Returns true if a local key was found and loaded successfully.
  Future<bool> loadLocalKey() async {
    try {
      final stored = await _secure.read(key: _localKeyStorageKey);
      if (stored == null) return false;

      final keyBytes = base64Decode(stored);
      await EncryptionService.instance.initializeWithKey(keyBytes);
      return true;
    } catch (e) {
      debugPrint('Failed to load local key: $e');
      return false;
    }
  }

  /// Returns true if the user has a verified key registered in Firestore.
  Future<bool> hasRegisteredKey(String uid) async {
    try {
      final doc = await _db
          .collection(_keyVerificationCollection)
          .doc(uid)
          .get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  /// Clears the local key from secure storage (e.g. on sign-out).
  Future<void> clearLocalKey() async {
    await _secure.delete(key: _localKeyStorageKey);
  }

  // ─── HELPERS ─────────────────────────────────────────────────────────────

  String _computeVerificationHash(String masterKey, String uid) {
    final clean = masterKey.replaceAll('-', '').toLowerCase();
    final input = '$clean:$uid:vault_v2';
    return sha256.convert(utf8.encode(input)).toString();
  }
}
