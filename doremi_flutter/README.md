# RoyalPixel 36 (`doremi_flutter`)

Offline-first Android personal utility, direct file/folder explorer, ultra-zoom lossless media suite, accounts vault, theme studio, and voice companion.

- **Current Version:** `2.5.0+33`
- **Package ID:** `com.doremi.doremi_flutter`

## Key Directories
- `lib/screens/omni_os_shell.dart` — Main 4-tab shell (`Home`, `Files & Media`, `Schedule`, `Settings`)
- `lib/widgets/media_view_modes.dart` — Shared **7 UI View Formats** (`Grid 2/3/4`, `Compact List`, `Detailed Cards`, `Date Timeline`, `By Folder`)
- `lib/screens/tools/contacts_dialer_screen.dart` — Dialer, Contacts & Call History with stored call recordings playback/share & background recorder controls
- `android/app/src/main/kotlin/com/doremi/doremi_flutter/BackgroundRecorderService.kt` — Persistent Foreground Microphone Recording Service
- `lib/screens/tools/folder_explorer_screen.dart` — Direct device storage explorer (Date ↑/↓, Name, Size, Category & Exact Format filters, Hidden items toggle)
- `lib/screens/tools/image_viewer_screen.dart` — Dedicated full-resolution lossless Image Viewer (`0.25x – 100x` zoom, HD vs Raw Pixel toggle)
- `lib/screens/tools/media_camera_screen.dart` — Photos, Audio, & Videos scanner and players with Date ↑/↓ and Format filters
- `lib/screens/tools/file_doc_reader_screen.dart` — PDF, DOCX, PPTX, ZIP, TXT/CSV/JSON reader with Date ↑/↓ and Format tabs
- `lib/screens/tools/file_details_screen.dart` — File origin detection, metadata, companion links, and location opener
- `lib/screens/tools/accounts_vault_screen.dart` — Saved App Vault with Quick-Fill Phone & Email profiles
- `lib/screens/tools/calendar_screen.dart` — Gujarati–English Calendar with `showDatePicker` & Google Calendar sync
- `lib/screens/tools/theme_studio_screen.dart` — 20 Themes, Fonts, Global Widget Radius/Layout, Launcher Icon & Home Widget Customizer
- `android/app/src/main/kotlin/com/doremi/doremi_flutter/` — Native Android MethodChannels (`MainActivity.kt`, `DoremiWidgetProvider.kt`)

## Build & Verify
```bash
cd doremi_flutter
flutter analyze lib/ test/
flutter build apk --release
```
