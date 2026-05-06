import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart' as fp;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:permission_handler/permission_handler.dart';
import 'package:mime/mime.dart';
import 'package:uuid/uuid.dart';

import '../models/vault_file.dart';
import '../models/vault_folder.dart';
import 'encryption_service.dart';

class VaultService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _imagePicker = ImagePicker();
  final Uuid _uuid = const Uuid();

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  List<VaultFile> _files = [];
  List<VaultFolder> _folders = [];
  bool _isLoading = false;
  String? _currentFolderId;
  UploadProgress? _uploadProgress;

  List<VaultFile> get files => _files;
  List<VaultFolder> get folders => _folders;
  bool get isLoading => _isLoading;
  String? get currentFolderId => _currentFolderId;
  UploadProgress? get uploadProgress => _uploadProgress;

  List<VaultFile> get currentFiles => _currentFolderId == null
      ? _files
      : _files.where((f) => f.folderId == _currentFolderId).toList();

  /// Load all files and folders for current user
  Future<void> loadVaultData() async {
    if (_uid == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      // Load folders
      final foldersSnapshot = await _firestore
          .collection('users')
          .doc(_uid)
          .collection('folders')
          .orderBy('createdAt', descending: false)
          .get();

      _folders = foldersSnapshot.docs
          .map((doc) => VaultFolder.fromFirestore(doc))
          .toList();

      // Load files
      final filesSnapshot = await _firestore
          .collection('users')
          .doc(_uid)
          .collection('files')
          .orderBy('uploadedAt', descending: true)
          .get();

      _files =
          filesSnapshot.docs.map((doc) => VaultFile.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error loading vault data: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Create a new folder
  Future<VaultFolder?> createFolder(String name, {String? iconEmoji}) async {
    if (_uid == null) return null;

    try {
      final folderId = _uuid.v4();
      final folderData = {
        'id': folderId,
        'name': name,
        'iconEmoji': iconEmoji ?? '📁',
        'fileCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await _firestore
          .collection('users')
          .doc(_uid)
          .collection('folders')
          .doc(folderId)
          .set(folderData);

      final folder = VaultFolder(
        id: folderId,
        name: name,
        iconEmoji: iconEmoji ?? '📁',
        fileCount: 0,
        createdAt: DateTime.now(),
      );

      _folders.add(folder);
      notifyListeners();

      return folder;
    } catch (e) {
      debugPrint('Error creating folder: $e');
      return null;
    }
  }

  /// Delete a folder and its files
  Future<bool> deleteFolder(String folderId) async {
    if (_uid == null) return false;

    try {
      // Delete all files in folder
      final folderFiles = _files.where((f) => f.folderId == folderId).toList();
      for (final file in folderFiles) {
        await deleteFile(file.id);
      }

      // Delete folder document
      await _firestore
          .collection('users')
          .doc(_uid)
          .collection('folders')
          .doc(folderId)
          .delete();

      _folders.removeWhere((f) => f.id == folderId);
      notifyListeners();

      return true;
    } catch (e) {
      debugPrint('Error deleting folder: $e');
      return false;
    }
  }

  /// Pick image from gallery
  Future<XFile?> pickImage({bool fromCamera = false}) async {
    final status = fromCamera
        ? await Permission.camera.request()
        : await Permission.photos.request();

    if (status.isDenied) return null;

    try {
      return await _imagePicker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 100,
      );
    } catch (e) {
      debugPrint('Error picking image: $e');
      return null;
    }
  }

  /// Pick video from gallery
  Future<XFile?> pickVideo({bool fromCamera = false}) async {
    final status = fromCamera
        ? await Permission.camera.request()
        : await Permission.videos.request();

    if (status.isDenied) return null;

    try {
      return await _imagePicker.pickVideo(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxDuration: const Duration(minutes: 30),
      );
    } catch (e) {
      debugPrint('Error picking video: $e');
      return null;
    }
  }

  /// Pick any file
  Future<fp.FilePickerResult?> pickFile() async {
    try {
      return await fp.FilePicker.platform.pickFiles(
        allowMultiple: true,
        withData: false,
        withReadStream: false,
      );
    } catch (e) {
      debugPrint('Error picking file: $e');
      return null;
    }
  }

  /// Upload file with encryption
  Future<VaultFile?> uploadFile({
    required String filePath,
    required FileType fileType,
    String? folderId,
    Function(double)? onProgress,
  }) async {
    if (_uid == null) return null;

    final file = File(filePath);
    if (!await file.exists()) return null;

    try {
      final fileId = _uuid.v4();
      final fileName = path.basename(filePath);
      final extension = path.extension(filePath).replaceFirst('.', '');
      final mimeType = lookupMimeType(filePath) ?? 'application/octet-stream';

      // Update progress
      _uploadProgress = UploadProgress(
        fileName: fileName,
        progress: 0,
        status: UploadStatus.encrypting,
      );
      notifyListeners();

      // STEP 1: Encrypt the file
      final encryptResult = await EncryptionService.instance.encryptFile(file);

      _uploadProgress = _uploadProgress!.copyWith(
        progress: 0.1,
        status: UploadStatus.uploading,
      );
      notifyListeners();

      // STEP 2: Upload encrypted file to Firebase Storage
      final storagePath = 'users/$_uid/files/$fileId.enc';
      final storageRef = _storage.ref(storagePath);

      final uploadTask = storageRef.putFile(
        encryptResult.encryptedFile,
        SettableMetadata(
          contentType: 'application/octet-stream',
          customMetadata: {
            'originalMimeType': mimeType,
            'originalExtension': extension,
            'encrypted': 'true',
            'encryptionVersion': '1',
          },
        ),
      );

      // Listen to upload progress
      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        final progress =
            0.1 + (snapshot.bytesTransferred / snapshot.totalBytes) * 0.85;
        _uploadProgress = _uploadProgress!.copyWith(progress: progress);
        onProgress?.call(progress);
        notifyListeners();
      });

      await uploadTask;

      // STEP 3: Get download URL (for metadata, not for direct access)
      final downloadUrl = await storageRef.getDownloadURL();

      _uploadProgress = _uploadProgress!.copyWith(
        progress: 0.95,
        status: UploadStatus.savingMetadata,
      );
      notifyListeners();

      // STEP 4: Generate thumbnail for images
      String? thumbnailUrl;
      if (fileType == FileType.image) {
        thumbnailUrl = await _uploadThumbnail(file, fileId);
      }

      // STEP 5: Save metadata to Firestore
      final now = DateTime.now();
      final fileData = {
        'id': fileId,
        'name': fileName,
        'storagePath': storagePath,
        'downloadUrl': downloadUrl,
        'thumbnailUrl': thumbnailUrl,
        'fileType': fileType.name,
        'mimeType': mimeType,
        'extension': extension,
        'originalSize': encryptResult.originalSize,
        'originalHash': encryptResult.originalHash,
        'folderId': folderId,
        'uploadedAt': FieldValue.serverTimestamp(),
        'userId': _uid,
      };

      await _firestore
          .collection('users')
          .doc(_uid)
          .collection('files')
          .doc(fileId)
          .set(fileData);

      // Update folder file count
      if (folderId != null) {
        await _firestore
            .collection('users')
            .doc(_uid)
            .collection('folders')
            .doc(folderId)
            .update({'fileCount': FieldValue.increment(1)});
      }

      // STEP 6: Delete original file from gallery (hide it)
      await _hideOriginalFile(filePath);

      // Clean up temp encrypted file
      await encryptResult.encryptedFile.delete();

      // Create local VaultFile object
      final vaultFile = VaultFile(
        id: fileId,
        name: fileName,
        storagePath: storagePath,
        downloadUrl: downloadUrl,
        thumbnailUrl: thumbnailUrl,
        fileType: fileType,
        mimeType: mimeType,
        extension: extension,
        originalSize: encryptResult.originalSize,
        folderId: folderId,
        uploadedAt: now,
      );

      _files.insert(0, vaultFile);

      _uploadProgress = _uploadProgress!.copyWith(
        progress: 1.0,
        status: UploadStatus.complete,
      );
      notifyListeners();

      // Clear progress after delay
      await Future.delayed(const Duration(seconds: 2));
      _uploadProgress = null;
      notifyListeners();

      return vaultFile;
    } catch (e) {
      debugPrint('Upload error: $e');
      _uploadProgress = _uploadProgress?.copyWith(
        status: UploadStatus.failed,
        error: e.toString(),
      );
      notifyListeners();
      return null;
    }
  }

  /// Download and decrypt a file for display
  Future<File?> downloadAndDecryptFile(VaultFile vaultFile) async {
    if (_uid == null) return null;

    try {
      final storageRef = _storage.ref(vaultFile.storagePath);

      // Download encrypted bytes
      final Uint8List? encryptedBytes = await storageRef.getData(
        100 * 1024 * 1024, // Max 100MB
      );

      if (encryptedBytes == null) return null;

      // Decrypt and save to temp file
      final decryptedFile = await EncryptionService.instance.decryptToTempFile(
        encryptedBytes,
        vaultFile.extension,
      );

      return decryptedFile;
    } catch (e) {
      debugPrint('Download/decrypt error: $e');
      return null;
    }
  }

  /// Delete a vault file
  Future<bool> deleteFile(String fileId) async {
    if (_uid == null) return false;

    try {
      final vaultFile = _files.firstWhere((f) => f.id == fileId);

      // Delete from Storage
      await _storage.ref(vaultFile.storagePath).delete();

      // Delete thumbnail if exists
      if (vaultFile.thumbnailUrl != null) {
        try {
          await _storage.ref('users/$_uid/thumbnails/$fileId.jpg').delete();
        } catch (_) {}
      }

      // Delete from Firestore
      await _firestore
          .collection('users')
          .doc(_uid)
          .collection('files')
          .doc(fileId)
          .delete();

      // Update folder count
      if (vaultFile.folderId != null) {
        await _firestore
            .collection('users')
            .doc(_uid)
            .collection('folders')
            .doc(vaultFile.folderId)
            .update({'fileCount': FieldValue.increment(-1)});
      }

      _files.removeWhere((f) => f.id == fileId);
      notifyListeners();

      return true;
    } catch (e) {
      debugPrint('Delete error: $e');
      return false;
    }
  }

  /// Move file to different folder
  Future<bool> moveFile(String fileId, String? targetFolderId) async {
    if (_uid == null) return false;

    try {
      final fileIndex = _files.indexWhere((f) => f.id == fileId);
      if (fileIndex == -1) return false;

      final vaultFile = _files[fileIndex];

      // Update old folder count
      if (vaultFile.folderId != null) {
        await _firestore
            .collection('users')
            .doc(_uid)
            .collection('folders')
            .doc(vaultFile.folderId)
            .update({'fileCount': FieldValue.increment(-1)});
      }

      // Update file metadata
      await _firestore
          .collection('users')
          .doc(_uid)
          .collection('files')
          .doc(fileId)
          .update({'folderId': targetFolderId});

      // Update new folder count
      if (targetFolderId != null) {
        await _firestore
            .collection('users')
            .doc(_uid)
            .collection('folders')
            .doc(targetFolderId)
            .update({'fileCount': FieldValue.increment(1)});
      }

      _files[fileIndex] = vaultFile.copyWith(folderId: targetFolderId);
      notifyListeners();

      return true;
    } catch (e) {
      debugPrint('Move error: $e');
      return false;
    }
  }

  /// Set current folder
  void setCurrentFolder(String? folderId) {
    _currentFolderId = folderId;
    notifyListeners();
  }

  /// Upload thumbnail for images
  Future<String?> _uploadThumbnail(File imageFile, String fileId) async {
    if (_uid == null) return null;

    try {
      final thumbnailPath = 'users/$_uid/thumbnails/$fileId.jpg';
      final ref = _storage.ref(thumbnailPath);

      // Upload original as thumbnail (in production, resize first)
      await ref.putFile(
        imageFile,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      return await ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  /// Hide original file from gallery
  Future<void> _hideOriginalFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return;

      if (Platform.isAndroid) {
        // Move to hidden folder with .nomedia
        final appDir = await getApplicationDocumentsDirectory();
        final hiddenDir = Directory('${appDir.path}/.vault_hidden');
        if (!await hiddenDir.exists()) {
          await hiddenDir.create(recursive: true);

          // Create .nomedia file to hide from gallery
          final nomediaFile = File('${hiddenDir.path}/.nomedia');
          if (!await nomediaFile.exists()) {
            await nomediaFile.create();
          }
        }

        // Delete original - files are stored in Firebase
        await file.delete();
      } else if (Platform.isIOS) {
        // On iOS, just delete the local copy
        await file.delete();
      }
    } catch (e) {
      debugPrint('Error hiding file: $e');
    }
  }

  /// Get storage statistics
  Future<StorageStats> getStorageStats() async {
    final totalSize = _files.fold<int>(0, (sum, f) => sum + f.originalSize);
    final imageCount = _files.where((f) => f.fileType == FileType.image).length;
    final videoCount = _files.where((f) => f.fileType == FileType.video).length;
    final otherCount = _files.where((f) => f.fileType == FileType.other).length;

    return StorageStats(
      totalFiles: _files.length,
      totalSize: totalSize,
      imageCount: imageCount,
      videoCount: videoCount,
      otherCount: otherCount,
    );
  }

  /// Sort files
  void sortFiles(SortOption option) {
    switch (option) {
      case SortOption.dateDesc:
        _files.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
        break;
      case SortOption.dateAsc:
        _files.sort((a, b) => a.uploadedAt.compareTo(b.uploadedAt));
        break;
      case SortOption.nameAsc:
        _files.sort((a, b) => a.name.compareTo(b.name));
        break;
      case SortOption.nameDesc:
        _files.sort((a, b) => b.name.compareTo(a.name));
        break;
      case SortOption.sizeDesc:
        _files.sort((a, b) => b.originalSize.compareTo(a.originalSize));
        break;
    }
    notifyListeners();
  }
}

enum SortOption { dateDesc, dateAsc, nameAsc, nameDesc, sizeDesc }

class StorageStats {
  final int totalFiles;
  final int totalSize;
  final int imageCount;
  final int videoCount;
  final int otherCount;

  StorageStats({
    required this.totalFiles,
    required this.totalSize,
    required this.imageCount,
    required this.videoCount,
    required this.otherCount,
  });

  String get formattedSize {
    if (totalSize < 1024) return '${totalSize}B';
    if (totalSize < 1024 * 1024) return '${(totalSize / 1024).toStringAsFixed(1)}KB';
    if (totalSize < 1024 * 1024 * 1024) {
      return '${(totalSize / (1024 * 1024)).toStringAsFixed(1)}MB';
    }
    return '${(totalSize / (1024 * 1024 * 1024)).toStringAsFixed(1)}GB';
  }
}

class UploadProgress {
  final String fileName;
  final double progress;
  final UploadStatus status;
  final String? error;

  UploadProgress({
    required this.fileName,
    required this.progress,
    required this.status,
    this.error,
  });

  UploadProgress copyWith({
    String? fileName,
    double? progress,
    UploadStatus? status,
    String? error,
  }) {
    return UploadProgress(
      fileName: fileName ?? this.fileName,
      progress: progress ?? this.progress,
      status: status ?? this.status,
      error: error ?? this.error,
    );
  }
}

enum UploadStatus { encrypting, uploading, savingMetadata, complete, failed }
