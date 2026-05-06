import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import '../services/vault_service.dart';
import '../services/auth_service.dart';
import '../models/vault_file.dart';
import '../models/vault_folder.dart';
import '../utils/app_theme.dart';
import '../widgets/file_grid_item.dart';
import '../widgets/folder_card.dart';
import '../widgets/upload_progress_bar.dart';
import '../widgets/add_file_sheet.dart';
import '../widgets/create_folder_dialog.dart';
import 'file_viewer_screen.dart';
import 'settings_screen.dart';

class VaultHomeScreen extends StatefulWidget {
  const VaultHomeScreen({super.key});

  @override
  State<VaultHomeScreen> createState() => _VaultHomeScreenState();
}

class _VaultHomeScreenState extends State<VaultHomeScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int _currentTab = 0;
  bool _gridView = true;
  late AnimationController _fabController;
  DateTime? _lastActiveTime;

  static const Duration autoLockDuration = Duration(minutes: 5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fabController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _lastActiveTime = DateTime.now();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<VaultService>().loadVaultData();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fabController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _lastActiveTime = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      _checkAutoLock();
    }
  }

  void _checkAutoLock() {
    if (_lastActiveTime == null) return;
    final elapsed = DateTime.now().difference(_lastActiveTime!);
    if (elapsed > autoLockDuration) {
      _lockAndExit();
    }
  }

  void _lockAndExit() {
    Navigator.pushNamedAndRemoveUntil(
        context, '/calculator', (route) => false);
  }

  void _showAddFileSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => AddFileSheet(
        onFilesAdded: (files) {
          // Refresh vault
          context.read<VaultService>().loadVaultData();
        },
      ),
    );
  }

  void _showCreateFolderDialog() {
    showDialog(
      context: context,
      builder: (ctx) => CreateFolderDialog(
        onFolderCreated: (folder) {},
      ),
    );
  }

  void _showControlPanel() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildControlPanel(ctx),
    );
  }

  Widget _buildControlPanel(BuildContext ctx) {
    return Container(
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
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              color: AppTheme.vaultBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'OPTIONS',
            style: TextStyle(
              color: AppTheme.vaultTextMuted,
              fontSize: 11,
              letterSpacing: 3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          _controlItem(Icons.sort, 'Sort Files', () {
            Navigator.pop(ctx);
            _showSortOptions();
          }),
          _controlItem(Icons.create_new_folder_outlined, 'New Folder', () {
            Navigator.pop(ctx);
            _showCreateFolderDialog();
          }),
          _controlItem(Icons.add_circle_outline, 'Add Files', () {
            Navigator.pop(ctx);
            _showAddFileSheet();
          }),
          _controlItem(Icons.palette_outlined, 'Customize', () {
            Navigator.pop(ctx);
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()));
          }),
          _controlItem(Icons.settings_outlined, 'Settings', () {
            Navigator.pop(ctx);
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()));
          }),
          const Divider(color: AppTheme.vaultBorder, height: 1),
          _controlItem(
            Icons.lock_outline,
            'Lock & Exit',
            () {
              Navigator.pop(ctx);
              _lockAndExit();
            },
            color: AppTheme.vaultRed,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _controlItem(IconData icon, String label, VoidCallback onTap,
      {Color? color}) {
    return ListTile(
      leading: Icon(icon, color: color ?? AppTheme.vaultText, size: 22),
      title: Text(
        label,
        style: TextStyle(
          color: color ?? AppTheme.vaultText,
          fontSize: 15,
          fontWeight: FontWeight.w400,
        ),
      ),
      onTap: onTap,
      dense: true,
    );
  }

  void _showSortOptions() {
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
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'SORT BY',
                style: TextStyle(
                  color: AppTheme.vaultTextMuted,
                  fontSize: 11,
                  letterSpacing: 3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ...[
              ('Newest First', SortOption.dateDesc),
              ('Oldest First', SortOption.dateAsc),
              ('Name A-Z', SortOption.nameAsc),
              ('Name Z-A', SortOption.nameDesc),
              ('Largest First', SortOption.sizeDesc),
            ].map((item) => ListTile(
                  title: Text(item.$1,
                      style: const TextStyle(color: AppTheme.vaultText)),
                  onTap: () {
                    context.read<VaultService>().sortFiles(item.$2);
                    Navigator.pop(ctx);
                  },
                )),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // Prevent back navigation - lock instead
        _lockAndExit();
        return false;
      },
      child: Scaffold(
        backgroundColor: AppTheme.vaultBlack,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              const UploadProgressBar(),
              Expanded(
                child: _currentTab == 0
                    ? _buildFilesTab()
                    : _buildFoldersTab(),
              ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _showAddFileSheet,
          backgroundColor: AppTheme.vaultAccent,
          child: const Icon(Icons.add, color: Colors.white),
        ),
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  Widget _buildHeader() {
    final vaultService = context.watch<VaultService>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.shield, color: AppTheme.vaultAccent, size: 24),
          const SizedBox(width: 8),
          const Text(
            'VAULT',
            style: TextStyle(
              color: AppTheme.vaultText,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 4,
            ),
          ),
          const Spacer(),
          // View toggle
          IconButton(
            icon: Icon(
              _gridView ? Icons.view_list : Icons.grid_view,
              color: AppTheme.vaultTextMuted,
              size: 22,
            ),
            onPressed: () => setState(() => _gridView = !_gridView),
          ),
          // 3-dot menu
          IconButton(
            icon: const Icon(Icons.more_vert, color: AppTheme.vaultTextMuted),
            onPressed: _showControlPanel,
          ),
        ],
      ),
    );
  }

  Widget _buildFilesTab() {
    final vaultService = context.watch<VaultService>();

    if (vaultService.isLoading) {
      return _buildLoadingState();
    }

    final files = vaultService.currentFolderId == null
        ? vaultService.files
        : vaultService.files
            .where((f) => f.folderId == vaultService.currentFolderId)
            .toList();

    if (files.isEmpty) {
      return _buildEmptyState();
    }

    return _gridView ? _buildGridView(files) : _buildListView(files);
  }

  Widget _buildFoldersTab() {
    final vaultService = context.watch<VaultService>();

    if (vaultService.isLoading) {
      return _buildLoadingState();
    }

    return CustomScrollView(
      slivers: [
        // Create folder button
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: GestureDetector(
              onTap: _showCreateFolderDialog,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.vaultSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.vaultAccent.withOpacity(0.3),
                    style: BorderStyle.solid,
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.create_new_folder_outlined,
                        color: AppTheme.vaultAccent, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'New Folder',
                      style: TextStyle(
                        color: AppTheme.vaultAccent,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        if (vaultService.folders.isEmpty)
          SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.folder_outlined,
                      size: 64, color: AppTheme.vaultBorder),
                  const SizedBox(height: 16),
                  const Text('No folders yet',
                      style: TextStyle(color: AppTheme.vaultTextMuted)),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.3,
              ),
              delegate: SliverChildBuilderDelegate(
                (ctx, index) {
                  final folder = vaultService.folders[index];
                  return FolderCard(
                    folder: folder,
                    onTap: () {
                      vaultService.setCurrentFolder(folder.id);
                      setState(() => _currentTab = 0);
                    },
                    onDelete: () async {
                      final confirm = await _showDeleteConfirm(
                          'Delete folder "${folder.name}"?');
                      if (confirm == true) {
                        await vaultService.deleteFolder(folder.id);
                      }
                    },
                  );
                },
                childCount: vaultService.folders.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGridView(List<VaultFile> files) {
    return CustomScrollView(
      slivers: [
        // Folder filter chip
        if (context.watch<VaultService>().currentFolderId != null)
          SliverToBoxAdapter(child: _buildFolderFilterChip()),

        SliverPadding(
          padding: const EdgeInsets.all(8),
          sliver: SliverMasonryGrid.count(
            crossAxisCount: 3,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
            childCount: files.length,
            itemBuilder: (ctx, index) {
              final file = files[index];
              return FileGridItem(
                file: file,
                onTap: () => _openFile(file),
                onLongPress: () => _showFileOptions(file),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildListView(List<VaultFile> files) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: files.length,
      itemBuilder: (ctx, index) {
        final file = files[index];
        return _buildListItem(file);
      },
    );
  }

  Widget _buildListItem(VaultFile file) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.vaultSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.vaultBorder, width: 0.5),
      ),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: _fileTypeColor(file.fileType).withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            _fileTypeIcon(file.fileType),
            color: _fileTypeColor(file.fileType),
            size: 22,
          ),
        ),
        title: Text(
          file.name,
          style: const TextStyle(color: AppTheme.vaultText, fontSize: 14),
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${file.formattedSize} · ${_formatDate(file.uploadedAt)}',
          style: const TextStyle(color: AppTheme.vaultTextMuted, fontSize: 12),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert,
              color: AppTheme.vaultTextMuted, size: 18),
          onPressed: () => _showFileOptions(file),
        ),
        onTap: () => _openFile(file),
      ),
    );
  }

  Widget _buildFolderFilterChip() {
    final vaultService = context.watch<VaultService>();
    final folder = vaultService.folders.firstWhere(
      (f) => f.id == vaultService.currentFolderId,
      orElse: () => VaultFolder(
          id: '', name: 'Folder', iconEmoji: '📁', fileCount: 0, createdAt: DateTime.now()),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          Chip(
            backgroundColor: AppTheme.vaultAccent.withOpacity(0.2),
            side: const BorderSide(color: AppTheme.vaultAccent, width: 1),
            label: Text(
              '${folder.iconEmoji} ${folder.name}',
              style: const TextStyle(color: AppTheme.vaultAccent, fontSize: 13),
            ),
            deleteIcon: const Icon(Icons.close, size: 16, color: AppTheme.vaultAccent),
            onDeleted: () => vaultService.setCurrentFolder(null),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.lock_outline, size: 72, color: AppTheme.vaultBorder),
          const SizedBox(height: 20),
          const Text(
            'Your vault is empty',
            style: TextStyle(
              color: AppTheme.vaultText,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Add photos, videos, or files\nto keep them private',
            style: TextStyle(color: AppTheme.vaultTextMuted, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: _showAddFileSheet,
            icon: const Icon(Icons.add),
            label: const Text('ADD FILES'),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(color: AppTheme.vaultAccent),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.vaultDark,
        border: Border(top: BorderSide(color: AppTheme.vaultBorder, width: 0.5)),
      ),
      child: NavigationBar(
        backgroundColor: Colors.transparent,
        selectedIndex: _currentTab,
        onDestinationSelected: (index) {
          setState(() => _currentTab = index);
          if (index == 0) {
            context.read<VaultService>().setCurrentFolder(null);
          }
        },
        indicatorColor: AppTheme.vaultAccent.withOpacity(0.15),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view, color: AppTheme.vaultAccent),
            label: 'All Files',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder, color: AppTheme.vaultAccent),
            label: 'Folders',
          ),
        ],
      ),
    );
  }

  void _openFile(VaultFile file) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FileViewerScreen(file: file),
      ),
    );
  }

  void _showFileOptions(VaultFile file) {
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(_fileTypeIcon(file.fileType),
                      color: _fileTypeColor(file.fileType), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      file.name,
                      style: const TextStyle(
                          color: AppTheme.vaultText, fontWeight: FontWeight.w500),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: AppTheme.vaultBorder, height: 1),
            ListTile(
              leading: const Icon(Icons.open_in_full,
                  color: AppTheme.vaultText, size: 20),
              title: const Text('View',
                  style: TextStyle(color: AppTheme.vaultText)),
              onTap: () {
                Navigator.pop(ctx);
                _openFile(file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_outlined,
                  color: AppTheme.vaultText, size: 20),
              title: const Text('Move to Folder',
                  style: TextStyle(color: AppTheme.vaultText)),
              onTap: () {
                Navigator.pop(ctx);
                _showMoveToFolder(file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline,
                  color: AppTheme.vaultRed, size: 20),
              title: const Text('Delete',
                  style: TextStyle(color: AppTheme.vaultRed)),
              onTap: () async {
                Navigator.pop(ctx);
                final confirm = await _showDeleteConfirm(
                    'Delete "${file.name}"? This cannot be undone.');
                if (confirm == true) {
                  await context.read<VaultService>().deleteFile(file.id);
                }
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showMoveToFolder(VaultFile file) {
    final folders = context.read<VaultService>().folders;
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
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'MOVE TO FOLDER',
                style: TextStyle(
                  color: AppTheme.vaultTextMuted,
                  fontSize: 11,
                  letterSpacing: 3,
                ),
              ),
            ),
            ListTile(
              leading: const Text('📁', style: TextStyle(fontSize: 20)),
              title: const Text('No Folder (Root)',
                  style: TextStyle(color: AppTheme.vaultText)),
              onTap: () {
                Navigator.pop(ctx);
                context.read<VaultService>().moveFile(file.id, null);
              },
            ),
            ...folders.map((folder) => ListTile(
                  leading: Text(folder.iconEmoji,
                      style: const TextStyle(fontSize: 20)),
                  title: Text(folder.name,
                      style: const TextStyle(color: AppTheme.vaultText)),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.read<VaultService>().moveFile(file.id, folder.id);
                  },
                )),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<bool?> _showDeleteConfirm(String message) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Delete',
            style: TextStyle(color: AppTheme.vaultText)),
        content: Text(message,
            style: const TextStyle(color: AppTheme.vaultTextMuted)),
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
  }

  IconData _fileTypeIcon(FileType type) {
    switch (type) {
      case FileType.image:
        return Icons.image_outlined;
      case FileType.video:
        return Icons.videocam_outlined;
      case FileType.audio:
        return Icons.audio_file_outlined;
      case FileType.document:
        return Icons.description_outlined;
      case FileType.other:
        return Icons.insert_drive_file_outlined;
    }
  }

  Color _fileTypeColor(FileType type) {
    switch (type) {
      case FileType.image:
        return const Color(0xFF44AAFF);
      case FileType.video:
        return const Color(0xFFFF6B6B);
      case FileType.audio:
        return const Color(0xFF44FF88);
      case FileType.document:
        return const Color(0xFFFFCC44);
      case FileType.other:
        return AppTheme.vaultTextMuted;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
