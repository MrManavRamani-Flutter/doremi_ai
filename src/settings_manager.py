"""
Doremi AI - Persistent User Settings Manager
Provides persistent JSON-backed settings with real-time change observer notifications.
"""

import json
from pathlib import Path
from typing import Dict, Any, Callable, List

SETTINGS_FILE = Path(__file__).resolve().parent.parent / "config" / "user_settings.json"

DEFAULT_SETTINGS: Dict[str, Any] = {
    # Language
    "language": "hi",                 # "hi" (Hindi, default), "gu" (Gujarati), "en" (English)
    "greet_on_startup": True,

    # Voice & Audio
    "voice_preset": "doremi_anime",   # "doremi_anime", "doremi_sweet", "doraemon", "dekisugi", "nobita_mom"
    "speech_rate": 185,               # Words per minute (120 - 240)
    "speech_volume": 1.0,             # 0.2 - 1.0
    "pitch_offset": 0,                # -30 to +50 Hz
    "sfx_enabled": True,              # Foley anime sound effects
    "sfx_volume": 0.18,               # 0.05 - 0.50

    # Appearance & Theme
    "theme_appearance": "dark",       # "dark", "light", "system"
    "theme_accent": "pink",           # "pink", "blue", "purple", "green", "amber"
    "default_mode": "ui",             # "ui" (Full Dashboard), "pet" (Shimeji Pet)

    # Microphone & AI Listener
    "energy_threshold": 220,          # Microphone sensitivity (150 - 450)
    "auto_listen": True,              # Hands-free continuous listening
    "cloud_fallback": True,           # High-reliability Google Speech fallback
    "peeker_animation": True,         # Screen-edge peeking ("chhori chhori chupke chupke")

    # Assistant Persona
    "assistant_name": "Doremi",
    "user_name": "Sir",
}

class SettingsManager:
    def __init__(self):
        self.settings_path = SETTINGS_FILE
        self.settings_path.parent.mkdir(parents=True, exist_ok=True)
        self._settings = self._load_settings()
        self._observers: List[Callable[[Dict[str, Any]], None]] = []

    def _load_settings(self) -> Dict[str, Any]:
        """Loads settings from JSON or creates defaults."""
        if not self.settings_path.exists():
            self._save_settings_to_disk(DEFAULT_SETTINGS)
            return dict(DEFAULT_SETTINGS)

        try:
            with open(self.settings_path, "r", encoding="utf-8") as f:
                data = json.load(f)
            # Fill any missing default keys
            updated = False
            for k, v in DEFAULT_SETTINGS.items():
                if k not in data:
                    data[k] = v
                    updated = True
            if updated:
                self._save_settings_to_disk(data)
            return data
        except Exception:
            return dict(DEFAULT_SETTINGS)

    def _save_settings_to_disk(self, data: Dict[str, Any]):
        """Persists settings dictionary to JSON file."""
        try:
            with open(self.settings_path, "w", encoding="utf-8") as f:
                json.dump(data, f, indent=2, ensure_ascii=False)
        except Exception as e:
            print(f"⚠️ Failed to save settings: {e}")

    def get(self, key: str, default: Any = None) -> Any:
        """Retrieves a single setting value."""
        return self._settings.get(key, default if default is not None else DEFAULT_SETTINGS.get(key))

    def get_all(self) -> Dict[str, Any]:
        """Returns a copy of all current settings."""
        return dict(self._settings)

    def set(self, key: str, value: Any):
        """Sets a single setting and notifies observers."""
        self._settings[key] = value
        self._save_settings_to_disk(self._settings)
        self._notify_observers()

    def update(self, updates: Dict[str, Any]):
        """Updates multiple settings simultaneously."""
        self._settings.update(updates)
        self._save_settings_to_disk(self._settings)
        self._notify_observers()

    def reset_to_defaults(self):
        """Resets all settings to factory defaults."""
        self._settings = dict(DEFAULT_SETTINGS)
        self._save_settings_to_disk(self._settings)
        self._notify_observers()

    def subscribe(self, callback: Callable[[Dict[str, Any]], None]):
        """Registers a callback to receive setting change notifications."""
        if callback not in self._observers:
            self._observers.append(callback)

    def _notify_observers(self):
        for cb in self._observers:
            try:
                cb(self._settings)
            except Exception:
                pass

# Global Singleton
settings_manager = SettingsManager()
