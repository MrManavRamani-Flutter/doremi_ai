"""
Sound Effects Engine for Doremi Desktop Companion
Plays anime reaction sounds: sparkles, bubbles, pops, 4D pocket gadget fanfare, clapping applause, and footsteps.
"""

import os
import subprocess
import threading
from pathlib import Path
from typing import Optional

SOUNDS_DIR = Path(__file__).resolve().parent.parent / "assets" / "sounds"

SOUND_MAP = {
    "gadget": SOUNDS_DIR / "gadget_reveal.wav",
    "walk": SOUNDS_DIR / "walk_step.wav",
    "clap": SOUNDS_DIR / "clap.wav",
    "pop": Path("/System/Library/Sounds/Pop.aiff"),
    "tink": Path("/System/Library/Sounds/Tink.aiff"),
    "hero": Path("/System/Library/Sounds/Hero.aiff"),
    "ping": Path("/System/Library/Sounds/Ping.aiff"),
    "purr": Path("/System/Library/Sounds/Purr.aiff"),
    "bottle": Path("/System/Library/Sounds/Bottle.aiff"),
    "glass": Path("/System/Library/Sounds/Glass.aiff"),
    "blow": Path("/System/Library/Sounds/Blow.aiff"),
}

def detect_emotion_sfx(text: str) -> Optional[str]:
    """
    Detects emotional reaction sound effect from raw text & emojis.
    Selects the chronologically earliest emotional cue in the text
    so the sound effect matches the immediate mood/reaction.
    """
    if not text:
        return None

    triggers = [
        ("clap", ["👏", "🎉", "ताली", "વાહ", "બહુ સરસ", "बहुत बढ़िया", "શાબાસ", "शाबाश"]),
        ("gadget", ["🎒", "🪄", "गैजेट", "ગેજેટ", "4D जेब", "4D ખિસ્સા"]),
        ("pop", ["🫣", "👀", "🤭", "😜", "😉", "हीहीही", "હીહીહી", "चुपके", "छोरी", "ચુપકે"]),
        ("tink", ["✨", "🎀", "🌸", "🌟"]),
        ("purr", ["❤️", "💖", "🥰", "प्यार", "વ્હાલ"]),
        ("hero", ["🚨", "⚠️", "📢", "बग", "બગ", "खतरा"]),
        ("ping", ["💡", "👉", "🎯", "ટિપ", "टिप", "सलाह"]),
        ("glass", ["📸", "📷", "चीज़", "ચીઝ", "स्क्रीनशॉट", "સ્ક્રીનશોટ"]),
        ("walk", ["🚶", "ટપ-ટપ", "टप-टप"]),
        ("bottle", ["❓", "🤔", "સોચ", "विचार"]),
    ]

    earliest_idx = len(text) + 1
    selected_sfx = None

    for sfx_name, keywords in triggers:
        for kw in keywords:
            idx = text.find(kw)
            if idx != -1 and idx < earliest_idx:
                earliest_idx = idx
                selected_sfx = sfx_name

    return selected_sfx

def play_sfx(name: str, async_mode: bool = True, volume: float = 0.18):
    """
    Play a sound effect using macOS native afplay with volume scaling.
    """
    sound_path = SOUND_MAP.get(name)
    if not sound_path or not sound_path.exists():
        return

    def _run():
        try:
            cmd = ["afplay", "-v", str(volume), str(sound_path)]
            subprocess.run(cmd, capture_output=True)
        except Exception:
            pass

    if async_mode:
        t = threading.Thread(target=_run, daemon=True)
        t.start()
    else:
        _run()

