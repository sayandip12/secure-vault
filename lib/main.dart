import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'services/vault_service.dart';
import 'services/encryption_service.dart';
import 'services/biometric_service.dart';
import 'services/key_service.dart';
import 'screens/calculator_screen.dart';
import 'screens/login_screen.dart';
import 'screens/vault_home_screen.dart';
import 'screens/pin_entry_screen.dart';
import 'screens/setup_pin_screen.dart';
import 'screens/otp_verify_screen.dart';
import 'screens/recovery_key_screen.dart';
import 'screens/forgot_pin_screen.dart';
import 'utils/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enforce portrait orientation
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  // Initialize Firebase
  bool firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (e) {
    debugPrint('⚠️  Firebase not configured: $e');
  }

  // Try to load user-specific encryption key from secure storage
  bool hasLocalKey = false;
  if (firebaseReady) {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      hasLocalKey = await KeyService.instance.loadLocalKey();
    }
  }

  // Fallback: initialize default encryption engine
  if (!hasLocalKey) {
    await EncryptionService.instance.initialize();
  }

  final prefs = await SharedPreferences.getInstance();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => VaultService()),
        ChangeNotifierProvider(create: (_) => AppThemeNotifier(prefs)),
        Provider<bool>.value(value: firebaseReady),
      ],
      child: SecureVaultApp(prefs: prefs),
    ),
  );
}

class SecureVaultApp extends StatelessWidget {
  final SharedPreferences prefs;

  const SecureVaultApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<AppThemeNotifier>();

    return MaterialApp(
      title: themeNotifier.appName, // Shows as "Calculator" in recents
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: const CalculatorScreen(), // Always start with disguised calculator
      routes: {
        '/calculator': (ctx) => const CalculatorScreen(),
        '/login': (ctx) => const LoginScreen(),
        '/vault': (ctx) => const VaultHomeScreen(),
        '/pin-entry': (ctx) => const PinEntryScreen(),
        '/setup-pin': (ctx) => const SetupPinScreen(),
        '/forgot-pin': (ctx) => const ForgotPinScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/otp') {
          final args = settings.arguments as Map<String, dynamic>? ?? {};
          return MaterialPageRoute(
            builder: (_) => OtpVerifyScreen(
              email: args['email'] as String? ?? '',
              uid: args['uid'] as String? ?? '',
              isNewUser: args['isNewUser'] as bool? ?? false,
              hasLocalKey: args['hasLocalKey'] as bool? ?? false,
            ),
          );
        }
        if (settings.name == '/recovery-key') {
          final args = settings.arguments as Map<String, dynamic>? ?? {};
          return MaterialPageRoute(
            builder: (_) => RecoveryKeyScreen(
              isFirstSetup: args['isFirstSetup'] as bool? ?? false,
            ),
          );
        }
        return null;
      },
    );
  }
}
