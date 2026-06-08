# MedDispenser Flutter App — Setup Guide

## 1. Install Flutter
https://docs.flutter.dev/get-started/install

## 2. Install dependencies
```bash
cd med_dispenser_app
flutter pub add http   # add http package (not in pubspec yet)
flutter pub get
```

> **Note:** add `http: ^1.2.1` to pubspec.yaml dependencies

## 3. Firebase Setup (Required)

### a) Create Android app in Firebase Console
- Firebase Console → Your Project → Add app → Android
- Package name: `com.example.med_dispenser`
- Download `google-services.json`
- Place in: `android/app/google-services.json`

### b) Create iOS app in Firebase Console  
- Firebase Console → Your Project → Add app → iOS
- Bundle ID: `com.example.medDispenser`
- Download `GoogleService-Info.plist`
- Place in: `ios/Runner/GoogleService-Info.plist`

### c) Use FlutterFire CLI (easiest)
```bash
dart pub global activate flutterfire_cli
flutterfire configure
```
This auto-generates `firebase_options.dart` and replaces the manual options in `main.dart`.

### d) Fill in main.dart manually
Replace in `lib/main.dart`:
```dart
const firebaseOptions = FirebaseOptions(
  apiKey:            'AIzaSy...',        // Web API Key
  appId:             '1:xxx:android:xxx',
  messagingSenderId: '123456789',
  projectId:         'smart-medicine-dispenser-a1d81',
  databaseURL:       'https://smart-medicine-dispenser-a1d81-default-rtdb.firebaseio.com',
  storageBucket:     'smart-medicine-dispenser-a1d81.appspot.com',
);
```

## 4. Android Setup
Add to `android/app/build.gradle`:
```gradle
apply plugin: 'com.google.gms.google-services'
```
Add to `android/build.gradle`:
```gradle
classpath 'com.google.gms:google-services:4.4.0'
```

## 5. Enable Firebase Auth
Firebase Console → Authentication → Sign-in method → Email/Password → Enable

## 6. Firebase Database Rules
```json
{
  "rules": {
    "dispensers": {
      "$deviceId": {
        ".read":  "auth != null",
        ".write": "auth != null"
      }
    }
  }
}
```

## 7. Run the app
```bash
# Android
flutter run

# iOS
flutter run -d iphone
```

## 8. Build release
```bash
# Android APK
flutter build apk --release

# iOS (requires Mac + Xcode)
flutter build ios --release
```

## App Structure
```
lib/
  main.dart              ← Entry point, Firebase init, auth gate
  config.dart            ← Firebase credentials, device ID
  theme.dart             ← Dark theme, colors, typography
  models/
    models.dart           ← DoseEvent, DoseSlot, Analytics...
  services/
    firebase_service.dart ← All Firebase REST calls
  widgets/
    widgets.dart          ← StatCard, EventRow, DoseDialPainter...
  screens/
    login_screen.dart     ← Email/password + role selection
    home_screen.dart      ← Bottom nav, polling timer
    dashboard_tab.dart    ← Status + dose counter + stats
    schedule_tab.dart     ← Add/edit/delete doses
    log_tab.dart          ← Event log with delay badges
    analytics_tab.dart    ← Charts + behaviour verdict
```
