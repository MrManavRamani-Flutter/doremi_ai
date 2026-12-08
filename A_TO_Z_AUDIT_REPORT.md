# RoyalPixel 36 (`v2.3.0+31`) — Complete A-to-Z App & System Audit Report

## 1. Release Scope
- **App Name**: `RoyalPixel 36` (`com.doremi.doremi_flutter`)
- **Version**: `v2.3.0 (Build 31)`

## 2. Static & Code Architecture Audit (`v2.3.0+31`)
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
   - Silent two-way cellular/Bluetooth call recording is blocked by Android 15 (`CAPTURE_AUDIO_OUTPUT`).
   - Private `/data/data/<pkg>` directories of other apps are sandboxed by Android SELinux.
