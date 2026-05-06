import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppTheme {
  static const Color vaultBlack = Color(0xFF0A0A0F);
  static const Color vaultDark = Color(0xFF12121A);
  static const Color vaultSurface = Color(0xFF1A1A26);
  static const Color vaultBorder = Color(0xFF2A2A3E);
  static const Color vaultAccent = Color(0xFF6C63FF);
  static const Color vaultAccentGlow = Color(0xFF8B84FF);
  static const Color vaultGold = Color(0xFFFFCC44);
  static const Color vaultRed = Color(0xFFFF4466);
  static const Color vaultGreen = Color(0xFF44FF88);
  static const Color vaultText = Color(0xFFE8E8F0);
  static const Color vaultTextMuted = Color(0xFF8888AA);

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: vaultBlack,
      colorScheme: const ColorScheme.dark(
        primary: vaultAccent,
        secondary: vaultGold,
        surface: vaultSurface,
        background: vaultBlack,
        error: vaultRed,
        onPrimary: Colors.white,
        onSecondary: vaultBlack,
        onSurface: vaultText,
        onBackground: vaultText,
      ),
      fontFamily: 'SpaceMono',
      appBarTheme: const AppBarTheme(
        backgroundColor: vaultDark,
        foregroundColor: vaultText,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'SpaceMono',
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: vaultText,
          letterSpacing: 2,
        ),
      ),
      cardTheme: CardThemeData(
        color: vaultSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: vaultBorder, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: vaultAccent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: 'SpaceMono',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: vaultSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: vaultBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: vaultBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: vaultAccent, width: 2),
        ),
        labelStyle: const TextStyle(color: vaultTextMuted),
        hintStyle: const TextStyle(color: vaultTextMuted),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: vaultDark,
        selectedItemColor: vaultAccent,
        unselectedItemColor: vaultTextMuted,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: vaultSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: vaultBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: vaultSurface,
        contentTextStyle: const TextStyle(color: vaultText),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class AppThemeNotifier extends ChangeNotifier {
  final SharedPreferences _prefs;

  AppThemeNotifier(this._prefs);

  String get appName => _prefs.getString('app_name') ?? 'Calculator';
  String get appMode => _prefs.getString('app_mode') ?? 'calculator';
  int get accentColorIndex => _prefs.getInt('accent_color') ?? 0;

  static const List<Color> accentColors = [
    Color(0xFF6C63FF), // Purple
    Color(0xFF00D4AA), // Teal
    Color(0xFFFF6B6B), // Coral
    Color(0xFFFFCC44), // Gold
    Color(0xFF44AAFF), // Blue
    Color(0xFFFF44AA), // Pink
  ];

  Color get accentColor => accentColors[accentColorIndex % accentColors.length];

  Future<void> setAppName(String name) async {
    await _prefs.setString('app_name', name);
    notifyListeners();
  }

  Future<void> setAccentColor(int index) async {
    await _prefs.setInt('accent_color', index);
    notifyListeners();
  }

  Future<void> setAppMode(String mode) async {
    await _prefs.setString('app_mode', mode);
    notifyListeners();
  }
}
