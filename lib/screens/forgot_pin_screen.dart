import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/biometric_service.dart';
import '../services/key_service.dart';
import '../utils/app_theme.dart';
import 'otp_verify_screen.dart';
import 'setup_pin_screen.dart';

/// Forgot PIN flow:
///   Step 1: Re-verify identity via Google Sign-In + OTP
///   Step 2: If OTP passes AND local key exists → set new PIN
///   Step 3: If local key doesn't exist → enter recovery key first
///
/// The vault encryption key is NOT affected — only the daily PIN is reset.
/// All files remain accessible after PIN reset.
class ForgotPinScreen extends StatefulWidget {
  const ForgotPinScreen({super.key});

  @override
  State<ForgotPinScreen> createState() => _ForgotPinScreenState();
}

class _ForgotPinScreenState extends State<ForgotPinScreen> {
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _resetWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final authService = context.read<AuthService>();

    // Re-authenticate with Google
    final result = await authService.signInWithGoogle();
    if (!mounted) return;

    if (!result.success) {
      setState(() {
        _isLoading = false;
        _errorMessage =
            result.cancelled ? null : (result.error ?? 'Google sign-in failed');
      });
      return;
    }

    final user = result.user!;
    final email = user.email ?? '';

    // Send OTP to Gmail
    final otpResult = await authService.sendOtp(email);
    if (!mounted) return;

    if (!otpResult.success) {
      setState(() {
        _isLoading = false;
        _errorMessage = otpResult.error ?? 'Failed to send OTP';
      });
      return;
    }

    // Check if local key is present
    final hasLocalKey = await KeyService.instance.loadLocalKey();
    if (!mounted) return;

    setState(() => _isLoading = false);

    // Navigate to OTP verify
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ForgotPinOtpScreen(
          email: email,
          uid: user.uid,
          hasLocalKey: hasLocalKey,
        ),
      ),
    );
  }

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
        title: const Text('Reset PIN',
            style: TextStyle(color: AppTheme.vaultText, letterSpacing: 2)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.vaultGold.withOpacity(0.1),
                  border: Border.all(
                      color: AppTheme.vaultGold.withOpacity(0.4), width: 1.5),
                ),
                child: const Icon(Icons.lock_reset,
                    size: 40, color: AppTheme.vaultGold),
              ),

              const SizedBox(height: 28),

              const Text(
                'Reset Your Vault PIN',
                style: TextStyle(
                  color: AppTheme.vaultText,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Your encrypted files are SAFE.\nOnly the daily PIN is being reset.\n\n'
                'We\'ll verify your identity via Google\nand send an OTP to your Gmail.',
                style: TextStyle(
                    color: AppTheme.vaultTextMuted, fontSize: 13, height: 1.7),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 40),

              // Info box
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.vaultGreen.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppTheme.vaultGreen.withOpacity(0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.shield_outlined,
                        color: AppTheme.vaultGreen, size: 20),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Your vault encryption key and files are NOT affected by a PIN reset.',
                        style: TextStyle(
                            color: AppTheme.vaultGreen, fontSize: 12, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppTheme.vaultRed, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],

              const Spacer(),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _resetWithGoogle,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.vaultAccent,
                    disabledBackgroundColor:
                        AppTheme.vaultAccent.withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.login, color: Colors.white, size: 20),
                  label: Text(
                    _isLoading ? 'Verifying...' : 'VERIFY WITH GOOGLE',
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5),
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

/// Internal screen shown after Google auth in forgot-PIN flow.
/// Collects OTP then routes to SetupPinScreen.
class _ForgotPinOtpScreen extends StatefulWidget {
  final String email;
  final String uid;
  final bool hasLocalKey;

  const _ForgotPinOtpScreen({
    required this.email,
    required this.uid,
    required this.hasLocalKey,
  });

  @override
  State<_ForgotPinOtpScreen> createState() => _ForgotPinOtpScreenState();
}

class _ForgotPinOtpScreenState extends State<_ForgotPinOtpScreen> {
  final List<TextEditingController> _ctrs =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focuses = List.generate(6, (_) => FocusNode());
  bool _isVerifying = false;
  String? _error;

  String get _otp => _ctrs.map((c) => c.text.trim()).join();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _focuses[0].requestFocus());
  }

  @override
  void dispose() {
    for (final c in _ctrs) c.dispose();
    for (final f in _focuses) f.dispose();
    super.dispose();
  }

  void _onInput(int i, String val) {
    if (val.length > 1) {
      final digits = val.replaceAll(RegExp(r'\D'), '');
      for (int j = 0; j < 6 && j < digits.length; j++) _ctrs[j].text = digits[j];
      _focuses[5].requestFocus();
      if (digits.length == 6) _verify();
      return;
    }
    if (val.isNotEmpty && i < 5) _focuses[i + 1].requestFocus();
    if (_otp.length == 6) _verify();
  }

  Future<void> _verify() async {
    final otp = _otp;
    if (otp.length < 6) return;
    setState(() { _isVerifying = true; _error = null; });

    final authService = context.read<AuthService>();
    final result = await authService.verifyOtp(widget.email, otp);

    if (!mounted) return;

    if (result.success) {
      // Clear old PIN and go to setup
      await PinService.instance.clearPin();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SetupPinScreen()),
        (r) => false,
      );
    } else {
      setState(() { _isVerifying = false; _error = result.error; });
      for (final c in _ctrs) c.clear();
      _focuses[0].requestFocus();
    }
  }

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
        title: const Text('Verify OTP',
            style: TextStyle(color: AppTheme.vaultText, letterSpacing: 2)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const SizedBox(height: 24),
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: const TextStyle(
                      color: AppTheme.vaultTextMuted, fontSize: 14, height: 1.6),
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
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(6, (i) {
                  return SizedBox(
                    width: 46,
                    height: 54,
                    child: TextFormField(
                      controller: _ctrs[i],
                      focusNode: _focuses[i],
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      maxLength: i == 0 ? 6 : 1,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                          color: AppTheme.vaultText, fontSize: 20, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: AppTheme.vaultSurface,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppTheme.vaultBorder)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppTheme.vaultBorder)),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppTheme.vaultAccent, width: 2)),
                      ),
                      onChanged: (v) => _onInput(i, v),
                    ),
                  );
                }),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: const TextStyle(color: AppTheme.vaultRed, fontSize: 13)),
              ],
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isVerifying || _otp.length < 6 ? null : _verify,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.vaultAccent,
                    disabledBackgroundColor: AppTheme.vaultAccent.withOpacity(0.3),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isVerifying
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('VERIFY & RESET PIN',
                          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.5)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
