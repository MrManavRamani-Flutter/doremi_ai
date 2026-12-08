# Android Platform Configuration (RoyalPixel 36)

- **Min SDK**: 24 (Android 7.0)
- **Target SDK**: 36 (Android 16)
- **Native Components**:
  - `MainActivity.kt` — Device info, call logs, background recorder, widget & exact alarm channels
  - `AlarmReceiver.kt` — Exact offline alarms via `AlarmManager.setExactAndAllowWhileIdle`
  - `BackgroundRecorderService.kt` — Foreground microphone service
  - `DoremiWidgetProvider.kt` — Home screen widget

## Build & Install
```bash
cd doremi_flutter
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

