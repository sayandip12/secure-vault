import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/biometric_service.dart';
import '../utils/app_theme.dart';
import 'login_screen.dart';
import 'vault_home_screen.dart';
import 'pin_entry_screen.dart';

class BiometricUnlockScreen extends StatefulWidget {
  const BiometricUnlockScreen({super.key});

  @override
  State<BiometricUnlockScreen> createState() => _BiometricUnlockScreenState();
}

class _BiometricUnlockScreenState extends State<BiometricUnlockScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isAuthenticating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Auto-trigger biometric after a short delay
    Future.delayed(const Duration(milliseconds: 600), _authenticate);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _authenticate() async {
    if (_isAuthenticating) return;

    setState(() {
      _isAuthenticating = true;
      _errorMessage = null;
    });

    final result = await BiometricService.instance.authenticate(
      reason: 'Unlock your secure vault',
    );

    if (!mounted) return;

    if (result.success) {
      _onAuthSuccess();
    } else {
      setState(() {
        _isAuthenticating = false;
        _errorMessage = result.message;
      });

      // If permanently locked out, fall through to PIN
      if (result.type == BiometricResultType.permanentlyLockedOut ||
          result.type == BiometricResultType.notAvailable) {
        _showPinEntry();
      }
    }
  }

  void _onAuthSuccess() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const VaultHomeScreen(),
          transitionsBuilder: (_, anim, __, child) {
            return FadeTransition(opacity: anim, child: child);
          },
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  void _showPinEntry() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const PinEntryScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.vaultBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              // Lock icon with pulse animation
              AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _isAuthenticating ? _pulseAnimation.value : 1.0,
                    child: child,
                  );
                },
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.vaultAccent.withOpacity(0.6),
                      width: 2,
                    ),
                    color: AppTheme.vaultSurface,
                  ),
                  child: const Icon(
                    Icons.fingerprint,
                    size: 64,
                    color: AppTheme.vaultAccent,
                  ),
                ),
              ),

              const SizedBox(height: 40),

              const Text(
                'VAULT',
                style: TextStyle(
                  color: AppTheme.vaultText,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 8,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                _isAuthenticating
                    ? 'Touch the sensor...'
                    : _errorMessage ?? 'Tap to authenticate',
                style: TextStyle(
                  color: _errorMessage != null
                      ? AppTheme.vaultRed
                      : AppTheme.vaultTextMuted,
                  fontSize: 14,
                  letterSpacing: 1,
                ),
              ),

              const Spacer(),

              // Retry button
              if (!_isAuthenticating)
                TextButton.icon(
                  onPressed: _authenticate,
                  icon: const Icon(Icons.refresh, color: AppTheme.vaultAccent),
                  label: const Text(
                    'Try Again',
                    style: TextStyle(color: AppTheme.vaultAccent),
                  ),
                ),

              // PIN fallback
              TextButton(
                onPressed: _showPinEntry,
                child: const Text(
                  'Use PIN instead',
                  style: TextStyle(color: AppTheme.vaultTextMuted, fontSize: 13),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
