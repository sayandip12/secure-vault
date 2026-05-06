import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/vault_folder.dart';
import '../services/vault_service.dart';
import '../utils/app_theme.dart';

class CreateFolderDialog extends StatefulWidget {
  final Function(VaultFolder) onFolderCreated;

  const CreateFolderDialog({super.key, required this.onFolderCreated});

  @override
  State<CreateFolderDialog> createState() => _CreateFolderDialogState();
}

class _CreateFolderDialogState extends State<CreateFolderDialog> {
  final _controller = TextEditingController();
  String _selectedEmoji = '📁';
  bool _isCreating = false;

  static const List<String> _emojis = [
    '📁', '🔒', '💼', '📸', '🎬', '🎵', '📄', '🗂️',
    '❤️', '⭐', '🔑', '💎', '🎯', '🚀', '🌟', '💡',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;

    setState(() => _isCreating = true);

    final folder = await context.read<VaultService>().createFolder(
          name,
          iconEmoji: _selectedEmoji,
        );

    if (!mounted) return;

    if (folder != null) {
      widget.onFolderCreated(folder);
      Navigator.pop(context);
    } else {
      setState(() => _isCreating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to create folder')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.vaultSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.vaultBorder),
      ),
      title: const Text(
        'New Folder',
        style: TextStyle(
            color: AppTheme.vaultText, fontWeight: FontWeight.w600),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Emoji selector
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _emojis.map((emoji) {
              final selected = emoji == _selectedEmoji;
              return GestureDetector(
                onTap: () => setState(() => _selectedEmoji = emoji),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.vaultAccent.withOpacity(0.2)
                        : AppTheme.vaultDark,
                    borderRadius: BorderRadius.circular(10),
                    border: selected
                        ? Border.all(
                            color: AppTheme.vaultAccent, width: 2)
                        : null,
                  ),
                  child: Center(
                    child: Text(emoji,
                        style: const TextStyle(fontSize: 20)),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          // Folder name input
          TextField(
            controller: _controller,
            style: const TextStyle(color: AppTheme.vaultText),
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Folder name',
              hintStyle: TextStyle(color: AppTheme.vaultTextMuted),
            ),
            onSubmitted: (_) => _create(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel',
              style: TextStyle(color: AppTheme.vaultTextMuted)),
        ),
        ElevatedButton(
          onPressed: _isCreating ? null : _create,
          child: _isCreating
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Text('CREATE'),
        ),
      ],
    );
  }
}
