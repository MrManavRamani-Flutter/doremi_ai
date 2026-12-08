# RoyalPixel 36 — Known Issues, Root Causes & Prevention Checklist

## Current Release
- **App Name**: RoyalPixel 36 (`com.doremi.doremi_flutter`)
- **Version**: `2.4.0 (Build 32)` (Android `versionCode: 32` — kept monotonic so `adb install -r` preserves user data without `INSTALL_FAILED_VERSION_DOWNGRADE`)

---

## Issues Found & Fixed (Never Repeat Checklist)

1. **Empty File / Media Scans on Android 15**
   - **Cause**: `READ_MEDIA_VIDEO` was missing from runtime requests, Photos used Limited Selected mode (`READ_MEDIA_VISUAL_USER_SELECTED`), and `MANAGE_EXTERNAL_STORAGE` (All Files Access) was not prompted; `scanPhoneFiles` only walked `Environment.getExternalStorageDirectory()` without querying `MediaStore.Files`.
   - **Fix**: Added `Permission.videos` + `All files access` prompt in `OmniOsShell._grantAllPermissions()`, and added `MediaStore.Files` fallback in `MainActivity.kt`.

2. **ColorOS ADB `pm grant` Blocked (`SecurityException`)**
   - **Cause**: OPPO ColorOS 15 blocks `pm grant` and `appops set` from `uid 2000` unless *Disable permission monitoring* is enabled in Developer Options.
   - **Fix**: Built an in-app **Permissions Audit** card in `OmniOsShell` (`System` tab + top banner) so users can grant all permissions cleanly in 1 tap.

3. **Deleted Items Invisible After UI Redesign**
   - **Cause**: `deletedAlarms` / `deletedNotes` were persisted in `SharedPreferences`, but the UI had no unified Trash screen after switching to `OmniOsShell`.
   - **Fix**: Added `TrashBinScreen` accessible from the AppBar, Home Hero Card, and `System` tab, supporting **Restore**, **Permanent Delete**, and **Empty All Trash** across Alarms, Notes, Accounts, Photos, Audio, and Videos.

4. **Overlapping & Mismatched Voices**
   - **Cause**: Separate `AudioPlayer` MP3s and `FlutterTts` spoke simultaneously or used a male network voice.
   - **Fix**: Added `_stopAllAudio()` before every playback, generated unified neural female clips (`en-IN-NeerjaNeural`), and initialized `_lastBatteryNotifyTime = DateTime.now()` so startup doesn't trigger an immediate battery announcement.

5. **FilePicker v13 & `compileSdk` Mismatch**
   - **Cause**: `file_picker` 13.x removed `FilePicker.platform.pickFiles` in favor of static `FilePicker.pickFiles(...)`, and `permission_handler_android` required `compileSdk = 37`.
   - **Fix**: Updated `FilePicker.pickFiles(...)` calls and set `compileSdk = 37` in `android/app/build.gradle.kts`.

---

## Android 15 OS Boundaries (By Design — Cannot Be Bypassed)
- **System / Default Privacy Password & Security Answers**: Hardware-backed Android Keystore / TEE prevents apps and non-root ADB from reading lock-screen or OPPO Privacy Safe passwords/answers.
- **Saved Wi-Fi Passwords**: Restricted to system `wifi` UID; users can view them via *Settings → Wi-Fi → Share (QR Code)*.
- **Silent Two-Way Cellular / Bluetooth Call Recording**: Blocked by Android 15 (`CAPTURE_AUDIO_OUTPUT` requires system/privileged signature).

