# RoyalPixel 36 — Complete A-to-Z App & System Audit Report

## 1. Static Code Audit (`flutter analyze lib/ test/`)
- **Compile Errors**: `0`
- **Warnings**: `0`
- **Minor `info` notices** (non-breaking):
  1. `package:flutter/material.dart` deprecation notice in Flutter 3.47+ (21 occurrences across `lib/` and `test/`).
  2. `use_build_context_synchronously` info in 6 `async` dialog callbacks (guarded by `mounted`, safe at runtime).
  3. `SpeechListenOptions` deprecation info for `localeId` / `listenFor` in `mobile_assistant_service.dart`.
  4. `unnecessary_brace_in_string_interps` in `mobile_assistant_service.dart`.

## 2. Functional & Architecture Audit (What Was Found & Fixed)
- **File Previews & External Dependency**: Fixed — Images, Text/CSV/JSON/MD/XML/SRT, Audio, Video (Pro Player), PDF (`PdfRenderer`), DOCX, PPTX, and ZIP all preview inside **RoyalPixel 36** (`FileDetailsScreen`, `MediaCameraScreen`, `FileDocReaderScreen`). Only unsupported binary codecs/formats (`.rar`, `.apk`, `.xls`, legacy `.doc`, exotic 4K HEVC profiles) offer a 1-tap external fallback.
- **File Origin, Linked Data & Location Navigation**: Fixed — `FileDetailsScreen` detects source origin (Camera, WhatsApp, Telegram, Instagram, Downloads, Share, Hidden), lists same-folder linked files (`.srt`/companions), and opens `FolderExplorerScreen` right at the file's directory.
- **Deleted Data Visibility**: Fixed — `TrashBinScreen` unifies Alarms, Notes, Saved Accounts, Photos, Audio, and Videos Trash with Restore & Permanent Delete.
- **Call History Persistence & Start/End Timestamps**: Fixed — `ContactsDialerScreen` archives every synced call (`archived_call_logs_v1`) so calls deleted later from the default dialer stay visible in RoyalPixel 36, with exact Start Time, End Time, Date, and Duration per contact.
- **Android 15 Permissions**: `Permission.videos`, `Permission.calendarFullAccess`, and `All files access` (`MANAGE_EXTERNAL_STORAGE`) added in `OmniOsShell` Permissions Audit.

## 3. Remaining Known Limitations & OS Boundaries
1. **Calls Deleted *Before* RoyalPixel 36 Synced Them**: Android permanently removes deleted rows from `CallLog.Calls`; only calls synced while RoyalPixel 36 was installed are preserved in `archived_call_logs_v1`.
2. **Background Alarms When App Is Force-Stopped**: Scheduled alarms and periodic battery checks run inside the app timer (`15s` tick) and via the Home Screen Widget (`15m` / manual tap); full killed-state alarm wakeup requires an exact `AlarmManager` native receiver.
3. **Offline Translator Scope**: Uses a built-in English–Gujarati–Hindi phrasebook (no live server/API). Long arbitrary paragraphs require an on-device ML model (`google_mlkit_translation`).
4. **Android 15 Security Restrictions (Unchangeable Without Root/OEM Signature)**:
   - System/OPPO Privacy Safe password & security answers cannot be read by any app or ADB.
   - Saved Wi-Fi passwords cannot be read directly (viewable via *Settings → Wi-Fi → Share QR*).
   - Silent two-way cellular/Bluetooth call recording is blocked by Android 15 (`CAPTURE_AUDIO_OUTPUT`).
   - Private `/data/data/<pkg>` databases of other apps cannot be scanned.

