import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:photo_view/photo_view.dart';
import 'package:video_player/video_player.dart';
import '../models/vault_file.dart';
import '../services/vault_service.dart';
import '../utils/app_theme.dart';

class FileViewerScreen extends StatefulWidget {
  final VaultFile file;

  const FileViewerScreen({super.key, required this.file});

  @override
  State<FileViewerScreen> createState() => _FileViewerScreenState();
}

class _FileViewerScreenState extends State<FileViewerScreen> {
  File? _decryptedFile;
  bool _isLoading = true;
  String? _error;
  VideoPlayerController? _videoController;
  bool _isPlaying = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _loadFile();
  }

  @override
  void dispose() {
    _videoController?.dispose();
    // Clean up temp file
    _decryptedFile?.delete().catchError((_) => File(''));
    super.dispose();
  }

  Future<void> _loadFile() async {
    try {
      final vaultService = context.read<VaultService>();
      final file = await vaultService.downloadAndDecryptFile(widget.file);

      if (!mounted) return;

      if (file == null) {
        setState(() {
          _isLoading = false;
          _error = 'Failed to load file';
        });
        return;
      }

      _decryptedFile = file;

      if (widget.file.isVideo) {
        _videoController = VideoPlayerController.file(file);
        await _videoController!.initialize();
        _videoController!.addListener(() {
          if (mounted) setState(() {});
        });
      }

      setState(() => _isLoading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Decryption failed: ${e.toString()}';
        });
      }
    }
  }

  void _togglePlayPause() {
    if (_videoController == null) return;
    setState(() {
      if (_videoController!.value.isPlaying) {
        _videoController!.pause();
        _isPlaying = false;
      } else {
        _videoController!.play();
        _isPlaying = true;
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: _showControls
          ? AppBar(
              backgroundColor: Colors.black54,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
              title: Text(
                widget.file.name,
                style: const TextStyle(
                    color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                PopupMenuButton<String>(
                  color: AppTheme.vaultSurface,
                  icon: const Icon(Icons.more_vert, color: Colors.white),
                  onSelected: (value) {
                    if (value == 'delete') _deleteFile();
                    if (value == 'info') _showFileInfo();
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'info',
                      child: Row(
                        children: [
                          Icon(Icons.info_outline,
                              color: AppTheme.vaultText, size: 18),
                          SizedBox(width: 8),
                          Text('File Info',
                              style: TextStyle(color: AppTheme.vaultText)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline,
                              color: AppTheme.vaultRed, size: 18),
                          SizedBox(width: 8),
                          Text('Delete',
                              style: TextStyle(color: AppTheme.vaultRed)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            )
          : null,
      body: GestureDetector(
        onTap: _toggleControls,
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppTheme.vaultAccent),
            SizedBox(height: 16),
            Text(
              'Decrypting...',
              style: TextStyle(color: AppTheme.vaultTextMuted),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: AppTheme.vaultRed, size: 52),
            const SizedBox(height: 16),
            Text(
              _error!,
              style: const TextStyle(color: AppTheme.vaultRed),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (widget.file.isImage && _decryptedFile != null) {
      return PhotoView(
        imageProvider: FileImage(_decryptedFile!),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 4,
        backgroundDecoration: const BoxDecoration(color: Colors.black),
      );
    }

    if (widget.file.isVideo && _videoController != null) {
      return _buildVideoPlayer();
    }

    return _buildUnsupportedFile();
  }

  Widget _buildVideoPlayer() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: _videoController!.value.aspectRatio,
            child: VideoPlayer(_videoController!),
          ),
        ),

        // Video controls overlay
        if (_showControls)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black54,
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black54,
                  ],
                ),
              ),
            ),
          ),

        if (_showControls)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Progress bar
                  VideoProgressIndicator(
                    _videoController!,
                    allowScrubbing: true,
                    colors: const VideoProgressColors(
                      playedColor: AppTheme.vaultAccent,
                      bufferedColor: Colors.white30,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(
                            _videoController!.value.position),
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12),
                      ),
                      Text(
                        _formatDuration(_videoController!.value.duration),
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

        // Play/pause button
        if (_showControls)
          Center(
            child: GestureDetector(
              onTap: _togglePlayPause,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: Icon(
                  _videoController!.value.isPlaying
                      ? Icons.pause
                      : Icons.play_arrow,
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildUnsupportedFile() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.insert_drive_file,
              size: 72, color: AppTheme.vaultAccent),
          const SizedBox(height: 16),
          Text(
            widget.file.name,
            style: const TextStyle(color: AppTheme.vaultText, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            widget.file.formattedSize,
            style: const TextStyle(
                color: AppTheme.vaultTextMuted, fontSize: 13),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.vaultSurface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Preview not available for this file type',
              style: TextStyle(color: AppTheme.vaultTextMuted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _showFileInfo() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.vaultSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'FILE INFO',
              style: TextStyle(
                color: AppTheme.vaultTextMuted,
                fontSize: 11,
                letterSpacing: 3,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            _infoRow('Name', widget.file.name),
            _infoRow('Size', widget.file.formattedSize),
            _infoRow('Type', widget.file.mimeType),
            _infoRow(
                'Added',
                '${widget.file.uploadedAt.day}/${widget.file.uploadedAt.month}/${widget.file.uploadedAt.year}'),
            _infoRow('Encrypted', 'AES-256'),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(
                  color: AppTheme.vaultTextMuted, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: AppTheme.vaultText, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteFile() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete File',
            style: TextStyle(color: AppTheme.vaultText)),
        content: const Text(
          'This file will be permanently deleted from your vault and cloud storage.',
          style: TextStyle(color: AppTheme.vaultTextMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppTheme.vaultTextMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(color: AppTheme.vaultRed)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await context.read<VaultService>().deleteFile(widget.file.id);
      if (mounted) Navigator.pop(context);
    }
  }
}
