import 'package:cloud_firestore/cloud_firestore.dart';

enum FileType { image, video, audio, document, other }

class VaultFile {
  final String id;
  final String name;
  final String storagePath;
  final String downloadUrl;
  final String? thumbnailUrl;
  final FileType fileType;
  final String mimeType;
  final String extension;
  final int originalSize;
  final String? folderId;
  final DateTime uploadedAt;

  VaultFile({
    required this.id,
    required this.name,
    required this.storagePath,
    required this.downloadUrl,
    this.thumbnailUrl,
    required this.fileType,
    required this.mimeType,
    required this.extension,
    required this.originalSize,
    this.folderId,
    required this.uploadedAt,
  });

  factory VaultFile.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return VaultFile(
      id: data['id'] ?? doc.id,
      name: data['name'] ?? 'Unknown',
      storagePath: data['storagePath'] ?? '',
      downloadUrl: data['downloadUrl'] ?? '',
      thumbnailUrl: data['thumbnailUrl'],
      fileType: FileType.values.firstWhere(
        (e) => e.name == data['fileType'],
        orElse: () => FileType.other,
      ),
      mimeType: data['mimeType'] ?? 'application/octet-stream',
      extension: data['extension'] ?? '',
      originalSize: data['originalSize'] ?? 0,
      folderId: data['folderId'],
      uploadedAt: (data['uploadedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'storagePath': storagePath,
      'downloadUrl': downloadUrl,
      'thumbnailUrl': thumbnailUrl,
      'fileType': fileType.name,
      'mimeType': mimeType,
      'extension': extension,
      'originalSize': originalSize,
      'folderId': folderId,
      'uploadedAt': Timestamp.fromDate(uploadedAt),
    };
  }

  VaultFile copyWith({
    String? id,
    String? name,
    String? storagePath,
    String? downloadUrl,
    String? thumbnailUrl,
    FileType? fileType,
    String? mimeType,
    String? extension,
    int? originalSize,
    String? folderId,
    DateTime? uploadedAt,
  }) {
    return VaultFile(
      id: id ?? this.id,
      name: name ?? this.name,
      storagePath: storagePath ?? this.storagePath,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      fileType: fileType ?? this.fileType,
      mimeType: mimeType ?? this.mimeType,
      extension: extension ?? this.extension,
      originalSize: originalSize ?? this.originalSize,
      folderId: folderId ?? this.folderId,
      uploadedAt: uploadedAt ?? this.uploadedAt,
    );
  }

  String get formattedSize {
    if (originalSize < 1024) return '${originalSize}B';
    if (originalSize < 1024 * 1024) {
      return '${(originalSize / 1024).toStringAsFixed(1)}KB';
    }
    return '${(originalSize / (1024 * 1024)).toStringAsFixed(1)}MB';
  }

  bool get isImage => fileType == FileType.image;
  bool get isVideo => fileType == FileType.video;
  bool get isAudio => fileType == FileType.audio;
  bool get isDocument => fileType == FileType.document;
}
