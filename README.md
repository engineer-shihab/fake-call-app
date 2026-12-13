[English](README.md) | [العربية](README.ar.md)

# Fake Call & SMS (Tayf / طيف) — Flutter, Android only

A personal-use Android app (sideloaded APK, not for Google Play) that simulates an incoming phone call
and a text message at a time you choose. **This is a simulation:** the app cannot place a real call over
the cellular network or send real SMS messages.

- **Package name:** `com.example.fake_call_app`
- **Version:** `1.1.8` (see `pubspec.yaml` and `kAppVersion` in the settings screen)
- **Tested on:** Samsung Galaxy Note 9 (SM-N960U), Android 10 (API 29)
- **UI:** Arabic, right-to-left (RTL), an "obsidian and gold" design with an optional light theme

## Features

**Tabs:** Fake call, Fake SMS, Schedule, then the Settings screen.

- **Fake call** (native Kotlin): a full-screen call UI over the lock screen, repeating ringtone and vibration,
  a system ringtone or a custom audio file, a caller voice (audio file), and call-log insertion
  (incoming, missed, rejected, outgoing).
- **Fake SMS:** inserted into the real message inbox (incoming or sent) when the app is the default SMS app;
  otherwise only a notification is shown. The notification sound is selectable.
- **Scheduling:** exact alarms (AlarmManager) that survive a phone reboot, with daily or weekly repeat.
  Items are removed with a delete button and go to a **trash bin** (restore or delete forever, emptied
  automatically after 30 days). **Saved templates** are applied with one tap from the templates bar at the
  top of the call and SMS tabs.
- **Quick launch:** an app-icon shortcut (long-press), a home-screen widget, and an optional
  "shake to start a call" mode (runs a background service with a persistent notification and uses more battery).
- **App lock:** password (PBKDF2 with salt) plus fingerprint, all stored locally.
- **Theme:** dark / light / follow system (Settings → Theme). Dark by default.
- **Settings:** permissions, report a problem (shares a text with device info), the system app settings,
  and a privacy policy (a local screen).

## Requirements and running

1. Flutter (stable channel), the Android SDK, and an Android 10+ phone with USB debugging enabled.
2. From the project folder:

```bat
flutter pub get
flutter run
```

To build an APK for manual installation: `flutter build apk --release`, then copy
`build\app\outputs\flutter-apk\app-release.apk` to the phone.

### Mirrors (for slow internet)

- **Dart packages:** set this environment variable before any command (Windows):

```bat
set PUB_HOSTED_URL=https://pub.flutter-io.cn
```

  Do not set `FLUTTER_STORAGE_BASE_URL`. (To make it permanent, add it in the Windows environment variables.)
- **Android libraries (Maven):** Aliyun mirrors are configured in `android/build.gradle.kts` before
  `google()` and `mavenCentral()`, so nothing needs changing. If `dl.google.com` is still slow, retry;
  downloads are cached once they succeed.
- **Gradle:** version 8.14 (`gradle-wrapper.properties`); memory is configured in `android/gradle.properties`.
- Core library desugaring is enabled in `android/app/build.gradle.kts` (required by Flutter notifications).
- Do not use the `flutter_timezone` package (it broke our build).

After changing any Kotlin, Manifest, or `res` file: stop the app completely and run `flutter run` again
(hot reload is not enough).

## Permissions and why

| Permission | Reason |
|---|---|
| POST_NOTIFICATIONS | Show the call and message notifications (Android 13+) |
| USE_FULL_SCREEN_INTENT | Show the call full-screen over the lock screen (needs manual enabling from Android 14) |
| SYSTEM_ALERT_WINDOW | Optional: show the call screen while the phone is in use |
| VIBRATE, WAKE_LOCK, MODIFY_AUDIO_SETTINGS | Vibration, ringing, and waking the screen |
| FOREGROUND_SERVICE (+ MEDIA_PLAYBACK) | The call service while ringing |
| FOREGROUND_SERVICE_SPECIAL_USE | The optional "shake" service (Android 14+) |
| USE_BIOMETRIC / USE_FINGERPRINT | Fingerprint app lock |
| RECEIVE_BOOT_COMPLETED | Reschedule alarms after a reboot |
| SCHEDULE_EXACT_ALARM (up to API 32) / USE_EXACT_ALARM | Exact timing for calls and messages |
| REQUEST_IGNORE_BATTERY_OPTIMIZATIONS | Accurate timing while the app is closed |
| READ_SMS, SEND_SMS, RECEIVE_SMS, RECEIVE_MMS, RECEIVE_WAP_PUSH | Required by Android for any default SMS app (granted when you make the app default). The app does not read your real messages or send anything |
| WRITE_CALL_LOG | Insert the fake call into the phone's call log (optional, from Settings) |

The app requests neither the internet permission nor the contacts permission (picking a contact uses the
system picker). In debug builds Flutter adds the internet permission automatically for development tools only.

## Project structure

```
lib/
  main.dart                 two entry points (the app + callMain for the call screen) and the theme
  theme.dart                buildTheme (main) and buildCallTheme (call screen, intentionally neutral)
  design/                   tokens.dart (colors, fonts) · theme_controller.dart · app_widgets.dart · brand.dart
  screens/                  the tabs, settings, privacy, trash, and the incoming-call screen
  security/                 app lock
  services/                 notification_service.dart (MethodChannel bridge "fakecall/native") ·
                            storage_service.dart · trash_service.dart
  quick_call.dart · templates.dart · models.dart
android/app/src/main/kotlin/…   AlarmScheduler, AlarmReceiver, CallService, CallActivity, SmsStore,
                                 CallLogStore, QuickCall*, ShakeService, LockChannel, NotifHelper …
test/widget_test.dart       quick tests that need no phone
tools/                      optional Python scripts that generate the icons
```

## Colors and theming

All colors come from `lib/design/tokens.dart` through `AppColors` and `AppText`, and follow the current theme.
Do not hard-code colors in screens. These values are **not `const`**, so do not put `const` in front of a
widget that uses them (it causes a compile error). The incoming-call screen uses a separate fixed theme and is
not affected by the app theme.

## Font (optional): IBM Plex Sans Arabic

The app works with the system font by default. To enable IBM Plex Sans Arabic, see `assets/fonts/README.txt`
(full steps).

## Tests

```bat
flutter test
```

Local tests (scheduling model, theme persistence, color palette, button widgets). They do not test the native
(Kotlin) code; that is tested on the phone.

## Known limitations

- Simulation only: no real calls and no real SMS sending.
- From Android 10 an app cannot set another app as the default; to restore your original SMS app, the system
  settings are opened.
- **MMS is not supported:** while this app is the default SMS app you will not receive media messages. Set
  your original app as default again after use.
- The native splash screen is always dark, so a brief dark flash may appear in the light theme.
- Samsung: enable "ignore battery optimization" and add the app to "never sleeping apps" for more accurate timing.
- Android 14+: full-screen notifications need a manual permission.

## Troubleshooting

- `Constant evaluation error` in a Dart file: was `const` removed from, or added to, a place that uses colors?
  Add `const` only where no colors are involved.
- Gradle/Maven download failure: check the mirrors above, then run `flutter run` again.
- A shortcut or widget does not work after changing code: stop the app completely and restart it, and re-add
  the widget if needed.

## License and notices

- The IBM Plex Sans Arabic font is licensed under the SIL Open Font License 1.1 (free to use and distribute).
- The app is for personal and educational use: do not use it to deceive others or for any harmful purpose.
- Signing: the release build is signed with the debug key (enough for manual installation). The repository
  contains no keys or passwords; if you add a release key, keep `key.properties` and `*.jks` outside the
  repository (they are excluded in `.gitignore`).
