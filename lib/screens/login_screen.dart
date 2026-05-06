import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/key_service.dart';
import '../utils/app_theme.dart';
import 'otp_verify_screen.dart';

/// Google Sign-In screen. After Google auth succeeds:
///   • If new user → OTP verify → Recovery key display → PIN setup
///   • If returning user (has key) → OTP verify → PIN entry (unlock)
///   • If reinstalling (no local key) → OTP verify → Recovery key entry
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  String? _errorMessage;
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final authService = context.read<AuthService>();
    final result = await authService.signInWithGoogle();

    if (!mounted) return;

    if (result.success && result.user != null) {
      final user = result.user!;
      final email = user.email ?? '';

      // Send OTP to the verified Gmail address
      final otpResult = await authService.sendOtp(email);

      if (!mounted) return;

      if (otpResult.success) {
        // Determine next step after OTP
        final hasRegisteredKey =
            await KeyService.instance.hasRegisteredKey(user.uid);
        final hasLocalKey = await KeyService.instance.loadLocalKey();

        if (!mounted) return;

        Navigator.push(
          context,
          _fadeRoute(OtpVerifyScreen(
            email: email,
            uid: user.uid,
            isNewUser: !hasRegisteredKey,
            hasLocalKey: hasLocalKey,
          )),
        );
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = otpResult.error ?? 'Failed to send OTP';
        });
      }
    } else if (!result.cancelled) {
      setState(() {
        _isLoading = false;
        _errorMessage = result.error;
      });
    } else {
      setState(() => _isLoading = false);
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
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                const Spacer(flex: 2),

                // ── Shield Icon ──────────────────────────────────────────
                _buildLogo(),

                const SizedBox(height: 36),

                const Text(
                  'SECURE VAULT',
                  style: TextStyle(
                    color: AppTheme.vaultText,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 6,
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'Sign in with Google to access your\nAES-256 encrypted private vault.',
                  style: TextStyle(
                    color: AppTheme.vaultTextMuted,
                    fontSize: 13,
                    height: 1.6,
                  ),
                  textAlign: TextAlign.center,
                ),

                const Spacer(flex: 2),

                // ── Error ────────────────────────────────────────────────
                if (_errorMessage != null)
                  _buildErrorBanner(_errorMessage!),

                // ── Google Button ────────────────────────────────────────
                _buildGoogleButton(),

                const SizedBox(height: 20),

                // ── Security badge ───────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.verified_user_outlined,
                        size: 13, color: AppTheme.vaultTextMuted),
                    const SizedBox(width: 6),
                    Text(
                      'AES-256 • OTP verified • No plaintext stored',
                      style: TextStyle(
                        color: AppTheme.vaultTextMuted.withOpacity(0.7),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),

                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          AppTheme.vaultAccent.withOpacity(0.25),
          AppTheme.vaultAccent.withOpacity(0.05),
        ]),
        border: Border.all(
          color: AppTheme.vaultAccent.withOpacity(0.5),
          width: 1.5,
        ),
      ),
      child: const Icon(Icons.shield, size: 48, color: AppTheme.vaultAccent),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: AppTheme.vaultRed.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.vaultRed.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppTheme.vaultRed, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppTheme.vaultRed, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        elevation: 2,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isLoading ? null : _signInWithGoogle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isLoading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.black54),
                  )
                else ...[
                  // G logo (colored circles)
                  _buildGoogleG(),
                  const SizedBox(width: 12),
                  const Text(
                    'Continue with Google',
                    style: TextStyle(
                      color: Colors.black87,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleG() {
    return SizedBox(
      width: 22,
      height: 22,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

/// Draws the colorful Google "G" logo using a custom painter
class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final colors = [
      const Color(0xFF4285F4), // blue
      const Color(0xFF34A853), // green
      const Color(0xFFFBBC04), // yellow
      const Color(0xFFEA4335), // red
    ];

    final sweeps = [
      [0.0, 90.0],
      [90.0, 90.0],
      [180.0, 90.0],
      [270.0, 90.0],
    ];

    for (int i = 0; i < 4; i++) {
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 1.5),
        sweeps[i][0] * 3.14159 / 180,
        sweeps[i][1] * 3.14159 / 180,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
