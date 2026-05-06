import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/biometric_service.dart';
import '../utils/app_theme.dart';
import 'vault_home_screen.dart';

/// Collects and sets up a 6-digit vault PIN after first login or recovery.
/// The PIN is stored as a SHA-256 hash in SharedPreferences.
class SetupPinScreen extends StatefulWidget {
  const SetupPinScreen({super.key});

  @override
  State<SetupPinScreen> createState() => _SetupPinScreenState();
}

class _SetupPinScreenState extends State<SetupPinScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  String _confirmPin = '';
  bool _confirming = false;
  String? _errorMessage;

  static const int _pinLength = 6;

  late AnimationController _successCtrl;
  late Animation<double> _successScale;

  @override
  void initState() {
    super.initState();
    _successCtrl = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _successScale = CurvedAnimation(parent: _successCtrl, curve: Curves.elasticOut);
  }

  @override
  void dispose() {
    _successCtrl.dispose();
    super.dispose();
  }

  void _onDigit(String d) {
    HapticFeedback.lightImpact();
    setState(() => _errorMessage = null);

    if (!_confirming) {
      if (_pin.length < _pinLength) {
        _pin += d;
        if (_pin.length == _pinLength) {
          Future.delayed(
              const Duration(milliseconds: 350),
              () => setState(() => _confirming = true));
        }
      }
    } else {
      if (_confirmPin.length < _pinLength) {
        _confirmPin += d;
        if (_confirmPin.length == _pinLength) {
          _verify();
        }
      }
    }
    setState(() {});
  }

  void _onDelete() {
    HapticFeedback.lightImpact();
    setState(() {
      if (_confirming && _confirmPin.isNotEmpty) {
        _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
      } else if (!_confirming && _pin.isNotEmpty) {
        _pin = _pin.substring(0, _pin.length - 1);
      }
    });
  }

  Future<void> _verify() async {
    if (_pin != _confirmPin) {
      HapticFeedback.heavyImpact();
      setState(() {
        _confirmPin = '';
        _errorMessage = 'PINs do not match. Try again.';
      });
      return;
    }

    await PinService.instance.setPin(_pin);
    await _successCtrl.forward();

    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(
          context, '/vault', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _confirming ? _confirmPin : _pin;
    final step = _confirming ? 2 : 1;

    return Scaffold(
      backgroundColor: AppTheme.vaultBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              const SizedBox(height: 48),

              // Step indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [1, 2].map((s) {
                  final active = s == step;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? AppTheme.vaultAccent
                          : AppTheme.vaultBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 40),

              const Icon(Icons.shield_outlined,
                  size: 52, color: AppTheme.vaultAccent),

              const SizedBox(height: 20),

              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  _confirming ? 'Confirm Your PIN' : 'Create Vault PIN',
                  key: ValueKey(_confirming),
                  style: const TextStyle(
                    color: AppTheme.vaultText,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                  ),
                ),
              ),

              const SizedBox(height: 8),

              Text(
                _confirming
                    ? 'Re-enter your 6-digit PIN to confirm'
                    : 'Choose a 6-digit PIN.\nYou\'ll enter this every time you open the vault.',
                style: const TextStyle(
                    color: AppTheme.vaultTextMuted, fontSize: 13, height: 1.6),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 40),

              // PIN dots
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_pinLength, (i) {
                  final filled = i < current.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          filled ? AppTheme.vaultAccent : Colors.transparent,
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

              const SizedBox(height: 20),

              AnimatedOpacity(
                opacity: _errorMessage != null ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: Text(
                  _errorMessage ?? '',
                  style: const TextStyle(
                      color: AppTheme.vaultRed, fontSize: 13),
                ),
              ),

              const Spacer(),

              _buildNumpad(),

              const SizedBox(height: 40),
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
          color: AppTheme.vaultSurface,
          borderRadius: BorderRadius.circular(37),
          child: InkWell(
            borderRadius: BorderRadius.circular(37),
            onTap: () => _onDigit(d),
            splashColor: AppTheme.vaultAccent.withOpacity(0.2),
            child: Center(
              child: Text(d,
                  style: const TextStyle(
                      color: AppTheme.vaultText,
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
