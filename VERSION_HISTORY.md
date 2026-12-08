# RoyalPixel 36 — Version History & Feature Matrix

Har ek update ke baad version number increment hota hai aur us version ke har ek feature ka complete record yahan maintain kiya jata hai.

---

## Current Mobile Release: `v2.5.0 (Build 33)` — Modern Zero-Duplicate UI, Strict Category Isolation & Password Save Removed
- **Application ID:** `com.doremi.doremi_flutter` (`version: 2.5.0+33`)
- **Platform:** Android (`compileSdk = 37`, verified on OPPO Reno 8T 5G / Android 15)

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **Modern Zero-Duplicate UI** | `OmniOsShell` | Removed repeated AppBar icons (`Theme Studio`, `Trash`, `Key`), duplicate Hero buttons, and duplicate Home/Files tiles so every tool lives cleanly in one place (`Home` for daily tools, `Files & Media` for files/media, `Schedule` for alarms/notes, `Settings` for appearance/recorder/logs). |
| **Strict Category Isolation** | `MainActivity.kt`, `MediaCameraScreen`, `FileDocReaderScreen` | Enforced strict extension + non-zero file size checks so Photos only shows real images, Audio only shows audio, Videos only shows videos, and PDF/ZIP/Docs modes open strictly filtered to their own format. |
| **Password Save Removed** | App-wide cleanup | Removed `AccountsVaultScreen`, `PasswordVaultScreen`, vault trash section, and vault voice route completely. |

---

### `v2.4.0 (Build 32)` — 7-Mode Media & Doc UI, Format-Wise Auto-Scan Hubs, Persistent Background Recorder, Call History Sharing & Upgraded Settings
- **Application ID:** `com.doremi.doremi_flutter` (`version: 2.4.0+32`)
- **Platform:** Android (`compileSdk = 37`, verified on OPPO Reno 8T 5G / Android 15)

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **7 UI View Formats & Format Separation** | `MultiModeItemsView`, `MediaViewModeBar`, `OmniOsShell` | Separated **Photos**, **Audio**, **Videos**, **PDFs Only**, **ZIP Archives**, **Office/TXT Docs**, and **Direct Folders** format-wise; added 7 switchable layouts across all screens (`2-Col Grid`, `3-Col Grid`, `4-Col Grid`, `Compact List`, `Detailed Cards`, `Date Timeline`, `By Folder`). |
| **Auto-Scan Media & Docs** | `MediaCameraScreen`, `FileDocReaderScreen` | Cached instant loads + automatic background silent re-scan on screen launch when permissions are granted (manual Rescan kept optional). Native sharing (`shareFile` via `FileProvider`) added across Photos, Audio, Videos, Docs, ZIP, Folders. |
| **Persistent Background Audio/Call Recorder** | `BackgroundRecorderService.kt`, `AndroidManifest.xml`, `MainActivity.kt` | Added official `FOREGROUND_SERVICE_MICROPHONE` service saving `.m4a` into `RoyalPixel36_Calls` with persistent notification (`Pause/Resume`, `Stop & Save`) so recording stays active even when the app closes. |
| **Call History Recordings Playback & Share** | `ContactsDialerScreen` | Auto-scans stored call recordings (RoyalPixel 36 + device/dialer Call Recordings folders), links them to contacts/calls, and provides inline `AudioPlayer` playback with seek slider + 1-tap Android `FileProvider` Share + Start/Stop Background Recording right inside History. |
| **Upgraded Settings Control Center** | `OmniOsShell._buildSystemTab()` | Redesigned Settings with category filter (`All`, `UI`, `Recorder`, `Perms`, `System`), inline horizontal 20-theme palette switcher, Corner Radius/Home Layout controls, Default 7-Mode View selector, Background Recorder card, Phone/Notification permissions audit, and Battery/Logs cards. |

---

### `v2.3.0 (Build 31)` — Direct File & Folder Explorer, Lossless 100x Image Viewer, Global UI & Widget Customizer + Quick-Fill Vault
- **Application ID:** `com.doremi.doremi_flutter` (`version: 2.3.0+31`)
- **Platform:** Android (`compileSdk = 37`, verified on OPPO Reno 8T 5G / Android 15)

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **Direct Folder Explorer** | `FolderExplorerScreen` (`folder_explorer_screen.dart`) | Direct phone storage browser (`/storage/emulated/0`) with quick-jump root chips (`Download`, `DCIM`, `Camera`, `Screenshots`, `Pictures`, `Documents`, `Movies`, `Music`, `WhatsApp`, `Telegram`), parent (`..`) navigation, search, hidden (`.*`) toggle, **Date ↑/↓**, **Name A-Z/Z-A**, **Size ↓**, **Format** sorting, `Folders Top` switch, Category filters, and dynamic exact extension chips (`.jpg`, `.png`, `.mp4`, `.pdf`, etc.). Opens Images, Videos, Docs/PDF/ZIP directly in-app. |
| **Lossless Image Viewer** | `ImageViewerScreen` (`image_viewer_screen.dart`) | Separate dedicated full-screen image previewer rendering full original resolution without `cacheWidth` downsampling. Includes pinch-to-zoom, `+`/`-` Zoom In/Out buttons, double-tap (4x/1x), logarithmic zoom slider up to **100x (`10,000%`)**, **HD Smooth vs Raw Pixel Sharpness** toggle, resolution & size HUD, copy path, and prev/next navigation. |
| **Media Hub Filtering** | `MediaCameraScreen` | Added **Date ↓ Newest / Date ↑ Oldest / Name** sorting and exact extension filters across **Photos**, **Audio**, and **Videos** tabs; tapping any photo opens `ImageViewerScreen`. Native `MainActivity.kt` scanners now attach `lastModified` epoch timestamps. |
| **Doc Reader Sorting** | `FileDocReaderScreen` | Added **Date ↓ Newest / Date ↑ Oldest / Name A→Z / Size ↓** sorting alongside format tabs (`All`, `PDF`, `DOC`, `PPT`, `ZIP`, `TXT/CSV`, `Other`) and image redirection to `ImageViewerScreen`. |
| **Global Widget UI & Home Widget Customizer** | `ThemeManager`, `AppTheme`, `ThemeStudioScreen`, `OmniOsShell`, `DoremiWidgetProvider` | Added global **Widget Corner Style** (`Sharp 6px`, `Rounded 14px`, `Pill 24px`) styling Cards, Inputs, Buttons, Chips, Dialogs & Dashboard tiles; **Home Dashboard Layout** (`2-Column Grid` vs `Compact List`); and **Android Home Screen Widget Style** (`Obsidian`, `Royal Gold`, `Cyber Pink`, `Ocean Cyan`, `Emerald`) with real-time `RemoteViews` updates via `setWidgetStyle`. |
| **Quick-Fill Accounts Vault** | `AccountsVaultScreen` | Removed old password-file scanner and ZIP cracker; added pre-saved Quick-Fill Phone & Email profiles (`vault_quick_phones`, `vault_quick_emails`) with 1-tap entry chips for App, Phone, Email, Username, Password, Security Q&A, and Category. |
| **Calendar Date Picker** | `GujaratiEnglishCalendarScreen` | Added AppBar `showDatePicker` jump-to-date selector synced with Google Calendar events & Gujarati Tithi view. |

---

## Previous Mobile Releases

### `v2.2.0 (Build 30)` — Auto Issue Queue & Auto-Dismiss SnackBars
- Added `IssueLogger`, `IssueQueueScreen`, and `./scripts/pre_build_scan.sh` pre-build Flutter analyzer + logcat issue scanner (`NEXT_VERSION_FIX_QUEUE.md`).
- Fixed floating `SnackBar` timer via `AppUi.showSnack` so notifications with action buttons auto-close reliably.

### `v2.1.0 (Build 29)` — In-App Brand/Icon Switcher & Cosmic Splash Screen
- Added `ThemeStudioScreen` App Name editor & 5 Android `<activity-alias>` launcher icon presets (`RoyalPixel 36`, `Royal Roy 36`, `Dream Pixel`, `RoyalDream OS`, `RoyPixel Pro`).
- Built animated `FuturisticSplashScreen` (`CustomPainter` orbiting particles + pulsing Nova Star).

### `v2.0.0 (Build 28)` — 20 Themes, Google Calendar Access, File Origin, Call History Archive & In-App Players
- Built `ThemeManager` & `AppTheme` with 20 dark color presets, font size slider (`85%–130%`), and 5 font families.
- Added `FileDetailsScreen` (origin detection, linked companion `.srt`/folder files, inline preview, "Go to File Folder Location").
- Added `ContactsDialerScreen` call history archival (`archived_call_logs_v1`) preserving deleted call records with Start/End time, Date, and Duration.
- Added Google Calendar interactive permission prompt and event/birthday loading per selected day.
- Removed server-dependent/non-working features so app runs 100% offline.

### `v1.0.0 (Build 24)` — OmniOS Mobile Foundation
- Unified 4-tab `OmniOsShell` (`Home`, `Files & Media`, `Schedule`, `System`), `TrashBinScreen`, Permissions Audit banner, `VideoPlayerScreen`, `MediaCameraScreen`, `FileDocReaderScreen`, and Android Home Widget.

---

# Legacy macOS Desktop Edition History (`Doremi AI`)

The section below preserves changelog notes from the earlier macOS desktop companion (`v3.x`).

## 📌 Legacy Archive: `v3.5.2` (Build: *High-Contrast Cyber-Glass UI Dashboard & Zero-Blend Visibility Engine*)
* **Release Date:** October 13, 2026
* **Status:** Active & Production Running

### 📋 Full Feature Manifest in `v3.5.2`:

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **High-Contrast Dashboard** | **Zero-Blend Cyber-Glass UI (NEW in v3.5.2)** | Purana problem jisme UI dashboard blank lagta tha kyunki sabhi dark elements background color ke sath mix ho gaye the, poori tarah solve kiya gaya: Window, main container (`#121629`), avatar card (`#181E34`), live HUD (`#161C32`), aur chat feed (`#101426`) ab alag-alag elevated layers par hain jisme vibrant glowing neon borders (`#3B82F6`, `#EC4899`, `#8B5CF6`) aur bright crisp text (`#FFFFFF`, `#FEF08A`, `#93C5FD`) hai! |
| **Live 3-Part Status Monitor HUD** | **Persistent Real-Time Step & Speech Tracker (NEW in v3.5.2)** | Dedicated HUD card add kiya gaya hai jisme 3 persistent rows hain: <br>1. **⚡ प्रोसेस (Live Process)**: Real-time system pipeline status (स्टैंडबाय / माइक सक्रिय / ट्रांसक्रिप्शन / ऐप निष्पादन) amber glow me dikhta hai.<br>2. **👤 आप बोले (Verbatim Speech)**: User jo bolta/type karta hai wo live blue card me render hota hai.<br>3. **🎀 डोरेमी (Spoken Reply)**: Doremi ka current spoken dialogue yellow-pink card me render hota hai. |
| **Zero-Clipped Chips Grid** | **2-Row Quick Suggestion Dock (NEW in v3.5.2)** | Quick chips dock ab ek structured 2-row grid hai jisse sabhi 6 chips (`▶️ YouTube`, `📑 1st टैब`, `📑 Last टैब`, `🖥️ स्क्रीन रीड`, `🌐 प्रोफाइल`, `🔋 बैटरी`) 100% visible rehte hain aur koi bhi button screen se overflow hokar hide nahi hota. |
| **Rich Initial Greeting** | **Populated On-Launch Welcome Card (NEW in v3.5.2)** | App launch hone par chat stream blank nahi rehti; ek rich purple welcome card render hota hai jisme assistant greeting aur quick voice suggestion examples pehle se display hote hain. |
| **Header Button Preservation** | **Anti-Squish Header Layout (NEW in v3.5.2)** | Header bar me buttons ko right-side fixed dimensions ke sath pack kiya gaya hai jisse `🪟 पेट मोड` button ka text kabhi squish hokar invisible na ho. |

---

## 📌 Previous Version: `v3.5.1` (Build: *Omni-Intent Reasoning, Full OS Control & Zero-Fail Super-Assistant Engine*)
* **Release Date:** October 12, 2026
* **Status:** Archived

### 📋 Full Feature Manifest in `v3.5.1`:

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **Zero-Fail Omni-Brain** | **Zero-Fail Super-Assistant Engine (NEW in v3.5.1)** | "Samajh nahi aaya" jaisi dead-end apologies ko completely khatam kiya gaya hai. User koi bhi sawal ya command de, Doremi turant math calculate karti hai, Wikipedia encyclopedia se summary leti hai, Mac app launch karti hai, ya proactive Google web assistance provide karti hai. |
| **Instant Encyclopedia** | **Live Wikipedia Knowledge REST API (NEW in v3.5.1)** | "Bharat kya hai", "Doraemon kaun hai", "Python kya hai" jaise general knowledge queries ke liye Wikipedia se clean, concise summaries bol kar sunati hai. |
| **Natural Math Solver** | **Safe Math & Percentage Engine (NEW in v3.5.1)** | "500 ka 20 percent", "25 into 40", "1200 / 4" jaise queries ko zero latency ke sath calculate karke bolti hai: *"मानव जी, इसका गणितीय उत्तर 100 है! 🧮✨"*. |
| **Live Real-Time Weather** | **Instant Live Weather without API Keys (NEW in v3.5.1)** | "Mausam kaisa hai", "Delhi me weather kaisa hai" ke liye live real-time conditions aur temperature (jaise: *"धूपदार +25°C"*) bol kar batati hai. |
| **Full macOS Hardware Controls** | **Dark Mode, Wi-Fi, System RAM/CPU & Sleep (NEW in v3.5.1)** | Voice commands se Dark Mode/Light Mode toggle, Wi-Fi connection check, CPU/RAM performance stats, Trash empty karna, aur Mac ko sleep mode me dalna effortlessly perform karti hai. |
| **Multi-Word Media Engine** | **Smart Song Extraction for YouTube (NEW in v3.5.1)** | "डोरेमोन थीम सोंग ईजी पियानो ट्यूटोरियल", "पहले सॉन्ग बजा कर दो", "दिलबर सॉन्ग" jaise complex voice phrases se noise hata kar seedhe 100% accurate YouTube results play karti hai, bina Nobita joke trigger kiye. |

---

## 📌 Previous Version: `v3.5.0` (Build: *Interactive AI Chat Studio & High-Precision Speech Engine*)
* **Release Date:** October 12, 2026
* **Status:** Archived

### 📋 Full Feature Manifest in `v3.5.0`:

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **Interactive Chat UI** | **Full AI Chat Studio Feed (NEW in v3.5.0)** | Ek real-time scrollable Chat stream jahan user ka har voice command ya typed message (`👤 मानव जी`) ek modern chat bubble me render hota hai. Sath me clear chat (`🗑️`) button provide kiya gaya hai. |
| **Real-Time Typed Actions** | **Intermediate Process Action Cards (NEW in v3.5.0)** | User ke command dene ke turant baad, Doremi jo jo action le rahi hai wo chat feed me type hokar live cards ke roop me dikhti hain (`⚡ [सिस्टम प्रोसेस]: Chrome टैब नेविगेशन / YouTube म्यूजिक प्ले / स्क्रीन विश्लेषण...`). |
| **Spoken Assistant Dialogue** | **Verbatim Audio & Dialogue Sync (NEW in v3.5.0)** | Jo text chat me Doremi ke reply bubble (`🎀 डोरेमी`) me send hota hai, wahi exact dialogue Doremi apni anime voice me speak karti hai. |
| **Speech Precision Engine** | **Zero-Hallucination Multilingual Listening (NEW in v3.5.0)** | Faster-Whisper tiny loop hallucinations (`"नमस्ते डोरेमी..."`, `"पाओ पाओ..."`) ko completely fix kiya gaya hai. Primary Google Speech Recognition (Hindi, Hinglish, Gujarati) priority aur smart VAD filter ke sath crystal-clear voice recognition activate ki gayi hai. |
| **Smart Media Search** | **Direct YouTube Song Search & Play (NEW in v3.5.0)** | User ke kehne par *"यूट्यूब में दिलबर सॉन्ग स्टार्ट करो"* ya *"डोरेमोन सॉन्ग बजाओ"*, Doremi YouTube search URL bana kar directly Google Chrome me play karwati hai! |
| **Quick Action Chips** | **1-Click Suggestion Dock (NEW in v3.5.0)** | `▶️ YouTube`, `📑 1st टैब`, `📑 Last टैब`, `🖥️ स्क्रीन रीड`, `🌐 प्रोफाइल` quick clickable pills ek click me command execute karne ke liye. |

---

## 📌 Previous Version: `v3.4.3` (Build: *Google Chrome Tab Navigator & Screen Analysis Engine*)
* **Release Date:** October 12, 2026
* **Status:** Archived

### 📋 Full Feature Manifest in `v3.4.3`:

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **Chrome Web Launch** | **Smart Chrome YouTube & Web App Launch (NEW in v3.4.3)** | User ke kehne par *"crome mai youtube open kar ke do"* ya kisi bhi web URL ko seedhe Google Chrome me open karta hai. Agar tab pehle se open hai to turant us tab pe switch karta hai, warna nayi tab me launch karta hai. |
| **Chrome Tab Navigation** | **Ordinal Tab Switching (1st, 2nd, 3rd, 4th, 10th, Last) (NEW in v3.4.3)** | User kisi bhi tab par jump kar sakta hai: <br>• *"crome mai pahele vali tab kholo"* (1st tab)<br>• *"crome mai dusari tab pe jao"* (2nd tab)<br>• *"3rd / 4th / 10th tab switch karo"*<br>• *"crome mai last vali tab open karo"* (Aakhri tab) |
| **Tab Title Search** | **Title-Based Tab Switching (NEW in v3.4.3)** | Chrome me kisi bhi tab ke title ya keyword bolne par us tab ko samne le aati hai (jaise: *"youtube vali tab open karo"*, *"github wali tab dikhao"*). |
| **Live Screen Analysis** | **Screen & Active Window Reader (NEW in v3.4.3)** | Screen par chal rahi applications aur active window ko inspect karke bolti hai: <br>• *"screen me jo bhi ho usko read ya analysis karke batao"*<br>• *"screen dekho kya khula hai"*<br>Frontmost application, uski active window ka title, aur background me chal rahi open apps ki live analysis provide karti hai! |
| **Universal App Focus** | **Universal Application & Window Focusing (NEW in v3.4.3)** | User ke instruction par macOS ki kisi bhi app window ko samne la sakti hai (jaise: *"Terminal saamne lao"*, *"Chrome focus karo"*). |

---

## 📌 Previous Version: `v3.4.2` (Build: *Google Chrome Profile Manager & Finder Integration*)
* **Release Date:** October 12, 2026
* **Status:** Archived

### 📋 Full Feature Manifest in `v3.4.2`:

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **Chrome Profile Switcher** | **Google Chrome Profile Manager (NEW in v3.4.2)** | Chrome me multiple profiles hone par profile name se direct profile open hoti hai! AppleScript ke zariye native Profiles menu se accurate profile (`Pure Pixel` / `Pure`, `doremi_`, `rama`, `Manav`, `Manav patel`) activate hoti hai aur 'Who's using Chrome?' picker screen bypass ho jati hai. |
| **Multilingual Profile Speech** | **Voice Commands for Profiles (NEW in v3.4.2)** | User ke kisi bhi tarah ke utterance ko samajhti hai: <br>• *"pure pixel profile open kar ke do"*<br>• *"pure pixel profile kholo"*<br>• *"chrome me pure pixel profile open karo"*<br>• *"प्योर पिक्सल प्रोफाइल खोलो"*<br>• *"પ્યોર પિક્સેલ પ્રોફાઇલ ઓપન કરો"*. |
| **macOS Finder Integration** | **Direct Finder Search & Launch (NEW in v3.4.2)** | User agar bolta hai *"फाइंडर में फाइंड करके दो"* ya *"फाइंडर खोलो"*, to Doremi seedhe macOS Finder ko bring-to-front karke activate karti hai! |

---

## 📌 Previous Version: `v3.4.1` (Build: *Live Process Monitor & Application Terminology Engine*)
* **Release Date:** October 12, 2026
* **Status:** Archived

### 📋 Full Feature Manifest in `v3.4.1`:

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **Real-Time UI Transparency** | **Live 3-Part Interaction Monitor (NEW in v3.4.1)** | UI Dashboard me ab 3 alag-alag, clear sections hain: <br>1. **👤 मानव जी (User Speech)**: User jo bolta hai ya type karta hai wo exact verbatim yahan show hota hai.<br>2. **⚡ सिस्टम प्रोसेस (Real-Time Process)**: System real time me kya kar raha hai (माइक सक्रिय ➔ विश्लेषण ➔ एप्लीकेशन लॉन्च/सिस्टम एक्शन ➔ उत्तर जनरेशन ➔ स्टैंडबाय) step-by-step display hota hai.<br>3. **🎀 डोरेमी (Reply)**: Doremi ka voice audio response yahan anime dialogue bubble me show hota hai. |
| **Terminology Engine** | **Strict "Application" (No "Gadget") Rule (NEW in v3.4.1)** | User ke instruction par "गैजेट" (gadget) aur "सीक्रेट टूल" (secret tool) sabhi jagah se remove karke strictly **"एप्लीकेशन" / "ऐप" (Application)** kar diya gaya hai across Hindi, Gujarati, aur English responses! |
| **UI Action Dock** | **🚀 एप्लीकेशन Launcher Button (NEW in v3.4.1)** | Action dock button ab `🚀 एप्लीकेशन` hai jisse click karne par 22nd-century application launcher fanfare bajta hai aur *"22वीं सदी की नई एप्लीकेशन हाज़िर है, मानव जी! 🚀✨"* bolti hai. |
| **Direct App Recognition** | **Standalone YouTube & App Detection (NEW in v3.4.1)** | User agar bina 'खोलो' bole sirf "युटुब", "यूट्यूब", "youtube", "क्रोम", "safari", ya kisi bhi application ka naam bolta hai, to Doremi seedhe us application/website ko open karti hai! |

---

## 📌 Previous Version: `v3.4.0` (Build: *Doremi AI Studio Settings & Custom Commands Control Center*)
* **Release Date:** October 12, 2026
* **Status:** Archived

| Category | Feature Name | Description & Behavior |
| :--- | :--- | :--- |
| **Mac Control Center App** | **Master Settings Studio (NEW in v3.4.0)** | macOS Ventura/Sonoma-styled control panel app! Frosted glass sidebar navigation, commands manager, voice studio, language switcher, appearance, microphone tuning, Mac system tools, aur live previews. |
| **Custom Commands Engine** | **Dynamic Command & Shortcuts Manager (NEW in v3.4.0)** | User seedhe UI se naye voice shortcuts add kar sakta hai, unki action chun sakta hai (`Speak response`, `Open Mac App`, `Open Web URL`, `Run Shell Script`), unhe enable/disable kar sakta hai, ya delete kar sakta hai! |
| **Voice & Acoustic Studio** | **Live Multi-Voice & SFX Tuning Studio** | 5 Anime Presets (Doremi 426Hz, Sweet, Doraemon, Dekisugi, Nobita Mom) ke sath real-time pitch slider (`-30Hz` to `+50Hz`), speech rate slider (`130` to `240` wpm), volume, aur anime Foley SFX slider! Sath hi "Test Voice" button. |
| **Native macOS App Bundle** | **Double-Clickable `Doremi AI.app`** | Native macOS `.app` bundle banaya gaya hai jisme high-res `AppIcon.icns`, `Info.plist` aur executable script hai. User desktop ya Finder se seedhe double-click karke launch kar sakta hai! |
| **Quick Access in UI** | **Direct `⚙️` Settings Button** | Doremi ke UI Dashboard aur Pet Dock dono jagah `⚙️` button add kiya gaya hai jisse user 1 click me ya voice se ("सेटिंग्स खोलो") control panel khol sakta hai. |
| **Complete UI Interface** | **Master UI Dashboard** | App launch hone par poora rich UI interface khulta hai: Header, live status indicator, 3-language selector, high-res Dorami avatar, live chat speech bubble, action feature dock, aur text command input bar! |
| **Instant Pet Mode Switch** | **Dual-Mode UI <-> Desktop Pet Toggle** | Ek click me poora Dashboard UI aur 100% transparent floating Shimeji Desktop Pet ke beech switch ho jata hai! Shimeji mode me wo wallpaper par float karti hai aur screen edges se peep karti hai. |
| **Sensitive Listening** | **Microphone Sensitivity & Dual-Engine STT** | Listening issue ko poori tarah solve kiya gaya: 1. Energy threshold `220` par calibrate kiya gaya (halka/normal bolne par bhi turant pakadti hai), 2. Pre-VAD filter drop hataya gaya, 3. Seamless Google Speech fallback jisse ek bhi shabd miss na ho! |
| **Live Listening Feedback** | **Microsecond-by-Microsecond Status Indicator** | Screen par saaf dikhta hai ki kab Doremi sun rahi hai (`● 🎧 सुन रही हूँ... बोलिए!` - glowing red), kab samajh rahi hai (`● ⚡ आवाज़ पहचानी जा रही है...` - amber), kab bol rahi hai (`● 🔊 बोल रही हूँ...` - purple), aur kab ready hai (`● 🟢 तैयार` - green)! |
| **Text Command Bar** | **Type-to-Command Bar in UI** | UI me text input bar add kiya gaya hai jisse user voice ke alawa kisi bhi samay Hindi/English/Gujarati me command type karke Enter daba kar execute kar sakta hai! |
| **Audio Balancing** | **Anti-Spike Sound Normalization** | Sound ke shuru me tez hone aur thodi der baad kam hone ki dikkat ko poori tarah solve kiya gaya: Background SFX volume `0.18` par calibrate hai aur speech consistent `1.0` gain par chalta hai. |
| **Tech Assistant Gadget** | **22nd-Century Secret Tool Dialogue** | Gadget reveal dialogue: *"22वीं सदी का नया सीक्रेट टूल हाज़िर है, मानव जी! 💡✨"*. |
| **High-Tech Chime** | **Ascending Sci-Fi Crystal Chime** | Purane cartoon fanfare ki jagah 4-harmonic ascending high-tech crystal chime (`880Hz` ➔ `1174Hz` ➔ `1760Hz` ➔ `2637Hz`) synthesize karke set kiya gaya hai. |
| **Dock Button Speech** | **Interactive 🎒 Dock Speech Trigger** | Dock me 🎒 button click karne par avatar gadget nikaalti hai, high-tech chime bajta hai, aur speech bubble update hone ke sath wo aawaz me dialogue bolti hai! |
| **Clean Speech TTS** | **Strict Zero-Emoji Speech Engine** | TTS synthesis me emojis ko bolna poori tarah band kar diya gaya hai (`clean_speech_text`). Emoji ke names (jaise "sparkles", "ribbon", "backpack") audio me bolne ke bajay sirf visual speech bubble me dikhte hain! Text clean aur natural human voice me speak hota hai. |
| **Emotion Reaction SFX** | **Chronological Anime Foley Sound Effects** | Emojis aur bhavnaon ko real anime reaction sounds me convert kiya gaya hai (`detect_emotion_sfx`): `✨`/`🎀` par sparkle chime (`tink`), `🫣`/`😜` par playful giggle pop (`pop`), `👏`/`🎉` par applause (`clap`), `🎒`/`🪄` par 22nd-century chime (`gadget`), `🚨` par alert fanfare (`hero`), `💡` par lightbulb chime (`ping`), `❤️` par sweet affection (`purr`). |
| **Emotion Pose Reactions** | **Live Pose Reaction to Text Sentiment** | Response me emojis aane par avatar real-time me apne poses badalti hai (`clapping` pose for `👏`, `gadget` pose for `🎒`, `peeker` glide for `🫣`, `walking` for `🚶`). |
| **True Transparency** | **100% Native macOS Window Transparency** | Window container ka background poori tarah transparent kar diya gaya hai (`systemTransparent`). Zero black box, zero dark rectangle borders. Doremi seedhe aapke desktop wallpaper aur apps par stand karti hai! |
| **Clean PNG Assets** | **Background-Removed Character Poses** | Sabhi poses (`idle`, `speaking`, `walking`, `clapping`, `gadget`) ko flood-fill contour analysis aur Gaussian alpha smoothing ke sath transparent PNGs me convert kar diya gaya hai. |
| **Screen-Edge Peeker** | **Naughty Screen-Edge Peeker Mode** | "Chhori Chhori Chupke Chupke" mode! Screen ke 4 edges (Left bezel, Right bezel, Top menu bar ceiling, Bottom dock) se cubic ease-in-out gliding ke sath chupp kar jhankti hai aur Manav ko naughty girl ki tarah dekhti hai (`👀✨`, `🫣`). |
| **On-Demand Turn Taking** | **Strict "Jab Puchu Tabhi Answer" Rule** | Unsolicited audio chatter (har 70s par bolna) band kar diya gaya hai. Doremi sirf tabhi bolti hai jab Manav usse kuch poochta ya bolta hai! Idle time me wo silent peeking karti hai bina koi shor machaye. |
| **Single-Instance Daemon** | **Strict Single Companion Enforcement** | Duplicate instances prevent karne ke liye automatic PID daemon lock lagaya gaya hai. Ek samay par screen par strictly SIRF EK HI companion widget rahega. |
| **Always-On-Top Persistence** | **Persistent Topmost Level** | Kisi bhi full screen app ya active window ke upar hamesha floating visible rehti hai. |
| **Priority Bug Auditor** | **Priority-Wise Single-Bug Interactive Review** | Jab user poochta hai "koi ek bug batao", to Doremi priority ke order me (CRITICAL ➔ HIGH ➔ MEDIUM ➔ LOW) **sirf ek bug aur uska solution** batati hai, aur har ek ke baad pehle poochti hai: *"क्या मैं अगला बग बताऊँ? (हाँ / अगला बोलिए)"*! User ke "haan" kehne par hi agla bug khulta hai! |
| **Acoustic Model** | **YouTube Episode Voice Analysis & 426Hz Doremi Anime Model** | Reference video `https://youtu.be/n3cwIYbjgiI` ke acoustic profile par based Doremi ka voice exact **426.2 Hz (soprano anime sister register)** par calibrate kiya gaya (`pitch=+38Hz`, `rate=+14%`). |
| **Multi-Voice Studio** | **Multi-Voice Character Preset Switcher** | 5 character presets: **1. Doremi Anime (426Hz)**, **2. Doremi Sweet**, **3. Doraemon (268Hz)**, **4. Dekisugi (252Hz)**, aur **5. Nobita's Mom (280Hz)**. |
| **Language Lock** | **Strict Single-Language Enforcement (Default: Hindi)** | Default language strictly Hindi set hai. Single language lock rule ke tahat ek samay par sirf ek hi language me bina script flipping ke bolti hai. |
| **Pure Offline STT** | **100% Offline Speech Recognition** | Local `faster-whisper-tiny` model Apple Silicon Neural Engine par `local_files_only=True` ke sath chalta hai. Zero internet dependency. |

---

## ⏳ Version Evolution History

### `v3.1.0` — *Doremi Emotional Reaction & Real Anime Expression Engine* (CURRENT)
- **Strict Zero-Emoji Speech Engine:** Integrated Unicode category filters into speech synthesis. Emojis are completely stripped from audio, ensuring zero awkward reading of emoji descriptions.
- **Chronological Emotion-to-SFX Engine:** Maps emojis to authentic anime reaction sounds (`tink`, `pop`, `clap`, `gadget`, `hero`, `ping`, `purr`, `glass`). Sounds play synchronously at speech start via macOS CoreAudio volume scaling (`0.7`).
- **Real-Time Pose Reactions:** Avatar poses switch automatically to match response sentiment (`clapping`, `gadget presentation`, `peeker glide`, `walking`).
- **Complete Audio Cache Reset:** Purged legacy cache containing emoji artifacts for clean, organic sound generation.

### `v3.0.0` — *Doremi Screen-Edge Peeking & True Transparent Pet Engine*
- **100% True Native macOS Transparency:** Implemented `systemTransparent` and removed dark container frames.
- **Background-Removed Transparent PNGs:** Converted all character images to clean transparent PNGs.
- **Naughty Screen-Edge Peeker ("Chhori Chhori Chupke Chupke"):** Added 4-edge peeking gliding engine (left, right, top, bottom) with `🫣` toggle button and voice trigger.
- **Strict Turn-Taking ("Jab Puchu Tabhi Answer"):** Eliminated unsolicited voice chatter during idle; Doremi only answers on-demand.
- **Priority-Wise Single-Bug Pagination:** When asked "koi ek bug batao", reports strictly by priority (HIGH ➔ MEDIUM ➔ LOW), explains solution, and asks *"क्या मैं अगला बग बताऊँ?"* before continuing.
- **Single-Instance Enforcement:** Automatic PID process tracking terminates duplicate companion instances.
- **Always-on-Top Loop:** Persistent topmost level over all apps and full screen spaces.

### `v2.9.0` — *Doremi Multi-Voice Studio & YouTube Episode Acoustic Model*
- **YouTube Episode Audio Analysis:** Extracted and analyzed audio from `https://youtu.be/n3cwIYbjgiI` across all 4 characters (Doremi: 426.2 Hz, Doraemon: 267.8 Hz, Dekisugi: 252.0 Hz, Nobita's Mom: 279.7 Hz).
- **426Hz Doremi Anime Voice Model:** Calibrated primary anime voice directly to the video's measured 426Hz soprano register using neural frequency shifts.
- **Multi-Voice Studio:** Added 5 character voice presets with on-the-fly switching via voice commands or dock button (`🎭`).
- **Cache Isolation:** Added preset-aware deterministic MD5 hashing for cached audio files.

### `v2.8.0` — *Doremi Unified Female Companion Engine*
- **Unified Doremi Female Persona:** Character identity officially solidified as **Doremi AI** (Female Anime Companion) across all UI titles, docks, speech models, audio prompts, and documentation.
- **Female Grammatical Alignment:** Ensured 100% consistent female first-person expressions across Hindi ("सुन रही हूँ", "तैयार हूँ", "करूँगी") and Gujarati ("સાંભળી રહી છું", "હાજર છું").
- **Full Compatibility Aliases:** Created module aliases (`DoremiDesktopCompanion`, `doremi_voice`, `DoremiVoiceEngine`) for complete architectural consistency.

### `v2.7.0` — *Dorami Autonomous Continuous Voice & Turn-Taking Engine*
- Continuous Hands-Free Listening Loop: Automatically listens whenever user speaks.
- Natural Conversational Turn-Taking (1.0s silence detection).
- Self-voice muting and echo cancellation while speaking.

### `v2.6.0` — *Dorami 100% Pure Offline & Autonomous Single-Language Engine*
- Completely eliminated Google Speech API fallback.
- Pre-cached 27 essential audio clips for 0ms instant playback.
- Mac-native female anime fallback voice (`Lekha` & `Samantha`).
- Fixed dock widget & brain state synchronization.
- **Eliminated Google Speech Completely:** Completely removed any fallback or connection to `recognize_google`. Speech recognition runs 100% offline via local Apple Silicon `faster-whisper`.
- **Pre-cached 27 Essential Audio Clips:** Key responses, greetings, goodbyes, and animations play instantly (0ms) from local disk without needing internet or cloud synthesis.
- **Mac-Native Female Anime Fallback:** Dynamic offline TTS uses native female voice `Lekha` (tuned at 200 wpm) for Hindi/Gujarati and `Samantha` for English.
- **Strict Single-Language Enforcement:** Fixed dock widget and brain synchronization bug where clicking the language button didn't update brain state.
- **Accurate Self-Diagnostics:** Diagnostic engine updated to report offline Whisper STT as active strength rather than warning about missing internet.

### `v2.5.0` — *Dorami Pure Offline & Single-Language Engine*
- Local speech recognition with `faster-whisper` introduced.
- Initial single-language lock rules.

### `v2.4.0` — *Dorami Original Voice Synthesis*
- Complete acoustic analysis of Dorami's anime voice documented in `DORAMI_VOICE_ANALYSIS.md`.
- Implemented `src/dorami_voice.py` featuring neural synthesis with `+28Hz` pitch elevation and `+12%` rate boost.
- Replaced monotone robot TTS with natural, human-like, cheerful cartoon sister voice.
- Implemented deterministic audio cache (`cache/audio/`) for 0ms instant playback.

### `v2.3.0` — *Dorami Conversational Language Router*
- Default language set to Hindi / Hinglish.
- Interactive multi-turn language switching: "change bhasha" triggers 3 options (Gujarati, Hindi, English).
- Dynamic synchronization of active language across companion widget dock buttons and brain state.

### `v2.2.0` — *Dorami Self-Aware Companion*
- Added `src/diagnostics.py` for automated health, limitation, and bug auditing.
- Dorami can talk about her own limitations candidly and give actionable ideas/solutions to solve them.
- Updated version display badges across all UI components.

### `v2.1.0` — *Dorami Magic Companion*
- Full-body animated Dorami character with 5 interactive poses.
- 4D belly pocket gadget reveal animation with Doraemon fanfare sound (`gadget_reveal.wav`).
- Desktop walking movement with pitter-patter footstep sounds (`walk_step.wav`).
- Clapping & applause animation with sound effect (`clap.wav`).
- Spontaneous idle companion conversations (70s idle chatter).
- Caring emotional follow-up questions for Gujarati/Hindi companionship.

### `v2.0.0` — *Dorami Quick Trackball & Lip-Sync*
- Circular floating desktop trackball orb with Dorami head avatar and live lip-sync animation.

### `v1.5.0` — *Multilingual & Dashboard Widget*
- Gujarati (`gu-IN`) aur Hindi (`hi-IN`) voice recognition aur TTS support.
- Modern dark-mode draggable dashboard widget (`customtkinter`).

### `v1.0.0` — *macOS Siri-like Core Engine*
- Initial Python core architecture, app management, autostart on boot daemon.
