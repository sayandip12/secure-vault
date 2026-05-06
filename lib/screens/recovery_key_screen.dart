import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/key_service.dart';
import '../utils/app_theme.dart';
import 'setup_pin_screen.dart';

/// Recovery Key screen — serves two purposes:
///   1. [isFirstSetup = true]  → Display the generated recovery key to the user
///   2. [isFirstSetup = false] → Ask the user to enter their recovery key (reinstall)
class RecoveryKeyScreen extends StatefulWidget {
  final bool isFirstSetup;

  const RecoveryKeyScreen({super.key, required this.isFirstSetup});

  @override
  State<RecoveryKeyScreen> createState() => _RecoveryKeyScreenState();
}

class _RecoveryKeyScreenState extends State<RecoveryKeyScreen>
    with SingleTickerProviderStateMixin {
  // ─── First setup ───────────────────────────────────────────────────────────
  late String _generatedKey;
  bool _savedConfirmed = false;

  // ─── Recovery entry ────────────────────────────────────────────────────────
  final TextEditingController _keyCtrl = TextEditingController();
  bool _isVerifying = false;
  String? _errorMessage;
  bool _showKey = false;

  late AnimationController _glowCtrl;
  late Animation<double> _glow;

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
    _glow = Tween<double>(begin: 0.3, end: 0.8).animate(_glowCtrl);

    if (widget.isFirstSetup) {
      _generatedKey = KeyService.instance.generateMasterKey();
    }
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  // ─── FIRST SETUP ──────────────────────────────────────────────────────────

  Future<void> _confirmAndProceed() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    // Setup: derive AES key from master key + uid, store locally & in Firestore
    await KeyService.instance.setupUserKey(_generatedKey, uid);

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      _fadeRoute(const SetupPinScreen()),
    );
  }

  // ─── REINSTALL RECOVERY ────────────────────────────────────────────────────

  Future<void> _verifyAndRestore() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final inputKey = _keyCtrl.text.trim().toUpperCase();
    if (inputKey.isEmpty) {
      setState(() => _errorMessage = 'Please enter your recovery key.');
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    final isValid = await KeyService.instance.verifyRecoveryKey(inputKey, uid);

    if (!mounted) return;

    if (isValid) {
      await KeyService.instance.restoreFromRecoveryKey(inputKey, uid);
      HapticFeedback.mediumImpact();

      if (!mounted) return;
      // Key restored — proceed to setup new PIN
      Navigator.pushReplacement(
        context,
        _fadeRoute(const SetupPinScreen()),
      );
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _isVerifying = false;
        _errorMessage = 'Incorrect recovery key. Please check and try again.';
      });
    }
  }

  PageRouteBuilder _fadeRoute(Widget page) => PageRouteBuilder(
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 450),
      );

  @override
  Widget build(BuildContext context) {
    return widget.isFirstSetup ? _buildFirstSetup() : _buildRecoveryEntry();
  }

  // ─── FIRST SETUP UI ───────────────────────────────────────────────────────

  Widget _buildFirstSetup() {
    // Split key into groups for display
    final parts = _generatedKey.split('-');

    return Scaffold(
      backgroundColor: AppTheme.vaultBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 40),

              // Icon with glow
              AnimatedBuilder(
                animation: _glow,
                builder: (_, child) => Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.vaultGold.withOpacity(0.1),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.vaultGold.withOpacity(_glow.value * 0.3),
                        blurRadius: 24,
                        spreadRadius: 4,
                      )
                    ],
                    border: Border.all(
                        color: AppTheme.vaultGold.withOpacity(0.5), width: 1.5),
                  ),
                  child: const Icon(Icons.key, size: 40, color: AppTheme.vaultGold),
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                'Your Recovery Key',
                style: TextStyle(
                  color: AppTheme.vaultText,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                '⚠️  Write this down and keep it SAFE.\nIf you uninstall the app, this is the ONLY\nway to recover your encrypted files.',
                style: TextStyle(
                  color: AppTheme.vaultTextMuted,
                  fontSize: 13,
                  height: 1.7,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 32),

              // Key display grid
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                decoration: BoxDecoration(
                  color: AppTheme.vaultSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: AppTheme.vaultGold.withOpacity(0.4), width: 1.5),
                ),
                child: Column(
                  children: [
                    // 4 rows of 2 groups each
                    for (int row = 0; row < 4; row++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _keyGroup(parts[row * 2], row * 2 + 1),
                            const Text('—',
                                style: TextStyle(
                                    color: AppTheme.vaultBorder, fontSize: 16)),
                            _keyGroup(parts[row * 2 + 1], row * 2 + 2),
                          ],
                        ),
                      ),

                    const SizedBox(height: 12),

                    // Copy button
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(
                            ClipboardData(text: _generatedKey));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Recovery key copied to clipboard'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.copy,
                              size: 14,
                              color: AppTheme.vaultAccent.withOpacity(0.8)),
                          const SizedBox(width: 6),
                          Text(
                            'Copy to clipboard',
                            style: TextStyle(
                              color: AppTheme.vaultAccent.withOpacity(0.8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Confirm checkbox
              GestureDetector(
                onTap: () =>
                    setState(() => _savedConfirmed = !_savedConfirmed),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: _savedConfirmed
                            ? AppTheme.vaultAccent
                            : Colors.transparent,
                        border: Border.all(
                          color: _savedConfirmed
                              ? AppTheme.vaultAccent
                              : AppTheme.vaultBorder,
                          width: 2,
                        ),
                      ),
                      child: _savedConfirmed
                          ? const Icon(Icons.check,
                              size: 14, color: Colors.white)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'I have safely saved my recovery key',
                        style: TextStyle(
                            color: AppTheme.vaultText, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Continue button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _savedConfirmed ? _confirmAndProceed : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.vaultAccent,
                    disabledBackgroundColor:
                        AppTheme.vaultAccent.withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text(
                    'CONTINUE — SET UP PIN',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5),
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _keyGroup(String text, int index) {
    return Column(
      children: [
        Text(
          text,
          style: const TextStyle(
            color: AppTheme.vaultGold,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: 3,
            fontFamily: 'monospace',
          ),
        ),
        const SizedBox(height: 2),
        Text(
          index.toString().padLeft(2, '0'),
          style: const TextStyle(
              color: AppTheme.vaultTextMuted,
              fontSize: 10,
              letterSpacing: 1),
        ),
      ],
    );
  }

  // ─── RECOVERY ENTRY UI ────────────────────────────────────────────────────

  Widget _buildRecoveryEntry() {
    return Scaffold(
      backgroundColor: AppTheme.vaultBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.vaultTextMuted),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),

              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.vaultAccent.withOpacity(0.1),
                  border: Border.all(
                      color: AppTheme.vaultAccent.withOpacity(0.4), width: 1.5),
                ),
                child: const Icon(Icons.restore, size: 42, color: AppTheme.vaultAccent),
              ),

              const SizedBox(height: 24),

              const Text(
                'Enter Recovery Key',
                style: TextStyle(
                  color: AppTheme.vaultText,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 10),

              const Text(
                'Enter the recovery key you saved when\nyou first set up your vault. This will\nrestore access to all your encrypted files.',
                style: TextStyle(
                    color: AppTheme.vaultTextMuted,
                    fontSize: 13,
                    height: 1.7),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 32),

              // Key input field
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.vaultSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _errorMessage != null
                        ? AppTheme.vaultRed.withOpacity(0.5)
                        : AppTheme.vaultBorder,
                  ),
                ),
                child: TextField(
                  controller: _keyCtrl,
                  style: const TextStyle(
                    color: AppTheme.vaultGold,
                    fontSize: 15,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: 'XXXXXXXX-XXXXXXXX-XXXXXXXX-XXXXXXXX-XXXXXXXX-XXXXXXXX-XXXXXXXX-XXXXXXXX',
                    hintStyle: const TextStyle(
                        color: AppTheme.vaultTextMuted,
                        fontSize: 11,
                        letterSpacing: 0),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(16),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showKey
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: AppTheme.vaultTextMuted,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _showKey = !_showKey),
                    ),
                  ),
                  obscureText: !_showKey,
                  maxLines: 1,
                  onSubmitted: (_) => _verifyAndRestore(),
                ),
              ),

              const SizedBox(height: 16),

              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.vaultRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppTheme.vaultRed.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: AppTheme.vaultRed, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                              color: AppTheme.vaultRed, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isVerifying ? null : _verifyAndRestore,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.vaultAccent,
                    disabledBackgroundColor:
                        AppTheme.vaultAccent.withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isVerifying
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Text(
                          'RESTORE MY VAULT',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5),
                        ),
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                '⚠️  Without the correct recovery key,\nyour encrypted files cannot be recovered.',
                style: TextStyle(
                    color: AppTheme.vaultTextMuted,
                    fontSize: 12,
                    height: 1.6),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
