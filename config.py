"""
Configuration settings for Doremi AI macOS Voice Assistant
Supports English, Hindi, and Gujarati with a draggable desktop widget.
"""

import os
from pathlib import Path

# Assistant Identity
ASSISTANT_NAME = "Doremi"
USER_NAME = "Sir"

# Version Metadata (Managed in src/version.py)
from src.version import APP_VERSION, BUILD_CODENAME, FEATURE_CATALOG

# Supported Languages
LANGUAGES = {
    "en": {
        "name": "English",
        "label": "🇬🇧 English",
        "stt_code": "en-IN",
        "tts_lang": "en",
        "greeting_morning": "Good morning",
        "greeting_afternoon": "Good afternoon",
        "greeting_evening": "Good evening",
        "online_msg": "Doremi AI is online and ready.",
    },
    "hi": {
        "name": "Hindi",
        "label": "🇮🇳 हिंदी",
        "stt_code": "hi-IN",
        "tts_lang": "hi",
        "greeting_morning": "शुभ प्रभात",
        "greeting_afternoon": "नमस्ते",
        "greeting_evening": "शुभ संध्या",
        "online_msg": "डोरेमी एआई तैयार है।",
    },
    "gu": {
        "name": "Gujarati",
        "label": "🇮🇳 ગુજરાતી",
        "stt_code": "gu-IN",
        "tts_lang": "gu",
        "greeting_morning": "શુભ સવાર",
        "greeting_afternoon": "નમસ્તે",
        "greeting_evening": "શુભ સાંજ",
        "online_msg": "દોરેમી એઆઈ તૈયાર છે.",
    }
}

DEFAULT_LANGUAGE = "hi"  # Default is Hindi / Hinglish

# Base Paths
PROJECT_DIR = Path(__file__).resolve().parent
LOG_DIR = PROJECT_DIR / "logs"
LOG_DIR.mkdir(exist_ok=True)

# Voice & Speech Settings (macOS native 'say')
DEFAULT_VOICE = "Samantha"
SPEECH_RATE = 185  # Words per minute

# Common Voice-to-App Aliases for macOS
APP_ALIASES = {
    # Browsers & Media
    "youtube": "YouTube",
    "युटुब": "YouTube",
    "यूट्यूब": "YouTube",
    "યુટ્યુબ": "YouTube",
    "યૂટ્યુબ": "YouTube",
    "chrome": "Google Chrome",
    "google chrome": "Google Chrome",
    "crome": "Google Chrome",
    "google crome": "Google Chrome",
    "गूगल क्रोम": "Google Chrome",
    "क्रोम": "Google Chrome",
    "ગુગલ ક્રોમ": "Google Chrome",
    "ક્રોમ": "Google Chrome",
    "safari": "Safari",
    "सफारी": "Safari",
    "સફારી": "Safari",
    "brave": "Brave Browser",
    "brave browser": "Brave Browser",
    "ब्रेव": "Brave Browser",
    "બ્રેવ": "Brave Browser",
    
    # Development Tools
    "antigravity": "Antigravity IDE",
    "antigravity ide": "Antigravity IDE",
    "code": "Visual Studio Code",
    "vscode": "Visual Studio Code",
    "vs code": "Visual Studio Code",
    "xcode": "Xcode",
    "android studio": "Android Studio",
    "studio": "Android Studio",
    "github": "GitHub Desktop",
    "github desktop": "GitHub Desktop",
    "filezilla": "FileZilla",
    "terminal": "Terminal",
    "टर्मिनल": "Terminal",
    "ટર્મિનલ": "Terminal",
    "iterm": "iTerm",
    "sqlite": "DB Browser for SQLite",

    # Apple & System Apps
    "calculator": "Calculator",
    "calc": "Calculator",
    "कैलकुलेटर": "Calculator",
    "केलकुलेटर": "Calculator",
    "કેલ્ક્યુલેટર": "Calculator",
    "calendar": "Calendar",
    "कैलेंडर": "Calendar",
    "केलेंडर": "Calendar",
    "કેલેન્ડર": "Calendar",
    "notes": "Notes",
    "नोट्स": "Notes",
    "નોટ્સ": "Notes",
    "music": "Music",
    "photos": "Photos",
    "फोटो": "Photos",
    "फोटोस": "Photos",
    "फोटोज़": "Photos",
    "फ़ोटो": "Photos",
    "फ़ोटोस": "Photos",
    "ફોટો": "Photos",
    "ફોટોઝ": "Photos",
    "camera": "Photo Booth",
    "कैमरा": "Photo Booth",
    "केमेरा": "Photo Booth",
    "photo booth": "Photo Booth",
    "photobooth": "Photo Booth",
    "फोटो बूथ": "Photo Booth",
    "फोटो बोथ": "Photo Booth",
    "ફોટો બૂથ": "Photo Booth",
    "facetime": "FaceTime",
    "फेसटाइम": "FaceTime",
    "ફેસટાઇમ": "FaceTime",
    "messages": "Messages",
    "मैसेज": "Messages",
    "मेसेज": "Messages",
    "મેસેજ": "Messages",
    "mail": "Mail",
    "मेल": "Mail",
    "ईमेल": "Mail",
    "maps": "Maps",
    "settings": "System Settings",
    "system settings": "System Settings",
    "सेटिंग्स": "System Settings",
    "સેટિંગ્સ": "System Settings",
    "सिस्टम सेटिंग्स": "System Settings",
    "system preferences": "System Settings",
    "finder": "Finder",
    "फाइंडर": "Finder",
    "ફાઇન્ડર": "Finder",
    "activity monitor": "Activity Monitor",
    "reminders": "Reminders",
    "app store": "App Store",
    "clock": "Clock",
    "contacts": "Contacts",
    "books": "Books",
    "freeform": "Freeform",
}
