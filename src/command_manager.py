"""
Doremi AI - Custom Commands & Feature Registry Manager
Allows users to add, edit, toggle, and delete custom voice & text commands,
as well as explore the catalog of built-in system features.
"""

import json
import time
import uuid
import re
from pathlib import Path
from typing import List, Dict, Any, Optional, Tuple
from src.macos_controller import controller

COMMANDS_FILE = Path(__file__).resolve().parent.parent / "config" / "custom_commands.json"

DEFAULT_CUSTOM_COMMANDS: List[Dict[str, Any]] = [
    {
        "id": "cmd_study_mode",
        "trigger": "स्टडी मोड",
        "match_type": "contains",
        "action_type": "speak",
        "action_target": "",
        "response_hi": "स्टडी मोड चालू हो गया है, सर! पूरा ध्यान पढ़ाई पर दीजिए, मैं आपके साथ हूँ! 📚✨",
        "response_gu": "સ્ટડી મોડ ચાલુ થઈ ગયો છે, સર! પૂરું ધ્યાન ભણવા પર આપો! 📚✨",
        "response_en": "Study mode activated, Sir! Focus on your work, I'm right here! 📚✨",
        "animation": "gadget",
        "enabled": True,
        "created_at": "2026-10-12"
    },
    {
        "id": "cmd_coding_time",
        "trigger": "कोडिंग मोड",
        "match_type": "contains",
        "action_type": "open_app",
        "action_target": "Visual Studio Code",
        "response_hi": "कोडिंग मोड सक्रिय! आपके लिए एडिटर खोल दिया है, सर! 💻🚀",
        "response_gu": "કોડિંગ મોડ સક્રિય! એડિટર ઓપન કરી દીધું છે! 💻🚀",
        "response_en": "Coding mode active! Opening your coding environment now! 💻🚀",
        "animation": "gadget",
        "enabled": True,
        "created_at": "2026-10-12"
    },
    {
        "id": "cmd_good_night",
        "trigger": "गुड नाईट",
        "match_type": "contains",
        "action_type": "speak",
        "action_target": "",
        "response_hi": "शुभ रात्रि सर! मीठे सपने देखिएगा, कल सुबह फिर मिलेंगे! 🌙😴✨",
        "response_gu": "શુભ રાત્રિ સર! સરસ ઊંઘ કરો, કાલે સવારે ફરી મળીશું! 🌙😴✨",
        "response_en": "Good night Sir! Sleep well and sweet dreams! 🌙😴✨",
        "animation": "clap",
        "enabled": True,
        "created_at": "2026-10-12"
    }
]

BUILT_IN_COMMANDS: List[Dict[str, Any]] = [
    {
        "category": "Apps & Web",
        "title": "Open Application",
        "example_hi": "क्रोम खोलो / ओपन क्रोम",
        "example_gu": "ક્રોમ ખોલો",
        "example_en": "Open Chrome",
        "description": "Launches any installed Mac application as a 22nd-century secret tool."
    },
    {
        "category": "Apps & Web",
        "title": "Close Application",
        "example_hi": "क्रोम बंद करो",
        "example_gu": "ક્રોમ બંધ કરો",
        "example_en": "Close Chrome",
        "description": "Gracefully quits open macOS applications."
    },
    {
        "category": "Applications & Tools",
        "title": "22nd-Century Application Launcher",
        "example_hi": "एप्लीकेशन खोलो",
        "example_gu": "એપ્લિકેશન ખોલો",
        "example_en": "Open application",
        "description": "Launches applications with high-tech fanfare and animated presentation."
    },
    {
        "category": "Gadgets & Anime",
        "title": "Clapping Cheer",
        "example_hi": "ताली बजाओ",
        "example_gu": "તાળી પાડો",
        "example_en": "Clap hands",
        "description": "Winks and claps hands with anime cheer sound effects."
    },
    {
        "category": "Gadgets & Anime",
        "title": "Desktop Walk",
        "example_hi": "घूमो / वॉक करो",
        "example_gu": "ચાલો / વોક કરો",
        "example_en": "Walk on desktop",
        "description": "Walks across your desktop screen with synchronized footstep sounds."
    },
    {
        "category": "Gadgets & Anime",
        "title": "Screen-Edge Peeker",
        "example_hi": "चुपके चुपके देखो / पीक करो",
        "example_gu": "ચુપકે ચુપકે જુઓ",
        "example_en": "Peek from edge",
        "description": "Slides and peeks playfully from screen bezels ('Chhori Chhori Chupke Chupke')."
    },
    {
        "category": "Voice Studio",
        "title": "Voice Presets",
        "example_hi": "डोरेमोन की आवाज़ / आवाज़ बदलो",
        "example_gu": "દોરેમોનનો અવાજ",
        "example_en": "Switch voice preset",
        "description": "Switches between Doremi (426Hz), Sweet, Doraemon, Dekisugi, and Nobita Mom."
    },
    {
        "category": "System Controls",
        "title": "Battery Level",
        "example_hi": "बैटरी कितनी है?",
        "example_gu": "બેટરી કેટલી છે?",
        "example_en": "Check battery",
        "description": "Reports current MacBook battery percentage and charging state."
    },
    {
        "category": "System Controls",
        "title": "Volume Adjustment",
        "example_hi": "आवाज़ 60 करो / म्यूट करो",
        "example_gu": "અવાજ વધારો",
        "example_en": "Set volume to 50%",
        "description": "Adjusts macOS system master audio volume level."
    },
    {
        "category": "System Controls",
        "title": "Screenshot",
        "example_hi": "स्क्रीनशॉट लो",
        "example_gu": "સ્ક્રીનશોટ પાડો",
        "example_en": "Take screenshot",
        "description": "Captures instant screen capture to desktop."
    },
    {
        "category": "Diagnostics",
        "title": "Priority Bug Auditor",
        "example_hi": "कोई एक बग बताओ",
        "example_gu": "કોઈ એક બગ બતાવો",
        "example_en": "Audit bugs",
        "description": "Provides priority-sorted (High->Low) bug reviews with turn-taking confirmation."
    }
]

class CommandManager:
    def __init__(self):
        self.commands_path = COMMANDS_FILE
        self.commands_path.parent.mkdir(parents=True, exist_ok=True)
        self._commands = self._load_commands()

    def _load_commands(self) -> List[Dict[str, Any]]:
        """Loads custom commands from JSON or initializes defaults."""
        if not self.commands_path.exists():
            self._save_commands_to_disk(DEFAULT_CUSTOM_COMMANDS)
            return list(DEFAULT_CUSTOM_COMMANDS)

        try:
            with open(self.commands_path, "r", encoding="utf-8") as f:
                data = json.load(f)
            return data if isinstance(data, list) else list(DEFAULT_CUSTOM_COMMANDS)
        except Exception:
            return list(DEFAULT_CUSTOM_COMMANDS)

    def _save_commands_to_disk(self, data: List[Dict[str, Any]]):
        """Persists custom commands list to JSON."""
        try:
            with open(self.commands_path, "w", encoding="utf-8") as f:
                json.dump(data, f, indent=2, ensure_ascii=False)
        except Exception as e:
            print(f"⚠️ Failed to save custom commands: {e}")

    def get_all_custom_commands(self) -> List[Dict[str, Any]]:
        return list(self._commands)

    def get_built_in_commands(self) -> List[Dict[str, Any]]:
        return list(BUILT_IN_COMMANDS)

    def add_command(
        self,
        trigger: str,
        response_hi: str,
        response_gu: str = "",
        response_en: str = "",
        action_type: str = "speak",
        action_target: str = "",
        animation: str = "gadget",
        match_type: str = "contains"
    ) -> Dict[str, Any]:
        """Creates and stores a new custom command."""
        cmd = {
            "id": f"cmd_{uuid.uuid4().hex[:8]}",
            "trigger": trigger.strip(),
            "match_type": match_type,
            "action_type": action_type,
            "action_target": action_target.strip(),
            "response_hi": response_hi.strip(),
            "response_gu": response_gu.strip() if response_gu else response_hi.strip(),
            "response_en": response_en.strip() if response_en else response_hi.strip(),
            "animation": animation,
            "enabled": True,
            "created_at": time.strftime("%Y-%m-%d")
        }
        self._commands.append(cmd)
        self._save_commands_to_disk(self._commands)
        return cmd

    def update_command(self, cmd_id: str, updates: Dict[str, Any]) -> bool:
        """Updates fields of an existing custom command."""
        for cmd in self._commands:
            if cmd["id"] == cmd_id:
                cmd.update(updates)
                self._save_commands_to_disk(self._commands)
                return True
        return False

    def delete_command(self, cmd_id: str) -> bool:
        """Deletes a custom command by ID."""
        initial_len = len(self._commands)
        self._commands = [c for c in self._commands if c["id"] != cmd_id]
        if len(self._commands) < initial_len:
            self._save_commands_to_disk(self._commands)
            return True
        return False

    def toggle_command(self, cmd_id: str) -> bool:
        """Toggles enable/disable state of a custom command."""
        for cmd in self._commands:
            if cmd["id"] == cmd_id:
                cmd["enabled"] = not cmd.get("enabled", True)
                self._save_commands_to_disk(self._commands)
                return cmd["enabled"]
        return False

    def match_custom_command(self, query: str, lang: str = "hi") -> Optional[Tuple[str, bool, str]]:
        """
        Matches user query against custom commands.
        Returns:
            (response_text, should_exit, animation) or None
        """
        if not query:
            return None

        q_clean = query.strip().lower()

        for cmd in self._commands:
            if not cmd.get("enabled", True):
                continue

            trigger = cmd.get("trigger", "").strip().lower()
            if not trigger:
                continue

            matched = False
            if cmd.get("match_type") == "exact":
                matched = (q_clean == trigger)
            else: # contains
                matched = (trigger in q_clean or q_clean in trigger)

            if matched:
                # Select response for current language
                if lang == "gu":
                    resp = cmd.get("response_gu") or cmd.get("response_hi")
                elif lang == "en":
                    resp = cmd.get("response_en") or cmd.get("response_hi")
                else:
                    resp = cmd.get("response_hi") or cmd.get("response_en") or "कमांड पूरा किया!"

                action = cmd.get("action_type", "speak")
                target = cmd.get("action_target", "").strip()

                # Execute action
                if action == "open_app" and target:
                    controller.open_app(target)
                elif action == "open_url" and target:
                    url = target if target.startswith("http") else f"https://{target}"
                    controller.open_url(url)
                elif action == "shell" and target:
                    try:
                        import subprocess
                        subprocess.Popen(target, shell=True)
                    except Exception as e:
                        print(f"Shell action error: {e}")

                anim = cmd.get("animation", "speaking")
                return resp, False, anim

        return None

# Global Singleton
command_manager = CommandManager()
