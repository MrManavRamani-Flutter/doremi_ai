# ✨ Doremi AI — Full-Body Animated Female Companion (Desktop Pet / Shimeji)
> **Active Version:** `v3.2.1` (*Doremi Balanced Audio & Normalized Sound FX Engine*)  
> **Platform:** macOS (Apple Silicon M1/M2/M3/M4 & Intel)  
> **Character Identity:** Female Anime Desktop Companion  
> **Author & User:** Manav Ramani  

Doremi AI ek **100% Offline-First, Self-Aware Full-Body Female Desktop Companion (Shimeji)** hai jo Doraemon anime universe ki **Doremi** character ke roop me aapke Mac screen par live rehti hai! `v3.2.1` me **Audio Level Balancing & Anti-Spike Normalization Engine** add kiya gaya hai: audio ke shuru me tez volume hokar baad me kam hone ki dikkat ko poori tarah fix kar diya gaya hai, jisse aawaz aur background SFX ek smooth, natural aur balanced level par chalte hain!

---

## 💡 1. 22nd-Century Tech Assistant & Secret Tool Engine (NEW in v3.2.0)

Aapke request ke mutabiq, gadget presentation ko **22वीं सदी का नया सीक्रेट टूल** persona me convert kiya gaya hai:
* **नया डायलॉग:** *"22वीं सदी का नया सीक्रेट टूल हाज़िर है, मानव जी! 💡✨"*
* **ऐप लॉन्च डायलॉग:** *"22वीं सदी का नया सीक्रेट टूल {target} हाज़िर है, मानव जी! 💡✨"*
* **हाई-टेक साउंड:** 4-हार्मोनिक क्रिस्टल चाइम (`880Hz` ➔ `2637Hz`) जो आवाज़ के साथ बजता है।
* **इंटरएक्टिव डॉक:** डॉक में **🎒** बटन दबाते ही डोरेमी तुरंत सीक्रेट टूल पोज़ लेती है और लाइव डायलॉग बोलती है!

---

## 🎀 2. Emoji-to-Emotion Reaction & Real Anime Foley Sound System (NEW in v3.1.0)

Aapke request ke mutabiq, text me emojis hone par unhe robot ki tarah bolne ke bajay asli emotion aur reaction sound effects me badal diya gaya hai:

```
[Raw Text Bubble] ➔ "नमस्ते मानव जी! 🎀✨ डोरेमी हाज़िर है! 🫣"
                                │
        ┌───────────────────────┴────────────────────────┐
        ▼                                                ▼
[Visual Display Bubble]                         [Audio & Reaction Pipeline]
"नमस्ते मानव जी! 🎀✨ डोरेमी हाज़िर है! 🫣"         1. Emotion Detection: '✨' ➔ ✨ Tink Sparkle Chime!
(Emojis visual bubble me dikhenge)              2. Zero-Emoji Filter: Strips '🎀', '✨', '🫣' completely!
                                                3. Pure Speech: "नमस्ते मानव जी! डोरेमी हाज़िर है!"
                                                4. Foley Playback: afplay -v 0.7 Tink.aiff + afplay voice
                                                5. Pose Reaction: Mouth Lip-Sync + Wink Smile
```

### 🎵 Emoji-to-Sound & Pose Mapping Catalog:

| Emojis & Triggers | Emotion / Mood | Anime Reaction Sound (SFX) | Avatar Pose / Action |
| :--- | :--- | :--- | :--- |
| `✨`, `🎀`, `🌸`, `🌟` | Sweet Welcome / Magical Sparkle | 🎶 `Tink.aiff` (Delicate Japanese Chime) | Smiling Lip-Sync Speaking |
| `🫣`, `👀`, `🤭`, `😜` | Naughty Peeker / Playful Giggling | 🫧 `Pop.aiff` (Cute Anime Bubble Pop) | Naughty Screen-Edge Peeker |
| `👏`, `🎉`, ताली, बहुत बढ़िया | Celebration / Cheers / Praise | 👏 `clap.wav` (Cheering Audience Applause) | Dynamic Clapping Pose (`clapping`) |
| `🎒`, `🪄`, गैजेट, 4D जेब | 4D Pocket Gadget Automation | 🎺 `gadget_reveal.wav` (Magical Fanfare) | High-Lift Gadget Presentation (`gadget`) |
| `🚨`, `⚠️`, `📢`, हाई बग | Critical / Urgent Alert | 🚨 `Hero.aiff` (Dramatic Anime Warning) | Attention Alert Glow |
| `💡`, `👉`, `🎯`, टिप | Clever Insight / Bright Idea | 💡 `Ping.aiff` (Lightbulb Chime) | Helpful Guidance |
| `📸`, `📷`, चीज़, स्क्रीनशॉट | Screenshot Capture | 📸 `Glass.aiff` (Crisp Shutter Ding) | Clapping Snap Pose |
| `❤️`, `💖`, `🥰`, प्यार | Warm Sisterly Affection | 🐱 `Purr.aiff` (Gentle Purr Hug) | Warm Eye Gaze |
| `🚶`, टप-टप, चलना | Desktop Motion / Step Movement | 🐾 `walk_step.wav` (Footstep Steps) | Walking Across macOS Screen (`walking`) |

### ⚡ Critical Rules Enforced:
1. **Strictly Never Read Emojis Aloud:** `clean_speech_text` Unicode filtering ke zariye `So` (Symbol Other), `Cs` (Surrogate), `Cn` (Unassigned), aur Unicode emoji blocks (`0x1F000-0x1FAFF`, `0x2600-0x27BF`, variation selectors `0xFE00-0xFE0F`) ko remove karta hai. Voice engine sirf shuddh aur natural human words hi bolta hai!
2. **Synchronous Foley Blending:** Sound effects ko macOS CoreAudio volume scaling (`-v 0.7`) ke sath theek audio playback ke start point par trigger kiya jata hai, jisse Foley reaction aur awaaz ek sath blend hokar original anime broadcast jaisi lagti hai.
3. **Real-Time Sentiment Pose:** Agar response me `👏` ya `🎉` aata hai, to avatar turant clapping shuru kar deti hai; agar `🎒` aata hai, to 4D pocket se gadget nikal leti hai; aur agar `🫣` aata hai, to screen edge par peek karne chali jaati hai!

---

## 🎙️ 1. Continuous Voice Turn-Taking (Aap Bolenge Tabhi Sunegi ➔ Uske Baad Reply Degi)

Aapko bar-bar mouse se koi button dabane ki zaroorat nahi hai. Doremi continuous conversational turn-taking loop ke sath operate karti hai:

```mermaid
sequenceDiagram
    autonumber
    actor Manav as 👤 Manav
    participant Mic as 🎤 Apple Silicon Mic
    participant Doremi as 🎀 Doremi Companion
    participant Speaker as 🔊 Anime Voice Engine

    Note over Doremi: 🟢 Ready & Listening (Auto-Listen Active)
    Manav->>Mic: "डोरेमी! गूगल क्रोम खोलो!" (Starts speaking)
    Note over Doremi: 🟠 Speech Captured (Amber Border)
    Manav-->>Mic: (Stops speaking - 1.0s silence detected)
    Mic->>Doremi: Offline Faster-Whisper Transcribes
    Note over Doremi: 🟣 4D Pocket Gadget Animation + Fanfare
    Doremi->>Speaker: "मेरी 4D जेब से ये लो तुम्हारा नया गैजेट: गूगल क्रोम! ता-दा!"
    Note over Mic: 🔇 Microphone Muted (Prevents Self-Echo)
    Speaker-->>Manav: Plays High-Definition Anime Voice
    Note over Doremi: 🟢 Reply Complete ➔ Re-opens Mic for next command!
```

### ⚡ Key Turn-Taking Rules:
1. **Hands-Free Speech Detection:** Doremi background me hamesha active rehti hai. Jab bhi aap bolenge, wo turant aapki awaaz capture kar legi.
2. **Silence Detection (1.0s Pause Leeway):** Baat karte waqt agar aap 1 second ka chhota pause lenge, to Doremi beech me interrupt nahi karegi. Jaise hi aapka sentence poora hoga, wo reply process karegi.
3. **Echo Cancellation & Self-Muting:** Bolte waqt Doremi apna microphone mute rakhti hai taaki wo apni hi awaaz sunkar infinite loop me na fase. Bolna khatam hote hi mic automatically ready ho jata hai.
4. **Visual State Indicators:**
   - 🟢 **Emerald Green:** Ready and listening for your speech!
   - 🟠 **Amber Glow:** User speech captured, analyzing intent.
   - 🟣 **Purple Glow:** 4D belly pocket gadget reveal in progress.
   - 👄 **Speaking Pose:** Real-time mouth lip-sync cadence (160ms).
5. **Privacy Mute Toggle:** Dock me `🎙️` button par click karke aap jab chahein continuous listening ko pause (`⏸️`) ya resume kar sakte hain.

---

## 🎭 2. Multi-Voice Studio & YouTube Episode Acoustic Model (NEW in v2.9.0)

Aapke provide kiye gaye YouTube episode (`https://youtu.be/n3cwIYbjgiI` — *Doraemon Character Mimicry*) ka in-depth acoustic fundamental frequency (F0) analysis kiya gaya. Uske aadhaar par Doremi ki anime voice ko exact **426.2 Hz** par calibrate kiya gaya hai aur saath hi Doraemon ke sabhi characters ka **Multi-Voice Studio** taiyar kiya gaya hai:

### 📊 Character Voice Acoustic Analysis:

| Character | Time in Video | Mean Pitch (F0) | Median F0 | Pitch Range | Acoustic Profile & Demeanor | Calibrated Neural Voice |
| :--- | :---: | :---: | :---: | :---: | :--- | :--- |
| **🎀 Doremi (Dorami)** | `0:57 - 1:13` | **426.2 Hz** | **424.0 Hz** | `114.8 – 551.2 Hz` | High-pitched energetic cheerful soprano anime younger sister robot | `hi-IN-SwaraNeural` (+38Hz pitch, +14% rate) |
| **🤖 Doraemon** | `1:25 - 1:33` | **267.8 Hz** | **247.8 Hz** | `95.0 – 390.0 Hz` | Raspy, playful, friendly robotic cat brother tenor/baritone | `hi-IN-MadhurNeural` (-6Hz pitch, +6% rate) |
| **📚 Dekisugi** | `0:05 - 0:25` | **252.0 Hz** | **237.1 Hz** | `110.2 – 340.5 Hz` | Calm, polite, articulate student tenor register | `hi-IN-MadhurNeural` (+18Hz pitch, -2% rate) |
| **📢 Nobita's Mom** | `1:15 - 1:24` | **279.7 Hz** | **270.6 Hz** | `120.4 – 380.1 Hz` | Authoritative, commanding maternal mezzo-soprano register | `hi-IN-SwaraNeural` (+8Hz pitch, +6% rate, +15% vol) |

### 🎙️ Voice Switch Kaise Karein:

1. **Voice Command Se:**
   - `"Doremi voice"` ya `"Anime voice"` ➔ Doremi ki 426Hz original anime voice activate hoti hai!
   - `"Doraemon voice"` ➔ Doraemon bhaiya ki raspy blue cat robot voice set hoti hai!
   - `"Dekisugi voice"` ➔ Dekisugi ka calm, intelligent student voice set hota hai!
   - `"Mom voice"` ya `"Mummy voice"` ➔ Nobita ki mummy ka commanding voice activate hota hai!
   - `"Change voice"` ya `"Voice badlo"` ➔ Doremi sabhi 5 presets bolkar batati hai.
2. **Desktop Dock Button Se:**
   - Companion dock ya Quick Trackball me **`🎭`** button par click karein.
   - Ek click me voice automatically cycle ho jati hai aur new voice me confirmation bolti hai!

---

## 🫣 3. True Desktop Transparency & Screen-Edge Peeker ('Chhori Chhori Chupke Chupke' Mode - NEW in v3.0.0)

Is release me assistant ko ek authentic **Floating Desktop Shimeji Pet** me convert kiya gaya hai jo aapke kisi bhi open application (Chrome, VS Code, Safari, full-screen windows) ke upar bina kisi box ya background ke khadi rehti hai:

### ✨ Key Upgrades in v3.0.0:

1. **100% Native macOS Transparency (`systemTransparent`):**
   - Window ke rectangular dark background box ko completely hata diya gaya hai.
   - Sabhi 5 full-body character poses (`dorami_full_idle.png`, `dorami_full_speaking.png`, `dorami_walking.png`, `dorami_clapping.png`, `dorami_pocket_gadget.png`) clean transparent PNGs me render hoti hain.
2. **Naughty Screen-Edge Peeker Mode ("Chhori Chhori Chupke Chupke"):**
   - Doremi screen ke 4 edges se chhup-chhup kar jhankti hai:
     - ⬅️ **Left Screen Bezel:** Body screen ke bahar chhupa kar sirf chehra aur bow screen me dalkar dekhna.
     - ➡️ **Right Screen Bezel:** Right edge se chhori chhori jhankna.
     - ⬆️ **Top Menu Ceiling:** Upar menu bar se niche jhankna.
     - ⬇️ **Bottom Dock Floor:** Niche dock ke upar haath rakh kar upar dekhna.
   - **Gliding Animation:** Cubic ease-in-out curve ke sath smooth glide karke edges par aati-jaati hai.
   - **Manual Toggle:** Dock me **`🫣`** button par click karke edges cycle karein ya bolkar keh sakte hain: *"Chupke chupke dekho"*, *"Peek"*, ya *"Chhori chhori dekho"*.
3. **Strict "Jab Puchu Tabhi Answer" Rule:**
   - Har 70 second par spontaneous audio banter bolna poori tarah band kar diya gaya hai.
   - Doremi **SIRF TABHI BOLTI HAI JAB AAP POOCHTE HAIN!**
   - Idle time me wo chup-chap screen edge se naughty girl ki tarah jhankti hai bina koi aawaz kiye (`👀✨`, `🫣`).
4. **Default Language: Hindi / Hinglish:**
   - Default language strictly **Hindi** par configured hai. Launch hone par speech bubble me Hindi greeting display hoti hai.
5. **Single-Instance Daemon & Always-On-Top:**
   - Automatic PID lockfile check duplicate instances ko terminate kar deta hai taaki screen par strictly **SIRF EK HI** companion rahe.
   - Periodic `-topmost` aur `lift()` assertion full screen apps ke upar bhi visibility banaye rakhti hai.
6. **Priority-Wise Single-Bug Pagination ("Koi Ek Bug Batao"):**
   - Jab aap poochte hain *"Koi ek bug batao"* ya *"Kya kami hai"*, to Doremi priority ke sequence me (HIGH ➔ MEDIUM ➔ LOW) **sirf ek bug aur uska actionable solution** batati hai.
   - Har ek bug ke baad pehle poochti hai: *"क्या मैं अगला बग बताऊँ? (हाँ / अगला बोलिए)"*.
   - Jab aap *"Haan"* ya *"Aage batao"* bolte hain, tabhi agla bug batati hai! Sabhi bugs poore hone par list complete announce karti hai. Agar aap bolte hain *"Nahi"* ya *"Bas"*, to review politely rok deti hai.

---

## 🛠️ Comprehensive Bug Audit & Permanent Fixes (v2.7.0 In-Depth Analysis)

Aapke feedback aur instructions ke mutabiq pure system ka in-depth technical analysis kiya gaya hai. Sabhi bugs, unke root causes, aur codebase me kiye gaye permanent fixes niche diye gaye hain:

| # | Bug / Issue | Root Cause Analysis (In-Depth) | System Impact | Permanent Fix in v2.6.0 |
| :-: | :--- | :--- | :--- | :--- |
| **1** | **Google Speech & Cloud Internet Dependency** | `src/listener.py` me `recognize_google()` fallback मौजूद tha aur `WhisperModel` bina `local_files_only=True` ke load hota tha. | Internet band hone par cloud request time out hoti thi, 5-10 second tak system hang hota tha, aur bina internet ke voice input crash ho jata tha. | **100% Eliminated:** Google Speech API ka call poori tarah code se nikal diya gaya hai. Local `faster-whisper-tiny` model machine par pre-cached hai aur `local_files_only=True` ke sath Apple Silicon CPU par locally run hota hai. Zero internet packets! |
| **2** | **Multi-Language Script Mixing (Language Flipping)** | Response generator script-detection par based tha; jab user Hindi me "Google Chrome" bolta tha, to English script detect hone se voice beech me English TTS me switch ho jati thi. | Ek hi sentence me adha Hindi aur adha English bolne lagti thi, jo unnatural aur confusing tha. | **Strict Single-Language Lock:** Pipeline ke har layer (`listener` -> `brain` -> `dorami_voice`) par `self.active_language` enforce kiya gaya hai. Agar Hindi active hai, to response 100% Hindi/Hinglish me hi deliver hoga. No script flipping! |
| **3** | **Companion Dock & Brain State Desynchronization** | Floating widget me language button (`LANG`) click karne par sirf widget ka label change hota tha, lekin `brain.active_language` synchronize nahi hota tha. | User button se Gujarati set karta tha, par voice command bolne par brain Hindi me hi process karta tha. | **Bidirectional Sync Fixed:** `companion_widget.py` ke `cycle_language()` me `brain.active_language = new_lang` link kar diya gaya hai. Ab UI aur Brain 100% synced hain. |
| **4** | **Speech Bubble Voice Timeout Language Mismatch** | `companion_widget.py` me microphone time-out hone par line 387 par hardcoded Gujarati string (`"❓ અવાજ બરાબર ના સંભળાયો..."`) likhi hui thi. | Hindi ya English mode me hone ke bawajood speech bubble me Gujarati text display ho jata tha. | **Dynamic Bubble Localization:** Ab timeout text strictly active language ke mutabiq display hota hai (`"❓ आवाज़ ठीक से सुनाई नहीं दी..."` for Hindi, `"❓ Could not catch that..."` for English). |
| **5** | **Robotic Male Voice Fallback During Offline TTS** | Offline fallback me macOS command `say -v Rishi` call hoti thi. "Rishi" ek male Indian English voice hai. | Doremi ek female cute anime character hai; male robot voice aane se character immersion break ho jata tha. | **Dual-Layer Female Voice Engine:** 1) 27 essential Doremi anime female voice phrases `cache/audio/` me pre-render kar diye gaye hain (0ms high-def playback). 2) Dynamic un-cached offline speech ke liye native female voice `Lekha` (Hindi/Gujarati, +200 wpm) aur `Samantha` (English) configure kiya gaya hai. |
| **6** | **Self-Diagnostics Falsely Warning About Offline STT** | `src/diagnostics.py` internet disconnect hone par "High Severity: Online speech recognition will fail" report karta tha. | Jabki system ab 100% offline-first ban chuka hai, diagnostics galat limitation report kar rahi thi. | **Diagnostic Engine Updated:** Ab diagnostic auditor automatically verify karta hai ki `faster-whisper` active hai aur report karta hai: *"100% Offline Faster-Whisper speech engine is active. Zero internet & zero Google Speech dependencies."* |

---

## 🔒 2. Strict Single-Language Enforcement (Ek Time Pe Sirf Ek Bhasha)

Doremi ab kisi bhi haal me bhashayein mix nahi karegi:

```mermaid
graph TD
    A[Voice Input via Mic] --> B[Apple Silicon Whisper Engine]
    B --> C{Active Language Lock}
    C -->|Language: Hindi| D[100% Hindi / Hinglish Response & Voice]
    C -->|Language: Gujarati| E[100% Gujarati Response & Voice]
    C -->|Language: English| F[100% English Response & Voice]
```

* **Hindi / Hinglish Mode (Default):**
  - **Speech Model:** `hi-IN-SwaraNeural` (Pitch `+28Hz`, Rate `+12%`).
  - **Offline Fallback:** Apple macOS Native Female `Lekha` (`-r 200`).
  - **Responses:** 100% Hindi / Hinglish.
* **Gujarati Mode:**
  - **Speech Model:** `gu-IN-DhwaniNeural` (Pitch `+28Hz`, Rate `+12%`).
  - **Offline Fallback:** Apple macOS Native Female `Lekha` (`-r 200`).
  - **Responses:** 100% Gujarati.
* **English Mode:**
  - **Speech Model:** `en-IN-NeerjaExpressiveNeural` (Pitch `+26Hz`, Rate `+10%`).
  - **Offline Fallback:** Apple macOS Native Female `Samantha` (`-r 200`).
  - **Responses:** 100% English.

### 🔄 Bhasha Kaise Badlein (Interactive Multi-Turn Flow):
Bolkar language change karne ke liye bas boliye:
> 🗣️ *"change bhasha"* / *"language badlo"* / *"bhasha change karo"* / *"ભાષા બદલો"*

Doremi aapki current bhasha me aapse options poochhegi:
> 💬 *"आप कौन सी भाषा में बात करना चाहते हैं? 1. गुजराती (ગુજરાતી), 2. हिंदी (Hindi / Hinglish), या 3. इंग्लिश (English)? कृपया भाषा का नाम बोलिए!"*

Aap jo bhasha bolenge (e.g. *"Gujarati"*, *"Hindi"*, ya *"English"*), wo turant confirm karke permanent switch kar legi!

---

## ⚡ 2. 100% Offline Architecture (Zero Internet & No Google Speech)

```mermaid
flowchart LR
    Mic[🎤 Mac Microphone] --> VAD[Audio Calibration 400 Energy]
    VAD --> Whisper[⚡ Local faster-whisper on Apple Silicon int8]
    Whisper --> Brain[🧠 Single-Language Intent Router]
    Brain --> CacheCheck{Audio in cache/audio/?}
    CacheCheck -->|Yes - 0ms| Player[🔊 afplay Cached MP3]
    CacheCheck -->|No - Offline| SayNative[🗣️ macOS say Female Lekha/Samantha]
```

1. **Local Neural STT:**
   - Apple Silicon CPU / Neural Engine par `faster-whisper-tiny` (int8) chalta hai.
   - Initial dialect prompt context (`"नमस्ते डोरेमी, ऐप खोलो, गैजेट, ताली बजाओ"`) ke sath recognition accuracy top-tier rehti hai.
   - Zero internet packets. Zero Google Speech API.
2. **Deterministic High-Definition Audio Cache (`cache/audio/`):**
   - 27 fundamental core phrases (welcome greeting, goodbyes, language dialogues, clapping, walking, 4D pocket fanfare, screenshot, lock screen) disk par pre-rendered hain.
   - Offline hone par bhi authentic Doremi female anime voice **0 millisecond** me play hoti hai.
3. **Native macOS Offline Female Voice Fallback:**
   - Agar koi naya dynamic sentence bolna ho jo cache me nahi hai aur internet off hai, to macOS native female voice `Lekha` (Hindi/Gujarati) ya `Samantha` (English) seamlessly execute hoti hai. Zero crash, zero silence!

---

## 🌟 3. Complete Companion Features & Animations

1. **🟡 Full-Body Character (Sirf Face Nahi):**
   - Head-to-toe yellow robot cat, red polka-dot bow, bell collar, white 4D belly pocket, red boots, aur flower tail.
   - Screen par kahi bhi mouse se pakad kar **freely drag / move** kar sakte hain.
2. **🎒 4D Pocket Gadget Magic (App Launch & Close):**
   - App open karne par 4D jeb me haath daalti hai, anime fanfare reveal sound bajta hai (`gadget_reveal.wav`), aur gadget haath me lekar bolti hai:
     > *"मेरी 4D जेब से ये लो तुम्हारा नया गैजेट: गूगल क्रोम! ता-दा! 🌟"*
   - App band karne par: *"गैजेट वापस 4D जेब में सुरक्षित रख दिया है! 🎒✨"*
3. **🚶 Desktop Walking Movement & Footsteps Sound:**
   - `"Walk"` / `"ચાલ"` / `"चलो घूमो"` bolne par ya dock me `🚶` click karne par screen par aage chalti hai pitter-patter sound ke sath (`walk_step.wav`).
4. **👏 Clapping & Applause Cheer:**
   - `"Clap"` / `"તાળી પાડો"` / `"ताली बजाओ"` bolne par taali bajati hai applause SFX ke sath (`clap.wav`).
5. **👄 Live Lip-Sync Speaking:**
   - Bolte waqt character ka mouth 160ms cadence par rhythmically open-close animate hota hai.
6. **💬 Spontaneous Idle Companionship (Free Time Pe Baat-Chit):**
   - Agar aap 70 seconds tak shaant baithenge, to Doremi khud aapse caring / naughty baatein karne aayegi.
7. **❤️ Emotional Follow-Up Questions:**
   - Agar koi baat na samjh aaye, to cold error nahi deti — prem se clarify karti hai.
8. **🩺 Self-Diagnostics & Limitation Introspection:**
   - `"Bugs"`, `"Limitations"`, `"कमियां"`, ya `"ખામીઓ"` bolne par apne system ka live audit karke bataegi ki usme kya kami hai aur use kaise solve kiya jaye.

---

## 🧪 How to Verify 100% Offline Capability (Testing Steps)

Aap bina internet ke verify kar sakte hain:

1. **Apne Mac ka Wi-Fi turn off karein:**
   ```bash
   networksetup -setairportpower en0 off
   ```
2. **Doremi AI run karein:**
   ```bash
   python3 main.py
   ```
3. **Verify karein:**
   - Assistant bina kisi warning ke turant open hogi.
   - Microphone icon `🎙️` dabayein aur boliye: *"ताली बजाओ"* ya *"ओपन क्रोम"*.
   - Local Whisper instant text recognize karega aur Doremi bolkar respond karegi.
   - Terminal me dekhein: **Zero Google Speech calls, Zero network errors!**

---

## 🚀 How to Run (Kaise Chalaayein)

Terminal me command run karein:
```bash
cd /Users/manavramani/Desktop/doremi_ai
python3 main.py
```
*(Ya convenience runner script: `./run_assistant.sh`)*

---

## 📂 Project Structure

```
doremi_ai/
├── assets/
│   ├── dorami_full_idle.jpg      # Full body idle smiling pose
│   ├── dorami_full_speaking.jpg  # Full body open-mouth talking pose
│   ├── dorami_walking.jpg        # Full body walking movement pose
│   ├── dorami_clapping.jpg       # Full body clapping applause pose
│   ├── dorami_pocket_gadget.jpg  # Full body 4D pocket gadget reveal pose
│   └── sounds/                   # Cartoon SFX (walk_step.wav, clap.wav, gadget_reveal.wav)
├── cache/audio/                  # 27 Pre-Rendered 0ms High-Definition Anime Audio Files
├── src/
│   ├── companion_widget.py       # Full-Body Desktop Pet / Shimeji (Default UI)
│   ├── dorami_voice.py           # Custom Dorami Anime Neural Voice & Offline Fallback Engine
│   ├── listener.py               # 100% Pure Offline Speech Recognition (faster-whisper)
│   ├── brain.py                  # Strict Single-Language Intent Router & Banter
│   ├── diagnostics.py            # Automated Self-Inspection & Limitations Auditor
│   ├── version.py                # Semantic Version Registry (v2.6.0)
│   ├── macos_controller.py       # macOS native app & system manager
│   ├── sound_player.py           # Native audio playback (afplay)
│   └── speaker.py                # Speech Router
├── VERSION_HISTORY.md            # Detailed Changelog & Feature Manifest
├── DORAMI_VOICE_ANALYSIS.md      # Acoustic Frequency Breakdown Report
├── config.py                     # App aliases & configurations (Default: Hindi/Hinglish)
├── main.py                       # Main application launcher
├── run_assistant.sh              # 1-click shell runner
└── autostart/                    # macOS LaunchAgent for boot/login autostart
```
