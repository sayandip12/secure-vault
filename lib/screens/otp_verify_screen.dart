import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import 'recovery_key_screen.dart';
import 'pin_entry_screen.dart';
import 'setup_pin_screen.dart';

/// OTP verification screen shown after Google Sign-In.
///
/// Routes after success:
///   [isNewUser] = true  → RecoveryKeyScreen(isFirstSetup: true) → SetupPinScreen
///   [hasLocalKey] = true → PinEntryScreen (vault unlocked with local key)
///   [reinstalling]       → RecoveryKeyScreen(isFirstSetup: false) (enter recovery key)
class OtpVerifyScreen extends StatefulWidget {
  final String email;
  final String uid;
  final bool isNewUser;    // True if no key registered in Firestore
  final bool hasLocalKey;  // True if local AES key found on device

  const OtpVerifyScreen({
    super.key,
    required this.email,
    required this.uid,
    required this.isNewUser,
    required this.hasLocalKey,
  });

  @override
  State<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends State<OtpVerifyScreen> {
  final List<TextEditingController> _ctrs =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focuses = List.generate(6, (_) => FocusNode());

  bool _isVerifying = false;
  bool _isResending = false;
  String? _errorMessage;
  int _resendCooldown = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focuses[0].requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _ctrs) {
      c.dispose();
    }
    for (final f in _focuses) {
      f.dispose();
    }
    super.dispose();
  }

  void _startCooldown() {
    _resendCooldown = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendCooldown <= 1) {
        t.cancel();
        if (mounted) setState(() => _resendCooldown = 0);
      } else {
        if (mounted) setState(() => _resendCooldown--);
      }
    });
  }

  String get _enteredOtp =>
      _ctrs.map((c) => c.text.trim()).join();

  void _onDigitEntered(int index, String val) {
    if (val.length > 1) {
      // Handle paste
      final digits = val.replaceAll(RegExp(r'\D'), '');
      for (int i = 0; i < 6 && i < digits.length; i++) {
        _ctrs[i].text = digits[i];
      }
      _focuses[5].requestFocus();
      if (digits.length == 6) _verify();
      return;
    }

    if (val.isNotEmpty && index < 5) {
      _focuses[index + 1].requestFocus();
    }

    if (_enteredOtp.length == 6) {
      _verify();
    }
  }

  void _onBackspace(int index) {
    if (_ctrs[index].text.isEmpty && index > 0) {
      _focuses[index - 1].requestFocus();
      _ctrs[index - 1].clear();
    }
  }

  Future<void> _verify() async {
    final otp = _enteredOtp;
    if (otp.length < 6) return;

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    final authService = context.read<AuthService>();
    final result =
        await authService.verifyOtp(widget.email, otp);

    if (!mounted) return;

    if (result.success) {
      HapticFeedback.mediumImpact();
      _navigateAfterOtp();
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _isVerifying = false;
        _errorMessage = result.error;
      });
      // Clear OTP boxes
      for (final c in _ctrs) {
        c.clear();
      }
      _focuses[0].requestFocus();
    }
  }

  void _navigateAfterOtp() {
    if (widget.isNewUser) {
      // Brand new user → show recovery key (first-time setup)
      Navigator.pushReplacement(
        context,
        _fadeRoute(const RecoveryKeyScreen(isFirstSetup: true)),
      );
    } else if (widget.hasLocalKey) {
      // Returning user with local key → enter vault PIN
      Navigator.pushReplacement(
        context,
        _fadeRoute(const PinEntryScreen()),
      );
    } else {
      // Reinstalled app — local key gone → must enter recovery key
      Navigator.pushReplacement(
        context,
        _fadeRoute(const RecoveryKeyScreen(isFirstSetup: false)),
      );
    }
  }

  Future<void> _resendOtp() async {
    if (_resendCooldown > 0 || _isResending) return;

    setState(() => _isResending = true);
    final authService = context.read<AuthService>();
    final result = await authService.sendOtp(widget.email);

    if (!mounted) return;
    setState(() => _isResending = false);

    if (result.success) {
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('OTP resent to ${widget.email}'),
          backgroundColor: AppTheme.vaultGreen.withOpacity(0.9),
        ),
      );
    } else {
      setState(() => _errorMessage = result.error);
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),

              // ── Icon ───────────────────────────────────────────────────
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.vaultAccent.withOpacity(0.12),
                  border: Border.all(
                      color: AppTheme.vaultAccent.withOpacity(0.4), width: 1.5),
                ),
                child: const Icon(Icons.mark_email_read_outlined,
                    size: 40, color: AppTheme.vaultAccent),
              ),

              const SizedBox(height: 24),

              const Text(
                'Verify Your Gmail',
                style: TextStyle(
                  color: AppTheme.vaultText,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),

              const SizedBox(height: 10),

              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: const TextStyle(
                      color: AppTheme.vaultTextMuted, fontSize: 14, height: 1.5),
                  children: [
                    const TextSpan(text: 'Enter the 6-digit OTP sent to\n'),
                    TextSpan(
                      text: widget.email,
                      style: const TextStyle(
                          color: AppTheme.vaultAccent, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),

              // ── OTP boxes ──────────────────────────────────────────────
              _buildOtpBoxes(),

              const SizedBox(height: 20),

              // ── Error ──────────────────────────────────────────────────
              AnimatedOpacity(
                opacity: _errorMessage != null ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: Text(
                  _errorMessage ?? '',
                  style: const TextStyle(
                      color: AppTheme.vaultRed, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 36),

              // ── Verify Button ──────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed:
                      _isVerifying || _enteredOtp.length < 6 ? null : _verify,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.vaultAccent,
                    disabledBackgroundColor:
                        AppTheme.vaultAccent.withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isVerifying
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Text(
                          'VERIFY OTP',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2),
                        ),
                ),
              ),

              const SizedBox(height: 24),

              // ── Resend ─────────────────────────────────────────────────
              GestureDetector(
                onTap: _resendCooldown == 0 ? _resendOtp : null,
                child: Text(
                  _resendCooldown > 0
                      ? 'Resend OTP in ${_resendCooldown}s'
                      : _isResending
                          ? 'Sending...'
                          : 'Resend OTP',
                  style: TextStyle(
                    color: _resendCooldown == 0
                        ? AppTheme.vaultAccent
                        : AppTheme.vaultTextMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOtpBoxes() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(6, (i) {
        return SizedBox(
          width: 48,
          height: 56,
          child: TextFormField(
            controller: _ctrs[i],
            focusNode: _focuses[i],
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            maxLength: i == 0 ? 6 : 1, // Allow paste on first box
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              color: AppTheme.vaultText,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: AppTheme.vaultSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.vaultBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.vaultBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    const BorderSide(color: AppTheme.vaultAccent, width: 2),
              ),
            ),
            onChanged: (val) => _onDigitEntered(i, val),
            onEditingComplete: () {
              if (i < 5) _focuses[i + 1].requestFocus();
            },
          ),
        );
      }),
    );
  }
}
