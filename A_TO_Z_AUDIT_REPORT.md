# RoyalPixel 36 (`v2.5.0+33`) — Complete A-to-Z App & System Audit Report

## 1. Release Scope
- **App Name**: `RoyalPixel 36` (`com.doremi.doremi_flutter`)
- **Version**: `v2.5.0 (Build 33)`

## 2. Static & Code Architecture Audit (`v2.5.0+33`)
1. **Modern Zero-Duplicate Navigation (`OmniOsShell`)**:
   - Removed duplicate AppBar icons (`Theme Studio`, `Trash`, `Key`), duplicate Hero buttons, and overlapping Home/Media tiles so each feature has one clean location.
2. **Strict Category Isolation**:
   - `MainActivity.kt` (`scanPhonePhotos` + `scanDirForExt`), `MediaCameraScreen`, and `FileDocReaderScreen` enforce strict extension and non-zero size checks so Photos only contains images, Audio only audio, Videos only videos, and PDF/ZIP/Office modes filter strictly.
3. **Password Save Completely Removed**:
   - Removed `AccountsVaultScreen`, `PasswordVaultScreen`, vault trash entries, and vault voice route.
4. **Prior `v2.4.0` Improvements Retained**:
1. **Format-Wise Media/Document Separation & 7 UI View Layouts**:
   - Implemented `MediaViewMode` + `MultiModeItemsView` (`media_view_modes.dart`) across `MediaCameraScreen`, `FileDocReaderScreen`, and `FolderExplorerScreen`, plus format-specific launchers (`PDFs Only`, `ZIP Archives`, `Office & Docs`, `Photos`, `Audio`, `Videos`) and automatic background incremental scans (`_autoScanIfStale` / `_loadCachedAndAutoScan`).
2. **Background Recording Persistence & Call Recordings Playback/Share**:
   - Added `BackgroundRecorderService.kt` (`FOREGROUND_SERVICE_MICROPHONE`, persistent notification controls, `onTaskRemoved` survival) so mic/voice recording continues when the UI closes.
   - Added native `scanCallRecordings` and `shareFile` (`FileProvider`) in `MainActivity.kt`, wired into `ContactsDialerScreen` for viewing, playing/seeking inline, and sharing stored call recordings.
3. **Settings & Control Center UI Polish**:
   - Upgraded `OmniOsShell._buildSystemTab()` into a categorized Settings center with inline quick themes, Corner/Layout/7-View toggles, Background Recorder controls, and expanded Permission checks (`Phone`, `Notification`).
4. **Android 15 Folder Access & `Android/media` Scanning Fix**:
   - **Previous Gap**: `FolderExplorerScreen` mislabeled kernel-restricted `/Android/data` and `/Android/obb` as "All Files Access needed" even when `MANAGE_EXTERNAL_STORAGE` was enabled, and `MainActivity.scanDirForExt` skipped the entire `Android/` folder including readable `Android/media`.
   - **Fixed in `v2.4.0+32`**: Added native `listDirectory` distinguishing `all_files_required` vs `android_restricted`, updated `scanDirForExt` to skip only `Android/data` & `Android/obb` (maxDepth 7) so `Android/media` (WhatsApp/Telegram) scans fully, and added quick `Open Android/media` & System File Picker fallbacks.
5. **Prior `v2.3.0` Improvements Retained**:
1. **Image Preview Clarity & Zoom**:
   - **Previous Gap**: Photos in `MediaCameraScreen` opened `FileDetailsScreen` where `Image.file` sat inside a small 220px card with `InteractiveViewer` default `maxScale: 2.5`.
   - **Fixed in `v2.3.0+31`**: Created dedicated `ImageViewerScreen` (`lib/screens/tools/image_viewer_screen.dart`) decoding full native resolution (no `cacheWidth`/`cacheHeight`), supporting `0.25x` to `100x` (`10,000%`) pinch/button/slider/double-tap zoom plus a Raw Pixel Crisp (`FilterQuality.none`) toggle.
2. **Direct File & Folder Viewing + Sorting + Format Filtering**:
   - **Previous Gap**: `FolderExplorerScreen` was only reachable from `FileDetailsScreen` for a single parent directory without Date Ascending/Descending or Format filters, and scanned lists lacked chronological Date ↑/↓ sorting.
   - **Fixed in `v2.3.0+31`**: Moved `FolderExplorerScreen` into its own file (`lib/screens/tools/folder_explorer_screen.dart`), linked directly from Home Dashboard & `Files & Media` hub, with quick root shortcuts, Hidden (`.*`) toggle, **Date ↓ / Date ↑ / Name / Size / Format** sorting, and Category + exact `.ext` filters. Added `modified` timestamps to `MainActivity.kt` scanners and added sorting/format controls to `MediaCameraScreen` and `FileDocReaderScreen`.
3. **Global Widget UI & Android Home Widget Customization**:
   - **Fixed in `v2.3.0+31`**: Added `cardRadius` (`Sharp 6px`, `Rounded 14px`, `Pill 24px`) across `AppTheme` and `OmniOsShell`, `useListLayout` (`Grid` vs `List`) toggle, and `setWidgetStyle` MethodChannel customizing `DoremiWidgetProvider` background, accent, and title.
4. **Accounts Vault & Calendar Upgrade**:
   - Removed unreliable password-file scanner and ZIP cracker; replaced with pre-saved Quick-Fill Phone & Email profiles (`AccountsVaultScreen`).
   - Added `showDatePicker` direct date jump to `GujaratiEnglishCalendarScreen`.
5. **Previously Resolved Gaps Retained**:
   - **Trash & Restore**: `TrashBinScreen` unifies Alarms, Notes, Saved Accounts, Photos, Audio, and Videos Trash.
   - **Call History Persistence**: `ContactsDialerScreen` archives every synced call (`archived_call_logs_v1`) with Start/End time, Date, and Duration.
   - **File Origin & Linked Files**: `FileDetailsScreen` detects source origin and same-folder companion files.
   - **Non-Sticky SnackBars**: `AppUi.showSnack` enforces automatic dismissal timer even with action buttons.

## 3. Remaining Known Limitations & Android OS Boundaries
1. **Calls Deleted *Before* RoyalPixel 36 Synced Them**: Android permanently removes deleted rows from `CallLog.Calls`; only calls synced while RoyalPixel 36 was installed are preserved in `archived_call_logs_v1`.
2. **Background Alarms When App Is Force-Stopped**: Scheduled alarms rely on in-app timers (`15s`) while running; killed-state alarm wakeup requires an exact `AlarmManager` native receiver.
3. **Offline Translator Scope**: Built-in EN–GU–HI phrasebook operates 100% offline with zero live API dependency.
4. **Android 15 Security Boundaries (Unchangeable Without Root/OEM Signature)**:
   - System/OPPO Privacy Safe passwords & security answers cannot be read by third-party apps or ADB.
   - Saved Wi-Fi passwords remain restricted to system `wifi` UID.
   - **Silent Two-Way Cellular / Bluetooth Downlink Capture (`CAPTURE_AUDIO_OUTPUT`)**: Android 15 restricts raw cellular downlink capture to system-signed OEM Dialers (`OPPO/ColorOS Dialer`). RoyalPixel 36 addresses this lawfully by (a) providing a visible Foreground Recording Service that continues recording mic audio even when the app closes, and (b) auto-scanning OPPO/device call recording folders into Call History for playback and sharing.
   - Private `/data/data/<pkg>` directories of other apps are sandboxed by Android SELinux.
