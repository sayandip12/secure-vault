import 'package:cloud_firestore/cloud_firestore.dart';

class VaultFolder {
  final String id;
  final String name;
  final String iconEmoji;
  final int fileCount;
  final DateTime createdAt;

  VaultFolder({
    required this.id,
    required this.name,
    required this.iconEmoji,
    required this.fileCount,
    required this.createdAt,
  });

  factory VaultFolder.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return VaultFolder(
      id: data['id'] ?? doc.id,
      name: data['name'] ?? 'Folder',
      iconEmoji: data['iconEmoji'] ?? '📁',
      fileCount: data['fileCount'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'iconEmoji': iconEmoji,
      'fileCount': fileCount,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  VaultFolder copyWith({
    String? id,
    String? name,
    String? iconEmoji,
    int? fileCount,
    DateTime? createdAt,
  }) {
    return VaultFolder(
      id: id ?? this.id,
      name: name ?? this.name,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      fileCount: fileCount ?? this.fileCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
