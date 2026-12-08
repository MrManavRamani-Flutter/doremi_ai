# RoyalPixel 36 — Offline-First Android Super-Companion & Utility OS

> **Active Version:** `v2.4.0 (Build 32)` (`2.4.0+32`)  
> **Application ID:** `com.doremi.doremi_flutter`  
> **Platform:** Android 8.0 – Android 15 (Tested on OPPO Reno 8T 5G / ColorOS 15)  
> **Architecture:** 100% Offline-First Flutter + Native Android Kotlin MethodChannels & Foreground Service (`No External Servers`)

---

## Core Feature Modules

### 1. Format-Wise Separation + 7 UI View Formats + Auto-Scan (`MediaCameraScreen`, `FileDocReaderScreen`, `FolderExplorerScreen`, `MultiModeItemsView`)
- **Format-Wise Hubs**: Separated sections in **Files & Media** tab for **All Files & Folders**, **Photos (`JPG/PNG/WEBP/HEIC`)**, **Audio & Call Recordings (`MP3/M4A/WAV`)**, **Videos (`MP4/MKV/MOV`)**, **PDFs Only**, **ZIP Archives**, and **Office & Text Docs (`DOCX/PPTX/TXT/APK`)**.
- **7 Switchable UI View Formats**: Switch anytime across Photos, Audio, Videos, PDFs, ZIPs, Docs, and Folders between:
  1. `2-Col Grid` (Large visual tiles)
  2. `3-Col Grid` (Balanced gallery grid)
  3. `4-Col Grid` (High-density grid)
  4. `Compact List` (Dense fast-scroll rows)
  5. `Detailed Cards` (Full metadata, size, date, parent folder, inline Share & Details)
  6. `Date Timeline` (Grouped under Today / Yesterday / Date headers)
  7. `By Folder` (Grouped by parent directory)
- **Zero-Effort Background Auto-Scan**: Media & Doc screens load cached lists immediately on open and silently sync new files in background when permitted, keeping manual Rescan optional.

### 2. Persistent Background Audio/Call Recorder + History Playback & Share (`BackgroundRecorderService`, `ContactsDialerScreen`)
- **Background Foreground Service**: Official Android `FOREGROUND_SERVICE_MICROPHONE` (`BackgroundRecorderService.kt`) with persistent notification (`Pause/Resume` & `Stop & Save`) continues recording even after the app UI is closed/swiped away.
- **Call History + Stored Recordings Hub**: Automatically scans RoyalPixel 36 recordings (`RoyalPixel36_Calls`) and device/dialer call recording folders (`Music/Recordings/Call Recordings`, `Recordings/Call Recordings`, etc.), matches them to contacts & call timestamps, and lets you **View**, **Play / Pause with Seek Bar**, and **Share** (`FileProvider`) directly inside Call History and Contact Timelines.

### 3. Direct File & Folder Explorer (`FolderExplorerScreen`)
- **Direct Storage Browsing**: Browse `/storage/emulated/0` and any subfolder directly from the Home Dashboard (`Files & Folders`) or `Files & Media` tab with 1-tap quick root chips (`Root`, `Download`, `DCIM`, `Camera`, `Screenshots`, `Pictures`, `Documents`, `Movies`, `Music`, `WhatsApp`, `Telegram`).
- **Sorting Engine**: Sort by **Date ↓ (Newest First)**, **Date ↑ (Oldest First)**, **Name (A→Z / Z→A)**, **Size ↓**, or **Format (Ext)**, with a **Folders Top** toggle and real-time search box.
- **Format Filtering**: Filter by category (`All`, `Folders`, `Images`, `Videos`, `Audio`, `Docs`, `ZIP/APK`) AND by dynamic exact file extension (`.jpg`, `.png`, `.pdf`, `.mp4`, etc.).
- **Hidden Items Toggle**: Show or hide dot-prefixed hidden files/folders (`.*`).
- **In-App Opening**: Directly opens Images in `ImageViewerScreen`, Videos in `VideoPlayerScreen`, Docs/PDF/ZIP in `FileDocReaderScreen`, and Audio/Other/Metadata in `FileDetailsScreen`.

### 2. Dedicated Ultra-Zoom Lossless Image Viewer (`ImageViewerScreen`)
- **Zero Clarity Loss**: Loads original full-resolution bitmaps (`Image.file` without downsampling) with `FilterQuality.high` HD mode and 1-tap **Raw Pixel Crisp (`FilterQuality.none`)** mode.
- **Extreme Zoom (`0.25x` to `100x` / `10,000%`)**: Pinch-to-zoom, double-tap (4x / 1x focal toggle), dedicated **Zoom In (`+`)** & **Zoom Out (`-`)** buttons, logarithmic zoom slider, and **1:1 Reset**.
- **Metadata HUD & Gallery Navigation**: Displays exact pixel resolution (`W × H px`), file size, live zoom %, previous/next image buttons, copy path, and 1-tap jump to `FileDetailsScreen`.

### 3. Photos, Audio & Video Hub (`MediaCameraScreen`)
- **All-Device & Hidden Photo Scanner**: Scans `MediaStore` + storage directories (including hidden/nomedia folders) with **Date ↓ / Date ↑ / Name** sorting and exact format filters (`JPG`, `PNG`, `WEBP`, `HEIC`, `Hidden`).
- **Audio & Video Players**: Built-in multi-format music player (`audioplayers`) and native Pro Video Player (`video_player`) with Date ↑/↓ sorting and format filters.

### 4. Built-in Document, PDF, Office & ZIP Reader (`FileDocReaderScreen`)
- In-app PDF page renderer (`PdfRenderer`), DOCX/PPTX XML text extraction, ZIP preview & extraction, TXT/CSV/JSON/MD/XML/SRT viewer with Base64/Hex decoder.
- **Format Tabs & Date Sorting**: Format tabs (`All`, `PDF`, `DOC`, `PPT`, `ZIP`, `TXT/CSV`, `Other`) combined with **Date ↓ Newest**, **Date ↑ Oldest**, **Name A→Z**, and **Size ↓** sorting.

### 5. Brand, Icon, Widget & 20-Theme Studio (`ThemeStudioScreen`)
- **20 Curated Dark Themes** + animated theme transitions.
- **Typography**: Font Size slider (`85% – 130%`) and 5 Font Families (`System`, `sans-serif`, `serif`, `monospace`, `sans-serif-condensed`).
- **All-Widgets UI Customizer**: Switch global corner radius (`Sharp 6px`, `Rounded 14px`, `Pill 24px`) across Cards, Inputs, Buttons, Chips, Dialogs, and Home Dashboard Layout (`2-Column Grid` vs `Compact List`).
- **App Title & Phone Drawer Launcher Switcher**: Change app title and switch between 5 Android launcher icon presets (`.AliasRoyalPixel`, `.AliasRoyalRoy`, `.AliasDreamPixel`, `.AliasRoyalDream`, `.AliasRoyPro`).
- **Android Home Screen Widget Style (`DoremiWidgetProvider`)**: Customize desktop widget theme (`Obsidian`, `Royal Gold`, `Cyber Pink`, `Ocean Cyan`, `Emerald`) with live refresh, Speak, Battery, Check, and Stop actions.

### 6. Quick-Fill Accounts Vault (`AccountsVaultScreen`)
- Pre-save **My Phone Numbers** and **My Emails** for 1-tap quick-fill chips when saving App Credentials (`App`, `Username`, `Password`, `Phone`, `Email`, `Security Q&A`, `Category`).
- Search, category filtering, copy helpers, and soft-delete Trash recovery.

### 7. Gujarati–English Calendar (`GujaratiEnglishCalendarScreen`)
- Integrated **Date Picker (`showDatePicker`)** to jump straight to any year/month/day.
- Gujarati Vikram Samvat month & Tithi calculation + Google Calendar events & Birthdays synced via Android `CalendarContract` per selected date with interactive permission dialog.

### 8. Additional Offline Utilities & Diagnostics
- **Contacts & Call History (`ContactsDialerScreen`)**: Archives synced call logs (`archived_call_logs_v1`) so call history remains viewable even after deletion in the default dialer, with Start Time, End Time, Date, and Duration.
- **File Details (`FileDetailsScreen`)**: Origin/source detection, companion/subtitle linking (`.srt`), inline preview, and "Go to File Folder Location".
- **Unified Trash Bin (`TrashBinScreen`)**: Restore or permanently delete Alarms, Notes, Vault Accounts, Photos, Audio, and Videos.
- **Self-Audit & Issue Queue (`IssueLogger`, `IssueQueueScreen`, `./scripts/pre_build_scan.sh`)**: Captures Flutter/Kotlin analyzer & runtime issues into an on-device and repo queue before every release.
- **Additional Screens**: Futuristic Cosmic Splash Screen, Wi-Fi & Bluetooth Manager, Scientific Calculator, Clock & Timer, Offline EN–GU–HI Phrasebook Translator, Cleaner & Security Scanner, App Activity Logs, and Quick Alert SOS.

---

## Documentation Index
- [VERSION_HISTORY.md](VERSION_HISTORY.md) — Release-by-release changelog & feature manifest
- [A_TO_Z_AUDIT_REPORT.md](A_TO_Z_AUDIT_REPORT.md) — Static & functional architecture audit
- [KNOWN_ISSUES_AND_GUIDE.md](KNOWN_ISSUES_AND_GUIDE.md) — Resolved bugs & Android 15 OS boundaries
- [NEXT_VERSION_FIX_QUEUE.md](NEXT_VERSION_FIX_QUEUE.md) — Pre-build static analyzer & device logcat report
- [doremi_flutter/README.md](doremi_flutter/README.md) — Flutter module structure & build instructions
