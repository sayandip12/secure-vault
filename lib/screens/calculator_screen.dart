import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/biometric_service.dart';
import '../utils/app_theme.dart';
import 'biometric_unlock_screen.dart';
import 'login_screen.dart';
import 'pin_entry_screen.dart';
import 'setup_pin_screen.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen>
    with TickerProviderStateMixin {
  String _display = '0';
  String _expression = '';
  String _secretInput = '';
  bool _hasDecimal = false;
  double? _firstOperand;
  String? _operator;
  bool _waitingForSecond = false;
  bool _showingResult = false;

  // Secret PIN: user must type this in calculator format, then press =
  static const String _secretSequence = '1234='; // Default, changeable in settings

  late AnimationController _buttonController;
  late AnimationController _displayController;
  late Animation<double> _displayFade;

  @override
  void initState() {
    super.initState();
    _buttonController = AnimationController(
      duration: const Duration(milliseconds: 80),
      vsync: this,
    );
    _displayController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _displayFade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _displayController, curve: Curves.easeOut),
    );
    _displayController.forward();
  }

  @override
  void dispose() {
    _buttonController.dispose();
    _displayController.dispose();
    super.dispose();
  }

  void _onButtonPress(String value) {
    HapticFeedback.lightImpact();

    // Track secret input sequence
    _secretInput += value;

    // Check if secret sequence entered
    _checkSecretSequence();

    // Normal calculator logic
    if (value == 'C') {
      _clear();
    } else if (value == '⌫') {
      _backspace();
    } else if (value == '%') {
      _percentage();
    } else if (['+', '-', '×', '÷'].contains(value)) {
      _setOperator(value);
    } else if (value == '=') {
      _calculate();
    } else if (value == '.') {
      _addDecimal();
    } else {
      _addDigit(value);
    }
  }

  void _checkSecretSequence() async {
    // Only trigger on '=' press
    if (!_secretInput.endsWith('=')) return;

    // Extract digits typed before the '='
    final beforeEquals = _secretInput.substring(0, _secretInput.length - 1);
    final match = RegExp(r'\d+$').firstMatch(beforeEquals);
    if (match == null) return;

    final candidate = match.group(0)!;

    final isPinSet = await PinService.instance.isPinSet();

    bool correct;
    if (!isPinSet) {
      // No PIN configured yet — use default trigger '1234' so first-time
      // users can open the hidden door and reach Google Sign-In / setup.
      correct = (candidate == '1234');
    } else {
      // Verify against stored SHA-256 hash
      correct = await PinService.instance.verifyPin(candidate);
    }

    if (correct) {
      _secretInput = '';
      _enterVault();
    }

    // Keep last 20 chars only to avoid unbounded growth
    if (_secretInput.length > 20) {
      _secretInput = _secretInput.substring(_secretInput.length - 20);
    }
  }

  void _enterVault() async {
    if (!mounted) return;

    // Safely check Firebase auth state — if Firebase isn't configured
    // (placeholder google-services.json / not initialized), fall through
    // to LoginScreen rather than crashing silently.
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (e) {
      debugPrint('Firebase not ready: $e');
      user = null;
    }

    if (!mounted) return;

    if (user == null) {
      // Not logged in → go to Google Sign-In
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const LoginScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 400),
        ),
      );
      return;
    }

    // User is logged in — check for PIN
    final hasPinSet = await PinService.instance.isPinSet();

    if (!mounted) return;

    if (!hasPinSet) {
      // Has account but no PIN (fresh app after login) → setup PIN
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const SetupPinScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
      return;
    }

    // Has PIN — check biometrics
    final biometricAvail =
        await BiometricService.instance.checkBiometricAvailability();

    if (!mounted) return;

    if (biometricAvail == BiometricAvailability.available) {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const BiometricUnlockScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 400),
        ),
      );
    } else {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const PinEntryScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
    }
  }

  void _clear() {
    setState(() {
      _display = '0';
      _expression = '';
      _hasDecimal = false;
      _firstOperand = null;
      _operator = null;
      _waitingForSecond = false;
      _showingResult = false;
    });
  }

  void _backspace() {
    setState(() {
      if (_display.length > 1) {
        _display = _display.substring(0, _display.length - 1);
        if (!_display.contains('.')) _hasDecimal = false;
      } else {
        _display = '0';
        _hasDecimal = false;
      }
    });
  }

  void _percentage() {
    setState(() {
      final value = double.tryParse(_display) ?? 0;
      _display = _formatResult(value / 100);
    });
  }

  void _setOperator(String op) {
    setState(() {
      if (!_waitingForSecond) {
        _firstOperand = double.tryParse(_display);
        _operator = op;
        _expression = '$_display $op';
        _waitingForSecond = true;
        _hasDecimal = false;
      } else {
        _calculate();
        _operator = op;
        _waitingForSecond = true;
      }
    });
  }

  void _calculate() {
    if (_firstOperand == null || _operator == null) return;

    final secondOperand = double.tryParse(_display) ?? 0;
    double result = 0;

    switch (_operator) {
      case '+':
        result = _firstOperand! + secondOperand;
        break;
      case '-':
        result = _firstOperand! - secondOperand;
        break;
      case '×':
        result = _firstOperand! * secondOperand;
        break;
      case '÷':
        if (secondOperand == 0) {
          setState(() => _display = 'Error');
          return;
        }
        result = _firstOperand! / secondOperand;
        break;
    }

    setState(() {
      _expression = '';
      _display = _formatResult(result);
      _firstOperand = null;
      _operator = null;
      _waitingForSecond = false;
      _hasDecimal = _display.contains('.');
      _showingResult = true;
    });
  }

  void _addDecimal() {
    if (_hasDecimal) return;
    setState(() {
      if (_waitingForSecond) {
        _display = '0.';
        _waitingForSecond = false;
      } else if (_showingResult) {
        _display = '0.';
        _showingResult = false;
      } else {
        _display = '$_display.';
      }
      _hasDecimal = true;
    });
  }

  void _addDigit(String digit) {
    setState(() {
      if (_waitingForSecond || _showingResult) {
        _display = digit;
        _waitingForSecond = false;
        _showingResult = false;
        _hasDecimal = false;
      } else if (_display == '0') {
        _display = digit;
      } else if (_display.length < 12) {
        _display = _display + digit;
      }
    });
  }

  String _formatResult(double value) {
    if (value == value.truncate()) {
      return value.truncate().toString();
    }
    String result = value.toStringAsFixed(8);
    // Remove trailing zeros
    result = result.replaceAll(RegExp(r'0+$'), '');
    result = result.replaceAll(RegExp(r'\.$'), '');
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1E),
      body: SafeArea(
        child: Column(
          children: [
            // Display
            Expanded(
              flex: 3,
              child: _buildDisplay(),
            ),
            // Buttons
            Expanded(
              flex: 5,
              child: _buildButtonGrid(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDisplay() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      alignment: Alignment.bottomRight,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (_expression.isNotEmpty)
            AnimatedOpacity(
              opacity: 0.5,
              duration: const Duration(milliseconds: 200),
              child: Text(
                _expression,
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 22,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ),
          const SizedBox(height: 8),
          FadeTransition(
            opacity: _displayFade,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _display,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 72,
                  fontWeight: FontWeight.w200,
                  letterSpacing: -2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildButtonGrid() {
    final buttons = [
      ['C', '⌫', '%', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '-'],
      ['1', '2', '3', '+'],
      ['', '0', '.', '='],
    ];

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: buttons.map((row) {
          return Expanded(
            child: Row(
              children: row.map((label) {
                if (label.isEmpty) return const Expanded(child: SizedBox());
                return Expanded(
                  child: _buildButton(label),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildButton(String label) {
    Color bgColor;
    Color textColor = Colors.white;
    double fontSize = 26;

    // Style based on button type
    if (['C', '⌫', '%'].contains(label)) {
      bgColor = const Color(0xFF3A3A3C);
      textColor = Colors.white;
      if (label == 'C') textColor = const Color(0xFFFF9F0A);
    } else if (['+', '-', '×', '÷', '='].contains(label)) {
      bgColor = const Color(0xFFFF9F0A);
      textColor = Colors.white;
    } else {
      bgColor = const Color(0xFF2C2C2E);
    }

    return Padding(
      padding: const EdgeInsets.all(5),
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _onButtonPress(label),
          splashColor: Colors.white24,
          highlightColor: Colors.white12,
          child: Container(
            alignment: Alignment.center,
            child: label == '⌫'
                ? Icon(Icons.backspace_outlined, color: textColor, size: 24)
                : Text(
                    label,
                    style: TextStyle(
                      color: textColor,
                      fontSize: fontSize,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
