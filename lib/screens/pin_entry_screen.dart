import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/biometric_service.dart';
import '../utils/app_theme.dart';
import 'vault_home_screen.dart';
import 'forgot_pin_screen.dart';

/// 6-digit PIN entry screen. Shown when:
///   • User has a local key (returning user with valid session)
///   • After biometric fallback
///   • After recovery key restore (to set new PIN, this is now SetupPinScreen)
class PinEntryScreen extends StatefulWidget {
  const PinEntryScreen({super.key});

  @override
  State<PinEntryScreen> createState() => _PinEntryScreenState();
}

class _PinEntryScreenState extends State<PinEntryScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  int _attempts = 0;
  bool _locked = false;
  String? _errorMessage;

  late AnimationController _shakeCtrl;
  late Animation<double> _shakeAnim;

  static const int _maxAttempts = 5;
  static const int _pinLength = 6;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _shakeAnim = Tween<double>(begin: 0, end: 24).animate(
      CurvedAnimation(parent: _shakeCtrl, curve: Curves.elasticIn),
    );
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _onDigit(String d) {
    if (_locked || _pin.length >= _pinLength) return;
    HapticFeedback.lightImpact();
    setState(() {
      _pin += d;
      _errorMessage = null;
    });
    if (_pin.length == _pinLength) _verifyPin();
  }

  void _onDelete() {
    if (_pin.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _verifyPin() async {
    final isValid = await PinService.instance.verifyPin(_pin);

    if (isValid) {
      HapticFeedback.mediumImpact();
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => const VaultHomeScreen(),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
            transitionDuration: const Duration(milliseconds: 400),
          ),
        );
      } else if (mounted) {
        Navigator.pushReplacementNamed(context, '/login');
      }
    } else {
      _attempts++;
      HapticFeedback.heavyImpact();
      _shakeCtrl.forward(from: 0);

      if (_attempts >= _maxAttempts) {
        setState(() {
          _locked = true;
          _errorMessage = 'Too many attempts. Locked for 30 seconds.';
          _pin = '';
        });
        Future.delayed(const Duration(seconds: 30), () {
          if (mounted) {
            setState(() {
              _locked = false;
              _attempts = 0;
              _errorMessage = null;
            });
          }
        });
      } else {
        setState(() {
          _errorMessage =
              'Wrong PIN. ${_maxAttempts - _attempts} attempts left.';
          _pin = '';
        });
      }
    }
  }

  void _forgotPin() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ForgotPinScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Show user photo if available
    final user = FirebaseAuth.instance.currentUser;
    final photoUrl = user?.photoURL;
    final name = user?.displayName?.split(' ').first ?? 'User';

    return Scaffold(
      backgroundColor: AppTheme.vaultBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              const Spacer(flex: 2),

              // User avatar
              if (photoUrl != null)
                CircleAvatar(
                  radius: 34,
                  backgroundImage: NetworkImage(photoUrl),
                )
              else
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.vaultAccent.withOpacity(0.15),
                    border: Border.all(
                        color: AppTheme.vaultAccent.withOpacity(0.4),
                        width: 1.5),
                  ),
                  child: const Icon(Icons.lock_outline,
                      size: 32, color: AppTheme.vaultAccent),
                ),

              const SizedBox(height: 16),

              Text(
                'Welcome back, $name',
                style: const TextStyle(
                  color: AppTheme.vaultText,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'Enter your vault PIN',
                style: TextStyle(
                    color: AppTheme.vaultTextMuted, fontSize: 13),
              ),

              const SizedBox(height: 36),

              // PIN dots with shake
              AnimatedBuilder(
                animation: _shakeAnim,
                builder: (_, child) => Transform.translate(
                  offset: Offset(
                    _shakeAnim.value *
                        (_shakeCtrl.status == AnimationStatus.forward
                            ? 1
                            : -1),
                    0,
                  ),
                  child: child,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_pinLength, (i) {
                    final filled = i < _pin.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled
                            ? AppTheme.vaultAccent
                            : Colors.transparent,
                        border: Border.all(
                          color: filled
                              ? AppTheme.vaultAccent
                              : AppTheme.vaultBorder,
                          width: 2,
                        ),
                      ),
                    );
                  }),
                ),
              ),

              const SizedBox(height: 18),

              AnimatedOpacity(
                opacity: _errorMessage != null ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: Text(
                  _errorMessage ?? '',
                  style: const TextStyle(
                      color: AppTheme.vaultRed, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 32),

              _buildNumpad(),

              const SizedBox(height: 20),

              // Forgot PIN
              TextButton(
                onPressed: _forgotPin,
                child: const Text(
                  'Forgot PIN?',
                  style: TextStyle(
                      color: AppTheme.vaultTextMuted, fontSize: 13),
                ),
              ),

              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNumpad() {
    return Column(
      children: [
        _row(['1', '2', '3']),
        const SizedBox(height: 10),
        _row(['4', '5', '6']),
        const SizedBox(height: 10),
        _row(['7', '8', '9']),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 74),
            const SizedBox(width: 10),
            _numBtn('0'),
            const SizedBox(width: 10),
            _delBtn(),
          ],
        ),
      ],
    );
  }

  Widget _row(List<String> digits) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: digits.asMap().entries.map((e) {
          return Padding(
            padding: EdgeInsets.only(left: e.key > 0 ? 10 : 0),
            child: _numBtn(e.value),
          );
        }).toList(),
      );

  Widget _numBtn(String d) => SizedBox(
        width: 74,
        height: 74,
        child: Material(
          color: _locked
              ? AppTheme.vaultSurface.withOpacity(0.5)
              : AppTheme.vaultSurface,
          borderRadius: BorderRadius.circular(37),
          child: InkWell(
            borderRadius: BorderRadius.circular(37),
            onTap: _locked ? null : () => _onDigit(d),
            splashColor: AppTheme.vaultAccent.withOpacity(0.15),
            child: Center(
              child: Text(d,
                  style: TextStyle(
                      color: _locked
                          ? AppTheme.vaultTextMuted
                          : AppTheme.vaultText,
                      fontSize: 26,
                      fontWeight: FontWeight.w300)),
            ),
          ),
        ),
      );

  Widget _delBtn() => SizedBox(
        width: 74,
        height: 74,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(37),
          child: InkWell(
            borderRadius: BorderRadius.circular(37),
            onTap: _onDelete,
            child: const Center(
              child: Icon(Icons.backspace_outlined,
                  color: AppTheme.vaultTextMuted, size: 24),
            ),
          ),
        ),
      );
}
