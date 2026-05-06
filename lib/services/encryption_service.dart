import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

/// AES-256-CBC encryption engine.
///
/// Key lifecycle:
///   1. App install: KeyService generates a user-specific key from the master key
///   2. EncryptionService.initializeWithKey() is called with the derived key
///   3. All file encryption/decryption uses that key + a random per-file IV
///
/// The encryption key NEVER leaves the device — only encrypted blobs go to Firebase.
class EncryptionService {
  static final EncryptionService instance = EncryptionService._internal();
  EncryptionService._internal();

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  late enc.Key _key;
  bool _initialized = false;

  static const String _fallbackKeyStorageKey = 'vault_aes_key_v1';

  bool get isInitialized => _initialized;

  // ─── INITIALIZATION ────────────────────────────────────────────────────────

  /// Initialize with a user-specific derived key (from KeyService).
  Future<void> initializeWithKey(Uint8List keyBytes) async {
    _key = enc.Key(keyBytes);
    _initialized = true;
  }

  /// Fallback initialization — generates or loads a local key (legacy / offline).
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      String? storedKey = await _secureStorage.read(key: _fallbackKeyStorageKey);

      if (storedKey == null) {
        _key = enc.Key.fromSecureRandom(32);
        await _secureStorage.write(
          key: _fallbackKeyStorageKey,
          value: base64Encode(_key.bytes),
        );
      } else {
        _key = enc.Key(base64Decode(storedKey));
      }
      _initialized = true;
    } catch (e) {
      _key = enc.Key.fromSecureRandom(32);
      _initialized = true;
    }
  }

  // ─── ENCRYPTION / DECRYPTION ───────────────────────────────────────────────

  /// Encrypts raw bytes with AES-256-CBC.
  /// Format: [16-byte IV][encrypted bytes]
  Uint8List encryptBytes(Uint8List data) {
    _ensureInitialized();
    final fileIv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(_key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encryptBytes(data, iv: fileIv);

    final result = Uint8List(16 + encrypted.bytes.length);
    result.setRange(0, 16, fileIv.bytes);
    result.setRange(16, result.length, encrypted.bytes);
    return result;
  }

  /// Decrypts bytes encrypted by [encryptBytes].
  Uint8List decryptBytes(Uint8List data) {
    _ensureInitialized();
    final fileIv = enc.IV(data.sublist(0, 16));
    final encryptedBytes = data.sublist(16);
    final encrypter = enc.Encrypter(enc.AES(_key, mode: enc.AESMode.cbc));
    return Uint8List.fromList(
      encrypter.decryptBytes(enc.Encrypted(encryptedBytes), iv: fileIv),
    );
  }

  /// Encrypts a file and saves it to a temp path. Returns an [EncryptedFileResult].
  Future<EncryptedFileResult> encryptFile(File file) async {
    _ensureInitialized();
    final bytes = await file.readAsBytes();
    final encryptedBytes = encryptBytes(bytes);

    final tempDir = await getTemporaryDirectory();
    final encryptedFile =
        File(path.join(tempDir.path, '${_fileId()}.enc'));
    await encryptedFile.writeAsBytes(encryptedBytes);

    final hash = sha256.convert(bytes).toString();
    return EncryptedFileResult(
      encryptedFile: encryptedFile,
      originalHash: hash,
      originalSize: bytes.length,
    );
  }

  /// Decrypts encrypted bytes and writes to a temporary file for display.
  Future<File> decryptToTempFile(
    Uint8List encryptedBytes,
    String originalExtension,
  ) async {
    _ensureInitialized();
    final decryptedBytes = decryptBytes(encryptedBytes);
    final tempDir = await getTemporaryDirectory();
    final tempFile = File(
      path.join(tempDir.path, '${_fileId()}.$originalExtension'),
    );
    await tempFile.writeAsBytes(decryptedBytes);
    return tempFile;
  }

  // ─── PIN HELPERS ───────────────────────────────────────────────────────────

  /// Hashes a PIN with SHA-256 (for fast local comparison without encryption).
  String hashPin(String pin) {
    return sha256.convert(utf8.encode(pin)).toString();
  }

  // ─── PRIVATE ──────────────────────────────────────────────────────────────

  void _ensureInitialized() {
    if (!_initialized) {
      throw StateError(
        'EncryptionService not initialized. Call initialize() or initializeWithKey() first.',
      );
    }
  }

  String _fileId() => DateTime.now().microsecondsSinceEpoch.toString();

  /// Clears the fallback local key (use with extreme caution).
  Future<void> clearFallbackKey() async {
    await _secureStorage.delete(key: _fallbackKeyStorageKey);
    _initialized = false;
  }
}

class EncryptedFileResult {
  final File encryptedFile;
  final String originalHash;
  final int originalSize;

  EncryptedFileResult({
    required this.encryptedFile,
    required this.originalHash,
    required this.originalSize,
  });
}
