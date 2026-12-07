"""
Dorami Original Anime Neural Voice Engine
Enforces STRICT SINGLE-LANGUAGE constraint (no mid-sentence language flipping).
Includes offline audio caching and zero-internet local fallback.
"""

import os
import re
import hashlib
import tempfile
import asyncio
import subprocess
import threading
import unicodedata
from pathlib import Path
from typing import Optional, Callable
import config
from src.sound_player import detect_emotion_sfx, play_sfx

try:
    import edge_tts
    HAS_EDGE_TTS = True
except ImportError:
    HAS_EDGE_TTS = False

# Emotion Prosody Offsets: (pitch_delta_hz, rate_delta_pct, volume_delta_pct, offline_rate_mult)
EMOTION_OFFSETS = {
    "questioning": {"pitch": 8, "rate": 2, "volume": 0, "offline_rate_mult": 1.05},
    "sad":         {"pitch": -10, "rate": -12, "volume": -8, "offline_rate_mult": 0.85},
    "angry":       {"pitch": -12, "rate": 8, "volume": 16, "offline_rate_mult": 1.15},
    "excited":     {"pitch": 14, "rate": 8, "volume": 8, "offline_rate_mult": 1.10},
    "neutral":     {"pitch": 0, "rate": 0, "volume": 0, "offline_rate_mult": 1.00}
}

RE_ANGRY = re.compile(
    r'(?i)(?:'
    r'😡|🤬|👿|💢|💥|'
    r'गुस्सा|क्रोध|बकवास|हिम्मत\s+कैसे\s+हुई|चुप\s+रहो|चुप\s+कर|खबरदार|'
    r'मारूँगा|मार\s+डालूंगा|डांट|बेवकूफ|बर्दाश्त\s+नहीं|औकात|चीख|लड़ना|खत्म\s+कर|दुश्मन|नालायक|गधा|'
    r'ગુસ્સો|ક્રોધ|બકવાસ|હિંમત\s+કેવી\s+રીતે|ચૂપ|ખબરદાર|મારીશ|લડવું|મૂર્ખ|'
    r'\b(?:angry|furious|mad|rage|how\s+dare|shut\s+up|destroy|attack|idiot|fool|nonsense|hate|hell|stop\s+it\s+now)\b'
    r')'
)

RE_SAD = re.compile(
    r'(?i)(?:'
    r'😢|😭|🥺|😔|😞|💔|😿|'
    r'उदास|दुख|दुखी|दर्द|रोना|रो\s+मत|परेशान|मायूस|निराश|अकेला|अफ़सोस|तकलीफ|माफ़\s+कर|माफी|सॉरी|बेचारा|बुरा\s+लगा|चिंता|'
    r'ઉદાસ|દુઃખ|દુઃખી|દર્દ|રડવું|રડશો\s+નહીં|હેરાન|નિરાશ|અફસોસ|તકલીફ|માફ|માફી|સોરી|'
    r'\b(?:sad|sorry|apologize|apology|crying|cry|hurt|pain|upset|depressed|mourn|grief|unhappy|heartbroken|helpless|unfortunately|pity|forgive)\b'
    r')'
)

RE_EXCITED = re.compile(
    r'(?i)(?:'
    r'🎉|🚀|⚡|🔥|🤩|👏|🥳|'
    r'अरे\s+वाह|वाह|शानदार|कमाल|मज़ा\s+आ\s+गया|जीत\s+गए|जीत|शाबाश|बधाई|मुबारक|हीरो\s+टाइम|जिंदाबाद|सुपर|धमाका|'
    r'અરે\s+વાહ|વાહ|સરસ|કમાલ|મજા\s+આવી\s+ગઈ|જીતી\s+ગયા|શાબાશ|અભિનંદન|શ્રેષ્ઠ|'
    r'\b(?:wow|awesome|amazing|yay|hurray|hero\s+time|victory|fantastic|incredible|superb|congrats|congratulations|celebrate|bravo|cheers)\b'
    r')'
)

RE_QUESTION = re.compile(
    r'(?i)(?:'
    r'\?|❓|'
    r'क्या|क्यों|कैसे|कब|कहाँ|किधर|किसका|किसने|किसको|कौन|किसे|सच\s+में|क्या\s+बात\s+है|क्या\s+हुआ|'
    r'શું|કેમ|કેવી\s+રીતે|ક્યારે|ક્યાં|કોણ|કોનું|કયું|સાચે|શું\s+થયું|'
    r'\b(?:what|why|how|when|where|who|which|whom|whose|really|is\s+it|are\s+you|can\s+you|could\s+you|do\s+you|did\s+you)\b'
    r')'
)

class DoramiVoiceEngine:
    def __init__(self):
        self.is_speaking = False
        self.on_speech_start: Optional[Callable[[], None]] = None
        self.on_speech_stop: Optional[Callable[[], None]] = None
        self._current_process: Optional[subprocess.Popen] = None

        # Audio Cache Directory for 0ms Instant Response
        self.cache_dir = Path(__file__).resolve().parent.parent / "cache" / "audio"
        self.cache_dir.mkdir(parents=True, exist_ok=True)

        # Multi-Voice Character Preset Catalog
        # Modern Smart AI Lady (Siri / Gemini / ChatGPT style) + Alternative Voices
        self.presets = {
            "smart_lady": {
                "key": "smart_lady",
                "name": "Smart Lady AI (AURA - Crystal Clear)",
                "character": "Smart AI Lady",
                "description": "Natural, articulate, crystal-clear smart AI assistant voice modeled after Siri, Gemini, and ChatGPT.",
                "profiles": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"},
                    "en": {"voice": "en-US-JennyNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 185
            },
            "doremi_anime": {
                "key": "doremi_anime",
                "name": "Doremi Anime (Classic)",
                "character": "Doremi",
                "description": "High-pitched energetic soprano anime sister voice.",
                "profiles": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+28Hz", "rate": "+10%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+28Hz", "rate": "+10%", "volume": "+0%"},
                    "en": {"voice": "en-IN-NeerjaExpressiveNeural", "pitch": "+25Hz", "rate": "+10%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 205
            },
            "doremi_sweet": {
                "key": "doremi_sweet",
                "name": "Gentle AI Lady",
                "character": "Gentle Assistant",
                "description": "Warm, cheerful, softer intelligent lady assistant tone.",
                "profiles": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+12Hz", "rate": "+4%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+12Hz", "rate": "+4%", "volume": "+0%"},
                    "en": {"voice": "en-IN-NeerjaExpressiveNeural", "pitch": "+10Hz", "rate": "+4%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 190
            },
            "doraemon": {
                "key": "doraemon",
                "name": "Doraemon (Robot)",
                "character": "Doraemon",
                "description": "Raspy, friendly robotic cat brother voice.",
                "profiles": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-6Hz", "rate": "+4%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-6Hz", "rate": "+4%", "volume": "+0%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-4Hz", "rate": "+4%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 185
            },
            "custom": {
                "key": "custom",
                "name": "Custom Tuned Voice",
                "character": "User Custom Tuning",
                "description": "User customized pitch, tempo, and base neural model.",
                "profiles": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"},
                    "en": {"voice": "en-US-JennyNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 185
            },
            "amitabh": {
                "key": "amitabh",
                "name": "Amitabh Bachchan (Voice Clone)",
                "character": "Amitabh Bachchan",
                "description": "Deep resonant baritone with slow dramatic cadence and legendary Bollywood authority.",
                "profiles": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-28Hz", "rate": "-8%", "volume": "+5%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-28Hz", "rate": "-8%", "volume": "+5%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-25Hz", "rate": "-8%", "volume": "+5%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 140
            },
            "srk": {
                "key": "srk",
                "name": "Shah Rukh Khan (Voice Clone)",
                "character": "Shah Rukh Khan",
                "description": "Energetic, passionate, romantic baritone with signature charm.",
                "profiles": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-10Hz", "rate": "+4%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-10Hz", "rate": "+4%", "volume": "+0%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-8Hz", "rate": "+4%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 185
            },
            "modi": {
                "key": "modi",
                "name": "Narendra Modi (Voice Clone)",
                "character": "Narendra Modi",
                "description": "Resonant, impactful, emphatic oratory style.",
                "profiles": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-18Hz", "rate": "-6%", "volume": "+4%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-18Hz", "rate": "-6%", "volume": "+4%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-16Hz", "rate": "-6%", "volume": "+4%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 150
            },
            "salu": {
                "key": "salu",
                "name": "Salman Khan (Sallu Bhai)",
                "character": "Salman Khan",
                "description": "Confident, swaggering, powerful Bollywood superstar baritone.",
                "profiles": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-16Hz", "rate": "-2%", "volume": "+6%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-16Hz", "rate": "-2%", "volume": "+6%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-14Hz", "rate": "-2%", "volume": "+6%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 160
            },
            "ben10": {
                "key": "ben10",
                "name": "Ben 10 (Hero Time)",
                "character": "Ben Tennyson",
                "description": "Youthful, energetic, brave superhero anime hero with Omnitrix.",
                "profiles": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "+18Hz", "rate": "+12%", "volume": "+4%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "+18Hz", "rate": "+12%", "volume": "+4%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "+16Hz", "rate": "+12%", "volume": "+4%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 200
            },
            "gwen": {
                "key": "gwen",
                "name": "Gwen Tennyson (Mana Magic)",
                "character": "Gwen Tennyson",
                "description": "Smart, articulate, mystical collegiate heroine with Anodite magic.",
                "profiles": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+4Hz", "rate": "+4%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+4Hz", "rate": "+4%", "volume": "+0%"},
                    "en": {"voice": "en-IN-NeerjaExpressiveNeural", "pitch": "+4Hz", "rate": "+4%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 190
            },
            "nobita": {
                "key": "nobita",
                "name": "Nobita Nobi (Emotional Boy)",
                "character": "Nobita Nobi",
                "description": "High-pitched, emotional, comedic, and sweet anime boy voice.",
                "profiles": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "+24Hz", "rate": "+8%", "volume": "-2%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "+24Hz", "rate": "+8%", "volume": "-2%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "+22Hz", "rate": "+8%", "volume": "-2%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 195
            },
            "shizuka": {
                "key": "shizuka",
                "name": "Shizuka Minamoto (Sweet Melody)",
                "character": "Shizuka Minamoto",
                "description": "Gentle, ultra-sweet, polite, and melodic feminine anime voice.",
                "profiles": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+20Hz", "rate": "-2%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+20Hz", "rate": "-2%", "volume": "+0%"},
                    "en": {"voice": "en-IN-NeerjaExpressiveNeural", "pitch": "+18Hz", "rate": "-2%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 180
            },
            "jiyan": {
                "key": "jiyan",
                "name": "Jiyan / Gian (Takeshi Gouda)",
                "character": "Gian",
                "description": "Loud, booming, aggressive, heavy powerhouse singer baritone.",
                "profiles": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-34Hz", "rate": "+4%", "volume": "+12%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-34Hz", "rate": "+4%", "volume": "+12%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-30Hz", "rate": "+4%", "volume": "+12%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 170
            }
        }
        self.active_preset = "smart_lady"

    def set_voice_preset(self, preset_key: str) -> bool:
        """Switch active character voice preset."""
        preset_clean = preset_key.lower().strip()
        alias_map = {
            "smart": "smart_lady",
            "smart_lady": "smart_lady",
            "lady": "smart_lady",
            "aura": "smart_lady",
            "siri": "smart_lady",
            "gemini": "smart_lady",
            "chatgpt": "smart_lady",
            "doremi": "doremi_anime",
            "dorami": "doremi_anime",
            "sweet": "doremi_sweet",
            "doraemon": "doraemon",
            "doremon": "doraemon",
            "डोरेमोन": "doraemon",
            "ડોરેમોન": "doraemon",
            "amitabh": "amitabh",
            "bachchan": "amitabh",
            "amitabh bachchan": "amitabh",
            "अमिताभ": "amitabh",
            "अमिताभ बच्चन": "amitabh",
            "srk": "srk",
            "shahrukh": "srk",
            "shah rukh": "srk",
            "shahrukh khan": "srk",
            "sharukh": "srk",
            "shahruk": "srk",
            "शाहरुख": "srk",
            "शाहरुख खान": "srk",
            "શાહરૂખ": "srk",
            "एसआरके": "srk",
            "એસઆરકે": "srk",
            "modi": "modi",
            "narendra modi": "modi",
            "modiji": "modi",
            "मोदी": "modi",
            "नरेंद्र मोदी": "modi",
            "મોદી": "modi",
            "મોદીજી": "modi",
            # Salman / Sallu
            "salu": "salu",
            "sallu": "salu",
            "salman": "salu",
            "salman khan": "salu",
            "bhai": "salu",
            "sallu bhai": "salu",
            "bhaijaan": "salu",
            "chulbul": "salu",
            "radhe": "salu",
            "सलमान": "salu",
            "सल्लू": "salu",
            "सल्लू भाई": "salu",
            "भाईजान": "salu",
            "સલમાન": "salu",
            # Ben 10
            "ben10": "ben10",
            "ben 10": "ben10",
            "ben ten": "ben10",
            "ben": "ben10",
            "omnitrix": "ben10",
            "hero time": "ben10",
            "बेन 10": "ben10",
            "बेन टेन": "ben10",
            "બેન ૧૦": "ben10",
            "બેન ટેન": "ben10",
            # Gwen
            "gwen": "gwen",
            "gwen ten": "gwen",
            "gwenten": "gwen",
            "gwen tennyson": "gwen",
            "anodite": "gwen",
            "mana": "gwen",
            "ग्लेन": "gwen",
            "ग्वेन": "gwen",
            "ग्वेन टेन": "gwen",
            "ગ્વેન": "gwen",
            # Nobita
            "nobita": "nobita",
            "nobita nobi": "nobita",
            "नोबिता": "nobita",
            "नोबिता नोबी": "nobita",
            "નોબિતા": "nobita",
            # Shizuka
            "shizuka": "shizuka",
            "sizuka": "shizuka",
            "shizukaka": "shizuka",
            "sizukaka": "shizuka",
            "shizuka minamoto": "shizuka",
            "शीजुका": "shizuka",
            "शिशुका": "shizuka",
            "शिजुका": "shizuka",
            "શિઝુકા": "shizuka",
            # Jiyan / Gian
            "jiyan": "jiyan",
            "gian": "jiyan",
            "takeshi": "jiyan",
            "takeshi gouda": "jiyan",
            "jiyana": "jiyan",
            "jiyana ka": "jiyan",
            "जियान": "jiyan",
            "जायन": "jiyan",
            "જીયાન": "jiyan"
        }
        resolved = alias_map.get(preset_clean, preset_clean)
        if resolved in self.presets:
            self.active_preset = resolved
            print(f"🎭 [Voice Engine] Switched to preset: {self.presets[resolved]['name']}")
            return True
        return False

    def get_active_preset(self) -> str:
        """Get key of current voice preset."""
        return self.active_preset

    def get_all_presets(self) -> list:
        """Return list of all available voice preset definitions."""
        return list(self.presets.values())

    def set_custom_tuning(self, pitch: str = "+38Hz", rate: str = "+14%", lang: str = "hi"):
        """Configure custom tuning parameters."""
        if "custom" in self.presets:
            if lang in self.presets["custom"]["profiles"]:
                self.presets["custom"]["profiles"][lang]["pitch"] = pitch
                self.presets["custom"]["profiles"][lang]["rate"] = rate
            self.active_preset = "custom"

    def detect_dialogue_emotion(self, text: str) -> str:
        """
        Classifies conversational emotional sentiment for adaptive prosody synthesis.
        Priority:
        1. Angry / Fierce (Urgent, powerful)
        2. Sad / Empathetic (Subdued, slow cadence)
        3. Excited / Joyful (Celebratory, bright pitch)
        4. Questioning (Inquiring intonation, rising melodic contour)
        5. Neutral (Balanced steady baseline)
        """
        if not text:
            return "neutral"
        if RE_ANGRY.search(text):
            return "angry"
        if RE_SAD.search(text):
            return "sad"
        if RE_EXCITED.search(text):
            return "excited"
        if RE_QUESTION.search(text) or text.strip().endswith('?'):
            return "questioning"
        return "neutral"

    @staticmethod
    def adjust_prosody(base_str: str, delta: int, unit: str = "Hz") -> str:
        """Safely adjusts pitch/rate/volume relative to base preset value."""
        try:
            m = re.search(r'([+-]?\d+)', str(base_str))
            base_val = int(m.group(1)) if m else 0
            new_val = base_val + delta
            prefix = "+" if new_val >= 0 else ""
            return f"{prefix}{new_val}{unit}"
        except Exception:
            prefix = "+" if delta >= 0 else ""
            return f"{prefix}{delta}{unit}"

    def clean_speech_text(self, text: str) -> str:
        """
        Strips all emojis, unicode symbols, markdown, and web URLs.
        CRITICAL: Completely replaces all '!' with natural pause (comma or period)
        and eliminates any literal spoken words like 'exclamation mark' or 'विस्मयादिबोधक'.
        Guarantees that TTS engines NEVER read '!' literally.
        """
        if not text:
            return ""
        # 1. Strip literal mentions of exclamation words in English, Hindi, Gujarati
        text = re.sub(r'(?i)\b(?:exclamation(?:\s+mark)?)\b', '', text)
        text = re.sub(r'(?:विस्मयादिबोधक(?:\s+चिह्न)?|आश्चर्यचिह्न|ઉદ્ગારચિહ્ન|વિસ્મયાદિબોધક(?:\s+ચિહ્ન)?)', '', text)
        
        # 2. Strip URLs & markdown / code formatting
        text = re.sub(r'https?://\S+', '', text)
        text = re.sub(r'[\*#_`~>\[\]\(\)\{\}\^%&@\$\|\+\=\<\>\"\\\']', ' ', text)

        # 3. Strip all emojis and non-alphanumeric pictographs
        cleaned_chars = []
        for ch in text:
            cat = unicodedata.category(ch)
            cp = ord(ch)
            # Unicode Symbol categories: So (Symbol Other), Cs (Surrogate), Cn (Unassigned)
            if cat in ("So", "Cs", "Cn"):
                continue
            # Emoji blocks, dingbats, supplemental symbols, skin tones, keycap selectors
            if (0x1F000 <= cp <= 0x1FAFF or 
                0x2600 <= cp <= 0x27BF or 
                0x2300 <= cp <= 0x23FF or 
                0x2B50 <= cp <= 0x2B55 or 
                0xFE00 <= cp <= 0xFE0F or 
                cp == 0x200D):
                continue
            cleaned_chars.append(ch)

        text = "".join(cleaned_chars)

        # 4. Strip exclamation marks: convert terminal '!' to '.', internal '!' to ', '
        text = re.sub(r'[!¡]+(?=\s*$|\s*[\n\r])', '.', text)
        text = re.sub(r'[!¡]+', ', ', text)

        # 5. Normalize punctuation (preserve clean question mark for rising inflection)
        text = re.sub(r'[\,\.\s]*\?[\,\.\s]*', '? ', text)
        text = re.sub(r'\.+', '.', text)
        text = re.sub(r'\,+', ',', text)
        text = re.sub(r'\,(?:\s*[\.,])+', ', ', text)
        text = re.sub(r'\.(?:\s*[\.,])+', '. ', text)

        # 6. Normalize excessive whitespaces and strip dangling edge commas
        text = re.sub(r'\s+', ' ', text).strip()
        text = re.sub(r'^[,\.\s]+', '', text)
        text = re.sub(r'[,\s]+$', '', text)
        return text

    def clean_text(self, text: str) -> str:
        """Backward compatible alias for clean_speech_text."""
        return self.clean_speech_text(text)

    def _get_cache_path(self, text: str, lang: str, emotion: str, pitch: str, rate: str, volume: str) -> Path:
        """Generate deterministic cache file path based on content, preset, emotion, and prosody parameters."""
        preset = self.presets.get(self.active_preset, self.presets["doremi_anime"])
        profile = preset["profiles"].get(lang, preset["profiles"]["hi"])
        sig = f"{text}_{lang}_{self.active_preset}_{profile['voice']}_{pitch}_{rate}_{volume}_{emotion}"
        text_hash = hashlib.md5(sig.encode('utf-8')).hexdigest()
        return self.cache_dir / f"voice_{self.active_preset}_{lang}_{emotion}_{text_hash}.mp3"

    async def _synthesize_neural_audio(self, text: str, voice: str, pitch: str, rate: str, volume: str, output_path: str):
        """Synthesize audio using active preset profile with emotion-adjusted prosody."""
        communicate = edge_tts.Communicate(
            text=text,
            voice=voice,
            pitch=pitch,
            rate=rate,
            volume=volume
        )
        await communicate.save(output_path)

    def speak(self, text: str, lang: str = "hi", block: bool = True, emotion: Optional[str] = None, play_emotion: bool = True):
        """
        Speaks strictly in the requested single language with Bhavatmak (Emotional) intonation:
        - NEVER reads '!' as a symbol or word (converts to natural speech pauses)
        - Questioning: Rising melodic pitch intonation
        - Sad: Subdued lower pitch, slower empathetic cadence
        - Angry: Forceful deeper pitch, aggressive tempo, loud volume boost
        - Excited: Bright energetic pitch and cheerful cadence
        """
        # 1. Detect emotion & SFX from original full text (including emojis & punctuation)
        raw_text = text or ""
        resolved_emotion = emotion if emotion and emotion in EMOTION_OFFSETS else self.detect_dialogue_emotion(raw_text)
        emotion_sfx = detect_emotion_sfx(raw_text) if play_emotion else None

        # 2. Clean speech text: completely strips emojis AND converts '!' to pauses/periods
        cleaned = self.clean_speech_text(raw_text)
        if not cleaned:
            # If text only had emojis or symbols, play SFX without speech
            if emotion_sfx:
                play_sfx(emotion_sfx, async_mode=not block, volume=0.18)
            return

        # 3. Calculate emotion-adjusted acoustic prosody
        supported_langs = ["hi", "gu", "en"]
        target_lang = lang if lang in supported_langs else "hi"
        preset = self.presets.get(self.active_preset, self.presets["doremi_anime"])
        profile = preset["profiles"].get(target_lang, preset["profiles"]["hi"])

        offsets = EMOTION_OFFSETS.get(resolved_emotion, EMOTION_OFFSETS["neutral"])
        adj_pitch = self.adjust_prosody(profile.get("pitch", "+0Hz"), offsets["pitch"], "Hz")
        adj_rate = self.adjust_prosody(profile.get("rate", "+0%"), offsets["rate"], "%")
        adj_volume = self.adjust_prosody(profile.get("volume", "+0%"), offsets["volume"], "%")

        # Visual log badge
        emotion_badges = {
            "questioning": "❓ [QUESTION]",
            "sad": "😢 [SAD/EMPATHY]",
            "angry": "🔥 [ANGRY/POWER]",
            "excited": "🎉 [EXCITED]",
            "neutral": "✨ [NEUTRAL]"
        }
        badge = emotion_badges.get(resolved_emotion, "✨")
        sfx_tag = f" 🎶 [{emotion_sfx}]" if emotion_sfx else ""
        print(f"\n🎀 [{preset['name']} ({target_lang.upper()}) {badge}]: {cleaned}{sfx_tag}")

        cache_file = self._get_cache_path(cleaned, target_lang, resolved_emotion, adj_pitch, adj_rate, adj_volume)

        def _worker():
            self.is_speaking = True
            if callable(self.on_speech_start):
                try:
                    self.on_speech_start()
                except Exception:
                    pass

            try:
                # 1. Synthesize neural audio with emotional prosody if not in cache
                if not cache_file.exists():
                    if HAS_EDGE_TTS:
                        asyncio.run(self._synthesize_neural_audio(
                            text=cleaned,
                            voice=profile["voice"],
                            pitch=adj_pitch,
                            rate=adj_rate,
                            volume=adj_volume,
                            output_path=str(cache_file)
                        ))
                    else:
                        raise RuntimeError("edge_tts not installed")

                # Play via native macOS audio player with steady, clean volume (zero ducking)
                if cache_file.exists() and cache_file.stat().st_size > 0:
                    self._current_process = subprocess.Popen(["afplay", "-v", "1.0", str(cache_file)])
                    self._current_process.wait()
                else:
                    raise RuntimeError("Cached audio invalid")

            except Exception:
                # Clean up invalid/empty cache file if created during failure
                if cache_file.exists() and cache_file.stat().st_size == 0:
                    try:
                        cache_file.unlink()
                    except OSError:
                        pass

                # 2. 100% Local Offline Fallback: native macOS tuned voice matching active preset & emotion
                preset_offline = preset.get("offline_voice", {})
                offline_voice = preset_offline.get(target_lang, "Lekha" if target_lang in ["hi", "gu"] else "Samantha")
                base_rate = preset.get("offline_rate", 185)
                # Apply emotional speed scaling to macOS say
                scaled_rate = int(base_rate * offsets.get("offline_rate_mult", 1.0))
                cmd = ["say", "-v", offline_voice, "-r", str(scaled_rate), cleaned]
                try:
                    self._current_process = subprocess.Popen(cmd)
                    self._current_process.wait()
                except Exception:
                    pass
            finally:
                self._current_process = None
                self.is_speaking = False
                if callable(self.on_speech_stop):
                    try:
                        self.on_speech_stop()
                    except Exception:
                        pass

        if block:
            _worker()
        else:
            t = threading.Thread(target=_worker, daemon=True)
            t.start()

    def stop(self):
        """Interrupt speech immediately and terminate any active audio playback."""
        if self._current_process and self._current_process.poll() is None:
            try:
                self._current_process.terminate()
                self._current_process.wait(timeout=0.2)
            except Exception:
                try:
                    self._current_process.kill()
                except Exception:
                    pass
        self._current_process = None
        self.is_speaking = False
        try:
            subprocess.run(["killall", "afplay"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except Exception:
            pass
        if callable(self.on_speech_stop):
            try:
                self.on_speech_stop()
            except Exception:
                pass

# Singleton
dorami_voice = DoramiVoiceEngine()
doremi_voice = dorami_voice
DoremiVoiceEngine = DoramiVoiceEngine
