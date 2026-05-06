import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import '../services/vault_service.dart';
import '../models/vault_file.dart';
import '../utils/app_theme.dart';

class AddFileSheet extends StatefulWidget {
  final Function(List<String>) onFilesAdded;

  const AddFileSheet({super.key, required this.onFilesAdded});

  @override
  State<AddFileSheet> createState() => _AddFileSheetState();
}

class _AddFileSheetState extends State<AddFileSheet> {
  bool _isUploading = false;
  String? _selectedFolderId;

  Future<void> _pickAndUpload(BuildContext context, _PickSource source) async {
    final vaultService = context.read<VaultService>();
    List<String> uploadedIds = [];

    setState(() => _isUploading = true);

    try {
      switch (source) {
        case _PickSource.galleryImage:
          final file = await vaultService.pickImage();
          if (file != null) {
            final result = await vaultService.uploadFile(
              filePath: file.path,
              fileType: FileType.image,
              folderId: _selectedFolderId,
            );
            if (result != null) uploadedIds.add(result.id);
          }
          break;

        case _PickSource.galleryVideo:
          final file = await vaultService.pickVideo();
          if (file != null) {
            final result = await vaultService.uploadFile(
              filePath: file.path,
              fileType: FileType.video,
              folderId: _selectedFolderId,
            );
            if (result != null) uploadedIds.add(result.id);
          }
          break;

        case _PickSource.camera:
          final file = await vaultService.pickImage(fromCamera: true);
          if (file != null) {
            final result = await vaultService.uploadFile(
              filePath: file.path,
              fileType: FileType.image,
              folderId: _selectedFolderId,
            );
            if (result != null) uploadedIds.add(result.id);
          }
          break;

        case _PickSource.cameraVideo:
          final file = await vaultService.pickVideo(fromCamera: true);
          if (file != null) {
            final result = await vaultService.uploadFile(
              filePath: file.path,
              fileType: FileType.video,
              folderId: _selectedFolderId,
            );
            if (result != null) uploadedIds.add(result.id);
          }
          break;

        case _PickSource.files:
          final result = await vaultService.pickFile();
          if (result != null && result.files.isNotEmpty) {
            for (final file in result.files) {
              if (file.path == null) continue;
              final mimeType = lookupMimeType(file.path!) ?? '';
              FileType fileType;
              if (mimeType.startsWith('image/')) {
                fileType = FileType.image;
              } else if (mimeType.startsWith('video/')) {
                fileType = FileType.video;
              } else if (mimeType.startsWith('audio/')) {
                fileType = FileType.audio;
              } else if (mimeType.contains('pdf') ||
                  mimeType.contains('document') ||
                  mimeType.contains('text')) {
                fileType = FileType.document;
              } else {
                fileType = FileType.other;
              }

              final uploaded = await vaultService.uploadFile(
                filePath: file.path!,
                fileType: fileType,
                folderId: _selectedFolderId,
              );
              if (uploaded != null) uploadedIds.add(uploaded.id);
            }
          }
          break;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
        Navigator.pop(context);
        widget.onFilesAdded(uploadedIds);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vaultService = context.watch<VaultService>();

    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.vaultSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.vaultBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              color: AppTheme.vaultBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'ADD TO VAULT',
              style: TextStyle(
                color: AppTheme.vaultTextMuted,
                fontSize: 11,
                letterSpacing: 3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          // Folder selector
          if (vaultService.folders.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.vaultDark,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.vaultBorder),
                ),
                child: DropdownButton<String?>(
                  value: _selectedFolderId,
                  isExpanded: true,
                  underline: const SizedBox(),
                  dropdownColor: AppTheme.vaultSurface,
                  hint: const Text('Add to folder (optional)',
                      style: TextStyle(
                          color: AppTheme.vaultTextMuted, fontSize: 13)),
                  style: const TextStyle(
                      color: AppTheme.vaultText, fontSize: 13),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No folder (root)'),
                    ),
                    ...vaultService.folders.map((folder) =>
                        DropdownMenuItem<String?>(
                          value: folder.id,
                          child: Text(
                              '${folder.iconEmoji} ${folder.name}'),
                        )),
                  ],
                  onChanged: (value) =>
                      setState(() => _selectedFolderId = value),
                ),
              ),
            ),

          const SizedBox(height: 8),

          // Source options grid
          Padding(
            padding: const EdgeInsets.all(16),
            child: GridView.count(
              shrinkWrap: true,
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _sourceButton(
                  context,
                  icon: Icons.photo_library_outlined,
                  label: 'Gallery\nPhotos',
                  color: const Color(0xFF44AAFF),
                  onTap: () => _pickAndUpload(context, _PickSource.galleryImage),
                ),
                _sourceButton(
                  context,
                  icon: Icons.video_library_outlined,
                  label: 'Gallery\nVideos',
                  color: const Color(0xFFFF6B6B),
                  onTap: () => _pickAndUpload(context, _PickSource.galleryVideo),
                ),
                _sourceButton(
                  context,
                  icon: Icons.camera_alt_outlined,
                  label: 'Camera\nPhoto',
                  color: const Color(0xFF44FF88),
                  onTap: () => _pickAndUpload(context, _PickSource.camera),
                ),
                _sourceButton(
                  context,
                  icon: Icons.videocam_outlined,
                  label: 'Camera\nVideo',
                  color: const Color(0xFFFF9F0A),
                  onTap: () => _pickAndUpload(context, _PickSource.cameraVideo),
                ),
                _sourceButton(
                  context,
                  icon: Icons.folder_open_outlined,
                  label: 'Files &\nDocs',
                  color: const Color(0xFFFFCC44),
                  onTap: () => _pickAndUpload(context, _PickSource.files),
                ),
              ],
            ),
          ),

          if (_isUploading)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.vaultAccent,
                    ),
                  ),
                  SizedBox(width: 8),
                  Text('Encrypting & uploading...',
                      style: TextStyle(
                          color: AppTheme.vaultTextMuted, fontSize: 13)),
                ],
              ),
            ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _sourceButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _isUploading ? null : onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 11, height: 1.3),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

enum _PickSource { galleryImage, galleryVideo, camera, cameraVideo, files }
