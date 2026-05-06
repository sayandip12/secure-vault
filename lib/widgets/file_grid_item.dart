import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import '../models/vault_file.dart';
import '../utils/app_theme.dart';

class FileGridItem extends StatelessWidget {
  final VaultFile file;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const FileGridItem({
    super.key,
    required this.file,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.vaultSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.vaultBorder, width: 0.5),
        ),
        clipBehavior: Clip.hardEdge,
        child: file.isImage && file.thumbnailUrl != null
            ? _buildImageThumbnail()
            : _buildFilePlaceholder(),
      ),
    );
  }

  Widget _buildImageThumbnail() {
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: file.thumbnailUrl!,
          fit: BoxFit.cover,
          placeholder: (context, url) => Shimmer.fromColors(
            baseColor: AppTheme.vaultSurface,
            highlightColor: AppTheme.vaultBorder,
            child: Container(color: AppTheme.vaultSurface),
          ),
          errorWidget: (context, url, error) => _buildFilePlaceholder(),
        ),
        if (file.isVideo)
          const Center(
            child: Icon(Icons.play_circle_outline,
                color: Colors.white70, size: 32),
          ),
      ],
    );
  }

  Widget _buildFilePlaceholder() {
    Color color;
    IconData icon;

    switch (file.fileType) {
      case FileType.image:
        color = const Color(0xFF44AAFF);
        icon = Icons.image_outlined;
        break;
      case FileType.video:
        color = const Color(0xFFFF6B6B);
        icon = Icons.videocam_outlined;
        break;
      case FileType.audio:
        color = const Color(0xFF44FF88);
        icon = Icons.audiotrack_outlined;
        break;
      case FileType.document:
        color = const Color(0xFFFFCC44);
        icon = Icons.description_outlined;
        break;
      default:
        color = AppTheme.vaultTextMuted;
        icon = Icons.insert_drive_file_outlined;
    }

    return Container(
      color: color.withOpacity(0.08),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              file.name,
              style: const TextStyle(
                  color: AppTheme.vaultTextMuted, fontSize: 10),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
