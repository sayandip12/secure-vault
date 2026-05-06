import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../services/biometric_service.dart';
import '../utils/app_theme.dart';
import 'setup_pin_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _appNameController;
  bool _biometricEnabled = true;
  bool _autoLockEnabled = true;
  int _autoLockMinutes = 5;

  @override
  void initState() {
    super.initState();
    final themeNotifier = context.read<AppThemeNotifier>();
    _appNameController = TextEditingController(text: themeNotifier.appName);
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _biometricEnabled = prefs.getBool('biometric_enabled') ?? true;
      _autoLockEnabled = prefs.getBool('auto_lock_enabled') ?? true;
      _autoLockMinutes = prefs.getInt('auto_lock_minutes') ?? 5;
    });
  }

  @override
  void dispose() {
    _appNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<AppThemeNotifier>();
    final authService = context.watch<AuthService>();

    return Scaffold(
      backgroundColor: AppTheme.vaultBlack,
      appBar: AppBar(
        title: const Text('SETTINGS'),
        backgroundColor: AppTheme.vaultDark,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Account section
          _sectionHeader('ACCOUNT'),
          _buildAccountCard(authService),

          const SizedBox(height: 24),

          // Customization section
          _sectionHeader('CUSTOMIZATION'),
          _buildCustomizationCard(themeNotifier),

          const SizedBox(height: 24),

          // Security section
          _sectionHeader('SECURITY'),
          _buildSecurityCard(),

          const SizedBox(height: 24),

          // App disguise section
          _sectionHeader('APP DISGUISE'),
          _buildDisguiseCard(themeNotifier),

          const SizedBox(height: 24),

          // Danger zone
          _sectionHeader('DANGER ZONE'),
          _buildDangerCard(authService),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        title,
        style: const TextStyle(
          color: AppTheme.vaultTextMuted,
          fontSize: 11,
          letterSpacing: 3,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildAccountCard(AuthService authService) {
    final user = authService.currentUser;
    return _settingsCard(
      children: [
        if (user != null)
          ListTile(
            leading: CircleAvatar(
              radius: 20,
              backgroundColor: AppTheme.vaultAccent.withOpacity(0.2),
              backgroundImage:
                  user.photoURL != null ? NetworkImage(user.photoURL!) : null,
              child: user.photoURL == null
                  ? Text(
                      user.displayName?.substring(0, 1).toUpperCase() ?? 'U',
                      style: const TextStyle(
                          color: AppTheme.vaultAccent,
                          fontWeight: FontWeight.w700),
                    )
                  : null,
            ),
            title: Text(
              user.displayName ?? 'User',
              style: const TextStyle(
                  color: AppTheme.vaultText, fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              user.email ?? '',
              style: const TextStyle(color: AppTheme.vaultTextMuted, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _buildCustomizationCard(AppThemeNotifier themeNotifier) {
    return _settingsCard(
      children: [
        // App name
        ListTile(
          title: const Text('App Name',
              style: TextStyle(color: AppTheme.vaultText)),
          subtitle: Text(
            'Shown in recent apps & launcher',
            style: const TextStyle(
                color: AppTheme.vaultTextMuted, fontSize: 12),
          ),
          trailing: SizedBox(
            width: 140,
            child: TextField(
              controller: _appNameController,
              style: const TextStyle(
                  color: AppTheme.vaultText, fontSize: 13),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              onSubmitted: (value) {
                themeNotifier.setAppName(value);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('App name updated')),
                );
              },
            ),
          ),
        ),

        const Divider(color: AppTheme.vaultBorder, height: 1),

        // Accent color
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Accent Color',
                  style: TextStyle(color: AppTheme.vaultText)),
              const SizedBox(height: 12),
              Row(
                children: List.generate(
                  AppThemeNotifier.accentColors.length,
                  (index) => GestureDetector(
                    onTap: () => themeNotifier.setAccentColor(index),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppThemeNotifier.accentColors[index],
                        shape: BoxShape.circle,
                        border: themeNotifier.accentColorIndex == index
                            ? Border.all(color: Colors.white, width: 2)
                            : null,
                      ),
                      child: themeNotifier.accentColorIndex == index
                          ? const Icon(Icons.check,
                              color: Colors.white, size: 18)
                          : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityCard() {
    return _settingsCard(
      children: [
        // Change PIN
        ListTile(
          leading: const Icon(Icons.pin_outlined,
              color: AppTheme.vaultText, size: 22),
          title: const Text('Change PIN',
              style: TextStyle(color: AppTheme.vaultText)),
          trailing: const Icon(Icons.chevron_right,
              color: AppTheme.vaultTextMuted),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SetupPinScreen()),
          ),
        ),

        const Divider(color: AppTheme.vaultBorder, height: 1),

        // Biometric toggle
        SwitchListTile(
          secondary: const Icon(Icons.fingerprint,
              color: AppTheme.vaultText, size: 22),
          title: const Text('Biometric Unlock',
              style: TextStyle(color: AppTheme.vaultText)),
          subtitle: const Text('Use fingerprint or Face ID',
              style: TextStyle(color: AppTheme.vaultTextMuted, fontSize: 12)),
          value: _biometricEnabled,
          activeColor: AppTheme.vaultAccent,
          onChanged: (value) async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('biometric_enabled', value);
            setState(() => _biometricEnabled = value);
          },
        ),

        const Divider(color: AppTheme.vaultBorder, height: 1),

        // Auto-lock
        SwitchListTile(
          secondary: const Icon(Icons.lock_clock_outlined,
              color: AppTheme.vaultText, size: 22),
          title: const Text('Auto-Lock',
              style: TextStyle(color: AppTheme.vaultText)),
          subtitle: Text('Lock after $_autoLockMinutes minutes of inactivity',
              style: const TextStyle(
                  color: AppTheme.vaultTextMuted, fontSize: 12)),
          value: _autoLockEnabled,
          activeColor: AppTheme.vaultAccent,
          onChanged: (value) async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('auto_lock_enabled', value);
            setState(() => _autoLockEnabled = value);
          },
        ),

        if (_autoLockEnabled) ...[
          const Divider(color: AppTheme.vaultBorder, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.timer_outlined,
                    color: AppTheme.vaultTextMuted, size: 20),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Auto-lock timeout',
                      style: TextStyle(color: AppTheme.vaultText)),
                ),
                DropdownButton<int>(
                  value: _autoLockMinutes,
                  dropdownColor: AppTheme.vaultSurface,
                  style:
                      const TextStyle(color: AppTheme.vaultText, fontSize: 14),
                  items: [1, 2, 5, 10, 15, 30]
                      .map((m) => DropdownMenuItem(
                            value: m,
                            child: Text('$m min'),
                          ))
                      .toList(),
                  onChanged: (value) async {
                    if (value == null) return;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setInt('auto_lock_minutes', value);
                    setState(() => _autoLockMinutes = value);
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDisguiseCard(AppThemeNotifier themeNotifier) {
    return _settingsCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.calculate_outlined,
                      color: AppTheme.vaultAccent, size: 20),
                  const SizedBox(width: 8),
                  const Text('Calculator Disguise',
                      style: TextStyle(
                          color: AppTheme.vaultText,
                          fontWeight: FontWeight.w500)),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.vaultGreen.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'ACTIVE',
                      style: TextStyle(
                        color: AppTheme.vaultGreen,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'The app opens as a calculator. Enter your PIN followed by = to unlock the vault.',
                style: TextStyle(
                    color: AppTheme.vaultTextMuted, fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
        const Divider(color: AppTheme.vaultBorder, height: 1),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'To change your vault PIN:',
                style: TextStyle(
                    color: AppTheme.vaultTextMuted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              const Text(
                '1. Enter new PIN in Change PIN above\n2. Use new PIN + = in calculator to open vault',
                style: TextStyle(
                    color: AppTheme.vaultTextMuted,
                    fontSize: 12,
                    height: 1.6),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDangerCard(AuthService authService) {
    return _settingsCard(
      children: [
        ListTile(
          leading: const Icon(Icons.logout, color: AppTheme.vaultRed, size: 22),
          title: const Text('Sign Out',
              style: TextStyle(color: AppTheme.vaultRed)),
          subtitle: const Text(
            'Your files remain safely in the cloud',
            style:
                TextStyle(color: AppTheme.vaultTextMuted, fontSize: 12),
          ),
          onTap: () => _confirmSignOut(authService),
        ),
      ],
    );
  }

  Widget _settingsCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.vaultSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.vaultBorder, width: 0.5),
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(children: children),
    );
  }

  Future<void> _confirmSignOut(AuthService authService) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out',
            style: TextStyle(color: AppTheme.vaultText)),
        content: const Text(
          'You will be signed out. Your encrypted files remain safely stored in the cloud and will be accessible after signing back in.',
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
            child: const Text('Sign Out',
                style: TextStyle(color: AppTheme.vaultRed)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await authService.signOut();
      Navigator.pushNamedAndRemoveUntil(
          context, '/calculator', (route) => false);
    }
  }
}
