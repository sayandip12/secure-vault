import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/vault_service.dart';
import '../utils/app_theme.dart';

class UploadProgressBar extends StatelessWidget {
  const UploadProgressBar({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<VaultService>().uploadProgress;
    if (progress == null) return const SizedBox.shrink();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      color: AppTheme.vaultDark,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (progress.status == UploadStatus.failed)
                const Icon(Icons.error_outline,
                    color: AppTheme.vaultRed, size: 16)
              else if (progress.status == UploadStatus.complete)
                const Icon(Icons.check_circle_outline,
                    color: AppTheme.vaultGreen, size: 16)
              else
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.vaultAccent,
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _statusLabel(progress),
                  style: const TextStyle(
                      color: AppTheme.vaultText, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                progress.status == UploadStatus.complete
                    ? 'Done!'
                    : '${(progress.progress * 100).toInt()}%',
                style: TextStyle(
                  color: progress.status == UploadStatus.failed
                      ? AppTheme.vaultRed
                      : AppTheme.vaultAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.progress,
              backgroundColor: AppTheme.vaultBorder,
              valueColor: AlwaysStoppedAnimation<Color>(
                progress.status == UploadStatus.failed
                    ? AppTheme.vaultRed
                    : progress.status == UploadStatus.complete
                        ? AppTheme.vaultGreen
                        : AppTheme.vaultAccent,
              ),
              minHeight: 3,
            ),
          ),
        ],
      ),
    );
  }

  String _statusLabel(UploadProgress progress) {
    switch (progress.status) {
      case UploadStatus.encrypting:
        return 'Encrypting ${progress.fileName}...';
      case UploadStatus.uploading:
        return 'Uploading ${progress.fileName}...';
      case UploadStatus.savingMetadata:
        return 'Saving metadata...';
      case UploadStatus.complete:
        return '${progress.fileName} secured';
      case UploadStatus.failed:
        return 'Failed: ${progress.error ?? 'Unknown error'}';
    }
  }
}
