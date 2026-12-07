"""
Doremi AI - Version Management & Feature Registry
Maintains version history, build metadata, and a comprehensive catalog of all active features.
"""

from datetime import datetime

# Semantic Versioning
APP_VERSION = "3.5.2"
BUILD_CODENAME = "High-Contrast Cyber-Glass UI Dashboard & Zero-Blend Visibility Engine"
LAST_UPDATED = "2026-10-13"

# Comprehensive Feature Catalog
FEATURE_CATALOG = {
    "version": APP_VERSION,
    "codename": BUILD_CODENAME,
    "last_updated": LAST_UPDATED,
    "categories": {
        "1. High-Contrast Cyber-Glass UI Dashboard (NEW in v3.5.2)": [
            "Zero-Blend Visibility Engine: Eliminated low-contrast dark-on-dark backgrounds. Master container, avatar card, chat feed, and chips now use distinct elevated surfaces (#121629, #181E34, #161C32) with vivid glowing borders (#3B82F6, #EC4899, #8B5CF6).",
            "Persistent 3-Part Live Interaction Monitor HUD: Dedicated cards for Real-Time Process (⚡ प्रोसेस), Verbatim User Speech (👤 आप बोले), and Spoken Assistant Dialogue (🎀 डोरेमी) always active and immediately visible.",
            "Zero-Clipped Quick Chips Grid: Suggestion dock restructured into a clean 2-row grid ensuring all 6 quick action pills (YouTube, 1st Tab, Last Tab, Screen Read, Profile, Battery) are 100% visible and accessible.",
            "Rich Welcome Cards: Instant populated welcome banner on launch with sample prompts so the dashboard never appears empty or blank.",
            "Header Label Preservation: Guaranteed minimum widths for header buttons so '🪟 पेट मोड' text label is never squished or hidden."
        ],
        "2. Omni-Intent Reasoning & Zero-Fail Omni-Brain (v3.5.1)": [
            "Zero-Fail Intelligence Engine: Completely eliminates dead-end 'samajh nahi aaya' apologies. Proactively calculates math, fetches encyclopedic knowledge, focuses/launches apps, or provides guided web assistance.",
            "Live Wikipedia Encyclopedic Knowledge: Fast REST API integration fetches concise encyclopedic extracts in Hindi, Gujarati, or English for who/what/history questions.",
            "Instant Math & Percentage Solver: Natural speech solver computes percentages ('500 ka 20 percent'), products ('25 into 40'), division, and complex arithmetic with 100% precision.",
            "Live Real-Time Weather Engine: Accurate live weather and temperature for any city without external API keys via wttr.in integration.",
            "Complete macOS Hardware & System Controls: Voice-driven control over Dark Mode/Light Mode toggle, Wi-Fi status, CPU & RAM memory metrics, Empty Trash, and Sleep Mac.",
            "Multi-Word YouTube Song Extraction: Flawless phrase cleaning handles complex song titles (e.g. 'डोरेमोन थीम सोंग ईजी पियानो ट्यूटोरियल', 'पहले सॉन्ग बजा कर दो', 'दिलबर सॉन्ग') without triggering Nobita jokes."
        ],
        "2. Interactive AI Chat Studio (v3.5.0)": [
            "Full Scrollable Chat Stream: Every user utterance and typed command is cleanly displayed as a distinct User Card ('👤 मानव जी (आप बोले)').",
            "Real-Time Intermediate Action Step Cards: Doremi types out exactly what system steps she is executing ('⚡ [सिस्टम प्रोसेस]: Chrome टैब नेविगेशन / YouTube म्यूजिक प्ले / स्क्रीन विश्लेषण...') into the chat feed before replying.",
            "Spoken Assistant Dialogue Bubble: Doremi's complete response is displayed in an anime dialogue card ('🎀 डोरेमी') and spoken aloud verbatim.",
            "Quick Command Chips Dock: 1-click suggestion chips for '▶️ YouTube', '📑 1st टैब', '📑 Last टैब', '🖥️ स्क्रीन रीड', and '🌐 प्रोफाइल'.",
            "Clear Chat Action: 1-click '🗑️' button in header to clear conversation history and reset to clean state."
        ],
        "2. High-Precision Speech Recognition & Hallucination Defense (NEW in v3.5.0)": [
            "High-Accuracy Google Speech Priority: Primary cloud-accelerated speech capture handles Hindi, Hinglish, and Gujarati accents seamlessly without prompt loops.",
            "Hallucination Defense: Fully eliminates whisper repetition loops ('नमस्ते डोरेमी...' and 'पाओ पाओ...') with VAD filtering, non-conditioned text, and repetition filters.",
            "Dynamic Noise Adaptation: Automatically adjusts microphone energy threshold to ambient environment."
        ],
        "3. Google Chrome Tab Navigator & Screen Analysis Engine": [
            "Smart Chrome URL & YouTube Launch: Directly opens YouTube or any web application inside Google Chrome (switches to existing tab or opens new).",
            "Ordinal & Index Tab Switching: Switches tabs by ordinal position: 1st ('pahele' / 'pahli'), 2nd ('dusari'), 3rd ('teesri'), 4th, 10th, or last ('last wali' / 'aakhri').",
            "Title-Based Tab Switching: Switches directly to open tabs matching keywords or title query (e.g. 'YouTube wali tab pe jao').",
            "Live Screen & Active Window Reading: In-depth analysis of frontmost active application, focused window title, all running windows, and active Chrome tabs via voice command ('screen par kya hai dekho', 'स्क्रीन रीड करो').",
            "Universal Application Focusing: Brings any opened application or window to the front on command ('focus Chrome', 'Terminal saamne lao')."
        ],
        "2. Google Chrome Profile Manager": [
            "Deep Native Chrome Profile Switching: Directly switches to requested profiles (e.g. 'Pure Pixel' / 'Pure', 'doremi_', 'rama', 'Manav') via AppleScript accessibility integration.",
            "Multilingual Voice Commands: Seamlessly handles 'pure pixel profile open kar ke do', 'pure pixel kholo', 'प्योर पिक्सल प्रोफाइल खोलो', 'પ્યોર પિક્સેલ પ્રોફાઇલ ઓપન કરો'.",
            "Automatic Profile Picker Dismissal: Automatically resolves the 'Who's using Chrome?' profile picker window and opens the exact requested user profile.",
            "Direct macOS Finder Integration: Recognizes 'फाइंडर', 'finder me find karke do' to activate Finder."
        ],
        "2. Live 3-Part Interaction Monitor": [
            "User Speech Transcriber ('👤 मानव जी / आप बोले'): Displays verbatim transcription of user's voice input or typed query.",
            "Real-Time Process Tracker ('⚡ सिस्टम प्रोसेस'): Real-time updates showing exact pipeline phase (🎧 सुनना ➔ 🧠 विश्लेषण ➔ 🚀 एप्लीकेशन निष्पादन ➔ 🔊 उत्तर ऑडियो ➔ 🟢 स्टैंडबाय).",
            "Doremi System Reply Card ('🎀 डोरेमी / Reply'): Clean, high-contrast anime dialogue box showing Doremi's spoken responses."
        ],
        "3. Strict Application Terminology Engine": [
            "100% Application Terminology: Replaced all 'गैजेट' (gadget) and 'सीक्रेट टूल' (secret tool) terms with 'एप्लीकेशन' / 'ऐप' (Application) across Hindi, Gujarati, and English.",
            "Action Dock Button: Renamed '🎒 सीक्रेट टूल' to '🚀 एप्लीकेशन' with high-tech 22nd-century application launcher fanfare.",
            "Direct Standalone Recognition: Recognizes direct app and site names like 'युटुब', 'यूट्यूब', 'youtube', 'chrome', 'safari' without requiring explicit 'खोलो' prefix."
        ],
        "3. Master Settings & Control Center Studio": [
            "Native macOS AI Studio App: Ventura/Sonoma-styled control panel with frosted glass sidebar navigation and modern cards.",
            "Dynamic Custom Commands Manager: Users can add, edit, test, toggle, and delete custom voice commands with custom actions (Speak, Open App, Open Web, Shell Script).",
            "Multi-Voice & Acoustic Studio: Live tuning for 5 voice presets (Doremi Anime 426Hz, Sweet, Doraemon, Dekisugi, Nobita Mom) with real-time pitch, speed, volume, and SFX sliders.",
            "Language & AI Persona Controls: Default language lock (Hindi, Gujarati, English), startup greeting toggle, and anime emotion reactions.",
            "Themes & Appearance Manager: Dark/Light/System themes, accent colors, and default window styles (Master UI vs Desktop Pet vs Trackball).",
            "Native macOS Application Bundle: Double-clickable 'Doremi AI.app' on macOS Desktop with genuine high-res AppIcon.icns."
        ],
        "2. Complete UI Dashboard Interface & Dual-Mode Pet": [
            "Unified Master UI Interface: On launch, presents full interactive UI with Header, Live Status, Multilingual Bar, Avatar, Speech Log, Action Dock, and Text Command Bar.",
            "Instant Pet Mode Toggle: 1-click switch between rich Dashboard UI and 100% transparent floating Shimeji Desktop Pet.",
            "Real-Time Listening Status Indicator: Visual status badge and mic button update microsecond-by-microsecond (Listening [Red] -> Processing [Amber] -> Speaking [Purple] -> Ready [Green]).",
            "Sensitive Dual-Engine Speech Recognition: Tuned energy threshold to 220, disabled pre-VAD dropping, and added seamless Google Speech fallback so Doremi never misses user voice.",
            "Text Command Entry Bar: Integrated input box allowing users to type commands anytime in Hindi, Gujarati, or English."
        ],
        "2. 22nd-Century Tech Assistant & Secret Tool Engine": [
            "Tech Assistant Persona: Gadget reveal transformed to '22वीं सदी का नया सीक्रेट टूल हाज़िर है, मानव जी! 💡✨'.",
            "Synthesized High-Tech Chime: Replaced old fanfare with multi-harmonic ascending sci-fi crystal chime (880Hz-2637Hz).",
            "Dock Button Interactive Speech: Clicking 🎒 triggers high-tech chime, secret tool pose, speech bubble, and spoken dialogue."
        ],
        "2. Emoji-to-Emotion Reaction & Real Anime Foley Sound System": [
            "Strict Zero-Emoji Speech Rule: TTS engine NEVER reads out emojis or mispronounces emoji names as text.",
            "Complete Unicode emoji & pictograph filtering across scripts (Hindi, Gujarati, English preserved 100%).",
            "Chronological Emotion Detection: Text emojis immediately trigger authentic anime sound effects (Tink sparkles ✨, Pop bubbles 🫣, Claps 👏, Gadget fanfare 🎒, Hero alert 🚨, Ping ideas 💡, Purr affection ❤️).",
            "Synchronous Foley Sound Playback: Reactions blend with dialogue commencement using macOS CoreAudio volume scaling (0.7).",
            "Dynamic Pose Reactions: Emojis trigger matching avatar poses (clapping, gadget presentation, walking, peeker) in real time."
        ],
        "2. True Native Desktop Transparency & Background Removal": [
            "100% True Native macOS Window Transparency (systemTransparent) - zero black/dark container box.",
            "All character poses converted to transparent PNG with flood-fill boundary segmentation and alpha smoothing.",
            "Character stands directly on desktop/apps with floating glassmorphic speech bubble and mini dock."
        ],
        "3. Naughty Screen-Edge Peeker Mode ('Chhori Chhori Chupke Chupke')": [
            "Four distinct screen edges supported: Left bezel, Right bezel, Top menu ceiling, and Bottom dock floor.",
            "Smooth cubic ease-in-out gliding animation across desktop screen.",
            "Silent idle peeker: After 50s of quiet, slides to an edge and peeks playfully at Manav with zero noise.",
            "Peeker trigger button ('🫣') on the dock and voice command trigger ('chupke chupke', 'chhori chhori', 'peek').",
            "When user speaks while she is peeking, she pops forward and answers directly."
        ],
        "4. Strict Turn-Taking Rule ('Jab Puchu Tabhi Answer')": [
            "Unsolicited audio chatter completely removed: Doremi only speaks when Manav asks or speaks to her.",
            "Visual-only initial greeting in speech bubble on launch without uninvited audio blast.",
            "Maintains full hands-free listening and responds instantly upon voice capture."
        ],
        "5. Strict Default Language: Hindi / Hinglish": [
            "Assistant defaults strictly to Hindi ('hi') across brain, speaker, and widgets.",
            "Speech bubble and voice confirmations in Hindi by default."
        ],
        "6. Priority-Wise Step-by-Step Bug Pagination": [
            "Bugs served strictly sorted from HIGH -> MEDIUM -> LOW priority.",
            "Serves exactly ONE bug at a time and asks confirmation before proceeding ('क्या मैं अगला बग बताऊँ?')."
        ],
        "7. Original Doremi Anime 426Hz Model & Multi-Voice Studio": [
            "Acoustic Calibration from YouTube Reference Video: Doremi mean fundamental frequency (F0) calibrated to 426.2 Hz.",
            "5 Built-In Character Presets: Doremi Anime (426Hz), Doremi Sweet & Gentle, Doraemon (268Hz raspy brother), Dekisugi (252Hz articulate student), and Nobita's Mom (280Hz authoritative mother).",
            "Conversational Voice Switching: Switch anytime by saying 'doremi voice', 'doraemon voice', 'dekisugi voice', 'mom voice', or 'change voice'.",
            "Desktop Dock Voice Studio (🎭): Cycle character presets with a single click on both Companion Widget and Quick Trackball.",
            "Isolated Deterministic Audio Cache: Audio cache signatures uniquely hash character preset, pitch, and rate."
        ],
        "8. 100% Pure Offline Speech & Zero-Google Architecture": [
            "Local offline speech recognition using 'faster-whisper' running locally on Apple Silicon CPU/Neural Engine.",
            "Zero Google Cloud Speech API dependency, zero internet packets sent for audio transcription.",
            "Pre-cached 27 essential Doremi female voice phrases for instantaneous 0ms offline playback.",
            "Offline native macOS female voice fallback: 'Lekha' for Hindi & Gujarati, 'Samantha' for English."
        ],
        "9. Full-Body Animated Female Companion (Shimeji Pet)": [
            "5 Distinct Animation Poses: Idle smiling, Lip-sync speaking, Walking motion, Clapping applause, and 4D Pocket gadget reveal.",
            "4D Pocket Gadget Automation with authentic reveal fanfare sound.",
            "Footstep sound effects during desktop walking and applause cheer during clapping."
        ]
    }
}

def get_version_summary(lang: str = "hi") -> str:
    """Returns a voice-friendly version & feature statement in the chosen language."""
    if lang == "gu":
        return (
            f"હું દોરેમી એઆઈ વર્ઝન {APP_VERSION} ({BUILD_CODENAME}) છું! "
            f"હવે ઇમોજી બોલવાને બદલે હું અસલ કાર્ટૂન સાઉન્ડ અને એનિમેશનથી રિએક્શન આપું છું! "
            f"તમે જ્યારે પૂછશો ત્યારે જ હું જવાબ આપીશ! ✨"
        )
    elif lang == "hi":
        return (
            f"मैं डोरेमी एआई वर्शन {APP_VERSION} ({BUILD_CODENAME}) हूँ! "
            f"अब इमोजी को मुँह से बोलने के बजाय मैं असली एनीमे रिएक्शन साउंड और पोज़ देती हूँ! "
            f"डिफ़ॉल्ट भाषा हिंदी है, और आप जब पूछेंगे मैं तभी जवाब दूँगी! ✨"
        )
    else:
        return (
            f"I am Doremi AI version {APP_VERSION} ({BUILD_CODENAME})! "
            f"Emojis are never read aloud—they trigger authentic anime Foley sound effects and dynamic poses! ✨"
        )
