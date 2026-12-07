"""
macOS System Controller
Handles all deep OS integrations: app opening, quitting, system volume, battery, system status, etc.
"""

import os
import glob
import re
import json
import subprocess
import psutil
from pathlib import Path
from typing import Optional, Dict, Tuple, List, Any, Union
from datetime import datetime
import time
import config

WEB_APPS: Dict[str, Tuple[str, str]] = {
    "whatsapp": ("WhatsApp Web", "https://web.whatsapp.com"),
    "व्हाट्सएप": ("WhatsApp Web", "https://web.whatsapp.com"),
    "વ્હોટ્સએપ": ("WhatsApp Web", "https://web.whatsapp.com"),
    "વોટ્સએપ": ("WhatsApp Web", "https://web.whatsapp.com"),
    "spotify": ("Spotify Web", "https://open.spotify.com"),
    "स्पॉटिफाई": ("Spotify Web", "https://open.spotify.com"),
    "સ્પોટિફાઇ": ("Spotify Web", "https://open.spotify.com"),
    "chatgpt": ("ChatGPT", "https://chatgpt.com"),
    "चैटजीपीटी": ("ChatGPT", "https://chatgpt.com"),
    "chat gpt": ("ChatGPT", "https://chatgpt.com"),
    "openai": ("ChatGPT", "https://chatgpt.com"),
    "instagram": ("Instagram", "https://instagram.com"),
    "इन्स्टाग्राम": ("Instagram", "https://instagram.com"),
    "ઇન્સ્ટાગ્રામ": ("Instagram", "https://instagram.com"),
    "insta": ("Instagram", "https://instagram.com"),
    "facebook": ("Facebook", "https://facebook.com"),
    "फेसबुक": ("Facebook", "https://facebook.com"),
    "telegram": ("Telegram Web", "https://web.telegram.org"),
    "टेलीग्राम": ("Telegram Web", "https://web.telegram.org"),
    "twitter": ("X (Twitter)", "https://x.com"),
    "ट्विटर": ("X (Twitter)", "https://x.com"),
    "x": ("X", "https://x.com"),
    "netflix": ("Netflix", "https://netflix.com"),
    "नेटफ्लिक्स": ("Netflix", "https://netflix.com"),
    "youtube": ("YouTube", "https://youtube.com"),
    "युटुब": ("YouTube", "https://youtube.com"),
    "यूट्यूब": ("YouTube", "https://youtube.com"),
    "युट्यूब": ("YouTube", "https://youtube.com"),
    "gmail": ("Gmail", "https://mail.google.com"),
    "जीमेल": ("Gmail", "https://mail.google.com"),
    "google": ("Google Search", "https://google.com"),
    "गूगल": ("Google Search", "https://google.com"),
    "ગુગલ": ("Google Search", "https://google.com"),
    "canva": ("Canva", "https://canva.com"),
    "कैनवा": ("Canva", "https://canva.com"),
    "figma": ("Figma", "https://figma.com"),
    "फिग्मा": ("Figma", "https://figma.com"),
    "linkedin": ("LinkedIn", "https://linkedin.com"),
    "लिंक्डइन": ("LinkedIn", "https://linkedin.com"),
    "reddit": ("Reddit", "https://reddit.com"),
    "रेडिट": ("Reddit", "https://reddit.com"),
    "meet": ("Google Meet", "https://meet.google.com"),
    "google meet": ("Google Meet", "https://meet.google.com"),
    "गूगल मीट": ("Google Meet", "https://meet.google.com"),
    "drive": ("Google Drive", "https://drive.google.com"),
    "google drive": ("Google Drive", "https://drive.google.com"),
    "docs": ("Google Docs", "https://docs.google.com"),
    "google docs": ("Google Docs", "https://docs.google.com"),
    "sheets": ("Google Sheets", "https://sheets.google.com"),
    "google sheets": ("Google Sheets", "https://sheets.google.com"),
}

class MacOSController:
    def __init__(self):
        self._installed_apps: Dict[str, str] = {}
        self.refresh_installed_apps()

    def refresh_installed_apps(self):
        """Scan macOS application directories to index installed apps."""
        apps = {}
        search_dirs = [
            "/Applications",
            "/System/Applications",
            "/System/Applications/Utilities",
            os.path.expanduser("~/Applications")
        ]
        for folder in search_dirs:
            if os.path.isdir(folder):
                for path in glob.glob(f"{folder}/*.app"):
                    base_name = os.path.basename(path).replace(".app", "")
                    apps[base_name.lower()] = base_name
        self._installed_apps = apps

    def _is_app_installed(self, app_name: str) -> bool:
        """Checks if application exists in index or filesystem."""
        if app_name.lower() in self._installed_apps:
            return True
        for folder in ["/Applications", "/System/Applications", "/System/Applications/Utilities"]:
            if os.path.exists(f"{folder}/{app_name}.app"):
                return True
        return False

    def clean_app_query(self, query: str) -> str:
        """Strips filler words and action verbs using word boundaries to avoid mutilating words like 'whatsapp'."""
        q = query.lower().strip()
        verbs = [
            r'\bopen\b', r'\blaunch\b', r'\bstart\b', r'\brun\b', r'\bplease\b', r'\bcan you\b',
            r'\bkholo\b', r'\bkhol\b', r'\bkhol do\b', r'\bkholna\b', r'\bkholke\b',
            r'\bchalu karo\b', r'\bchalu kar do\b', r'\bchalu\b', r'\bkaro\b', r'\bkar do\b',
            r'\bkarna hai\b', r'\bchahiye\b', r'\bde do\b', r'\blao\b', r'\bdikhao\b',
            r'\bmujhe\b', r'\bmera\b', r'\bmeri\b', r'\bhumara\b', r'\bhume\b', r'\bbhai\b', r'\byaar\b', r'\bsir\b', r'\bdoremi\b',
            r'\bthe\b', r'\ba\b', r'\ban\b',
            r'\bapplication\b', r'\bsoftware\b', r'\bapp\b', r'\bprogram\b',
            r'\bya\b', r'\byaa\b', r'\bor\b', r'\band\b', r'\bko\b', r'\bka\b', r'\bki\b', r'\bke\b', r'\bto\b', r'\bvali\b', r'\bvala\b', r'\bvale\b',
            r'खोलो', r'ओपन करो', r'ओपन', r'चालू करो', r'चालू कर दो', r'चालू', r'शुरू करो',
            r'एप्लिकेशन', r'ऐप', r'सॉफ्टवेयर', r'सॉफ़्टवेयर', r'खोल दो', r'खोल के दो', r'खोल',
            r'કરી આપો', r'કરી દો', r'ખોલો', r'ચાલુ કરો', r'ઓપન', r'શરૂ કરો', r'એપ્લિકેશન', r'સોફ્ટવેર'
        ]
        res = q
        for v in verbs:
            res = re.sub(v, ' ', res, flags=re.IGNORECASE)
        res = re.sub(r'[\?!,\.।]', '', res)
        return re.sub(r'\s+', ' ', res).strip()

    def resolve_app_name(self, query: str) -> Optional[str]:
        """Resolves colloquial spoken name into the exact macOS application name."""
        q = query.lower().strip()
        clean_q = self.clean_app_query(q)

        # Guard against conversational/confirmation words matching as app names
        ignored_tokens = {
            "ha", "haa", "haan", "han", "yes", "no", "na", "ok", "okay", "theek", "thik",
            "kardo", "kar do", "karo", "do", "in", "on", "at", "to", "is", "it", "me", "pe",
            "ka", "ki", "ke", "ko", "aur", "ya", "koi", "kuch", "ek", "nahi", "nahin",
            "chalega", "bilkul", "sahi", "haanji", "haji",
            "हाँ", "हां", "ना", "नहीं", "हा", "ના", "નહીં", "ઠીક", "બરાબર", "ચાલશે", "સારું"
        }
        if q in ignored_tokens or clean_q in ignored_tokens:
            return None

        # 0. Check auto-discovered app indexer first
        try:
            from src.app_indexer import app_indexer
            found = app_indexer.find_app(clean_q) or app_indexer.find_app(q)
            if found:
                return found["name"]
        except Exception:
            pass

        # 1. Exact match on cleaned string or original string in aliases
        if clean_q in config.APP_ALIASES:
            target = config.APP_ALIASES[clean_q]
            if self._is_app_installed(target):
                return target
            if target == "Visual Studio Code" and "antigravity ide" in self._installed_apps:
                return "Antigravity IDE"
            return target

        if q in config.APP_ALIASES:
            target = config.APP_ALIASES[q]
            if self._is_app_installed(target):
                return target
            if target == "Visual Studio Code" and "antigravity ide" in self._installed_apps:
                return "Antigravity IDE"
            return target

        # 2. Check multi-word alias containment (sorted by key length descending)
        sorted_aliases = sorted(config.APP_ALIASES.items(), key=lambda x: len(x[0]), reverse=True)
        for alias_key, app_target in sorted_aliases:
            if len(alias_key) <= 3 and alias_key != clean_q:
                continue
            if re.search(r'\b' + re.escape(alias_key) + r'\b', clean_q) or re.search(r'\b' + re.escape(alias_key) + r'\b', q):
                if self._is_app_installed(app_target):
                    return app_target
                if app_target == "Visual Studio Code" and "antigravity ide" in self._installed_apps:
                    return "Antigravity IDE"
                return app_target

        # 3. Check exact match in indexed apps
        if clean_q in self._installed_apps:
            return self._installed_apps[clean_q]
        if q in self._installed_apps:
            return self._installed_apps[q]

        # 4. Check partial match (only for substantive terms >= 4 characters, or exact word boundary)
        for low_name, real_name in self._installed_apps.items():
            if clean_q:
                if len(clean_q) >= 4 and clean_q in low_name:
                    return real_name
                if re.search(r'\b' + re.escape(clean_q) + r'\b', low_name):
                    return real_name
            if len(q) >= 4 and q in low_name:
                return real_name

        return None

    def smart_open_app(self, app_query: str) -> Tuple[bool, str, str]:
        """
        Smart Application Launcher:
        1. Checks local installed macOS apps via exact and fuzzy matching.
        2. If local app found: launches via 'open -a'.
        3. If not locally installed, checks popular Web Apps (WhatsApp, Spotify, ChatGPT, Instagram, etc.) and opens in browser.
        4. If not in web apps, falls back to opening official search/page so user is never rejected.
        Returns: (success: bool, app_label: str, launch_type: 'local' | 'web' | 'fallback')
        """
        clean_q = self.clean_app_query(app_query)
        target_name = clean_q if clean_q else app_query.strip()

        # 1. Try resolving to local app
        resolved_local = self.resolve_app_name(target_name) or self.resolve_app_name(app_query)
        if resolved_local:
            try:
                res = subprocess.run(["open", "-a", resolved_local], capture_output=True, text=True)
                if res.returncode == 0:
                    return True, resolved_local, "local"
            except Exception:
                pass

        # 2. Check if query is in WEB_APPS
        low_target = target_name.lower()
        low_query = app_query.lower()
        for k, (web_label, web_url) in WEB_APPS.items():
            if len(k) <= 2:
                if re.search(r'\b' + re.escape(k) + r'\b', low_target) or re.search(r'\b' + re.escape(k) + r'\b', low_query):
                    self.open_url(web_url)
                    return True, web_label, "web"
            else:
                if k == low_target or k in low_target or k in low_query:
                    self.open_url(web_url)
                    return True, web_label, "web"

        # 3. Check Spotlight fast search via mdfind for any app matching query
        try:
            mdfind_cmd = ["mdfind", f"kMDItemContentType == 'com.apple.application-bundle' && kMDItemFSName == '*{target_name}*'c"]
            mres = subprocess.run(mdfind_cmd, capture_output=True, text=True, timeout=3)
            if mres.returncode == 0 and mres.stdout.strip():
                first_app = mres.stdout.strip().split("\n")[0]
                if os.path.exists(first_app):
                    subprocess.run(["open", first_app])
                    app_name = os.path.basename(first_app).replace(".app", "")
                    return True, app_name, "local"
        except Exception:
            pass

        # 4. If application is neither installed nor in known web apps, return not found cleanly without opening browser
        return False, target_name, "not_found"

    def open_app(self, app_query: str) -> Tuple[bool, str]:
        """Opens an application on macOS (backward-compatible)."""
        success, label, _ = self.smart_open_app(app_query)
        if success:
            return True, f"Opened {label}"
        return False, f"Could not find or launch {app_query}"

    def get_chrome_profiles(self) -> List[str]:
        """Fetches active Google Chrome profile names from Chrome's Profiles menu via AppleScript."""
        script = '''
        tell application "System Events"
            if exists (process "Google Chrome") then
                tell process "Google Chrome"
                    tell menu "Profiles" of menu bar item "Profiles" of menu bar 1
                        set allItems to name of every menu item
                        set cleanList to {}
                        repeat with itemRef in allItems
                            if itemRef is not missing value and itemRef is not "" and itemRef does not contain "…" then
                                set end of cleanList to (itemRef as text)
                            end if
                        end repeat
                        return cleanList
                    end tell
                end tell
            end if
        end tell
        return {}
        '''
        try:
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
            raw = res.stdout.strip()
            if raw:
                items = [x.strip() for x in raw.split(",") if x.strip()]
                return items
        except Exception:
            pass
        return ["Pure", "doremi_", "rama", "Manav"]

    def open_chrome_profile(self, profile_query: str) -> Tuple[bool, str, str]:
        """
        Switches or opens Google Chrome with the requested user profile (e.g. 'Pure Pixel', 'Pure', 'doremi', 'Manav', 'rama').
        Uses AppleScript to interact with Chrome's native 'Profiles' menu.
        Returns (success, resolved_display_name, raw_menu_name).
        """
        q = profile_query.lower().strip()

        # Mapping for spoken terms to Chrome menu item substring and friendly display labels
        PROFILE_MAP = {
            "pure pixel": ("Pure", "Pure Pixel"),
            "purepixel": ("Pure", "Pure Pixel"),
            "pure": ("Pure", "Pure Pixel"),
            "pixel": ("Pure", "Pure Pixel"),
            "प्योर पिक्सल": ("Pure", "Pure Pixel"),
            "प्योर पिक्सेल": ("Pure", "Pure Pixel"),
            "प्योर": ("Pure", "Pure Pixel"),
            "પ્યોર પિક્સેલ": ("Pure", "Pure Pixel"),
            "પ્યોર": ("Pure", "Pure Pixel"),

            "doremi": ("doremi_", "doremi_"),
            "doremi_": ("doremi_", "doremi_"),
            "डोरेमी": ("doremi_", "doremi_"),
            "દોરેમી": ("doremi_", "doremi_"),

            "rama rajan": ("rama", "rama rajan"),
            "rama": ("rama", "rama rajan"),
            "रामा": ("rama", "rama rajan"),
            "રામા": ("rama", "rama rajan"),

            "manav patel": ("Manav (Manav patel", "Manav (patel)"),
            "manav rmi": ("Manav (Manav rmi)", "Manav rmi"),
            "your chrome": ("Manav (Your Chrome)", "Your Chrome"),
            "योर क्रोम": ("Manav (Your Chrome)", "Your Chrome"),
            "manav": ("Manav", "Manav"),
            "मानव": ("Manav", "Manav"),
        }

        target_menu = None
        display_label = None

        for alias, (menu_key, disp) in PROFILE_MAP.items():
            if alias in q or q in alias:
                target_menu = menu_key
                display_label = disp
                break

        if not target_menu:
            # Fallback to direct query term
            target_menu = q
            display_label = profile_query.strip().title()

        # 1. Ensure Google Chrome is running
        check = subprocess.run(["pgrep", "-x", "Google Chrome"], capture_output=True, text=True)
        if not check.stdout.strip():
            subprocess.run(["open", "-a", "Google Chrome"])
            time.sleep(0.6)

        # 2. AppleScript to click target profile in Profiles menu
        escaped_key = target_menu.replace('"', '\\"')
        script = f'''
        tell application "Google Chrome" to activate
        delay 0.2
        tell application "System Events"
            tell process "Google Chrome"
                set pMenu to menu "Profiles" of menu bar item "Profiles" of menu bar 1
                set itemNames to name of every menu item of pMenu
                repeat with mName in itemNames
                    if mName is not missing value and (mName as text) contains "{escaped_key}" then
                        click menu item (mName as text) of pMenu
                        return (mName as text)
                    end if
                end repeat
                return "NOT_FOUND"
            end tell
        end tell
        '''
        try:
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
            out = res.stdout.strip()
            if out and out != "NOT_FOUND":
                return True, display_label, out
            return False, display_label, "Profile not found in Chrome menu"
        except Exception as e:
            return False, display_label, str(e)

    def open_url_in_chrome(self, site_or_url: str) -> Tuple[bool, str, int]:
        """
        Opens a specific URL or site in Google Chrome.
        If a tab with that site already exists, switches to it; otherwise opens a new tab.
        Returns (success, page_title, tab_index).
        """
        site = site_or_url.strip()
        if not site.startswith("http://") and not site.startswith("https://"):
            full_url = f"https://{site}" if "." in site else f"https://www.{site}.com"
        else:
            full_url = site

        escaped_url = full_url.replace('"', '\\"')
        clean_key = site.replace("https://", "").replace("http://", "").replace("www.", "").split(".")[0].lower()

        script = f'''
        tell application "Google Chrome"
            activate
            if (count of windows) is 0 then
                make new window
                set URL of active tab of window 1 to "{escaped_url}"
                delay 0.5
                return "1__SPLIT__" & (title of active tab of window 1)
            end if

            tell window 1
                set tabCount to count of tabs
                repeat with i from 1 to tabCount
                    set tURL to (URL of item i of tabs) as text
                    set tTitle to (title of item i of tabs) as text
                    if tURL contains "{clean_key}" or tTitle contains "{clean_key}" then
                        set active tab index to i
                        return (i as text) & "__SPLIT__" & tTitle
                    end if
                end repeat

                make new tab with properties {{URL:"{escaped_url}"}}
                delay 0.5
                set newIdx to count of tabs
                return (newIdx as text) & "__SPLIT__" & (title of active tab)
            end tell
        end tell
        '''
        try:
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
            out = res.stdout.strip()
            if "__SPLIT__" in out:
                idx_str, title = out.split("__SPLIT__", 1)
                return True, title.strip() or site_or_url, int(idx_str)
            return True, site_or_url, 1
        except Exception as e:
            return False, str(e), 0

    def switch_chrome_tab(self, target: Any) -> Tuple[bool, str, int]:
        """
        Switches Chrome's active tab by index (1-based int), 'last', or search keyword (title/URL).
        Returns (success, tab_title, tab_index).
        """
        script = '''
        tell application "Google Chrome"
            activate
            if (count of windows) is 0 then
                return "ERROR__SPLIT__No open Chrome windows"
            end if
            tell window 1
                set tabCount to count of tabs
        '''
        if isinstance(target, int):
            script += f'''
                set targetIdx to {target}
                if targetIdx < 1 then set targetIdx to 1
                if targetIdx > tabCount then set targetIdx to tabCount
                set active tab index to targetIdx
                return (targetIdx as text) & "__SPLIT__" & (title of active tab)
            '''
        elif str(target).lower() == "last":
            script += '''
                set active tab index to tabCount
                return (tabCount as text) & "__SPLIT__" & (title of active tab)
            '''
        else:
            escaped = str(target).replace('"', '\\"').lower()
            script += f'''
                repeat with i from 1 to tabCount
                    set tTitle to (title of item i of tabs) as text
                    set tURL to (URL of item i of tabs) as text
                    set lowTitle to do shell script "echo " & quoted form of tTitle & " | tr '[:upper:]' '[:lower:]'"
                    set lowURL to do shell script "echo " & quoted form of tURL & " | tr '[:upper:]' '[:lower:]'"
                    if lowTitle contains "{escaped}" or lowURL contains "{escaped}" then
                        set active tab index to i
                        return (i as text) & "__SPLIT__" & tTitle
                    end if
                end repeat
                return "ERROR__SPLIT__Tab not found"
            '''
        script += '''
            end tell
        end tell
        '''
        try:
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
            out = res.stdout.strip()
            if "__SPLIT__" in out:
                p1, p2 = out.split("__SPLIT__", 1)
                if p1 == "ERROR":
                    return False, p2, 0
                return True, p2.strip(), int(p1)
            return False, "Could not switch tab", 0
        except Exception as e:
            return False, str(e), 0

    def get_chrome_tabs(self) -> List[Dict[str, Any]]:
        """Returns all open tab titles, URLs, and active status in Google Chrome."""
        script = '''
        tell application "Google Chrome"
            if (count of windows) is 0 then
                return ""
            end if
            tell window 1
                set tabCount to count of tabs
                set activeIdx to active tab index
                set outText to (tabCount as text) & "|||" & (activeIdx as text) & "|||"
                repeat with i from 1 to tabCount
                    set tTitle to (title of item i of tabs) as text
                    set tURL to (URL of item i of tabs) as text
                    set outText to outText & (tTitle & "::: " & tURL & "___")
                end repeat
                return outText
            end tell
        end tell
        '''
        try:
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
            raw = res.stdout.strip()
            if not raw or "|||" not in raw:
                return []
            parts = raw.split("|||")
            active_idx = int(parts[1])
            tabs_raw = parts[2].split("___")
            results = []
            for idx, item in enumerate(tabs_raw):
                if not item.strip():
                    continue
                t_parts = item.split(":::", 1)
                title = t_parts[0].strip() if len(t_parts) > 0 else f"Tab {idx+1}"
                url = t_parts[1].strip() if len(t_parts) > 1 else ""
                results.append({
                    "index": idx + 1,
                    "title": title,
                    "url": url,
                    "is_active": (idx + 1 == active_idx)
                })
            return results
        except Exception:
            return []

    def get_screen_analysis(self, target_app: str = None) -> Dict[str, Any]:
        """
        Reads and analyzes current screen: frontmost app or specific target app,
        focused window title, all open windows, running applications, and Chrome tabs/URLs.
        """
        resolved_app = self.resolve_app_name(target_app) if target_app else None
        target_name = resolved_app if resolved_app else (target_app.strip() if target_app else "")
        target_escaped = target_name.replace('"', '\\"') if target_name else ""

        script = f'''
        tell application "System Events"
            set targetAppName to "{target_escaped}"
            set frontProc to missing value
            if targetAppName is not "" then
                set procList to every application process whose background only is false
                repeat with p in procList
                    if (name of p as text) contains targetAppName then
                        set frontProc to p
                        set frontmost of p to true
                        exit repeat
                    end if
                end repeat
            end if
            if frontProc is missing value then
                set frontProc to first application process whose frontmost is true
            end if

            set appName to name of frontProc
            set winTitle to ""
            try
                set winTitle to name of front window of frontProc
            end try
            set allWins to ""
            try
                set winNames to name of every window of frontProc
                set AppleScript's text item delimiters to ", "
                set allWins to winNames as text
                set AppleScript's text item delimiters to ""
            end try
            set runningApps to ""
            try
                set rList to name of every application process whose background only is false
                set AppleScript's text item delimiters to ", "
                set runningApps to rList as text
                set AppleScript's text item delimiters to ""
            end try
        end tell

        set chromeDetails to ""
        tell application "System Events"
            set chromeRunning to exists (process "Google Chrome")
        end tell

        if chromeRunning then
            tell application "Google Chrome"
                if (count of windows) > 0 then
                    set tCount to count of tabs of window 1
                    set aTitle to title of active tab of window 1
                    set aURL to URL of active tab of window 1
                    set chromeDetails to (tCount as text) & " tabs | Active: " & aTitle & " (" & aURL & ")"
                end if
            end tell
        end if

        return appName & "__SPLIT__" & winTitle & "__SPLIT__" & allWins & "__SPLIT__" & runningApps & "__SPLIT__" & chromeDetails
        '''
        try:
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
            parts = res.stdout.strip().split("__SPLIT__")
            if len(parts) >= 5:
                return {
                    "front_app": parts[0].strip(),
                    "front_window": parts[1].strip(),
                    "app_windows": parts[2].strip(),
                    "running_apps": parts[3].strip(),
                    "chrome_details": parts[4].strip()
                }
        except Exception:
            pass
        return {}

    def focus_application(self, query: str) -> Tuple[bool, str]:
        """
        Activates and brings to front any running application or window matching the query.
        """
        app_name = self.resolve_app_name(query)
        target = app_name if app_name else query.strip()
        script = f'''
        tell application "System Events"
            set procList to every application process whose background only is false
            repeat with p in procList
                set pName to (name of p) as text
                if pName contains "{target}" then
                    set frontmost of p to true
                    return pName
                end if
            end repeat
        end tell
        tell application "{target}" to activate
        return "{target}"
        '''
        try:
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
            out = res.stdout.strip()
            if out:
                return True, out
            return False, f"Could not find application {target}"
        except Exception as e:
            return False, str(e)

    def close_app(self, app_query: str) -> Tuple[bool, str]:
        """Closes / quits an application gracefully using AppleScript, with fallback to killall."""
        app_name = self.resolve_app_name(app_query)
        target = app_name if app_name else app_query.strip()

        # Attempt 1: Graceful AppleScript quit
        script = f'tell application "{target}" to quit'
        res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
        if res.returncode == 0:
            return True, f"Closed {target}"

        # Attempt 2: Fallback to killall
        res_kill = subprocess.run(["killall", target], capture_output=True, text=True)
        if res_kill.returncode == 0:
            return True, f"Terminated {target}"

        return False, f"Could not close {target}. It might not be running."

    def set_volume(self, level: int) -> Tuple[bool, str]:
        """Set output volume level (0 to 100)."""
        level = max(0, min(100, level))
        script = f"set volume output volume {level}"
        subprocess.run(["osascript", "-e", script])
        return True, f"Volume set to {level} percent"

    def get_volume(self) -> int:
        """Get current output volume."""
        try:
            res = subprocess.run(["osascript", "-e", "output volume of (get volume settings)"], capture_output=True, text=True)
            return int(res.stdout.strip())
        except Exception:
            return 50

    def mute(self) -> Tuple[bool, str]:
        """Mute system sound."""
        subprocess.run(["osascript", "-e", "set volume with output muted"])
        return True, "Sound muted"

    def unmute(self) -> Tuple[bool, str]:
        """Unmute system sound."""
        subprocess.run(["osascript", "-e", "set volume without output muted"])
        return True, "Sound unmuted"

    def get_battery_status(self) -> str:
        """Get battery percentage and status."""
        try:
            res = subprocess.run(["pmset", "-g", "batt"], capture_output=True, text=True)
            lines = res.stdout.strip().split("\n")
            if len(lines) > 1:
                # E.g.: -InternalBattery-0 (id=...) 78%; discharging; 9:28 remaining
                match = re.search(r"(\d+%);\s*([^;]+);?(.*)?", lines[1])
                if match:
                    percent = match.group(1)
                    state = match.group(2).strip()
                    time_left = match.group(3).strip() if match.group(3) else ""
                    return f"Battery is at {percent}, currently {state}." + (f" Time left: {time_left}." if time_left else "")
            return "Battery information unavailable or running on desktop power."
        except Exception as e:
            return f"Could not check battery: {e}"

    def get_system_stats(self) -> str:
        """Get CPU and RAM stats."""
        cpu_usage = psutil.cpu_percent(interval=0.2)
        ram = psutil.virtual_memory()
        return f"CPU usage is at {cpu_usage} percent, and RAM usage is at {ram.percent} percent."

    def open_url(self, url: str) -> Tuple[bool, str]:
        """Open web URL in default browser."""
        if not url.startswith("http://") and not url.startswith("https://"):
            url = "https://" + url
        subprocess.run(["open", url])
        return True, f"Opening {url}"

    def search_web(self, query: str) -> Tuple[bool, str]:
        """Search query on Google."""
        url = f"https://www.google.com/search?q={query.replace(' ', '+')}"
        subprocess.run(["open", url])
        return True, f"Searching Google for {query}"

    def lock_screen(self) -> Tuple[bool, str]:
        """Locks the Mac screen."""
        subprocess.run(["pmset", "displaysleepnow"])
        return True, "Locking your screen"

    def sleep_mac(self) -> Tuple[bool, str]:
        """Puts Mac to sleep."""
        subprocess.run(["osascript", "-e", 'tell application "System Events" to sleep'])
        return True, "Putting Mac to sleep"

    def empty_trash(self) -> Tuple[bool, str]:
        """Empties macOS trash."""
        subprocess.run(["osascript", "-e", 'tell application "Finder" to empty trash'])
        return True, "Emptied the Trash"

    def take_screenshot(self) -> Tuple[bool, str]:
        """Takes a full screenshot and saves to Desktop."""
        desktop = os.path.expanduser("~/Desktop")
        file_path = os.path.join(desktop, "Doremi_Screenshot.png")
        subprocess.run(["screencapture", file_path])
        return True, f"Screenshot saved to Desktop as Doremi_Screenshot.png"

    def toggle_dark_mode(self) -> Tuple[bool, str]:
        """Toggles macOS Dark Mode on or off."""
        script = '''
        tell application "System Events"
            tell appearance preferences
                set dark mode to not dark mode
                return dark mode as text
            end tell
        end tell
        '''
        try:
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
            is_dark = "true" in res.stdout.strip().lower()
            state = "Dark Mode (डार्क मोड)" if is_dark else "Light Mode (लाइट मोड)"
            return True, state
        except Exception as e:
            return False, str(e)

    def get_wifi_status(self) -> str:
        """Returns Wi-Fi power and network connection status."""
        try:
            res = subprocess.run(["networksetup", "-getairportpower", "en0"], capture_output=True, text=True)
            power = "चालू (On)" if "on" in res.stdout.lower() else "बंद (Off)"
            # Check SSID
            ssid_res = subprocess.run(["ipconfig", "getsummary", "en0"], capture_output=True, text=True)
            ssid_match = re.search(r"SSID\s*:\s*(.+)", ssid_res.stdout)
            ssid = ssid_match.group(1).strip() if ssid_match else ""
            if ssid:
                return f"Wi-Fi चालू है और '{ssid}' नेटवर्क से कनेक्टेड है! 📶"
            return f"Wi-Fi {power} है! 📶"
        except Exception:
            return "Wi-Fi स्थिति जांची नहीं जा सकी।"

    def get_time_date_info(self, lang: str = "hi") -> str:
        """Returns natural formatted date, day, month, and time in Hindi, Gujarati, or English."""
        import datetime
        now = datetime.datetime.now()
        DAYS_HI = {0: "सोमवार", 1: "मंगलवार", 2: "बुधवार", 3: "गुरुवार", 4: "शुक्रवार", 5: "शनिवार", 6: "रविवार"}
        DAYS_GU = {0: "સોમવાર", 1: "મંગળવાર", 2: "બુધવાર", 3: "ગુરુવાર", 4: "શુક્રવાર", 5: "શનિવાર", 6: "રવિવાર"}
        MONTHS_HI = {1: "जनवरी", 2: "फ़रवरी", 3: "मार्च", 4: "अप्रैल", 5: "मई", 6: "जून", 7: "जुलाई", 8: "अगस्त", 9: "सितंबर", 10: "अक्टूबर", 11: "नवंबर", 12: "दिसंबर"}
        MONTHS_GU = {1: "જાન્યુઆરી", 2: "ફેબ્રુઆરી", 3: "માર્ચ", 4: "એપ્રિલ", 5: "મે", 6: "જૂન", 7: "જુલાઈ", 8: "ઓગસ્ટ", 9: "સપ્ટેમ્બર", 10: "ઓક્ટોબર", 11: "નવેમ્બર", 12: "ડિસેમ્બર"}

        time_str = now.strftime("%I:%M %p")
        if lang == "gu":
            day_name = DAYS_GU.get(now.weekday(), "")
            mon_name = MONTHS_GU.get(now.month, "")
            return f"સર, આજે {day_name}, {now.day} {mon_name} {now.year} છે, અને સમય {time_str} થયો છે! ⏰✨"
        elif lang == "hi":
            day_name = DAYS_HI.get(now.weekday(), "")
            mon_name = MONTHS_HI.get(now.month, "")
            return f"सर, आज {day_name}, {now.day} {mon_name} {now.year} है, और समय {time_str} हुआ है! ⏰✨"
        else:
            day_name = now.strftime("%A")
            return f"Sir, today is {day_name}, {now.strftime('%B %d, %Y')}, and the time is {time_str}! ⏰✨"

    def calculate_math(self, query: str) -> Optional[float]:
        """Calculates mathematical and percentage expressions."""
        q = query.lower().strip()
        # Pattern 1: X ka Y percent / Y percent of X
        m_pct = re.search(r'(\d+(?:\.\d+)?)\s*(?:ka|of|का|નું)\s*(\d+(?:\.\d+)?)\s*(?:percent|%|प्रतिशत|ટકા)', q)
        if m_pct:
            total = float(m_pct.group(1))
            pct = float(m_pct.group(2))
            return (total * pct) / 100.0
        m_pct2 = re.search(r'(\d+(?:\.\d+)?)\s*(?:percent|%|प्रतिशत|ટકા)\s*(?:of|ka|का|નું)?\s*(\d+(?:\.\d+)?)', q)
        if m_pct2:
            pct = float(m_pct2.group(1))
            total = float(m_pct2.group(2))
            return (total * pct) / 100.0

        # General arithmetic
        expr = q.replace('into', '*').replace('x', '*').replace('गुना', '*').replace('गुणा', '*').replace('guna', '*')
        expr = expr.replace('divide by', '/').replace('divided by', '/').replace('भाग', '/').replace('bhag', '/')
        expr = expr.replace('plus', '+').replace('aur', '+').replace('जोड़', '+').replace('વત્તા', '+')
        expr = expr.replace('minus', '-').replace('ghatao', '-').replace('घटाव', '-').replace('ઓછા', '-')
        
        m = re.findall(r'[\d\.\+\-\*/\(\)\s]+', expr)
        if m:
            candidate = max(m, key=len).strip()
            if any(op in candidate for op in ['+', '-', '*', '/']) and any(c.isdigit() for c in candidate):
                try:
                    res = eval(candidate, {'__builtins__': None}, {})
                    return round(float(res), 4) if isinstance(res, (int, float)) else None
                except Exception:
                    pass
        return None

    def get_live_weather(self, city: str = "", lang: str = "hi") -> Optional[str]:
        """Fetches live real-time weather from wttr.in."""
        import urllib.request
        target_city = city.strip().replace(" ", "+") if city.strip() else ""
        url = f"https://wttr.in/{target_city}?format=%C+%t"
        if lang in ["hi", "gu"]:
            url += f"&lang={lang}"
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "curl/7.68.0"})
            with urllib.request.urlopen(req, timeout=3.0) as resp:
                text = resp.read().decode("utf-8").strip()
                if text and "Unknown" not in text and "<html" not in text:
                    return text
        except Exception:
            pass
        return None

    def search_knowledge_ai(self, query: str, lang: str = "hi") -> Optional[str]:
        """
        Fetches instant encyclopedic knowledge summaries silently in background via Wikipedia & DuckDuckGo APIs.
        NEVER opens browser windows or Google search.
        """
        import urllib.request
        import urllib.parse
        import json

        # Strip conversational prefixes and suffixes
        clean = re.sub(
            r'\b(kya hai|kya hota hai|kya hoti hai|kaun hai|kaun tha|kaun the|kaha hai|kaha par hai|'
            r'kisne banaya|kisne banayi|kab hua|kab bana|batao|bataiye|samjhao|'
            r'who is|who was|who were|what is|what are|where is|when was|how does|'
            r'tell me about|explain|meaning of|definition of|details of|'
            r'બતાવો|કોણ છે|કોણ હતા|શું છે|ક્યાં છે|કોણે બનાવ્યું)\b',
            ' ', query, flags=re.IGNORECASE
        )
        clean = re.sub(r'[\?!,\.।]', '', clean).strip()
        clean = re.sub(r'\s+', ' ', clean).strip()
        if not clean or len(clean) < 2:
            clean = query.strip()

        encoded = urllib.parse.quote(clean)
        headers = {"User-Agent": "DoremiAI/3.5 (EducationalDesktopAssistant)"}

        # Multi-language Wikipedia Search (tries native language then English)
        wiki_langs = ["hi", "en"] if lang == "hi" else (["gu", "en"] if lang == "gu" else ["en", "hi"])

        for w_lang in wiki_langs:
            try:
                # 1. Search for best matched Wikipedia article title
                search_url = f"https://{w_lang}.wikipedia.org/w/api.php?action=query&list=search&srsearch={encoded}&utf8=&format=json"
                req = urllib.request.Request(search_url, headers=headers)
                with urllib.request.urlopen(req, timeout=2.5) as r:
                    sdata = json.loads(r.read().decode("utf-8"))
                    items = sdata.get("query", {}).get("search", [])
                    if items:
                        top_title = items[0]["title"]
                        sum_url = f"https://{w_lang}.wikipedia.org/api/rest_v1/page/summary/{urllib.parse.quote(top_title.replace(' ', '_'))}"
                        req2 = urllib.request.Request(sum_url, headers=headers)
                        with urllib.request.urlopen(req2, timeout=2.5) as r2:
                            d2 = json.loads(r2.read().decode("utf-8"))
                            extract = d2.get("extract")
                            if extract and len(extract.strip()) > 15:
                                return extract.strip()
            except Exception:
                pass

        # 2. DuckDuckGo Instant Answer API Fallback (Silent HTTP)
        try:
            ddg_url = f"https://api.duckduckgo.com/?q={encoded}&format=json&no_html=1&skip_disambig=1"
            req = urllib.request.Request(ddg_url, headers=headers)
            with urllib.request.urlopen(req, timeout=2.5) as r:
                d = json.loads(r.read().decode("utf-8"))
                abstract = d.get("Abstract") or d.get("Answer")
                if abstract and len(abstract.strip()) > 10:
                    return abstract.strip()
        except Exception:
            pass

        return None

    def type_text(self, text: str) -> Tuple[bool, str]:
        """
        Types out text into the currently focused window or application.
        ASCII is sent via direct keystroke; Unicode (Hindi, Gujarati, emojis) is sent via clipboard paste.
        """
        if not text:
            return False, "No text provided to type."

        # ASCII characters can be typed directly
        is_simple_ascii = all(32 <= ord(c) < 127 for c in text)
        if is_simple_ascii:
            escaped = text.replace('\\', '\\\\').replace('"', '\\"')
            script = f'''
            tell application "System Events"
                keystroke "{escaped}"
            end tell
            '''
            try:
                res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True, timeout=3)
                if res.returncode == 0:
                    return True, f"Typed: {text}"
            except Exception:
                pass

        # Unicode / multi-script text typing via clipboard paste
        try:
            p = subprocess.Popen(["pbcopy"], stdin=subprocess.PIPE)
            p.communicate(text.encode("utf-8"))
            script = '''
            tell application "System Events"
                keystroke "v" using {command down}
            end tell
            '''
            res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True, timeout=3)
            if res.returncode == 0:
                return True, f"Typed: {text}"
            return False, res.stderr.strip()
        except Exception as e:
            return False, str(e)

    def take_screenshot(self, filename: Optional[str] = None) -> Tuple[bool, str, str]:
        """Captures full screen screenshot and saves to Desktop."""
        desktop_dir = Path.home() / "Desktop"
        if not filename:
            ts = datetime.now().strftime("%Y%m%d_%H%M%S")
            filename = f"Screenshot_{ts}.png"
        out_path = desktop_dir / filename
        try:
            res = subprocess.run(["/usr/sbin/screencapture", "-x", str(out_path)], capture_output=True, timeout=4)
            if res.returncode == 0 and out_path.exists():
                return True, str(out_path), f"Screenshot saved to Desktop: {out_path.name}"
            return False, "", "Failed to capture screenshot."
        except Exception as e:
            return False, "", f"Screenshot error: {e}"

    def capture_camera_photo(self, filename: Optional[str] = None) -> Tuple[bool, str, str]:
        """Captures a photo using the Mac's FaceTime / USB webcam."""
        pictures_dir = Path.home() / "Pictures" / "Doremi_Captures"
        pictures_dir.mkdir(parents=True, exist_ok=True)
        if not filename:
            ts = datetime.now().strftime("%Y%m%d_%H%M%S")
            filename = f"Photo_{ts}.jpg"
        out_path = pictures_dir / filename

        bin_path = Path(__file__).resolve().parent.parent / "bin" / "capture_photo"
        if bin_path.exists() and os.access(bin_path, os.X_OK):
            try:
                res = subprocess.run([str(bin_path), str(out_path)], capture_output=True, text=True, timeout=8)
                if out_path.exists() and out_path.stat().st_size > 0:
                    subprocess.Popen(["open", str(out_path)])
                    return True, str(out_path), f"Photo captured successfully and saved to {out_path.name}"
            except Exception as e:
                pass

        return False, "", "Could not capture photo from camera."

    def click_browser_element(self, query: str) -> Tuple[bool, str]:
        """
        Finds and clicks any link, title, or button on the active Google Chrome or Safari tab.
        """
        q = query.strip()
        if not q:
            return False, "Query cannot be empty"

        q_json = json.dumps(q)
        js_code = f"""
        (function() {{
            var query = {q_json}.toLowerCase();
            var elements = Array.from(document.querySelectorAll('a, button, [role=button], input[type=submit], input[type=button], h1, h2, h3, h4, span, div'));
            
            var matched = elements.filter(function(el) {{
                var txt = (el.innerText || el.textContent || el.title || el.getAttribute('aria-label') || '').toLowerCase().trim();
                return txt.length > 0 && txt.includes(query);
            }});

            if (matched.length === 0) {{
                matched = Array.from(document.querySelectorAll('a')).filter(function(a) {{
                    return (a.href || '').toLowerCase().includes(query);
                }});
            }}

            if (matched.length > 0) {{
                matched.sort(function(a, b) {{
                    return (a.innerText || '').length - (b.innerText || '').length;
                }});
                var el = matched[0];
                el.scrollIntoView({{behavior: 'smooth', block: 'center'}});
                
                ['mouseover', 'mousedown', 'mouseup', 'click'].forEach(function(evt) {{
                    var ev = new MouseEvent(evt, {{bubbles: true, cancelable: true, view: window}});
                    el.dispatchEvent(ev);
                }});
                if (el.click) el.click();
                return "SUCCESS: Clicked '" + (el.innerText || query) + "'";
            }}
            return "NOT_FOUND: No matching element found for '" + query + "'";
        }})();
        """

        # 1. Try Google Chrome
        script_chrome = f'''
        tell application "System Events"
            if exists (process "Google Chrome") then
                tell application "Google Chrome"
                    if (count of windows) > 0 then
                        tell active tab of front window
                            return execute javascript {json.dumps(js_code)}
                        end tell
                    end if
                end tell
            end if
        end tell
        return "BROWSER_NOT_RUNNING"
        '''
        try:
            res = subprocess.run(["osascript", "-e", script_chrome], capture_output=True, text=True, timeout=5)
            out = res.stdout.strip()
            if "SUCCESS:" in out:
                return True, out
            elif "NOT_FOUND:" in out:
                return False, out
        except Exception:
            pass

        # 2. Try Safari
        script_safari = f'''
        tell application "System Events"
            if exists (process "Safari") then
                tell application "Safari"
                    if (count of windows) > 0 then
                        tell current tab of front window
                            return do JavaScript {json.dumps(js_code)}
                        end tell
                    end if
                end tell
            end if
        end tell
        return "BROWSER_NOT_RUNNING"
        '''
        try:
            res = subprocess.run(["osascript", "-e", script_safari], capture_output=True, text=True, timeout=5)
            out = res.stdout.strip()
            if "SUCCESS:" in out:
                return True, out
            elif "NOT_FOUND:" in out:
                return False, out
        except Exception:
            pass

        return False, f"Could not find or click element matching '{query}' in active browser window."

    def analyze_app_activity(self, app_query: str, lang: str = "hi") -> Tuple[bool, str, Dict[str, Any]]:
        """
        NON-DESTRUCTIVE App Activity & Process Analyzer.
        Inspects process count, CPU, RAM usage, and active window/tab titles WITHOUT
        killing, terminating, or cancelling the process in any way.
        """
        resolved_app = self.resolve_app_name(app_query)
        target_name = resolved_app if resolved_app else app_query.strip()

        # Clean search stems
        app_stem = target_name.split()[0].lower() if target_name else ""
        full_lower = target_name.lower()

        # 1. ps inspection
        cmd = ["ps", "-A", "-o", "pid,%cpu,%mem,rss,comm"]
        try:
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=3)
            lines = res.stdout.splitlines()
        except Exception:
            lines = []

        matched_pids = []
        total_cpu = 0.0
        total_rss_kb = 0
        main_pid = None

        for line in lines:
            line_str = line.strip()
            # Match application name in process path
            if full_lower in line_str.lower() or (len(app_stem) >= 4 and app_stem in line_str.lower()):
                parts = line_str.split(None, 4)
                if len(parts) >= 5:
                    try:
                        pid = int(parts[0])
                        cpu = float(parts[1])
                        rss = int(parts[3])
                        matched_pids.append(pid)
                        total_cpu += cpu
                        total_rss_kb += rss
                        if main_pid is None:
                            main_pid = pid
                    except Exception:
                        pass

        if not matched_pids:
            if lang == "gu":
                msg = f"સર, '{target_name}' એપ્લિકેશન હાલમાં બંધ છે (કોઈ એક્ટિવ પ્રોસેસ ચાલી રહી નથી). 🔍"
            elif lang == "hi":
                msg = f"सर, '{target_name}' एप्लीकेशन वर्तमान में बंद है (कोई सक्रिय प्रोसेस नहीं चल रही है)। 🔍"
            else:
                msg = f"Sir, '{target_name}' is currently not running (no active processes found). 🔍"
            return False, msg, {"running": False, "app": target_name}

        total_ram_mb = total_rss_kb // 1024

        # 2. Query active window / tab title safely via AppleScript
        win_title = "Active in background"
        if "chrome" in full_lower:
            as_code = '''
            tell application "Google Chrome"
                if (count of windows) > 0 then
                    return title of active tab of front window
                else
                    return "Background / No active window"
                end if
            end tell
            '''
        elif "safari" in full_lower:
            as_code = '''
            tell application "Safari"
                if (count of windows) > 0 then
                    return name of current tab of front window
                else
                    return "Background / No active window"
                end if
            end tell
            '''
        else:
            as_code = f'''
            tell application "System Events"
                if exists (process "{target_name}") then
                    tell process "{target_name}"
                        if (count of windows) > 0 then
                            return name of front window
                        else
                            return "Background process"
                        end if
                    end tell
                else
                    return "Background process"
                end if
            end tell
            '''

        try:
            as_res = subprocess.run(["osascript", "-e", as_code], capture_output=True, text=True, timeout=3)
            out_title = as_res.stdout.strip()
            if out_title and "error" not in out_title.lower():
                win_title = out_title
        except Exception:
            pass

        # 3. Multilingual formatted summary ensuring ZERO process cancellation
        if lang == "gu":
            msg = (
                f"સર, મેં '{target_name}' નું સંપૂર્ણ વિશ્લેષણ કરી લીધું છે! આ પ્રોસેસ સુરક્ષિત રીતે ચાલી રહી છે અને તેને બિલકુલ રદ કે બંધ કરવામાં આવી નથી. "
                f"હાલની સ્થિતિ: વિન્ડો '{win_title}' સક્રિય છે. "
                f"રિસોર્સ વપરાશ: {len(matched_pids)} પ્રોસેસીસ દ્વારા આશરે {total_ram_mb} MB રેમ અને {total_cpu:.1f}% CPU વપરાઈ રહ્યું છે (PID: {main_pid}). બધું જ વ્યવસ્થિત ચાલે છે! 📊✨"
            )
        elif lang == "hi":
            msg = (
                f"सर, मैंने '{target_name}' का पूरा विश्लेषण कर लिया है! यह प्रोसेस सुरक्षित रूप से चल रही है और इसे बिल्कुल भी बंद या कैंसिल नहीं किया गया है। "
                f"वर्तमान स्थिति: सक्रिय विंडो '{win_title}' खुली हुई है। "
                f"रिसोर्स उपयोग: {len(matched_pids)} प्रोसेसेस द्वारा लगभग {total_ram_mb} MB रैम और {total_cpu:.1f}% सीपीयू का उपयोग हो रहा है (PID: {main_pid})। सब कुछ बिल्कुल सुचारू रूप से कार्य कर रहा है! 📊✨"
            )
        else:
            msg = (
                f"Sir, I have analyzed '{target_name}'! The process continues to run safely and has not been cancelled or terminated. "
                f"Current state: Active window is '{win_title}'. "
                f"Resource usage: {len(matched_pids)} process threads utilizing approx {total_ram_mb} MB RAM and {total_cpu:.1f}% CPU (PID: {main_pid}). Everything is running smoothly! 📊✨"
            )

        details = {
            "running": True,
            "app": target_name,
            "main_pid": main_pid,
            "process_count": len(matched_pids),
            "cpu_percent": total_cpu,
            "ram_mb": total_ram_mb,
            "active_window": win_title
        }
        return True, msg, details

# Singleton
controller = MacOSController()

# Module-level convenience forwarders
type_text = controller.type_text
capture_camera_photo = controller.capture_camera_photo
take_screenshot = controller.take_screenshot
click_browser_element = controller.click_browser_element
resolve_app_name = controller.resolve_app_name
open_app = controller.open_app
close_app = controller.close_app

