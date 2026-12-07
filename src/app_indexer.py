"""
System Application Auto-Discovery & Indexing Engine for macOS
Discovers, indexes, and normalizes all installed macOS applications on startup.
Maps English names, Hindi transliterations, and colloquial aliases to actual system app bundles.
"""

import os
import json
import subprocess
from pathlib import Path
from typing import Dict, List, Optional, Any

CACHE_FILE = Path(__file__).resolve().parent.parent / "cache" / "system_apps.json"

class AppIndexer:
    def __init__(self):
        self.apps_by_name: Dict[str, Dict[str, Any]] = {}
        self.alias_to_app: Dict[str, str] = {}
        self._is_indexed = False
        CACHE_FILE.parent.mkdir(parents=True, exist_ok=True)

    def scan_and_index(self, force_refresh: bool = False) -> int:
        """
        Scans all macOS application directories and Spotlight index.
        Returns the total count of discovered applications.
        """
        if self._is_indexed and not force_refresh:
            return len(self.apps_by_name)

        discovered: Dict[str, Dict[str, Any]] = {}

        # 1. Standard application search locations
        search_dirs = [
            Path("/Applications"),
            Path("/System/Applications"),
            Path("/System/Applications/Utilities"),
            Path.home() / "Applications"
        ]

        for s_dir in search_dirs:
            if not s_dir.exists():
                continue
            try:
                for entry in s_dir.iterdir():
                    if entry.name.endswith(".app"):
                        app_name = entry.stem
                        discovered[app_name] = {
                            "name": app_name,
                            "path": str(entry),
                            "bundle_name": entry.name
                        }
            except Exception:
                pass

        # 2. Spotlight fast query for all registered application bundles
        try:
            cmd = ["mdfind", "kMDItemContentType == 'com.apple.application-bundle'"]
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
            if res.returncode == 0:
                for line in res.stdout.strip().split("\n"):
                    p = Path(line.strip())
                    if p.name.endswith(".app") and p.exists():
                        # Exclude deeply nested internal frameworks or plugins
                        if any(x in str(p) for x in ["/Library/", "/Contents/", "/PlugIns/"]):
                            continue
                        app_name = p.stem
                        if app_name not in discovered:
                            discovered[app_name] = {
                                "name": app_name,
                                "path": str(p),
                                "bundle_name": p.name
                            }
        except Exception:
            pass

        self.apps_by_name = discovered
        self._build_aliases()
        self._is_indexed = True

        # Save cache for instant retrieval
        try:
            with open(CACHE_FILE, "w", encoding="utf-8") as f:
                json.dump(self.apps_by_name, f, ensure_ascii=False, indent=2)
        except Exception:
            pass

        print(f"🔍 [App Indexer] Successfully indexed {len(self.apps_by_name)} macOS applications on this system.")
        return len(self.apps_by_name)

    def _build_aliases(self):
        """Creates multilingual and colloquial lookup keys for every indexed application."""
        self.alias_to_app.clear()

        # Common standard aliases
        predefined_aliases = {
            "Google Chrome": ["chrome", "google chrome", "क्रोम", "गूगल क्रोम", "બ્રાઉઝર", "browser", "internet"],
            "Safari": ["safari", "सफारी", "સફારી", "apple browser"],
            "Visual Studio Code": ["vs code", "vscode", "code", "एडिटर", "विजुअल स्टूडियो कोड", "કોડિંગ", "editor"],
            "Finder": ["finder", "फाइंडर", "ફાઇન્ડર", "files", "my mac"],
            "Terminal": ["terminal", "कमांड लाइन", "टर्मिनल", "ಟರ್ಮಿನಲ್", "console"],
            "System Settings": ["settings", "preferences", "सिस्टम सेटिंग्स", "સેટિંગ્સ", "config"],
            "Calculator": ["calculator", "कैल्कुलेटर", "ગણતરી", "calc"],
            "Notes": ["notes", "नोट्स", "નોટ્સ", "notepad"],
            "Calendar": ["calendar", "कैलेंडर", "કેલેન્ડર"],
            "Mail": ["mail", "ईमेल", "મેલ", "email"],
            "Music": ["music", "म्यूजिक", "સંગીત", "songs", "gana"],
            "Photos": ["photos", "फोटो", "તસવીરો", "gallery"],
            "Messages": ["messages", "मैसेज", "મેસેજ", "imessage"],
            "WhatsApp": ["whatsapp", "व्हाट्सएप", "વ્હોટ્સએપ"],
            "Telegram": ["telegram", "टेलीग्राम"],
            "Slack": ["slack", "स्लैक"],
            "Xcode": ["xcode", "एक्सकोड"]
        }

        for app_name in self.apps_by_name:
            low = app_name.lower()
            self.alias_to_app[low] = app_name
            # Strip non-alphanumeric
            norm = "".join(c for c in low if c.isalnum() or c == " ").strip()
            self.alias_to_app[norm] = app_name
            no_spaces = norm.replace(" ", "")
            self.alias_to_app[no_spaces] = app_name

        for target_app, aliases in predefined_aliases.items():
            if target_app in self.apps_by_name:
                for a in aliases:
                    self.alias_to_app[a.lower()] = target_app

    def find_app(self, query: str) -> Optional[Dict[str, Any]]:
        """Finds matching installed application from user query."""
        if not self._is_indexed:
            self.scan_and_index()

        q = query.strip().lower()
        if not q:
            return None

        # Guard against common conversational/confirmation words matching as app names
        ignored_words = {
            "ha", "haa", "haan", "han", "yes", "no", "na", "ok", "okay", "theek", "thik",
            "kardo", "kar do", "karo", "do", "in", "on", "at", "to", "is", "it", "me", "pe",
            "ka", "ki", "ke", "ko", "aur", "ya", "koi", "kuch", "ek", "nahi", "nahin",
            "हाँ", "हां", "ना", "नहीं", "हा", "ના", "નહીં", "ઠીક", "બરાબર"
        }
        if q in ignored_words:
            return None

        # Direct alias match
        if q in self.alias_to_app:
            target = self.alias_to_app[q]
            return self.apps_by_name.get(target)

        # Clean query
        q_norm = "".join(c for c in q if c.isalnum() or c == " ").strip()
        if not q_norm or q_norm in ignored_words:
            return None

        if q_norm in self.alias_to_app:
            target = self.alias_to_app[q_norm]
            return self.apps_by_name.get(target)

        # Prefix or exact word-boundary match in app names
        for app_name, app_info in self.apps_by_name.items():
            app_lower = app_name.lower()
            if app_lower == q_norm:
                return app_info
            if app_lower.startswith(q_norm + " ") or app_lower.startswith(q_norm):
                if len(q_norm) >= 3:
                    return app_info
            # Whole word match inside app name (e.g. "Sharing" in "Screen Sharing", but never "ha" in "Sharing")
            app_words = re.findall(r'[a-zA-Z0-9]+', app_lower)
            if q_norm in app_words:
                return app_info

        # Substring search only for specific, descriptive queries (length >= 4)
        if len(q_norm) >= 4:
            for app_name, app_info in self.apps_by_name.items():
                if q_norm in app_name.lower():
                    return app_info

        return None

    def get_summary(self, lang: str = "hi") -> str:
        """Returns localized summary of discovered system applications."""
        count = len(self.apps_by_name)
        if count == 0:
            count = self.scan_and_index()

        if lang == "gu":
            return f"સર, તમારી સિસ્ટમમાં કુલ {count} એપ્લિકેશન્સ મળી આવી છે."
        elif lang == "hi":
            return f"सर, आपके सिस्टम में कुल {count} एप्लीकेशन उपलब्ध हैं।"
        else:
            return f"Sir, I have indexed {count} installed applications on this Mac."

    def get_all_apps(self) -> Dict[str, Dict[str, Any]]:
        """Returns dict of all indexed applications."""
        if not self._is_indexed:
            self.scan_and_index()
        return self.apps_by_name

# Global Singleton
app_indexer = AppIndexer()
