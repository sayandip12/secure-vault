import 'package:flutter/material.dart';
import '../models/vault_folder.dart';
import '../utils/app_theme.dart';

class FolderCard extends StatelessWidget {
  final VaultFolder folder;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const FolderCard({
    super.key,
    required this.folder,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: () => _showOptions(context),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.vaultSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.vaultBorder, width: 0.5),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(folder.iconEmoji, style: const TextStyle(fontSize: 28)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  folder.name,
                  style: const TextStyle(
                    color: AppTheme.vaultText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${folder.fileCount} files',
                  style: const TextStyle(
                    color: AppTheme.vaultTextMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.vaultSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.vaultBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 16),
              decoration: BoxDecoration(
                color: AppTheme.vaultBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: Text(folder.iconEmoji,
                  style: const TextStyle(fontSize: 22)),
              title: Text(folder.name,
                  style: const TextStyle(
                      color: AppTheme.vaultText,
                      fontWeight: FontWeight.w600)),
            ),
            const Divider(color: AppTheme.vaultBorder, height: 1),
            ListTile(
              leading: const Icon(Icons.open_in_new,
                  color: AppTheme.vaultText, size: 20),
              title: const Text('Open',
                  style: TextStyle(color: AppTheme.vaultText)),
              onTap: () {
                Navigator.pop(ctx);
                onTap();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline,
                  color: AppTheme.vaultRed, size: 20),
              title: const Text('Delete Folder',
                  style: TextStyle(color: AppTheme.vaultRed)),
              onTap: () {
                Navigator.pop(ctx);
                onDelete();
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
