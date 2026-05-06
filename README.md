# 🔐 Secure Vault — Production Flutter App
### AES-256 Encrypted Private Vault · Biometric Auth · Calculator Disguise · Firebase Cloud Backup

---

## 🏗️ Architecture Overview

```
secure_vault/
├── lib/
│   ├── main.dart                    ← App entry, Firebase init, routing
│   ├── firebase_options.dart        ← ⚠️ Replace with flutterfire configure output
│   ├── screens/
│   │   ├── calculator_screen.dart   ← Disguised entry (fake calculator)
│   │   ├── biometric_unlock_screen.dart
│   │   ├── pin_entry_screen.dart
│   │   ├── setup_pin_screen.dart    ← First-time PIN creation
│   │   ├── login_screen.dart        ← Google Sign-In
│   │   ├── vault_home_screen.dart   ← Main vault with grid/list/folders
│   │   ├── file_viewer_screen.dart  ← Decrypts & shows images/videos
│   │   └── settings_screen.dart    ← Customization & security settings
│   ├── services/
│   │   ├── auth_service.dart        ← Firebase Auth + Google Sign-In
│   │   ├── vault_service.dart       ← Upload, download, encrypt, hide files
│   │   ├── encryption_service.dart  ← AES-256-CBC encrypt/decrypt
│   │   └── biometric_service.dart  ← Fingerprint/Face ID + PIN service
│   ├── models/
│   │   ├── vault_file.dart
│   │   └── vault_folder.dart
│   ├── widgets/
│   │   ├── file_grid_item.dart
│   │   ├── folder_card.dart
│   │   ├── upload_progress_bar.dart
│   │   ├── add_file_sheet.dart
│   │   └── create_folder_dialog.dart
│   └── utils/
│       └── app_theme.dart           ← Dark vault theme + AppThemeNotifier
├── android/
│   └── app/
│       ├── src/main/kotlin/.../MainActivity.kt  ← FLAG_SECURE (no screenshots)
│       ├── src/main/AndroidManifest.xml
│       └── build.gradle
├── ios/
│   ├── Runner/Info.plist            ← All privacy permissions
│   └── Podfile
├── firestore.rules                  ← Per-user Firestore security
├── storage.rules                    ← Per-user Storage security
└── firebase.json
```

---

## ✅ Step-by-Step Setup

### STEP 1 — Create Firebase Project

1. Go to [https://console.firebase.google.com](https://console.firebase.google.com)
2. Click **"Add project"** → name it `secure-vault`
3. Enable Google Analytics (optional)

### STEP 2 — Enable Firebase Services

In your Firebase Console:

**Authentication:**
- Go to **Authentication → Sign-in method**
- Enable **Google** (add your SHA-1 fingerprint for Android)
- Enable **Email/Password** (optional fallback)

**Firestore Database:**
- Go to **Firestore Database → Create database**
- Start in **production mode**

**Storage:**
- Go to **Storage → Get started**
- Start in **production mode**

### STEP 3 — Add Apps to Firebase

**Android:**
1. Click **"Add app" → Android**
2. Package name: `com.yourcompany.securevault`
3. App nickname: `Secure Vault`
4. Register app → Download `google-services.json`
5. Place it at: `android/app/google-services.json`

**iOS:**
1. Click **"Add app" → iOS**
2. Bundle ID: `com.yourcompany.securevault`
3. Register app → Download `GoogleService-Info.plist`
4. Place it at: `ios/Runner/GoogleService-Info.plist`
5. Open `ios/Runner/Info.plist`, replace `YOUR_REVERSED_CLIENT_ID` with the value from `GoogleService-Info.plist` → `REVERSED_CLIENT_ID`

### STEP 4 — Install FlutterFire CLI & Configure

```bash
# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# Configure (generates firebase_options.dart automatically)
flutterfire configure --project=YOUR_FIREBASE_PROJECT_ID

# This replaces lib/firebase_options.dart with real values ✅
```

### STEP 5 — Get Dependencies

```bash
flutter pub get
```

### STEP 6 — Deploy Firebase Security Rules

```bash
# Install Firebase CLI
npm install -g firebase-tools

# Login
firebase login

# Set your project
firebase use YOUR_PROJECT_ID

# Deploy rules
firebase deploy --only firestore:rules,storage
```

### STEP 7 — Android SHA-1 Fingerprint (for Google Sign-In)

```bash
# Debug SHA-1
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android

# Copy the SHA-1 value → paste in Firebase Console → Project Settings → Android App → Add fingerprint
```

### STEP 8 — Run the App

```bash
# Run on Android
flutter run --release

# Run on iOS (requires Xcode + Apple Developer account)
flutter run --release -d YOUR_IOS_DEVICE_UDID
```

---

## 🔐 How the Vault Works

### Entry Flow:
```
App Opens → Calculator Screen
   ↓
User types PIN (e.g. 1234) then = 
   ↓
Biometric Prompt (fingerprint/Face ID)
   ↓ success / fail → PIN fallback
   ↓
Check Firebase Auth session
   ↓ not logged in → Google Sign-In
   ↓ logged in
Vault Home Screen
```

### File Upload Flow:
```
User picks file from gallery/camera
   ↓
AES-256-CBC encryption (unique IV per file)
   ↓
Encrypted bytes uploaded to Firebase Storage
   Path: users/{uid}/files/{fileId}.enc
   ↓
Metadata saved to Firestore
   Path: users/{uid}/files/{fileId}
   ↓
Original file deleted from gallery (hidden)
   ↓
File appears in vault grid ✅
```

### File View Flow:
```
User taps file in vault
   ↓
Download encrypted bytes from Firebase Storage
   ↓
Decrypt with AES-256 (key from secure storage)
   ↓
Write decrypted bytes to temp file
   ↓
Display with PhotoView (image) or VideoPlayer (video)
   ↓
Temp file deleted on screen close
```

### Recovery After Reinstall:
```
User reinstalls app
   ↓
Enters calculator → correct PIN
   ↓
Google Sign-In (same account)
   ↓
loadVaultData() fetches all Firestore metadata
   ↓
All files restore automatically from Firebase Storage ✅
```

---

## 🔧 Customization Guide

### Change Secret PIN
In the app: **Settings → Security → Change PIN**
The new PIN is hashed with SHA-256 and stored in SharedPreferences.

### Change App Name (disguise)
In the app: **Settings → Customization → App Name**
Default is "Calculator" — matches the launcher icon disguise.

### Change Accent Color
In the app: **Settings → Customization → Accent Color**
6 color options available.

### Auto-Lock Timeout
In the app: **Settings → Security → Auto-lock timeout**
Options: 1, 2, 5, 10, 15, 30 minutes.

---

## 📱 Platform-Specific Notes

### Android
- `FLAG_SECURE` is set in `MainActivity.kt` → **prevents screenshots** in app AND in recents
- Files marked `.nomedia` to hide from gallery
- Minimum SDK: 23 (Android 6.0) — required for biometrics
- ProGuard rules protect encryption/Firebase classes in release builds

### iOS
- Face ID usage description required in `Info.plist` ✅
- `NSPhotoLibraryUsageDescription` required for image picker ✅
- Keychain used via `flutter_secure_storage` for AES keys
- Minimum iOS: 13.0

---

## 🛡️ Security Features Summary

| Feature | Implementation |
|--------|---------------|
| AES-256 encryption | `encrypt` package, CBC mode, unique IV per file |
| Key storage | `flutter_secure_storage` → Android Keystore / iOS Keychain |
| Biometrics | `local_auth` → Fingerprint / Face ID |
| PIN hashing | SHA-256 via `crypto` package |
| No screenshots | `FLAG_SECURE` on Android |
| Per-user cloud rules | Firebase Storage + Firestore rules |
| Auto-lock | `WidgetsBindingObserver` detects background |
| Gallery hiding | Delete original after upload |
| Disguised launcher | App name "Calculator", calc UI as entry |

---

## ⚠️ Important Notes

1. **Never commit** `google-services.json` or `GoogleService-Info.plist` to public repos
2. **Replace `com.yourcompany.securevault`** with your actual bundle ID in all config files
3. **Replace `YOUR_REVERSED_CLIENT_ID`** in iOS `Info.plist` with value from `GoogleService-Info.plist`
4. Run `flutterfire configure` to auto-generate `firebase_options.dart`
5. Add your **SHA-1 fingerprint** to Firebase for Google Sign-In on Android
6. For production iOS, you need an **Apple Developer account** ($99/year)

---

## 🧪 Testing Checklist

- [ ] Calculator opens on launch
- [ ] Wrong calculator input behaves like normal calculator
- [ ] Correct PIN + `=` opens biometric prompt
- [ ] Biometric success → navigates to vault (or login if not authenticated)
- [ ] Google Sign-In works
- [ ] Upload image → shows in vault grid
- [ ] Upload video → shows with play icon
- [ ] Tap image → decrypts and shows in full screen
- [ ] Tap video → decrypts and plays
- [ ] Original photo removed from gallery after upload
- [ ] Uninstall → reinstall → sign in → files restored
- [ ] Settings → change PIN → new PIN works in calculator
- [ ] Lock & Exit → returns to calculator
- [ ] Auto-lock triggers after timeout
- [ ] Firebase Storage shows `.enc` files (not readable outside app)
- [ ] No screenshots possible on Android
