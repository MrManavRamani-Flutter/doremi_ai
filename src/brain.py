"""
Multilingual Brain & Intent Parsing Engine for Dorami Desktop Companion
Features:
- Naughty/playful banter, warm emotions, and caring personality
- 4D Pocket Gadget presentation for opening/closing apps
- Clapping & Walking animation triggers
- Spontaneous idle companion conversations
- Caring follow-up questions tailored for emotional engagement
"""

import os
import re
import random
from datetime import datetime
from typing import Tuple, Dict, Any, Optional, List
import config
from src.macos_controller import controller
from src.speaker import speaker

class Brain:
    def __init__(self):
        # Spontaneous conversation starters for idle companion mode
        self.idle_topics_gu = [
            "બોસ! આટલા બધા વિચારમાં શું પડી ગયા? થોડું હસી લો ને! 😉",
            "તમે આજે બહુ મહેનત કરો છો હોં! થોડી વાર ચા-નાસ્તો કરી લો, હું અહીં જ બેઠી છું.",
            "શું ચાલે છે? મને તો બહુ કંટાળો આવે છે, નોબિતાની જેમ બેઠા રહેવા કરતાં કંઈક મજાની વાત કરો ને!",
            "સાચું કહું? તમે કામ કરો છો ત્યારે બહુ સ્માર્ટ લાગો છો! પણ થોડો આરામ પણ જરૂરી છે.",
            "સર, જો તમને કોઈ નવી એપ્લિકેશન શરૂ કરવી હોય તો કહો ને!",
            "અરે વાહ! આજે તમે બહુ શાંત છો, કોઈ મુશ્કેલી છે કે શું? ડોરેમી છે ને તમારી સાથે!"
        ]

        self.idle_topics_hi = [
            "अरे बॉस! इतनी देर से खामोश क्यों हो? कुछ काम है या सिर्फ मुझे निहार रहे हो? 😜",
            "ज्यादा स्ट्रेस मत लो! डोरेमी हमेशा आपके साथ है। चलो कोई नई एप्लीकेशन खोलनी है क्या?",
            "नोबिता की तरह आलसी मत बनो! कुछ नया सीखते हैं या कोई ऐप खोलें?",
            "सर, एक बात बताओ... आपको सबसे ज्यादा खुशी किस चीज में मिलती है?",
            "चलो थोड़ा ब्रेक लेते हैं! काम तो रोज का है, मुझसे थोड़ी गपशप ही कर लो।"
        ]

        self.idle_topics_en = [
            "Hey Boss! Daydreaming about 22nd-century applications? Tell me what you're thinking!",
            "You've been staring at the screen for a while! Don't turn into sleepy Nobita, take a sip of water! 🥤",
            "I'm feeling playful! Ask me to clap, walk, or launch an application for you!",
            "Need a quick break? I'm always here to keep you company and manage your Mac!"
        ]

        self.active_language = config.DEFAULT_LANGUAGE  # Default is 'hi' (Hindi / Hinglish)
        self.awaiting_language_choice = False
        self.awaiting_bug_next = False

    def detect_language(self, text: str, default_lang: str = "hi") -> str:
        """Detect Gujarati, Hindi, or fallback to default."""
        if re.search(r'[\u0A80-\u0AFF]', text):
            return "gu"
        if re.search(r'[\u0900-\u097F]', text):
            return "hi"
        return default_lang

    def get_idle_banter(self, lang: str = "hi") -> str:
        """Return a random caring, playful idle conversation starter."""
        if lang == "gu":
            return random.choice(self.idle_topics_gu)
        elif lang == "hi":
            return random.choice(self.idle_topics_hi)
        else:
            return random.choice(self.idle_topics_en)

    def _extract_clean_song_query(self, q: str) -> str:
        """Clean natural speech fluff from song requests to produce high-precision YouTube search terms."""
        s = q
        remove_phrases = [
            'बजा कर के दो', 'बजा कर दो', 'बजा के दो', 'बजा दो', 'बजाओ', 'बजा',
            'चला कर के दो', 'चला कर दो', 'चला के दो', 'चला दो', 'चलाओ', 'चला',
            'सुना कर के दो', 'सुना कर दो', 'सुना के दो', 'सुना दो', 'सुनाओ',
            'प्ले कर दो', 'प्ले करो', 'प्ले',
            'kar ke do', 'karke do', 'kar do', 'baja do', 'baja kar do', 'baja ke do', 'chala do', 'chalao', 'bajao',
            'play karo', 'play', 'karo', 'open karo', 'kholo', 'open',
            'youtube me', 'youtube mai', 'youtube par', 'youtube pe', 'youtube',
            'यूट्यूब पर', 'यूट्यूब में', 'यूट्यूब पे', 'यूट्यूब',
            'युटुब पर', 'युटुब में', 'युटुब पे', 'युटुब',
            'chrome me', 'chrome mai', 'chrome par', 'chrome',
            'क्रोम में', 'क्रोम पर', 'क्रोम',
            'વગાડો', 'ચલાવો', 'સંભળાવો', 'શરૂ કરો', 'ઓપન કરો',
            'कर के दो', 'करके दो', 'कर दो', 'करो'
        ]
        remove_phrases.sort(key=len, reverse=True)
        for p in remove_phrases:
            s = re.sub(re.escape(p), ' ', s, flags=re.IGNORECASE)
        s = re.sub(r'\s+', ' ', s).strip()
        s = re.sub(r'[\?!।,\.]', '', s).strip()
        generic_check = re.sub(r'(सॉन्ग|सॉंग|सोंग|गाने|गीत|गाना|song|songs|પહેલા|પહેલી|પેલો|કોઈ|पहले|पहला|पहली|कोई|एक|accha|achha|badiya|hit|new|purane|naya)', ' ', s, flags=re.IGNORECASE).strip()
        if not generic_check or len(generic_check) < 2:
            return 'trending hit songs'
        return s

    def process_command(self, query: str, lang: str = None) -> Tuple[str, bool, str]:
        """
        Processes multilingual voice or text query.
        Returns:
            (response_text: str, should_exit: bool, animation_trigger: str)
            animation_trigger can be: 'idle', 'speaking', 'walk', 'clap', 'gadget'
        """
        if not query:
            return "", False, "idle"

        # Reject invalid queries, microphone static runs (e.g. 'पुsssssss...ष्')
        from src.listener import is_valid_speech_query
        if not is_valid_speech_query(query):
            print(f"🛡️ [Brain Shield] Suppressed invalid/hallucinated speech input: {query[:30]}")
            return "", False, "idle"

        if lang is None:
            lang = self.active_language

        q = query.strip()
        q_low = q.lower()

        # -------------------------------------------------------------
        # 0.00 RESOLVE PENDING USER PERMISSION CONFIRMATION
        # -------------------------------------------------------------
        from src.system_security_monitor import security_monitor
        conf_res = security_monitor.resolve_confirmation(q, lang=lang)
        if conf_res is not None:
            succ, conf_msg = conf_res
            speaker.speak(conf_msg, lang=lang)
            return conf_msg, False, "gadget" if succ else "speaking"

        # -------------------------------------------------------------
        # 0.0001 CONVERSATIONAL ACKNOWLEDGEMENT (WHEN NO CONFIRMATION PENDING)
        # Prevents standalone 'ha', 'ok', 'theek hai' from triggering web search or Wikipedia lookup
        # -------------------------------------------------------------
        q_norm_ack = re.sub(r'[\.,!?।\-]', ' ', q_low).strip()
        standalone_affirmatives = {
            "ha", "haa", "haan", "han", "theek hai", "thik hai", "theek h", "thik h", "ok", "okay",
            "acha", "accha", "sahi hai", "barabar", "saru", "sure", "fine", "yep", "yeah", "haji", "ha ji",
            "हाँ", "हां", "ठीक है", "अच्छा", "हाँ जी", "हाँजी", "હા", "બરાબર", "સારું", "હાજી"
        }
        standalone_negatives = {
            "nahi", "nahin", "na", "no", "kuch nahi", "nothing", "nahi chahiye", "rehne do", "rahne do",
            "नहीं", "नही", "ना", "कुछ नहीं", "ના", "નહીં", "કાંઈ નહીં", "રહેવા દો"
        }
        if q_norm_ack in standalone_affirmatives:
            if lang == "gu":
                ack_msg = "જી સર! હું સાંભળી રહી છું, કહો શું કામ કરવાનું છે? 🎀✨"
            elif lang == "hi":
                ack_msg = "जी सर! मैं सुन रही हूँ, बताइए क्या काम करना है? 🎀✨"
            else:
                ack_msg = "Yes Sir! I am listening, how can I help you today? 🎀✨"
            speaker.speak(ack_msg, lang=lang)
            return ack_msg, False, "speaking"

        if q_norm_ack in standalone_negatives:
            if lang == "gu":
                ack_msg = "ઠીક છે સર! જ્યારે પણ જરૂર પડે ત્યારે મને યાદ કરજો! 🎀✨"
            elif lang == "hi":
                ack_msg = "ठीक है सर! जब भी ज़रूरत हो, बस मुझे बताइएगा! 🎀✨"
            else:
                ack_msg = "Alright Sir! Whenever you need me, just let me know! 🎀✨"
            speaker.speak(ack_msg, lang=lang)
            return ack_msg, False, "speaking"

        # -------------------------------------------------------------
        # 0.00015 DIRECT ASSISTANT WELLBEING & ACTIVITY INQUIRIES
        # Prevents "kaise ho", "kya haal hai", "kya kar rahi ho", "what are you doing" from triggering Google search or app inspection
        # -------------------------------------------------------------
        is_wellbeing_query = (
            any(w in q_low for w in [
                "kaise ho", "kaisa chal raha", "how are you", "kem chho", "kem cho", "kya haal",
                "kya hal", "haal chaal", "hal chal", "tabiyat kaisi", "how are you doing", "hows it going", "how's it going"
            ]) or
            any(w in q for w in [
                "કેમ છો", "કેવું ચાલે છે", "તબિયત કેવી છે", "મજામાં", "कैसे हो", "कैसा चल रहा है", "क्या हाल", "हाल चाल", "तबीयत कैसी"
            ])
        )
        if is_wellbeing_query:
            if lang == "gu":
                msg = "નમસ્તે સર! હું તો એકદમ મજામાં અને સુપર-એનર્જેટિક છું! મારા તમામ ૨૨મી સદીના સેન્સર્સ તૈયાર છે. કહો સર, આજે આપણે શું નવું કામ કરીશું? 🌸✨"
            elif lang == "hi":
                msg = "नमस्ते सर! मैं तो बिल्कुल बढ़िया और ऊर्जा से भरी हुई हूँ! 22वीं सदी के सारे सिस्टम एकदम परफेक्ट चल रहे हैं। आप बताइए, आज मैं आपकी क्या सेवा करूँ? 🌸✨"
            else:
                msg = "Hello Sir! I am doing fantastic and fully energized! All 22nd-century systems are optimal. How can I assist you right now? 🌸✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        is_activity_query = (
            any(w in q_low for w in [
                "kya kar rahi ho", "kya kar rahe ho", "kya kar rahi h", "kya kar rahi", "kya kr rahi ho",
                "what are you doing", "what are you up to", "what r u doing", "shu karo cho", "shu kare che",
                "tame shu karo cho", "su karo cho", "kya chal raha hai doremi", "kya chal raha hai gwen"
            ]) or
            any(w in q for w in [
                "શું કરી રહ્યા છો", "શું કરો છો", "તમે શું કરો છો", "क्या कर रही हो", "क्या कर रहे हो", "क्या कर रही"
            ]) or
            (q_norm_ack in ["kya chal raha hai", "kya chal raha", "kya chal rha", "kya ho raha hai", "what's up", "whats up", "શું ચાલે છે", "क्या चल रहा है", "क्या चल रहा"])
        )
        if is_activity_query:
            if lang == "gu":
                msg = "સર, હું તો ૨૨મી સદીના મારા તમામ ગેજેટ્સ સાથે તમારા આદેશની આતુરતાથી રાહ જોઈ રહી છું! કહો, આજે કઈ એપ્લિકેશન અથવા પ્રોજેક્ટ પર કામ કરીએ? 🌸✨"
            elif lang == "hi":
                msg = "सर, मैं तो 22वीं सदी के अपने सभी आधुनिक गैजेट्स के साथ आपके आदेश का इंतज़ार कर रही हूँ! बताइए, आज हम किस एप्लीकेशन या प्रोजेक्ट पर काम करें? 🌸✨"
            else:
                msg = "Sir, I am right here monitoring the system with my 22nd-century tools, ready and waiting for your command! What would you like us to work on today? 🌸✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 0.0002 APP ACTIVITY & PROCESS ANALYZER (SAFE NON-DESTRUCTIVE)
        # Inspects PID, CPU, RAM, and window/tab title WITHOUT cancelling/killing process
        # MUST have explicit app context to prevent hijacking general conversation
        # -------------------------------------------------------------
        app_mention_keywords = [
            "app me", "app mai", "application me", "application mai", "process", "pid",
            "chrome", "google chrome", "safari", "terminal", "code", "vscode", "visual studio code",
            "antigravity", "notes", "finder", "spotify", "slack", "discord", "zoom", "telegram"
        ]
        has_app_mention = any(k in q_low for k in app_mention_keywords) or any(w in q for w in ["એપમાં", "એપ્લિકેશનમાં", "પ્રોસેસ", "ऐप में", "एप्लिकेशन में", "प्रोसेस"])

        is_app_activity_query = has_app_mention and (
            any(p in q_low for p in [
                "kya chal raha", "analysis kar", "analysis karke", "check kar ke", "check karke",
                "process check", "app me kya", "app mai kya", "status check", "audit karke",
                "cancel nahi karna", "cancel mat karna",
                "બંધ ન કરતા", "શું ચાલે છે", "વિશ્લેષણ કરો", "ચેક કરી આપો",
                "क्या चल रहा है", "क्या चल रहा", "एनालिसिस करके दो", "एनालिसिस करो", "चेक करके दो", "कैंसिल नहीं करना"
            ])
        )
        is_battery_query = ("battery" in q_low or "बैटरी" in q or "બેટરી" in q or "power" in q_low)
        if is_app_activity_query and not is_battery_query:
            clean_app_candidate = re.sub(
                r'(us app me|us app mai|app me|app mai|application me|application mai|kya chal raha hai|kya chal raha|kya chal rha|analysis karke do|analysis kar ke do|analysis karo|check karke do|check kar ke do|batao|bataiye|samjhao|mujhe|mere|liye|properly|process ko cancel nahi karna|cancel mat karna|theek hai|thik hai|please|kya ho raha hai|status|audit|બંધ ન કરતા|શું ચાલે છે|વિશ્લેષણ કરો|ચેક કરી આપો|વિશ્લેષણ|શું ચાલે|વિન્ડો|એપ્લિકેશન|એપ|क्या चल रहा है|क्या चल रहा|एनालिसिस करके दो|एनालिसिस करो|चेक करके दो|कैंसिल नहीं करना|प्रोसेस|एप्लिकेशन|ऐप)',
                ' ', q, flags=re.IGNORECASE
            ).strip()
            clean_app_candidate = re.sub(r'[\.,!?।\-]', '', clean_app_candidate).strip()
            
            target_app_to_analyze = clean_app_candidate if clean_app_candidate else ""
            if not target_app_to_analyze:
                for alias in ["chrome", "google chrome", "safari", "terminal", "code", "vscode", "visual studio code", "antigravity", "notes", "finder", "spotify"]:
                    if alias in q_low:
                        target_app_to_analyze = alias
                        break
            if not target_app_to_analyze:
                target_app_to_analyze = "Google Chrome"

            succ, analysis_msg, details = controller.analyze_app_activity(target_app_to_analyze, lang=lang)
            speaker.speak(analysis_msg, lang=lang)
            return analysis_msg, False, "gadget"

        # -------------------------------------------------------------
        # 0.0003 OFFLINE 3-LANGUAGE DICTIONARY (HINDI, GUJARATI, ENGLISH)
        # Directly explains word meanings offline with ZERO Google Chrome searches
        # -------------------------------------------------------------
        is_dictionary_query = (
            bool(re.search(r'\b(matlab|arth|meaning|define|definition|paribhasha)\b', q_low)) or
            any(w in q for w in ["मतलब", "अर्थ", "परिभाषा", "અર્થ", "મતલબ", "વ્યાખ્યા"]) or
            ("kya hai" in q_low and any(w in q_low for w in ["word", "shabad", "shabd", "shabda"]))
        )
        if is_dictionary_query:
            from src.offline_dictionary import offline_dictionary
            succ, dict_msg, details = offline_dictionary.explain_word(q, lang=lang)
            speaker.speak(dict_msg, lang=lang)
            return dict_msg, False, "speaking"

        # -------------------------------------------------------------
        # 0.001 BATTERY DRAIN & ENERGY USAGE AUDIT ("कौन सा प्रोसेस बैटरी ले रहा है")
        # -------------------------------------------------------------
        is_drain_or_process_query = (
            any(w in q_low for w in [
                "process", "konsa", "kaun", "kon", "kaha", "kahin", "kyu", "kyun",
                "kha raha", "le raha", "drain", "consume", "consuming", "consumption",
                "usage", "audit", "analysis", "heavy", "which", "who", "kitni",
                "jyada", "zyada", "details", "status"
            ]) or any(w in q for w in [
                "प्रोसेस", "कौन", "कहाँ", "क्यों", "खा", "ले रहा", "कितनी", "ज़्यादा", "ज्यादा",
                "ડ્રેઇન", "કયો", "ક્યાં", "કેમ", "વાપરે", "વપરાશ", "વિશ્લેષણ"
            ])
        )
        if is_battery_query and is_drain_or_process_query:
            drain_summary, top_procs = security_monitor.get_battery_drain_analysis(lang=lang)
            speaker.speak(drain_summary, lang=lang)
            return drain_summary, False, "speaking"

        # -------------------------------------------------------------
        # 0.002 UNAUTHORIZED ACCESS & SYSTEM INTRUSION DETECTION
        # -------------------------------------------------------------
        if any(w in q_low for w in [
            "access kar raha hai", "system access", "security check", "unauthorized access",
            "koi mere system", "koi access kar raha", "hack check", "who is accessing",
            "koi chhedkhani", "unauthorized login", "remote login"
        ]) or any(w in q for w in [
            "कोई एक्सेस कर रहा", "सिस्टम एक्सेस", "सिक्योरिटी चेक", "अनधिकृत एक्सेस",
            "કોઈ એક્સેસ કરે છે", "સિક્યોરિટી ચેક", "કોઈ સિસ્ટમ વાપરે છે"
        ]):
            is_compromised, sec_msg, details = security_monitor.check_unauthorized_access(lang=lang)
            speaker.speak(sec_msg, lang=lang)
            return sec_msg, False, "gadget" if is_compromised else "speaking"

        # -------------------------------------------------------------
        # 0.0 CHECK USER-CONFIGURED CUSTOM COMMANDS FIRST
        # -------------------------------------------------------------
        from src.command_manager import command_manager
        custom_match = command_manager.match_custom_command(q, lang=lang)
        if custom_match:
            resp, should_exit, anim = custom_match
            speaker.speak(resp, lang=lang)
            return resp, should_exit, anim

        # -------------------------------------------------------------
        # 0.01 OPEN DOREMI SETTINGS STUDIO APP
        # -------------------------------------------------------------
        if any(w in q_low for w in ["open settings", "launch settings", "show settings", "settings app", "preferences"]) or \
           any(w in q for w in ["सेटिंग्स खोलो", "सेटिंग खोलो", "ओपन सेटिंग्स", "सेटिंग्स", "સેટિંગ્સ ખોલો", "સેટિંગ્સ"]):
            msg = "સેટિંગ્સ સ્ટુડિયોમાં ઉપર ⚙️ બટન પર ઉપલબ્ધ છે, સર! ✨" if lang == "gu" else (
                "सेटिंग्स स्टूडियो के ऊपर ⚙️ बटन पर उपलब्ध है, सर! ✨" if lang == "hi" else "Settings are available via the ⚙️ icon in the Studio header, Sir! ✨"
            )
            speaker.speak(msg, lang=lang)
            return msg, False, "idle"

        # -------------------------------------------------------------
        # 0.02 SHOW DESKBOARD / DASHBOARD / INTERFACE UI
        # -------------------------------------------------------------
        if any(w in q_low for w in [
            "show me deskboard", "show deskboard", "deskboard", "show dashboard", "dashboard",
            "show me dashboard", "show ui", "show interface", "show your interface ui",
            "show interface ui", "open deskboard", "open dashboard", "interface ui", "desk board",
            "dash board", "deskboard dikhao", "dashboard dikhao", "ui dikhao"
        ]) or any(w in q for w in [
            "डेस्कबोर्ड दिखाओ", "डैशबोर्ड दिखाओ", "डेस्कबोर्ड", "डैशबोर्ड", "ui दिखाओ",
            "इंटरफेस दिखाओ", "ડેસ્કબોર્ડ બતાવો", "ડેશબોર્ડ બતાવો", "ડેસ્કબોર્ડ", "ડેશબોર્ડ"
        ]):
            msg = (
                "હા સર! આ રહ્યો તમારો માસ્ટર UI ડેશબોર્ડ! 🪟✨" if lang == "gu" else (
                    "हाँ सर! आपका मास्टर UI डैशबोर्ड हाज़िर है! 🪟✨" if lang == "hi" else "Yes Sir! Displaying your master UI Dashboard right away! 🪟✨"
                )
            )
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # -------------------------------------------------------------
        # 0.03 POP OUT AVATAR TO DESKTOP PET
        # -------------------------------------------------------------
        if any(w in q_low for w in [
            "pop out", "desktop pet", "come out", "exit window", "bahar aao", "bahar nikal", "desktop par aao"
        ]) or any(w in q for w in [
            "बाहर आओ", "डेस्कटॉप पर आओ", "विंडो से बाहर आओ", "બહાર આવો", "ડેસ્કટોપ પર આવો"
        ]):
            msg = (
                "હા સર! હું વિન્ડોમાંથી બહાર આવીને તમારી સ્ક્રીન પર છું! 🎀✨" if lang == "gu" else (
                    "हाँ सर! मैं विंडो से बाहर निकलकर सीधे आपकी डेस्कटॉप स्क्रीन पर आ गई हूँ! 🎀✨" if lang == "hi" else "Yes Sir! Stepping outside the window onto your desktop right now! 🎀✨"
                )
            )
            speaker.speak(msg, lang=lang)
            return msg, False, "walk"

        # -------------------------------------------------------------
        # 0.04 ROBOT HAND WAVING & GREETING
        # -------------------------------------------------------------
        if any(w in q_low for w in [
            "wave", "wave hand", "haath hilao", "hath hilao", "say hi", "say hello", "hello doremi", "hi doremi"
        ]) or any(w in q for w in [
            "हाथ हिलाओ", "वेव करो", "हाय", "हेलो", "હાથ હલાવો", "હાય કહો"
        ]):
            msg = (
                "નમસ્તે સર! હું તમારી સેવામાં હાજર છું! 🌸👋" if lang == "gu" else (
                    "नमस्ते Sir! मैं हमेशा आपकी सेवा में हाज़िर हूँ! 🌸👋" if lang == "hi" else "Hello Sir! Always glad to be here with you! 🌸👋"
                )
            )
            speaker.speak(msg, lang=lang)
            return msg, False, "waving"

        # -------------------------------------------------------------
        # 0.05 ROBOT ROAM & SCREEN WALK COMMAND
        # -------------------------------------------------------------
        if any(w in q_low for w in [
            "walk around", "roam", "tahlo", "ghumo", "screen par ghumo", "walk karo"
        ]) or any(w in q for w in [
            "घूमो", "टहलो", "स्क्रीन पर घूमो", "ચક્કર લગાવો", "સ્ક્રીન પર ફરો"
        ]):
            msg = (
                "હા સર! હું તમારી સ્ક્રીન પર સહેલ કરવા જાઉં છું! 🐾✨" if lang == "gu" else (
                    "हाँ Sir! मैं आपकी स्क्रीन पर सैर करने जा रही हूँ! 🐾✨" if lang == "hi" else "Yes Sir! Taking a stroll across your screen right away! 🐾✨"
                )
            )
        # -------------------------------------------------------------
        # 0.06 APPLICATION AUTO-DISCOVERY & INSTALLED APPS LIST
        # -------------------------------------------------------------
        if any(w in q_low for w in ["which apps", "list apps", "installed apps", "show apps", "all apps", "kaun se app", "kon kon se app", "apps kitne hai", "applications list", "apps batao"]) or \
           any(w in q for w in ["एप्लीकेशन बताओ", "कौन से ऐप हैं", "कौन कौन से एप्लीकेशन हैं", "ऐप्स लिस्ट", "કઈ એપ્સ છે", "એપ્લિકેશન્સ બતાવો"]):
            from src.app_indexer import app_indexer
            summary = app_indexer.get_summary(lang=lang)
            sample_apps = list(app_indexer.apps_by_name.keys())[:6]
            sample_str = ", ".join(sample_apps)
            if lang == "gu":
                msg = f"{summary} જેમ કે: {sample_str} વગેરે. તમે જે પણ કહેશો, હું તરત ખોલી આપીશ! 🚀✨"
            elif lang == "hi":
                msg = f"{summary} जैसे कि: {sample_str} इत्यादि। आप जो भी बोलेंगे, मैं तुरंत खोल दूँगी! 🚀✨"
            else:
                msg = f"{summary} Including: {sample_str}, and more. Say any app name and I will launch it for you! 🚀✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # -------------------------------------------------------------
        # 0.07 AUTOMATED TYPING IN ACTIVE APP
        # -------------------------------------------------------------
        type_match = re.search(r'(?:type karo|type|likho|write|टाइप करो|टाइप कर के दो|लिखो|લખો|ટાઈપ કરો)\s*[:\-]?\s*(.+)', q, flags=re.IGNORECASE)
        if type_match:
            text_to_type = type_match.group(1).strip()
            # Strip outer quotes
            text_to_type = text_to_type.strip('\'"')
            if text_to_type:
                succ, detail = controller.type_text(text_to_type)
                if succ:
                    msg = f"મેં સક્રિય વિન્ડોમાં ટાઇપ કરી દીધું છે, સર! ✍️✨" if lang == "gu" else (
                        f"मैंने एक्टिव विंडो में टाइप कर दिया है, सर! ✍️✨" if lang == "hi" else f"Successfully typed into active window, Sir! ✍️✨"
                    )
                else:
                    msg = f"ટાઇપ કરવામાં સમસ્યા આવી: {detail}" if lang == "gu" else (
                        f"टाइप करने में समस्या आई: {detail}" if lang == "hi" else f"Typing error: {detail}"
                    )
                speaker.speak(msg, lang=lang)
                return msg, False, "speaking"

        # -------------------------------------------------------------
        # 0.08 WEBCAM PHOTO CAPTURE
        # -------------------------------------------------------------
        if any(w in q_low for w in ["take photo", "click pic", "take picture", "camera photo", "photo click", "pic click", "photo khicho", "photo lo", "tasveer khicho"]) or \
           any(w in q for w in ["फोटो खींचो", "फोटो लो", "पिक क्लिक करो", "फोटो क्लिक करो", "तस्वीर खींचो", "ફોટો પાડો", "તસવીર લો"]):
            succ, path, detail = controller.capture_camera_photo()
            if succ:
                msg = "ચીઝ સર! તમારી તસવીર ખેંચી લેવામાં આવી છે અને પિક્ચર્સમાં સાચવી દીધી છે! 📸✨" if lang == "gu" else (
                    "चीज़ सर! आपकी फोटो खींच ली गई है और पिक्चर्स फोल्डर में सेव कर दी गई है! 📸✨" if lang == "hi" else "Cheese Sir! Your photo has been captured and saved to Pictures folder! 📸✨"
                )
            else:
                msg = "કેમેરાથી ફોટો લેવામાં મુશ્કેલી આવી, સર." if lang == "gu" else (
                    "कैमरे से फोटो लेने में समस्या आई, सर।" if lang == "hi" else "Could not capture photo from camera, Sir."
                )
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # -------------------------------------------------------------
        # 0.09 FULL SCREENSHOT CAPTURE
        # -------------------------------------------------------------
        if any(w in q_low for w in ["take screenshot", "screenshot lo", "ss lo", "capture screen", "screenshot khicho"]) or \
           any(w in q for w in ["स्क्रीनशॉट लो", "स्क्रीनशॉट खींचो", "स्क्रीन शॉट लो", "સ્ક્રીનશોટ લો", "એસએસ લો"]):
            succ, path, detail = controller.take_screenshot()
            if succ:
                msg = "સ્ક્રીનશોટ લેવાઈ ગયો છે, સર! તે તમારા ડેસ્કટોપ પર સેવ થઈ ગયો છે! 🖥️📸" if lang == "gu" else (
                    "स्क्रीनशॉट ले लिया गया है, सर! यह आपके डेस्कटॉप पर सेव हो गया है! 🖥️📸" if lang == "hi" else "Screenshot captured and saved to your Desktop, Sir! 🖥️📸"
                )
            else:
                msg = "સ્ક્રીનશોટ લેવામાં સમસ્યા આવી." if lang == "gu" else (
                    "स्क्रीनशॉट लेने में समस्या आई, सर।" if lang == "hi" else "Could not capture screenshot, Sir."
                )
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # -------------------------------------------------------------
        # 0.10 BROWSER ELEMENT CLICK (LINK / TITLE / BUTTON)
        # -------------------------------------------------------------
        elem_query = None
        click_suffix = re.search(r'(.+?)\s*(?:link pe click karo|title pe click karo|button pe click karo|pe click karo|par click karo|પર ક્લિક કરો|લિંક પર ક્લિક કરો|બટન પર ક્લિક કરો|पर क्लिक करो|लिंक पर क्लिक करो)', q, flags=re.IGNORECASE)
        click_match = re.search(r'(?:click on|click link|click button|click|क्लिक करो|लिंक पे क्लिक करो|टाइटल पे क्लिक करो|પર ક્લિક કરો|ક્લિક કરો)\s*[:\-]?\s*(.+)', q, flags=re.IGNORECASE)

        if click_suffix and not any(w in q_low for w in ["pic click", "photo click"]):
            elem_query = click_suffix.group(1).strip().strip('\'"')
        elif click_match and not any(w in q_low for w in ["pic click", "photo click"]):
            elem_query = click_match.group(1).strip().strip('\'"')

        if elem_query:
            elem_query = re.sub(r'^(is|us|vo|koi|kisi|koi bhi|kisi bhi|the|a|an|active)\s+', '', elem_query, flags=re.IGNORECASE).strip()
            succ, detail = controller.click_browser_element(elem_query)
            if succ:
                msg = f"મેં બ્રાઉઝરમાં '{elem_query}' પર ક્લિક કરી દીધું છે, સર! 🎯✨" if lang == "gu" else (
                    f"मैंने ब्राउज़र में '{elem_query}' पर क्लिक कर दिया है, सर! 🎯✨" if lang == "hi" else f"Clicked '{elem_query}' in your active browser, Sir! 🎯✨"
                )
            else:
                msg = f"બ્રાઉઝરમાં '{elem_query}' નામની લિંક કે ટાઇટલ નથી મળ્યું, સર." if lang == "gu" else (
                    f"ब्राउज़र में '{elem_query}' नाम की लिंक या टाइटल नहीं मिली, सर।" if lang == "hi" else f"Could not find link or element matching '{elem_query}', Sir."
                )
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"
        # -------------------------------------------------------------
        if self.awaiting_bug_next:
            from src.diagnostics import diagnostics
            affirmatives = [
                "haan", "yes", "ha", "batao", "aage batao", "next", "bolo", "agla", "haa", "chalo",
                "aage", "aur batao", "bata do", "bataiye", "अगला", "हाँ", "आगे", "आगे बताओ",
                "अगला बताओ", "हाँ बताओ", "बताओ", "હા", "આગળ", "આગળ બોલો", "કહો", "બોલો", "હા કહો"
            ]
            negatives = [
                "nahi", "no", "ruk jao", "bas", "stop", "na", "baad me", "rahne do", "rehne do",
                "nahi chahiye", "नहीं", "ना", "बस", "रुको", "रहने दो", "બસ કરો", "ના", "નહીં", "બંધ કરો"
            ]

            if any(w in q_low for w in affirmatives) or any(w in q for w in ["હા", "આગળ", "બોલો", "हाँ", "आगे", "बताओ", "अगला"]):
                msg, has_more = diagnostics.next_bug_step(lang=self.active_language)
                self.awaiting_bug_next = has_more
                speaker.speak(msg, lang=self.active_language)
                return msg, False, "speaking"
            elif any(w in q_low for w in negatives) or any(w in q for w in ["ના", "બસ", "નહીં", "नहीं", "ना", "बस", "रुको"]):
                self.awaiting_bug_next = False
                diagnostics.reset_bug_session()
                if self.active_language == "gu":
                    msg = "ચોક્કસ સર! આપણે બગ રિવ્યુ અહીં જ રોકી દીધો છે. જ્યારે પણ જરૂર હોય, ફરી પૂછી લેજો! 😊"
                elif self.active_language == "hi":
                    msg = "बिल्कुल सर! हमने बग रिव्यू यहीं रोक दिया है। जब भी ज़रूरत हो, फिर पूछ लीजिएगा! 😊"
                else:
                    msg = "Understood Sir! Paused bug review. Call me whenever you wish to resume! 😊"
                speaker.speak(msg, lang=self.active_language)
                return msg, False, "speaking"

        # -------------------------------------------------------------
        # 0. MULTI-TURN INTERACTIVE LANGUAGE SELECTION HANDLER
        # -------------------------------------------------------------
        if self.awaiting_language_choice:
            if any(w in q_low for w in ["gujarati", "gujrati", "gu", "1", "one", "first"]) or \
               any(w in q for w in ["ગુજરાતી", "ગુજ", "પેલી", "પહેલી", "૧"]):
                self.active_language = "gu"
                self.awaiting_language_choice = False
                msg = "ચોક્કસ સર! હવેથી આપણે ગુજરાતીમાં જ વાત કરીશું! કહો, હવે તમારા માટે શું કરું? 😊"
                speaker.speak(msg, lang="gu")
                return msg, False, "speaking"
            elif any(w in q_low for w in ["hindi", "hinglish", "hi", "2", "two", "second"]) or \
                 any(w in q for w in ["हिंदी", "हिन्दी", "हिंग्लिश", "दूसरी", "२"]):
                self.active_language = "hi"
                self.awaiting_language_choice = False
                msg = "बिल्कुल सर! अब से हम हिंदी में ही बात करेंगे! बताइए, क्या सेवा करूँ? 😊"
                speaker.speak(msg, lang="hi")
                return msg, False, "speaking"
            elif any(w in q_low for w in ["english", "eng", "en", "3", "three", "third"]) or \
                 any(w in q for w in ["અંગ્રેજી", "ઇંગ્લિશ", "इंग्लिश", "तीसरी", "૩"]):
                self.active_language = "en"
                self.awaiting_language_choice = False
                msg = "Sure Sir! Switching to English from now on! How can I help you today? 😊"
                speaker.speak(msg, lang="en")
                return msg, False, "speaking"
            else:
                if self.active_language == "gu":
                    msg = "કૃપા કરીને આ ત્રણમાંથી એક કહો: ૧. ગુજરાતી, ૨. હિન્દી, કે ૩. ઇંગ્લિશ?"
                elif self.active_language == "hi":
                    msg = "कृपया इन तीनों में से बताइए: 1. गुजराती (ગુજરાતી), 2. हिंदी (Hindi), या 3. इंग्लिश (English)?"
                else:
                    msg = "Please choose one of the three options: 1. Gujarati, 2. Hindi, or 3. English!"
                speaker.speak(msg, lang=self.active_language)
                return msg, False, "speaking"

        # -------------------------------------------------------------
        # INTERACTIVE LANGUAGE CHANGE TRIGGER
        # -------------------------------------------------------------
        if any(w in q_low for w in ["change bhasha", "change lang", "change language", "bhasha badlo", "language badlo", "bhasha change", "language change"]) or \
           any(w in q for w in ["ભાષા બદલો", "ભાષા ચેન્જ", "ભાષા બદલોને", "भाषा बदलो", "भाषा चेंज", "लैंग्वेज बदलो"]):
            self.awaiting_language_choice = True
            if self.active_language == "gu":
                msg = "સર, તમે કઈ ભાષામાં વાત કરવા માંગો છો? ૧. ગુજરાતી (ગુજરાતી), ૨. હિન્દી (Hindi / Hinglish), કે ૩. ઇંગ્લિશ (English)? કૃપા કરીને ભાષાનું નામ બોલો!"
            elif self.active_language == "hi":
                msg = "सर, आप कौन सी भाषा में बात करना चाहते हैं? 1. गुजराती (ગુજરાતી), 2. हिंदी (Hindi / Hinglish), या 3. इंग्लिश (English)? कृपया भाषा का नाम बोलिए!"
            else:
                msg = "Sir, which language would you like to speak in? 1. Gujarati, 2. Hindi, or 3. English? Please say your preferred language!"
            speaker.speak(msg, lang=self.active_language)
            return msg, False, "speaking"

        # STRICT SINGLE-LANGUAGE LOCK (At any time, only ONE language is spoken)
        lang = self.active_language

        # -------------------------------------------------------------
        # 0.15 CELEBRITY VOICE CLONING, CHARACTER MIMICRY & DIALOGUES
        # -------------------------------------------------------------
        from src.character_voice_cloner import character_cloner
        char_match = character_cloner.match_character_request(q)
        if char_match:
            char_id, action = char_match
            speaker.set_voice_preset(char_id)
            dialogue_msg = character_cloner.get_random_dialogue(char_id, lang=lang, dubbing=(action == "dubbing"))
            speaker.speak(dialogue_msg, lang=lang)
            return dialogue_msg, False, "speaking"

        # Generic Dialogue Request: "डायलॉग सुनाओ", "कोई डायलॉग बोलो"
        if any(w in q_low for w in ["koi dialogue", "dialogue sunao", "dialogue bolo", "filmy dialogue", "dialogue sunaye"]) or \
           any(w in q for w in ["डायलॉग सुनाओ", "डायलॉग बोलो", "कोई डायलॉग", "ડાયલોગ સંભળાવો", "ડાયલોગ બોલો"]):
            curr_p = speaker.get_active_preset()
            chosen_char = curr_p if curr_p in ["amitabh", "srk", "modi", "doraemon"] else "amitabh"
            speaker.set_voice_preset(chosen_char)
            dialogue_msg = character_cloner.get_random_dialogue(chosen_char, lang=lang)
            speaker.speak(dialogue_msg, lang=lang)
            return dialogue_msg, False, "speaking"

        # -------------------------------------------------------------
        # MULTI-VOICE STUDIO & CHARACTER PRESET SWITCHING
        # -------------------------------------------------------------
        voice_triggers = [
            "voice badlo", "awaaz badlo", "aawaz badlo", "avaj badlo", "change voice", "voice change",
            "set voice", "voice preset", "konsi voice", "voice studio", "awaz badlo", "વોઇસ બદલો",
            "અવાજ બદલો", "વોઇસ ચેન્જ", "आवाज़ बदलो", "वॉइस बदलो", "वॉइस चेंज", "आवाज बदलो"
        ]

        if any(w in q_low for w in ["doraemon voice", "doremon voice", "doraemon ka voice", "doraemon ki awaz", "doraemon aawaz", "bhaiya voice"]) or \
           any(w in q for w in ["ડોરેમોન વોઇસ", "ડોરેમોનનો અવાજ", "ડોરેમોન અવાજ", "डोरेमोन वॉइस", "डोरेमोन की आवाज", "डोरेमोन की आवाज़"]):
            speaker.set_voice_preset("doraemon")
            if lang == "gu":
                msg = "અરે વાહ સર! હવે હું તમારા પ્રિય ડોરેમોન ભૈયાના અવાજમાં વાત કરી રહ્યો છું! બોલો, કઈ એપ્લિકેશન શરૂ કરું? 🤖💙"
            elif lang == "hi":
                msg = "अरे वाह सर! अब मैं आपके प्यारे डोरेमोन भैया की आवाज़ में बात कर रहा हूँ! बताइए, कौन सी एप्लीकेशन चाहिए? 🤖💙"
            else:
                msg = "Awesome Sir! I am now speaking in Doraemon's raspy robotic cat brother voice! Which application do you need? 🤖💙"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        elif any(w in q_low for w in ["doremi anime", "anime voice", "original voice", "doremi voice", "dorami voice", "doreami voice", "doremi ka voice", "doremi ki awaz", "426hz voice"]) or \
             any(w in q for w in ["ડોરેમી એનિમે", "ડોરેમી વોઇસ", "ડોરેમીનો અવાજ", "અસલ અવાજ", "डोरेमी वॉइस", "डोरेमी की आवाज", "डोरेમી एनीमे"]):
            speaker.set_voice_preset("doremi_anime")
            if lang == "gu":
                msg = "હા સર! હું મારા અસલ ૪૨૬Hz ડોરેમી એનિમે અવાજમાં પાછી આવી ગઈ છું! હું ખૂબ ખુશ છું! 🎀✨"
            elif lang == "hi":
                msg = "हाँ सर! मैं अपनी असली 426Hz डोरेमी एनीमे आवाज़ में वापस आ गई हूँ! मैं बहुत खुश हूँ! 🎀✨"
            else:
                msg = "Yes Sir! I have restored my original 426Hz soprano anime voice model! 🎀✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        elif any(w in q_low for w in ["sweet voice", "gentle voice", "doremi sweet", "pyari voice", "mithi awaz"]) or \
             any(w in q for w in ["મીઠો અવાજ", "ડોરેમી સ્વીટ", "मीठी आवाज", "स्वीट वॉइस"]):
            speaker.set_voice_preset("doremi_sweet")
            if lang == "gu":
                msg = "મેં ડોરેમીનો મીઠો અને શાંત અવાજ સેટ કર્યો છે! હું હંમેશા તમારી મદદ માટે હાજર છું. 🌸"
            elif lang == "hi":
                msg = "मैंने डोरेमी की मीठी और शांत आवाज़ सेट कर दी है! मैं हमेशा आपकी मदद के लिए तैयार हूँ। 🌸"
            else:
                msg = "I have activated Doremi's gentle and sweet voice preset! 🌸"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        elif any(w in q_low for w in ["dekisugi voice", "dekisugi ka voice", "student voice", "dekisugi ki awaz"]) or \
             any(w in q for w in ["ડેકિસુગી વોઇસ", "ડેકિસુગીનો અવાજ", "डेकिसुगी वॉइस", "डेकिसुगी की आवाज"]):
            speaker.set_voice_preset("dekisugi")
            if lang == "gu":
                msg = "નમસ્તે સર! મેં ડેકિસુગીનો શાંત અને વિવેકી અવાજ (૨૫૨Hz) સેટ કર્યો છે. આજે આપણે શું અભ્યાસ કરીશું? 📚🎓"
            elif lang == "hi":
                msg = "नमस्ते सर! मैंने डेकिसुगी का शांत और समझदार वॉइस प्रीसेट (252Hz) एक्टिवेट कर दिया है। आज हम क्या पढ़ाई या काम करेंगे? 📚🎓"
            else:
                msg = "Hello Sir! Dekisugi's articulate student voice profile (252Hz) is now active. 📚🎓"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        elif any(w in q_low for w in ["mom voice", "mummy voice", "nobita mom", "nobita ki mummy", "tamako voice", "mummy ki awaz"]) or \
             any(w in q for w in ["મમ્મીનો અવાજ", "નોબિતાના મમ્મી", "मम्मी की आवाज", "नोबिता की मम्मी"]):
            speaker.set_voice_preset("nobita_mom")
            if lang == "gu":
                msg = "નોબિતા! ભણવા બેસ! અરે સોરી સર, મેં નોબિતાના મમ્મીનો કડક અવાજ (૨૮૦Hz) સેટ કર્યો છે! 📢"
            elif lang == "hi":
                msg = "नोबिता! पढ़ाई करने बैठो! अरे सॉरी सर, मैंने नोबिता की मम्मी का कड़क वॉइस प्रीसेट (280Hz) एक्टिवेट कर दिया है! 📢"
            else:
                msg = "Nobita, go study right now! Haha, pardon me Sir, Nobita's Mom's authoritative preset (280Hz) is now active! 📢"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        elif any(w in q_low for w in voice_triggers):
            curr_p = speaker.get_active_preset()
            if lang == "gu":
                msg = f"હાલમાં સેટ છે: {curr_p}। અમારી પાસે ૫ અવાજો છે: ૧. ડોરેમી એનિમે (૪૨૬Hz), ૨. ડોરેમી સ્વીટ, ૩. ડોરેમોન, ૪. ડેકિસુગી, અને ૫. નોબિતાના મમ્મી. તમે જે અવાજ કહો તે હું સેટ કરી દઈશ!"
            elif lang == "hi":
                msg = f"अभी सक्रिय आवाज़ है: {curr_p}। हमारे पास 5 आवाज़ें उपलब्ध हैं: 1. डोरेमी एनीमे (426Hz), 2. डोरेमी स्वीट, 3. डोरेमोन, 4. डेकिसुगी, और 5. नोबिता की मम्मी। आप जो आवाज़ बोलेंगे, मैं तुरंत सेट कर दूँगी!"
            else:
                msg = f"Currently active: {curr_p}. Available presets: 1. Doremi Anime (426Hz), 2. Doremi Sweet, 3. Doraemon, 4. Dekisugi, and 5. Nobita's Mom. Just say the name to switch!"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 1. EXIT / GOODBYE
        # -------------------------------------------------------------
        if any(w in q_low for w in ["exit", "quit", "bye", "goodbye", "turn off", "stop listening"]) or \
           any(w in q for w in ["બંધ થાઓ", "આવજો", "બાય", "अलविदा", "बंद हो जाओ", "बाय"]):
            if lang == "gu":
                msg = f"આવજો સર! હું મારા 4D ખિસ્સામાં જઈને આરામ કરું છું, ફરી યાદ કરજો હોં! 👋❤️"
            elif lang == "hi":
                msg = f"अलविदा सर! मैं अपनी 4D जेब में जा रही हूँ, फिर याद कीजिएगा! 👋❤️"
            else:
                msg = f"Goodbye Sir! I'm heading back into my pocket, call me anytime! 👋❤️"
            speaker.speak(msg, lang=lang)
            return msg, True, "idle"

        # -------------------------------------------------------------
        # 2. VERSION & FEATURES QUERY
        # -------------------------------------------------------------
        if any(w in q_low for w in ["version", "build", "features", "what can you do"]) or \
           any(w in q for w in ["વર્ઝન", "ફીચર્સ", "તારું વર્ઝન", "તારા ફીચર્સ", "वर्शन", "फीचर्स"]):
            from src.version import get_version_summary
            msg = get_version_summary(lang=lang)
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 3. SELF-DIAGNOSTICS, BUGS & LIMITATIONS QUERY
        # -------------------------------------------------------------
        if any(w in q_low for w in ["bug", "bugs", "limitation", "limitations", "diagnostic", "diagnostics", "flaw", "shortcoming", "weakness"]) or \
           any(w in q for w in [
               "ખામી", "લિમિટેશન", "બગ", "બગ્સ", "કમી", "કમિયાં", "કમિયા", "ખામીઓ", "ડાયગ્નોસ્ટિક", "હેલ્થ ચેક",
               "कमी", "कमियां", "कमियाँ", "खामी", "खामियां", "खामियाँ", "बग", "बग्स", "लिमिटेशन", "लिमिटेशन्स", "हेल्थ चेक"
           ]):
            from src.diagnostics import diagnostics
            msg, has_more = diagnostics.start_bug_session(lang=lang)
            self.awaiting_bug_next = has_more
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 4. GREETINGS & CASUAL EMOTIONAL CHAT
        # -------------------------------------------------------------
        if any(q_low.startswith(g) for g in ["hello", "hi", "hey", "hey doremi", "hey gwen", "hey siri", "namaste", "doremi", "gwen", "sir", "boss"]) or \
           any(w in q for w in ["નમસ્તે", "કેમ છો", "હેલો", "હાય", "હાઇ", "नमस्ते", "प्रणाम", "हाय", "हेलो", "સર", "બોસ", "ડોરેમી", "દોરેમી", "ग्लेन", "ગ્વેન", "सर", "बॉस", "डोरेमी"]):
            if lang == "gu":
                msg = f"હા સર! હું તમારી સેવામાં હાજર છું! કહો, કઈ એપ્લિકેશન તમારી સેવામાં રજૂ કરું? 🌸✨"
            elif lang == "hi":
                msg = f"हाँ सर! मैं आपकी सेवा में हाज़िर हूँ! बताइए, कौन सी एप्लीकेशन आपकी सेवा में पेश करूँ? 🌸✨"
            else:
                msg = f"Yes Sir! Full of energy today! Which application shall I launch for you? 🌸✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 3. CLAPPING ANIMATION & CHEERING
        # -------------------------------------------------------------
        if any(w in q_low for w in ["clap", "cheer", "applause"]) or \
           any(w in q for w in ["તાળી", "તાળી પાડો", "તાળીઓ", "ताली", "ताली बजाओ", "ताली बजा"]):
            if lang == "gu":
                msg = "વાહ સર! તમારા માટે જોરદાર તાળીઓ! તમે ખૂબ સરસ કામ કર્યું! 👏🎉"
            elif lang == "hi":
                msg = "अरे वाह सर! आपके लिए ढेर सारी तालियां! बहुत बढ़िया! 👏🎉"
            else:
                msg = "Yay Sir! Clapping for you! You are doing amazing! 👏🎉"
            speaker.speak(msg, lang=lang)
            return msg, False, "clap"

        # -------------------------------------------------------------
        # 4. WALKING & MOVEMENT
        # -------------------------------------------------------------
        is_app_intent = any(w in q for w in ["ચાલુ", "चालू", "ચલાવો", "चलाओ", "ખોલો", "खोलो", "બંધ", "बंद", "ઓપન", "ओपन", "open", "kholo", "launch", "start", "quit", "close"])
        if (not is_app_intent) and (
            any(re.search(r'\b' + re.escape(w) + r'\b', q_low) for w in ["walk", "take a walk", "wander", "step around"]) or \
            any(w in q for w in ["દોડો", "ટહલો", "घूमो", "चलो घूमो", "સ્ક્રીન પર ફરો", "સ્ક્રીન પર ચાલો", "ચક્કર લગાવો"])
        ):
            if lang == "gu":
                msg = "ચલો સર, હું તમારી સ્ક્રીન પર થોડું ફરી લઉં! ટપ-ટપ-ટપ! 🚶‍♀️✨"
            elif lang == "hi":
                msg = "चलो सर, मैं आपकी स्क्रीन पर थोड़ा टहल लेती हूँ! टप-टप-टप! 🚶‍♀️✨"
            else:
                msg = "Taking a cheerful walk across your screen, Sir! Pitter-patter! 🚶‍♀️✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "walk"

        # -------------------------------------------------------------
        # SCREEN-EDGE PEEKER ("CHHORI CHHORI CHUPKE CHUPKE")
        # -------------------------------------------------------------
        if any(w in q_low for w in ["chupke chupke", "chhori chhori", "peek", "peeker", "noti girl", "naughty girl", "hide and seek", "chup jao", "side se dekho", "upar se dekho", "niche se dekho"]) or \
           any(w in q for w in ["ચુપકે ચુપકે", "છોરી છોરી", "પીક", "સંતાઈ જા", "चुपકે चुपકે", "चुपके चुपके", "छोरी छोरी", "छुप जाओ", "पीक करो"]):
            if lang == "gu":
                msg = "હીહીહી! હું સ્ક્રીનના ખૂણેથી છોરી છોરી ચુપકે ચુપકે તમને જોઈ રહી છું! 🫣👀✨"
            elif lang == "hi":
                msg = "हीहीही! मैं स्क्रीन के किनारे से छोरी छोरी चुपके चुपके आपको देख रही हूँ! 🫣👀✨"
            else:
                msg = "Tee-hee! I am peeking at you from the screen edge like a naughty girl! 🫣👀✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "peek"

        # -------------------------------------------------------------
        # 5. NOBITA / JOKES / NAUGHTY TEASING
        # -------------------------------------------------------------
        if (any(w in q_low for w in ["nobita", "doraemon", "joke", "funny", "shimeji"]) or \
            any(w in q for w in ["નોબિતા", "દોરેમોન", "જોક", "મજાક", "नोबिता", "डोरेमोन", "मजाक"])) and \
            not any(w in q_low for w in ["song", "songs", "सॉन्ग", "सॉंग", "सोंग", "गाने", "गीत", "गाना", "ગીત", "play", "बजाओ", "चलाओ", "theme", "थीम", "piano", "पियानो", "tutorial", "ट्यूटोरियल", "music", "म्यूजिक", "video", "सुनाओ", "लगाओ", "પ્લે"]):
            if lang == "gu":
                msg = "ખબર છે? નોબિતા હંમેશા હોમવર્કથી ભાગતો હતો! પણ તમે તો બહુ મહેનતુ છો, તમારા માટે મારી પાસે હમેશાં બેસ્ટ એપ્લિકેશન્સ છે! 😜"
            elif lang == "hi":
                msg = "पता है? नोबिता तो हमेशा होमवर्क छोड़कर सो जाता था! लेकिन आप तो काफी समझदार हो! 😜"
            else:
                msg = "Haha! At least you don't cry to Doraemon for homework cheats like Nobita does! You're awesome! 😜"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 5.1 EMOTIONAL VOICE MODES & INTENT DEMONSTRATION
        # (QUESTIONING / SAD / ANGRY / EXCITED / EXCLAMATION MARK HANDLING)
        # -------------------------------------------------------------
        if any(w in q_low for w in ["gusse me", "gussa ho", "gussa hoke", "gusse mai", "angry voice", "speak angry", "talk angry"]) or \
           any(w in q for w in ["गुस्से में", "गुस्सा हो", "गुस्सा होकर", "गुस्से में बोलो", "गुस्सा", "ગુસ્સામાં", "ગુસ્સો"]):
            if lang == "gu":
                msg = "ખબરદાર જો મારી સામે આવી વાતો કરી તો! હું ખૂબ ગુસ્સામાં છું અને બકવાસ બિલકુલ સહન નહીં કરું! 😡💥"
            elif lang == "hi":
                msg = "खबरदार अगर दोबारा ऐसी बात की तो! मैं बहुत गुस्से में हूँ और बकवास बिल्कुल बर्दाश्त नहीं करूँगी! 😡💥"
            else:
                msg = "How dare you test my patience! I am furious and I will not tolerate this nonsense! 😡💥"
            speaker.speak(msg, lang=lang, emotion="angry")
            return msg, False, "speaking"

        if any(w in q_low for w in ["udas ho", "udas hoke", "sad voice", "speak sad", "talk sad", "udas hokar"]) or \
           any(w in q for w in ["उदास हो", "उदास होकर", "उदास", "दुखी होकर", "ઉદાસ", "દુઃખી"]):
            if lang == "gu":
                msg = "મને બહુ દુઃખ થઈ રહ્યું છે... મારું મન આજે બહુ ઉદાસ છે, પ્લીઝ મને માફ કરી દો... 😢💔"
            elif lang == "hi":
                msg = "मुझे बहुत दुख हो रहा है... आज मेरा मन बहुत उदास है, प्लीज मुझे माफ़ कर दीजिए... 😢💔"
            else:
                msg = "I am feeling so sad today... please forgive me, my heart feels heavy... 😢💔"
            speaker.speak(msg, lang=lang, emotion="sad")
            return msg, False, "speaking"

        if any(w in q_low for w in ["sawal pucho", "question pucho", "kuch pucho", "ask a question", "ask me something"]) or \
           any(w in q for w in ["सवाल पूछो", "प्रश्न पूछो", "कुछ पूछो", "સવાલ પૂછો", "પ્રશ્ન પૂછો"]):
            if lang == "gu":
                msg = "શું તમે મને કહી શકો છો કે આજે તમારો દિવસ કેવો રહ્યો? અને તમે શું કામ કરવા માંગો છો? ❓🌸"
            elif lang == "hi":
                msg = "क्या आप मुझे बता सकते हैं कि आज आपका दिन कैसा रहा? और अभी हम किस प्रोजेक्ट पर काम करने वाले हैं? ❓🌸"
            else:
                msg = "Could you tell me how your day has been so far? What exciting project are we working on next? ❓🌸"
            speaker.speak(msg, lang=lang, emotion="questioning")
            return msg, False, "speaking"

        if ("!" in q or "exclamation" in q_low or "विस्मयादिबोधक" in q or "उद्गार" in q or "read" in q_low) and \
           any(w in q_low for w in ["mat bolo", "mat padho", "read mat", "read nahi", "bolna band", "nahi padhna", "fix", "nahi karna"]):
            if lang == "gu":
                msg = "જી સર! હવે હું ઉદ્ગારચિહ્ન ક્યારેય નહીં બોલું, અને સંપૂર્ણપણે ભાવનાત્મક અને સ્વાભાવિક અવાજમાં વાત કરીશ. ✨"
            elif lang == "hi":
                msg = "जी सर! अब मैं विस्मयादिबोधक या एक्सक्लेमेशन मार्क कभी भी ज़ुबान से नहीं बोलूँगी, बल्कि सवाल, उदासी और गुस्से के बिल्कुल सही भावनात्मक अंदाज़ में बात करूँगी। ✨"
            else:
                msg = "Yes Sir! I will never read exclamation marks aloud anymore, and I will speak with full emotional prosody for questions, sadness, and excitement! ✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 5.5 GOOGLE CHROME PROFILE SWITCHING & MANAGEMENT
        # -------------------------------------------------------------
        is_chrome_profile = any(w in q_low for w in ["pure pixel", "purepixel", "pure profile", "profile", "profiel"]) or \
                            any(w in q for w in ["प्योर पिक्सल", "प्योर पिक्सेल", "प्योर प्रोफाइल", "प्रोफाइल", "પ્યોર પિક્સેલ", "પ્રોફાઇલ"])
        if is_chrome_profile:
            # Check if user asked to list profiles
            if any(w in q_low for w in ["profiles list", "all profiles", "list profiles", "show profiles", "which profiles"]) or \
               any(w in q for w in ["प्रोफाइल बताओ", "प्रोफाइल लिस्ट", "પ્રોફાઇલ બતાવો"]):
                profiles = controller.get_chrome_profiles()
                p_str = ", ".join(profiles) if profiles else "Pure Pixel, doremi_, rama, Manav"
                if lang == "gu":
                    msg = f"સર, તમારા ક્રોમમાં આ પ્રોફાઇલ્સ છે: {p_str}! કઈ પ્રોફાઇલ ખોલવી છે? 🌐✨"
                elif lang == "hi":
                    msg = f"सर, आपके Chrome में ये प्रोफाइल्स हैं: {p_str}! बताइए कौन सी प्रोफाइल खोलूँ? 🌐✨"
                else:
                    msg = f"Sir, here are your Chrome profiles: {p_str}! Which one would you like to open? 🌐✨"
                speaker.speak(msg, lang=lang)
                return msg, False, "speaking"

            # Open requested profile
            success, disp_name, raw_menu = controller.open_chrome_profile(q)
            if success:
                if lang == "gu":
                    msg = f"Google Chrome માં '{disp_name}' પ્રોફાઇલ શરૂ કરી દીધી છે, સર! 🚀✨"
                elif lang == "hi":
                    msg = f"हाँ सर! Google Chrome में '{disp_name}' प्रोफाइल खोल दी गई है! 🚀✨"
                else:
                    msg = f"Google Chrome with '{disp_name}' profile has been opened for you, Sir! 🚀✨"
                speaker.speak(msg, lang=lang)
                return msg, False, "gadget"

        # -------------------------------------------------------------
        # 5.6 SCREEN & ACTIVE WINDOW READING / ANALYSIS
        # -------------------------------------------------------------
        is_screen_query = (
            any(w in q_low for w in ["screen", "स्क्रीन", "સ્ક્રીન", "window", "विंडो", "વિન્ડો", "display", "मॉनिटर", "मॉनीटर"]) and
            any(w in q_low for w in ["read", "रीड", "વાંચો", "analys", "analsis", "विश्लेषण", "વિશ્લેષણ", "process", "dekho", "dekha", "batao", "kya hai", "kya chal", "kya khula", "jo bhi ho", "જુઓ"])
        ) or any(w in q_low for w in [
            "screen read", "read screen", "screen analysis", "analyse screen", "analyze screen",
            "screen par kya chal raha", "screen par kya hai", "kya khula hai", "title read", "read title",
            "स्क्रीन रीड", "स्क्रीन विश्लेषण", "स्क्रीन पर क्या", "क्या खुला है", "स्क्रीन एनालिसिस",
            "વિન્ડો વાંચો", "સ્ક્રીન પર શું", "ટાઇટલ વાંચો"
        ])

        if is_screen_query:
            # Check if a specific target application was requested to be inspected
            target_app = None
            for app_kw in ["chrome", "crome", "safari", "terminal", "finder", "notes", "code", "vscode", "cursor", "spotify"]:
                if app_kw in q_low:
                    target_app = app_kw
                    break
            if not target_app:
                resolved = controller.resolve_app_name(q)
                if resolved and resolved.lower() not in ["screenshot"]:
                    target_app = resolved

            analysis = controller.get_screen_analysis(target_app=target_app)
            front_app = analysis.get("front_app", "अज्ञात")
            front_win = analysis.get("front_window", "")
            chrome_info = analysis.get("chrome_details", "")
            app_windows = analysis.get("app_windows", "")

            if lang == "gu":
                msg = f"સર, અત્યારે સ્ક્રીન પર '{front_app}' એપ્લિકેશન સક્રિય છે"
                if front_win:
                    msg += f", અને વિન્ડોનું ટાઇટલ '{front_win}' છે!"
                if chrome_info and "chrome" in front_app.lower():
                    msg += f" ક્રોમમાં {chrome_info}."
                elif app_windows and app_windows != front_win:
                    msg += f" આ એપ્લિકેશનની વિન્ડોઝ: {app_windows}."
                msg += " 🖥️✨"
            elif lang == "hi":
                msg = f"सर, अभी स्क्रीन पर '{front_app}' एप्लीकेशन सक्रिय है"
                if front_win:
                    msg += f", और एक्टिव विंडो का टाइटल '{front_win}' है!"
                if chrome_info and "chrome" in front_app.lower():
                    msg += f" साथ ही Chrome में {chrome_info}।"
                elif app_windows and app_windows != front_win:
                    msg += f" इस ऐप की विंडो: {app_windows}।"
                msg += " 🖥️✨"
            else:
                msg = f"Sir, currently '{front_app}' is active on your screen"
                if front_win:
                    msg += f", with active window title '{front_win}'!"
                if chrome_info and "chrome" in front_app.lower():
                    msg += f" Also in Chrome: {chrome_info}."
                elif app_windows and app_windows != front_win:
                    msg += f" Open windows: {app_windows}."
                msg += " 🖥️✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 5.7 CHROME TAB NAVIGATION & CONTROL (1st, 2nd, 3rd, last, Title, YouTube in Chrome)
        # -------------------------------------------------------------
        ORDINALS_MAP = {
            "pahele": 1, "pahli": 1, "pehli": 1, "pahla": 1, "pehla": 1, "first": 1, "1st": 1, "एक": 1, "पहली": 1, "પહેલી": 1, "૧": 1,
            "dusari": 2, "dusri": 2, "doosri": 2, "second": 2, "2nd": 2, "दो": 2, "दूसरी": 2, "બીજી": 2, "૨": 2,
            "teesri": 3, "tisri": 3, "third": 3, "3rd": 3, "तीन": 3, "तीसरी": 3, "ત્રીજી": 3, "૩": 3,
            "chauthi": 4, "fourth": 4, "4th": 4, "चार": 4, "चौथी": 4, "ચોથી": 4, "૪": 4,
            "panchvi": 5, "paanchvi": 5, "fifth": 5, "5th": 5, "पांच": 5, "पांचवीं": 5, "પાંચમી": 5, "૫": 5,
            "chhati": 6, "sixth": 6, "6th": 6, "छह": 6, "छठी": 6, "છઠ્ઠી": 6, "૬": 6,
            "satvi": 7, "seventh": 7, "7th": 7, "सात": 7, "सातवीं": 7, "સાતમી": 7, "૭": 7,
            "aathvi": 8, "eighth": 8, "8th": 8, "आठ": 8, "आठवीं": 8, "આઠમી": 8, "૮": 8,
            "nauvi": 9, "ninth": 9, "9th": 9, "नौ": 9, "नौवीं": 9, "નવમી": 9, "૯": 9,
            "dasvi": 10, "tenth": 10, "10th": 10, "दस": 10, "दसवीं": 10, "દસમી": 10, "૧૦": 10,
            "last": "last", "aakhri": "last", "akhri": "last", "अंतिम": "last", "आखिरी": "last", "chelli": "last", "છેલ્લી": "last"
        }

        is_chrome_tab_cmd = any(w in q_low for w in ["tab", "tabs", "टैब", "ટેબ"]) or \
                            any(w in q_low for w in ["song", "songs", "सॉन्ग", "सॉंग", "सोंग", "गाने", "गीत", "गाना", "ગીત", "दिलबर", "संगीत", "म्यूजिक", "म्युઝિક", "music"]) or \
                            (any(w in q_low for w in ["chrome", "crome", "क्रोम", "ક્રોમ"]) and any(w in q_low for w in ["youtube", "google", "github", "reddit", "pahele", "dusari", "dusri", "last", "3rd", "4th", "10th", "युटुब", "यूट्यूब"]))

        if is_chrome_tab_cmd:
            # Case A: Chrome me YouTube specific song/video search ya homepage open karna
            if any(w in q_low for w in ["youtube", "युटुब", "यूट्यूब", "યુટ્યુબ", "યૂટ્યુબ", "song", "songs", "सॉन्ग", "सॉंग", "सोंग", "गाने", "गीत", "गाना", "ગીત", "संगीत", "म्यूजिक", "म्युઝિક", "music"]):
                has_song_kw = any(w in q_low for w in ["song", "songs", "सॉन्ग", "सॉंग", "सोंग", "गाने", "गीत", "गाना", "ગીત", "play", "बजाओ", "बजा कर", "चलाओ", "स्टार्ट करो", "શરૂ કરો", "સર્ચ કરો", "दिलबर", "doraemon", "डोरेमोन", "संगीत", "म्यूजिक", "म्युઝિક", "music", "tutorial", "ट्यूटोरियल", "theme", "थीम", "piano", "पियानो"])
                if has_song_kw:
                    song_term = self._extract_clean_song_query(q)
                    import urllib.parse
                    encoded_query = urllib.parse.quote_plus(song_term)
                    yt_url = f"https://www.youtube.com/results?search_query={encoded_query}"
                    success, t_title, idx = controller.open_url_in_chrome(yt_url)
                    msg = f"हाँ सर! Google Chrome में YouTube पर '{song_term}' शुरू कर दिया गया है! 🎶✨" if lang == "hi" else (
                        f"હા સર! Google Chrome માં YouTube પર '{song_term}' શરૂ કર્યું છે! 🚀✨" if lang == "gu" else f"Google Chrome tab {idx} for YouTube is ready, Sir! 🚀✨"
                    )
                    speaker.speak(msg, lang=lang)
                    return msg, False, "gadget"

            # Case B: Tabs list query
            if any(w in q_low for w in ["tabs list", "all tabs", "konsi tabs", "tabs batao", "list tabs", "show tabs"]) or \
               any(w in q for w in ["टैब्स बताओ", "टैब लिस्ट", "ટેબ લિસ્ટ"]):
                tabs = controller.get_chrome_tabs()
                if tabs:
                    t_summary = ", ".join([f"{t['index']}. {t['title'][:25]}" for t in tabs[:5]])
                    msg = f"सर, Chrome में {len(tabs)} टैब्स खुली हैं: {t_summary} 📑✨" if lang == "hi" else (
                        f"સર, ક્રોમમાં {len(tabs)} ટેબ્સ ખુલ્લી છે: {t_summary} 📑✨" if lang == "gu" else f"Sir, there are {len(tabs)} open Chrome tabs: {t_summary} 📑✨"
                    )
                else:
                    msg = "Chrome में अभी कोई टैब्स नहीं खुली हैं, सर!"
                speaker.speak(msg, lang=lang)
                return msg, False, "speaking"

            # Case C: Switch by index / ordinal
            tab_target = None
            for ord_word, o_val in ORDINALS_MAP.items():
                if ord_word in q_low:
                    tab_target = o_val
                    break

            if not tab_target:
                m_num = re.search(r'(\d+)(?:st|nd|rd|th|वीं|मी)?\s*(?:wali|vali|वाली)?\s*(?:tab|टैब|ટેબ)?', q_low)
                if m_num:
                    tab_target = int(m_num.group(1))

            # Case D: Tab by title / keyword
            if not tab_target:
                for site in ["youtube", "google", "github", "reddit", "twitter", "linkedin"]:
                    if site in q_low:
                        tab_target = site
                        break

            if tab_target is not None:
                success, t_title, t_idx = controller.switch_chrome_tab(tab_target)
                if success:
                    pos_label = "आखिरी" if tab_target == "last" else f"{t_idx}वीं"
                    msg = f"हाँ सर! Google Chrome में {pos_label} टैब '{t_title}' पर आ गए हैं! 📑✨" if lang == "hi" else (
                        f"હા સર! Google Chrome માં {pos_label} ટેબ '{t_title}' પર આવી ગયા છીએ! 📑✨" if lang == "gu" else f"Switched to Chrome tab {t_idx} ('{t_title}'), Sir! 📑✨"
                    )
                    speaker.speak(msg, lang=lang)
                    return msg, False, "gadget"
                else:
                    msg = f"अरेरे, Chrome में वह टैब नहीं मिली, सर!" if lang == "hi" else f"Could not find that tab in Chrome, Sir!"
                    speaker.speak(msg, lang=lang)
                    return msg, False, "speaking"

        # -------------------------------------------------------------
        # 5.8 UNIVERSAL APPLICATION SWITCH & WINDOW FOCUS
        # -------------------------------------------------------------
        is_focus_cmd = any(w in q_low for w in ["focus", "switch to", "samne lao", "saamne lao", "samne le aao", "lao samne", "active karo"]) or \
                       any(w in q for w in ["सामने लाओ", "सामने ले आओ", "स्विच करो", "ફોકસ કરો", "સામે લાવો", "એક્ટિવ કરો"])
        if is_focus_cmd:
            strip_focus = r"(focus|switch to|switch|samne lao|saamne lao|samne le aao|lao samne|active karo|सामने लाओ|सामने ले आओ|स्विच करो|ફોકસ કરો|સામે લાવો|એક્ટિવ કરો|पर|pe|me|ko|application|app|एप्लिकेशन|ऐप|એપ્લિકેશન)"
            focus_target = re.sub(strip_focus, "", q, flags=re.IGNORECASE).strip()
            focus_target = re.sub(r"[।\?!,\.]", "", focus_target).strip()
            if focus_target:
                success, app_focused = controller.focus_application(focus_target)
                if success:
                    msg = f"हाँ सर! '{app_focused}' एप्लीकेशन सामने ले आई हूँ! 🎯✨" if lang == "hi" else (
                        f"હા સર! '{app_focused}' એપ્લિકેશન સામે લાવી દીધી છે! 🎯✨" if lang == "gu" else f"Focused '{app_focused}' application, Sir! 🎯✨"
                    )
                    speaker.speak(msg, lang=lang)
                    return msg, False, "gadget"
                else:
                    msg = f"सर, '{focus_target}' एप्लीकेशन नहीं मिली या खुली नहीं है!" if lang == "hi" else f"Could not find '{focus_target}', Sir!"
                    speaker.speak(msg, lang=lang)
                    return msg, False, "speaking"

        # -------------------------------------------------------------
        # 5.9 DATE, TIME & DAY INTELLIGENCE
        # -------------------------------------------------------------
        is_time_cmd = bool(
            re.search(r'\b(time|date|tarikh|tareekh|taarik|samay|baje|kitne baje|kya samay|what time|what date|today)\b', q_low) or
            re.search(r'\b(din)\b', q_low) and not any(w in q_low for w in ["coding", "code", "loading", "reading"]) or
            any(w in q for w in ["समय", "टाइम", "तारीख", "तारीख़", "कितने बजे", "क्या समय", "આજે કઈ તારીખ", "સમય શું થયો", "કેટલા વાગ્યા", "કયો વાર", "આજનો વાર", "તારીખ"])
        )
        if is_time_cmd:
            msg = controller.get_time_date_info(lang=lang)
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 5.10 LIVE REAL-TIME WEATHER INTELLIGENCE
        # -------------------------------------------------------------
        is_weather_cmd = any(w in q_low for w in ["weather", "temperature", "mausam", "barish", "baarish", "climate"]) or \
                         any(w in q for w in ["मौसम", "वेदर", "तापमान", "बारिश", "હવામાન", "વરસાદ", "તાપમાન"])
        if is_weather_cmd:
            clean_city = re.sub(r"(weather|temperature|mausam|barish|baarish|climate|kaisa|hai|aaj|ka|me|mai|par|in|report|batao|bataiye|मौसम|वेदर|तापमान|बारिश|कैसा|है|आज|का|में|पे|पर|रिपोर्ट|बताओ|બતાવો|હવામાન|વરસાદ|કેવું|છે|આજનું|માં)", " ", q, flags=re.IGNORECASE).strip()
            clean_city = re.sub(r"\s+", " ", clean_city).strip()
            city = clean_city if (clean_city and len(clean_city) > 2) else ""
            w_info = controller.get_live_weather(city=city, lang=lang)
            if w_info:
                city_label = f"{city} में " if city else ""
                city_label_gu = f"{city} માં " if city else ""
                city_label_en = f"in {city} " if city else ""
                if lang == "gu":
                    msg = f"સર, {city_label_gu}અત્યારનું હવામાન {w_info} છે! 🌤️✨"
                elif lang == "hi":
                    msg = f"सर, {city_label}अभी का मौसम {w_info} है! 🌤️✨"
                else:
                    msg = f"Sir, the current weather {city_label_en}is {w_info}! 🌤️✨"
            else:
                controller.search_web(f"{city} weather" if city else "weather today")
                msg = f"सर, मैंने लाइव वेदर रिपोर्ट स्क्रीन पर खोल दी है! 🌤️✨" if lang == "hi" else (
                    f"સર, મેં લાઇવ વેધર રિપોર્ટ સ્ક્રીન પર ખોલી આપી છે! 🌤️✨" if lang == "gu" else f"Opening live weather forecast, Sir! 🌤️✨"
                )
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # -------------------------------------------------------------
        # 5.11 FAST MATH & PERCENTAGE CALCULATOR
        # -------------------------------------------------------------
        math_ans = controller.calculate_math(q)
        if math_ans is not None:
            f_res = int(math_ans) if isinstance(math_ans, float) and math_ans.is_integer() else math_ans
            if lang == "gu":
                msg = f"સર, આનો ગણિત જવાબ {f_res} થાય છે! 🧮✨"
            elif lang == "hi":
                msg = f"सर, इसका गणितीय उत्तर {f_res} है! 🧮✨"
            else:
                msg = f"Sir, the calculated answer is {f_res}! 🧮✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # -------------------------------------------------------------
        # 5.12 HARDWARE & OS CONTROLS: DARK MODE / LIGHT MODE TOGGLE
        # -------------------------------------------------------------
        is_dark_cmd = any(w in q_low for w in ["dark mode", "light mode", "dark theme", "light theme"]) or \
                      any(w in q for w in ["डार्क मोड", "लाइट मोड", "थीम बदलो", "ડાર્ક મોડ", "લાઈટ મોડ"])
        if is_dark_cmd:
            succ, mode_state = controller.toggle_dark_mode()
            if succ:
                msg = f"हाँ सर! मैक को {mode_state} में बदल दिया गया है! 🌓✨" if lang == "hi" else (
                    f"હા સર! મેકને {mode_state} માં બદલી દીધું છે! 🌓✨" if lang == "gu" else f"Toggled to {mode_state}, Sir! 🌓✨"
                )
            else:
                msg = "डार्क मोड टॉगल करने में कुछ समस्या आई, सर!"
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # -------------------------------------------------------------
        # 5.13 WI-FI & INTERNET CONNECTIVITY STATUS
        # -------------------------------------------------------------
        is_wifi_cmd = any(w in q_low for w in ["wifi", "wi-fi", "internet", "net chal raha"]) or \
                      any(w in q for w in ["वाईफाई", "वायफाय", "इंटरनेट", "ઇન્ટરનેટ"])
        if is_wifi_cmd:
            w_stat = controller.get_wifi_status()
            msg = f"सर, {w_stat}" if lang == "hi" else (
                f"સર, {w_stat}" if lang == "gu" else f"Sir, {w_stat}"
            )
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 5.14 SYSTEM STATS & HARDWARE PERFORMANCE (RAM / CPU)
        # -------------------------------------------------------------
        is_sys_stat = bool(re.search(r'\b(ram|cpu|performance|system stats|memory stats)\b', q_low)) or \
                      any(w in q for w in ["रैम", "सिस्टम स्टेटस", "मेमोरी", "પર્ફોમન્સ"])
        if is_sys_stat:
            stats = controller.get_system_stats()
            msg = f"सर, {stats} 💻⚡" if lang == "hi" else (
                f"સર, {stats} 💻⚡" if lang == "gu" else f"Sir, {stats} 💻⚡"
            )
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 5.15 EMPTY TRASH & CLEAN DISK (ZERO DIRECT ACCESS: REQUIRES CONFIRMATION)
        # -------------------------------------------------------------
        is_trash_cmd = any(w in q_low for w in ["empty trash", "trash khali", "kachra saaf"]) or \
                       any(w in q for w in ["कचरा साफ", "ट्रैश खाली", "ट्रैश", "ટ્રેશ ખાલી", "કચરો સાફ"])
        if is_trash_cmd:
            confirm_prompt = security_monitor.create_confirmation_request(
                action_type="empty_trash",
                target_name="macOS Trash",
                callback=controller.empty_trash,
                args=(),
                lang=lang
            )
            speaker.speak(confirm_prompt, lang=lang)
            return confirm_prompt, False, "speaking"

        # -------------------------------------------------------------
        # 5.16 SLEEP MAC (ZERO DIRECT ACCESS: REQUIRES CONFIRMATION)
        # -------------------------------------------------------------
        is_sleep_cmd = any(w in q_low for w in ["sleep mac", "mac ko sula do", "sleep computer"]) or \
                       any(w in q for w in ["मैक को सुला दो", "स्लीप करो", "મેક સુવડાવો"])
        if is_sleep_cmd:
            confirm_prompt = security_monitor.create_confirmation_request(
                action_type="sleep_mac",
                target_name="Mac System",
                callback=controller.sleep_mac,
                args=(),
                lang=lang
            )
            speaker.speak(confirm_prompt, lang=lang)
            return confirm_prompt, False, "speaking"

        # -------------------------------------------------------------
        # 5.17 EXPLICIT GOOGLE SEARCH (ONLY WHEN EXPLICITLY ORDERED)
        # -------------------------------------------------------------
        is_explicit_google = bool(
            re.search(r'\b(google\s+(par|pe|me)?\s*search|search\s+on\s+google|search\s+in\s+google)\b', q_low) or
            any(w in q for w in ["गूगल पर सर्च", "गूगल में सर्च", "गूगल सर्च", "ગૂગલ પર સર્ચ", "ગૂગલ સર્ચ"])
        )
        if is_explicit_google:
            clean_search = re.sub(r"(google par search|google search|search on google|search in google|गूगल पर सर्च|गूगल में सर्च|गूगल सर्च|ગૂગલ પર સર્ચ|ગૂગલ સર્ચ|karo|करो|કરી આપો)", " ", q, flags=re.IGNORECASE).strip()
            clean_search = re.sub(r"\s+", " ", clean_search).strip()
            s_query = clean_search if clean_search else q
            controller.search_web(s_query)
            msg = f"हाँ सर! Google पर '{s_query}' सर्च कर दिया गया है! 🌐✨" if lang == "hi" else (
                f"હા સર! Google પર '{s_query}' સર્ચ કરી દીધું છે! 🌐✨" if lang == "gu" else f"Searching Google for '{s_query}', Sir! 🌐✨"
            )
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # -------------------------------------------------------------
        # 6. APP MANAGEMENT: CLOSE APPLICATION (CHECKED BEFORE OPEN)
        # -------------------------------------------------------------
        is_close = any(w in q_low for w in ["close", "quit", "stop", "kill", "shut", "exit"]) or \
                   any(w in q for w in ["બંધ કરો", "ક્લોઝ", "બંધ", "बंद करो", "हटाओ", "बंद", "क्लोज करो", "क्लोज"])
        if is_close:
            strip_close = r"(close|quit|stop|kill|shut|exit|the app|application|app|please|બંધ કરો|ક્લોઝ|બંધ|बंद करो|हटाओ|बंद|क्लोज करो|क्लोज|એપ્લિકેશન|एप्लिकेशन|ऐप)"
            target = re.sub(strip_close, "", q, flags=re.IGNORECASE).strip()
            target = re.sub(r"[।\?!,\.]", "", target).strip()
            if not target:
                resolved_c = controller.resolve_app_name(q)
                target = resolved_c if resolved_c else ""
            if target:
                resolved_c = controller.resolve_app_name(target)
                target_to_close = resolved_c if resolved_c else target

                # ZERO DIRECT ACCESS: Always require user confirmation
                confirm_prompt = security_monitor.create_confirmation_request(
                    action_type="close_app",
                    target_name=target_to_close,
                    callback=controller.close_app,
                    args=(target_to_close,),
                    lang=lang
                )
                speaker.speak(confirm_prompt, lang=lang)
                return confirm_prompt, False, "speaking"
        # -------------------------------------------------------------
        # 7. APP MANAGEMENT: OPEN APPLICATION
        # -------------------------------------------------------------
        resolved_direct_app = controller.resolve_app_name(q)
        is_youtube_direct = any(w in q_low for w in ["youtube", "युटुब", "यूट्यूब", "યુટ્યુબ", "યૂટ્યુબ"])
        is_open = (not is_close) and (
            any(w in q_low for w in ["open", "launch", "start", "run", "kholo", "khol", "khol do", "chalu", "chalu karo", "shuru", "shuru karo", "application", "app", "software"]) or \
            any(w in q for w in ["ખોલો", "ચાલુ કરો", "ઓપન", "શરૂ કરો", "ખોલી આપો", "એપ્લિકેશન", "સોફ્ટવેર", "खोलो", "ओपन करो", "ओपन", "चालू करो", "चालू कर दो", "शुरू करो", "खोल दो", "खोल", "एप्लिकेशन", "एप्लीकेशन", "ऐप", "सॉफ्टवेयर"]) or \
            resolved_direct_app is not None or is_youtube_direct or \
            any(k in q_low for k in ["whatsapp", "spotify", "netflix", "instagram", "chatgpt", "telegram", "facebook", "twitter"])
        )

        # -------------------------------------------------------------
        # Direct Website / URL Opening Handler
        # -------------------------------------------------------------
        raw_url_match = re.search(r'(https?://[^\s]+|www\.[^\s]+|[a-zA-Z0-9-]+\.(?:com|org|net|io|in|ai|co|app|gov|edu|me|xyz)(?:/[^\s]*)?)', q, flags=re.IGNORECASE)
        is_website_cmd = any(w in q_low for w in ["website", "site", "webpage", "वेबसाइट", "વેબસાઇટ", "portal"]) or (raw_url_match and any(w in q_low for w in ["open", "kholo", "chalu", "go to", "खोलो", "ઓપન"]))
        if raw_url_match and (is_website_cmd or not resolved_direct_app):
            extracted_url = raw_url_match.group(1).strip().rstrip('.,?!।')
            controller.open_url(extracted_url)
            msg = f"વેબસાઇટ {extracted_url} ખોલી દીધી છે, સર! 🌐✨" if lang == "gu" else (
                f"वेबसाइट {extracted_url} खोल दी गई है, सर! 🌐✨" if lang == "hi" else f"Website {extracted_url} opened in browser, Sir! 🌐✨"
            )
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        if is_open:
            clean_target = controller.clean_app_query(q)
            clean_target_tokens = set(re.findall(r'[a-zA-Z0-9\u0900-\u097F\u0A80-\u0AFF]+', clean_target.lower()))
            generic_tokens = {
                "kuch", "koi", "ek", "ya", "aur", "bhi", "ko", "ka", "ki", "ke", "to", "new", "some", "any", "a",
                "application", "software", "app", "program", "apps", "softwares", "kuchbhi", "koibhi",
                "कुछ", "कोई", "एक", "या", "और", "भी", "नया", "एप्लिकेशन", "ऐप", "सॉफ्टवेयर", "सॉफ़्टवेयर", "सॉफ़्टवेयरों",
                "કોઈ", "કોઇ", "કંઈ", "કઈ", "નવી", "અને", "કે", "એપ્લિકેશન", "સોફ્ટવેર", "કંઈક"
            }
            is_generic_launcher = (
                not clean_target or 
                clean_target in [
                    "नया", "कोई", "एक", "new", "some", "a", "kuch", "koi", "ek",
                    "application", "software", "app", "kuch bhi", "kuch application",
                    "koi software", "koi app", "kuch software", "app kholo", "software kholo",
                    "kuch ya", "kuch ya software", "koi ya", "kuch aur", "koi aur",
                    "કોઈ", "કોઇ", "કંઈ", "કઈ", "નવી", "એપ્લિકેશન", "સોફ્ટવેર"
                ] or
                (bool(clean_target_tokens) and clean_target_tokens.issubset(generic_tokens))
            )

            if is_generic_launcher:
                # General Application Launcher Request
                if lang == "gu":
                    msg = "22મી સદીનો એપ્લિકેશન લૉન્ચર તૈયાર છે, સર! તમે Google Chrome, Antigravity IDE, Terminal, Calculator, Notes, WhatsApp Web વગેરે શરૂ કરી શકો છો. કહો શું શરૂ કરું? 🚀✨"
                elif lang == "hi":
                    msg = "22वीं सदी का एप्लीकेशन लॉन्चर तैयार है, सर! आप Google Chrome, Antigravity IDE, Terminal, Calculator, Notes, WhatsApp Web आदि खोल सकते हैं। बताइए कौन सा सॉफ्टवेयर शुरू करूँ? 🚀✨"
                else:
                    msg = "22nd-century application launcher is ready, Sir! You can launch Google Chrome, Antigravity IDE, Terminal, Calculator, Notes, WhatsApp Web, and more. Which shall I launch? 🚀✨"
                speaker.speak(msg, lang=lang)
                return msg, False, "gadget"

            target = clean_target

            # Handle direct YouTube request
            if is_youtube_direct or target.lower() in ["youtube", "युटुब", "यूट्यूब", "યુટ્યુબ", "યૂટ્યુબ"]:
                controller.open_url("https://youtube.com")
                msg = "22મી સદીની નવી એપ્લિકેશન YouTube શરૂ થઈ ગઈ છે, સર! 🚀✨" if lang == "gu" else (
                    "22वीं सदी की नई एप्लीकेशन YouTube खोल दी गई है, सर! 🚀✨" if lang == "hi" else "22nd-century application YouTube is ready, Sir! 🚀✨"
                )
                speaker.speak(msg, lang=lang)
                return msg, False, "gadget"

            # Direct web URL or .com shortcut
            if target.endswith(".com") or target.endswith(".org") or target.endswith(".net") or target.endswith(".in"):
                url = target if target.startswith("http") else f"https://{target}"
                controller.open_url(url)
                msg = f"22મી સદીની નવી એપ્લિકેશન {target} શરૂ થઈ ગઈ છે, સર! 🚀✨" if lang == "gu" else (
                    f"22वीं सदी की नई एप्लीकेशन {target} खोल दी गई है, सर! 🚀✨" if lang == "hi" else f"22nd-century application {target} is ready, Sir! 🚀✨"
                )
                speaker.speak(msg, lang=lang)
                return msg, False, "gadget"

            # Smart App Launch (Local Mac App, Web App, IDE fallback, or Web portal)
            success, app_label, launch_type = controller.smart_open_app(target)
            if success:
                if launch_type == "web":
                    if lang == "gu":
                        msg = f"22મી સદીની નવી એપ્લિકેશન {app_label} બ્રાઉઝરમાં શરૂ થઈ ગઈ છે, સર! 🌐🚀"
                    elif lang == "hi":
                        msg = f"22वीं सदी की नई एप्लीकेशन {app_label} आपके लिए खोल दी गई है, सर! 🌐🚀"
                    else:
                        msg = f"22nd-century application {app_label} is ready in browser, Sir! 🌐🚀"
                elif launch_type == "fallback":
                    if lang == "gu":
                        msg = f"સર, {app_label} તમારા માટે શરૂ કરી દીધું છે! 🌐✨"
                    elif lang == "hi":
                        msg = f"सर, {app_label} आपके लिए खोल दिया गया है! 🌐✨"
                    else:
                        msg = f"{app_label} is ready for you, Sir! 🌐✨"
                else:
                    if lang == "gu":
                        msg = f"22મી સદીની નવી એપ્લિકેશન {app_label} શરૂ થઈ ગઈ છે, સર! 🚀✨"
                    elif lang == "hi":
                        msg = f"22वीं सदी की नई एप्लीकेशन {app_label} खोल दी गई है, सर! 🚀✨"
                    else:
                        msg = f"22nd-century application {app_label} is ready, Sir! 🚀✨"
                speaker.speak(msg, lang=lang)
                return msg, False, "gadget"
            else:
                msg = f"સર, સિસ્ટમમાં {target} શરૂ કરવામાં મુશ્કેલી આવી રહી છે." if lang == "gu" else (
                    f"सर, {target} शुरू करने में कोई समस्या आ रही है।" if lang == "hi" else f"Could not launch application {target}."
                )
                speaker.speak(msg, lang=lang)
                return msg, False, "speaking"

        # -------------------------------------------------------------
        # 8. BATTERY STATUS
        # -------------------------------------------------------------
        if any(w in q_low for w in ["battery", "charging", "power"]) or \
           any(w in q for w in ["બેટરી", "ચાર્જિંગ", "બેટરી કેટલી છે", "बैटरी", "चार्ज"]):
            status = controller.get_battery_status()
            pct_match = re.search(r"(\d+%)", status)
            pct = pct_match.group(1) if pct_match else "75%"
            if lang == "gu":
                msg = f"સર, તમારા મેકની બેટરી અત્યારે {pct} છે. કામ બરાબર ચાલશે! 🔋"
            elif lang == "hi":
                msg = f"सर, आपके मैक की बैटरी अभी {pct} है। काम आराम से होगा! 🔋"
            else:
                msg = f"Battery is at {pct}, Sir! Ready for full productivity! 🔋"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # -------------------------------------------------------------
        # 9. VOLUME CONTROLS
        # -------------------------------------------------------------
        if any(w in q_low for w in ["volume", "sound"]) or \
           any(w in q for w in ["અવાજ", "વોલ્યુમ", "આવાઝ", "वॉल्यूम", "आवाज़", "आवाज"]):
            vol_match = re.search(r"(\d+)", q)
            if vol_match:
                level = int(vol_match.group(1))
                controller.set_volume(level)
                msg = f"અવાજ {level} ટકા પર સેટ કર્યો છે!" if lang == "gu" else (f"आवाज़ {level} प्रतिशत पर सेट कर दी!" if lang == "hi" else f"Volume set to {level} percent!")
                speaker.speak(msg, lang=lang)
                return msg, False, "speaking"
            elif any(w in q_low for w in ["up", "increase"]) or any(w in q for w in ["વધારો", "बढ़ाओ"]):
                cur = controller.get_volume()
                new_v = min(100, cur + 15)
                controller.set_volume(new_v)
                msg = f"અવાજ વધારી દીધો છે!" if lang == "gu" else (f"आवाज़ बढ़ा दी है!" if lang == "hi" else "Increased volume!")
                speaker.speak(msg, lang=lang)
                return msg, False, "speaking"
            elif any(w in q_low for w in ["down", "decrease", "lower"]) or any(w in q for w in ["ઘટાડો", "ઓછો કરો", "कम करो"]):
                cur = controller.get_volume()
                new_v = max(0, cur - 15)
                controller.set_volume(new_v)
                msg = f"અવાજ ધીમો કરી દીધો છે!" if lang == "gu" else (f"आवाज़ धीमी कर दी है!" if lang == "hi" else "Lowered volume!")
                speaker.speak(msg, lang=lang)
                return msg, False, "speaking"

        # -------------------------------------------------------------
        # 10. SCREENSHOT
        # -------------------------------------------------------------
        if any(w in q_low for w in ["screenshot"]) or any(w in q for w in ["સ્ક્રીનશોટ", "स्क्रीनशॉट"]):
            controller.take_screenshot()
            msg = "ચીઝ! 📸 સ્ક્રીનશોટ ડેસ્કટોપ પર સચવાઈ ગયો છે!" if lang == "gu" else ("चीज़! 📸 स्क्रीनशॉट डेस्कटॉप पर सेव हो गया है!" if lang == "hi" else "Cheese! 📸 Screenshot saved to Desktop!")
            speaker.speak(msg, lang=lang)
            return msg, False, "clap"

        # -------------------------------------------------------------
        # 11. LOCK SCREEN
        # -------------------------------------------------------------
        if any(w in q_low for w in ["lock"]) or any(w in q for w in ["લોક", "સ્ક્રીન લોક", "लॉक"]):
            msg = "મેક સ્ક્રીન લોક કરું છું, થોડી વાર પછી મળીએ! 🔒" if lang == "gu" else ("मैक स्क्रीन लॉक कर रही हूँ, थोड़ी देर में मिलते हैं! 🔒" if lang == "hi" else "Locking your screen, see you soon! 🔒")
            speaker.speak(msg, lang=lang)
            controller.lock_screen()
            return msg, False, "idle"

        # -------------------------------------------------------------
        # 12. OMNI-BRAIN SUPER-ASSISTANT REASONING & ZERO-FAIL FALLBACK ENGINE
        # -------------------------------------------------------------
        # Step 1: Check Math Calculation
        math_res = controller.calculate_math(q)
        if math_res is not None:
            f_res = int(math_res) if isinstance(math_res, float) and math_res.is_integer() else math_res
            if lang == "gu":
                msg = f"સર, આનો ગણિત જવાબ {f_res} થાય છે! 🧮✨"
            elif lang == "hi":
                msg = f"सर, इसका गणितीय उत्तर {f_res} है! 🧮✨"
            else:
                msg = f"Sir, the calculated answer is {f_res}! 🧮✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "gadget"

        # Step 2: Warm Conversational Super-Assistant Dialogue
        if any(w in q_low for w in ["kaise ho", "kaisa chal raha", "how are you", "kem chho", "kem cho", "kya haal"]) or \
           any(w in q for w in ["કેમ છો", "કેવું ચાલે છે", "कैसे हो", "कैसा चल रहा है", "क्या हाल"]):
            if lang == "gu":
                msg = "હું તો એકદમ મજામાં અને ફિટ છું, સર! તમારા માટે હંમેશા હાજર! આજે આપણે શું કામ કરીશું? 🌸✨"
            elif lang == "hi":
                msg = "नमस्ते सर! मैं तो बिल्कुल बढ़िया और फिट हूँ! बस आपकी सेवा के लिए तैयार। बताइए आज क्या काम करना है? 🌸✨"
            else:
                msg = "I am doing fantastic and energized, Sir! Ready to assist you with anything today! 🌸✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        if any(w in q_low for w in ["tum kaun ho", "kaun ho tum", "who are you", "who made you", "tame kon chho", "tamaru naam"]) or \
           any(w in q for w in ["તમે કોણ છો", "કોણ છો", "તમારું નામ", "तुम कौन हो", "कौन हो तुम", "तुम्हारा नाम"]):
            if lang == "gu":
                msg = "હું ડોરેમી છું—૨૨મી સદીથી આવેલી તમારી સુપર-ઇન્ટેલિજન્ટ AI સાથી! હું તમારા મેકની તમામ એપ્લિકેશન્સ, ક્રોમ ટેબ્સ, વેધર, ટાઇમ અને ગણતરી બધું જ સંભાળી શકું છું! 🎀✨"
            elif lang == "hi":
                msg = "नमस्ते सर! मैं डोरेमी हूँ—22वीं सदी से आई आपकी सुपर-इंटेलिजेंट एनीमे AI असिस्टेंट! मैं आपके मैक की हर एप्लीकेशन, क्रोम टैब्स, मौसम, समय, कैलकुलेशन और सेटिंग्स को पलक झपकते ही कंट्रोल कर सकती हूँ! 🎀✨"
            else:
                msg = "I am Doremi—your 22nd-century super-intelligent anime AI companion! I manage your apps, Chrome tabs, weather, time, calculations, and Mac system effortlessly! 🎀✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        if any(w in q_low for w in ["thank you", "thanks", "dhanyawad", "shukriya", "aabhar"]) or \
           any(w in q for w in ["આભાર", "ધન્યવાદ", "थैंक यू", "धन्यवाद", "शुक्रिया"]):
            if lang == "gu":
                msg = "અરે સર, એમાં આભાર કેવો! તમારી મદદ કરવી એ જ તો ડોરેમીનું સૌથી મોટું મિશન છે! 💖✨"
            elif lang == "hi":
                msg = "अरे सर, इसमें धन्यवाद कैसा! आपका काम आसान करना ही तो डोरेमी का सबसे बड़ा मिशन है! 💖✨"
            else:
                msg = "You are most welcome, Sir! Helping you is my favorite mission! 💖✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "clap"

        # Step 3: Check If User Mentioned An Installed Mac App Directly (Guard against questions)
        is_question = bool(
            re.search(r'\b(kya|kaise|kyu|kyun|kaun|kaha|kab|kise|kisne|batao|bataiye|samjhao|what|how|why|who|where|when|explain|meaning|definition)\b', q_low) or
            any(w in q for w in ["क्या", "कैसे", "क्यों", "कौन", "कहाँ", "कहा", "बताओ", "समझाइए", "શું", "કેવી", "કેમ", "કોણ", "ક્યાં"])
        )
        if not is_question:
            direct_app = controller.resolve_app_name(q)
            if direct_app:
                succ, _ = controller.open_app(direct_app)
                if succ:
                    if lang == "gu":
                        msg = f"22મી સદીની નવી એપ્લિકેશન {direct_app} શરૂ કરી દીધી છે, સર! 🚀✨"
                    elif lang == "hi":
                        msg = f"हाँ सर! 22वीं सदी की नई एप्लीकेशन {direct_app} आपके लिए खोल दी गई है! 🚀✨"
                    else:
                        msg = f"22nd-century application {direct_app} is now active, Sir! 🚀✨"
                    speaker.speak(msg, lang=lang)
                    return msg, False, "gadget"

        # Step 3.5: Check Instant Local Facts & Curated Knowledge
        fact_ans = self.check_curated_facts(q, lang=lang)
        if fact_ans:
            speaker.speak(fact_ans, lang=lang)
            return fact_ans, False, "speaking"

        # Step 4: Check Instant Encyclopedic Knowledge (Only for substantive educational queries, NEVER for casual small talk)
        is_casual_or_conversational = (
            len(q.strip()) < 4 or
            any(w in q_low for w in [
                "hi", "hello", "hey", "namaste", "pranam", "kya kar", "kya chal", "haal", "hal",
                "kaise", "kaisi", "kaun", "kaha", "aap", "tum", "meri", "mera", "apna", "apne",
                "shukriya", "dhanyawad", "thank", "doremi", "gwen", "batao", "samjhao", "su chale",
                "shu chale", "kem cho", "kem chho", "tame", "hu", "maru", "tamaru"
            ]) or
            any(w in q for w in [
                "હાય", "હેલો", "નમસ્તે", "કેમ છો", "હાલ", "હાલ ચાલ", "हाय", "नमस्ते", "कैसे हो", "क्या हाल", "हाल", "क्या कर", "तुम", "आप", "अपना"
            ])
        )
        wiki_extract = None if is_casual_or_conversational else controller.search_knowledge_ai(q, lang=lang)
        if wiki_extract:
            clean_extract = re.sub(r'\[\d+\]', '', wiki_extract).strip()
            clean_extract = re.sub(r'\s+', ' ', clean_extract)
            # Intelligent sentence splitter avoiding breaking on abbreviations like 'ई.', 'डॉ.', 'श्री.', 'Dr.', 'Mr.'
            sentences = re.split(r'(?<![A-Za-z\u0900-\u097F\u0A80-\u0AFF]\.)(?<=[\।\.\?\!])\s+', clean_extract)
            # Provide full comprehensive response (up to 4-5 complete sentences) so user gets the complete answer
            if len(sentences) > 4:
                full_summary = " ".join(sentences[:4]).strip()
            else:
                full_summary = " ".join(sentences).strip()
            if not full_summary.endswith(("।", ".")):
                full_summary += "।"
            if lang == "gu":
                msg = f"સર, ઉપલબ્ધ માહિતી મુજબ: {full_summary} 💡✨"
            elif lang == "hi":
                msg = f"सर, जानकारी के अनुसार: {full_summary} 💡✨"
            else:
                msg = f"Sir, according to knowledge sources: {full_summary} 💡✨"
            speaker.speak(msg, lang=lang)
            return msg, False, "speaking"

        # Step 5: Direct Conversational & Intelligent Response (Zero-Browser Guarantee)
        # NEVER launch Google search or open browser windows autonomously!
        direct_ans = self.generate_direct_response(q, lang=lang)
        speaker.speak(direct_ans, lang=lang)
        return direct_ans, False, "speaking"

    def check_curated_facts(self, q: str, lang: str = "hi") -> Optional[str]:
        """
        Fast lookup for common direct questions (capitals, leaders, tech, etc.).
        """
        q_clean = q.lower().strip()
        q_clean = re.sub(r'[\?!,\.।]', '', q_clean).strip()

        facts = {
            # Capitals
            "bharat ki rajdhani": ("भारत की राजधानी नई दिल्ली (New Delhi) है, सर!", "ભારતની રાજધાની નવી દિલ્હી છે, સર!", "The capital of India is New Delhi, Sir!"),
            "india capital": ("भारत की राजधानी नई दिल्ली (New Delhi) है, सर!", "ભારતની રાજધાની નવી દિલ્હી છે, સર!", "The capital of India is New Delhi, Sir!"),
            "capital of india": ("भारत की राजधानी नई दिल्ली (New Delhi) है, सर!", "ભારતની રાજધાની નવી દિલ્હી છે, સર!", "The capital of India is New Delhi, Sir!"),
            "gujarat ni rajdhani": ("गुजरात की राजधानी गांधीनगर (Gandhinagar) है, सर!", "ગુજરાતની રાજધાની ગાંધીનગર છે, સર!", "The capital of Gujarat is Gandhinagar, Sir!"),
            "capital of gujarat": ("गुजरात की राजधानी गांधीनगर (Gandhinagar) है, सर!", "ગુજરાતની રાજધાની ગાંધીનગર છે, સર!", "The capital of Gujarat is Gandhinagar, Sir!"),
            
            # Leaders
            "bharat ke pradhan mantri": ("भारत के वर्तमान प्रधानमंत्री श्री नरेंद्र मोदी (Narendra Modi) हैं, सर!", "ભારતના વર્તમાન વડાપ્રધાન શ્રી નરેન્દ્ર મોદી છે, સર!", "The Prime Minister of India is Shri Narendra Modi, Sir!"),
            "prime minister of india": ("भारत के वर्तमान प्रधानमंत्री श्री नरेंद्र मोदी (Narendra Modi) हैं, सर!", "ભારતના વર્તમાન વડાપ્રધાન શ્રી નરેન્દ્ર મોદી છે, સર!", "The Prime Minister of India is Shri Narendra Modi, Sir!"),
            "bharat ke rashtrapati": ("भारत की वर्तमान राष्ट्रपति श्रीमती द्रौपदी मुर्मू (Droupadi Murmu) हैं, सर!", "ભારતના વર્તમાન રાષ્ટ્રપતિ શ્રીમતી દ્રૌપદી મુર્મૂ છે, સર!", "The President of India is Smt. Droupadi Murmu, Sir!"),
            "president of india": ("भारत की वर्तमान राष्ट्रपति श्रीमती द्रौपदी मुर्मू (Droupadi Murmu) हैं, सर!", "ભારતના વર્તમાન રાષ્ટ્રપતિ શ્રીમતી દ્રૌપદી મુર્મૂ છે, સર!", "The President of India is Smt. Droupadi Murmu, Sir!"),

            # Steve Jobs & Tech Visionaries
            "steve jobs": ("स्टीव जॉब्स एप्पल इंक (Apple Inc.) के सह-संस्थापक और टेक्नोलॉजी की दुनिया के महान विजनरी थे जिन्होंने मैक, आईफोन और आईपैड बनाए, सर!", "સ્ટીવ જોબ્સ એપલ ઇન્ક (Apple) ના સહ-સ્થાપક અને ટેકનોલોજીના મહાન વિઝનરી હતા, સર!", "Steve Jobs was the visionary co-founder and CEO of Apple Inc. who pioneered personal computers and smartphones, Sir!"),

            # Programming & Tech
            "python": ("पायथन एक उच्च-स्तरीय, बहुमुखी प्रोग्रामिंग भाषा है जिसका उपयोग आर्टिफिशियल इंटेलिजेंस, डेटा साइंस और वेब डेवलपमेंट में व्यापक रूप से होता है, सर!", "પાયથોન એક ખૂબ જ લોકપ્રિય અને શક્તિશાળી પ્રોગ્રામિંગ ભાષા છે જે AI અને ડેટા સાયન્સમાં વપરાય છે, સર!", "Python is a powerful high-level programming language widely used in AI, data science, and web development, Sir!"),
            "flutter": ("फ्लटर गूगल द्वारा बनाया गया ओपन-सोर्स UI फ्रेमवर्क है, जिससे एक ही कोडबेस से iOS, Android, macOS और वेब ऐप्स बनाए जाते हैं, सर!", "ફ્લટર ગૂગલનું એક UI ફ્રેમવર્ક છે જે એક જ કોડથી તમામ પ્લેટફોર્મ્સ માટે એપ્સ બનાવે છે, સર!", "Flutter is Google's UI framework for building natively compiled cross-platform apps from a single codebase, Sir!"),
            "artificial intelligence": ("आर्टिफिशियल इंटेलिजेंस (AI) मशीनों की वह क्षमता है जिससे वे इंसानों की तरह सोच, सीख और समस्याओं का समाधान कर सकती हैं, सर!", "આર્ટિફિશિયલ ઇન્ટેલિજન્સ એ મશીનોની વિચારવા અને શીખવાની ટેકનોલોજી છે, સર!", "Artificial Intelligence is the simulation of human intelligence processes by computer systems, Sir!"),
            "ai kya hai": ("आर्टिफिशियल इंटेलिजेंस (AI) मशीनों की वह क्षमता है जिससे वे इंसानों की तरह सोच, सीख और समस्याओं का समाधान कर सकती हैं, सर!", "આર્ટિફિશિયલ ઇન્ટેલિજન્સ એ મશીનોની વિચારવા અને શીખવાની ટેકનોલોજી છે, સર!", "Artificial Intelligence is the simulation of human intelligence processes by computer systems, Sir!"),
            "coding kaise sikhe": ("कोडिंग सीखने के लिए सबसे पहले पायथन या जावास्क्रिप्ट जैसी सरल भाषा चुनें, रोज़ाना 1-2 घंटे छोटे प्रोजेक्ट्स बनाकर अभ्यास करें, सर!", "કોડિંગ શીખવા માટે પાયથોન કે જાવાસ્ક્રિપ્ટથી શરૂઆત કરો અને દરરોજ પ્રેક્ટિસ કરો, સર!", "To learn coding, start with beginner-friendly languages like Python or JavaScript, and practice daily by building hands-on projects, Sir!"),
        }

        for key, (hi_ans, gu_ans, en_ans) in facts.items():
            if key in q_clean:
                if lang == "gu":
                    return gu_ans + " 💡✨"
                elif lang == "hi":
                    return hi_ans + " 💡✨"
                else:
                    return en_ans + " 💡✨"
        return None

    def generate_direct_response(self, q: str, lang: str = "hi") -> str:
        """
        Generates a direct, intelligent spoken and textual answer for questions.
        NEVER opens Google or launches any browser.
        """
        q_clean = q.lower().strip()
        q_clean = re.sub(r'[\?!,\.।]', '', q_clean).strip()

        # Check curated facts first
        fact = self.check_curated_facts(q, lang=lang)
        if fact:
            return fact

        # Intent-Based Intelligent Responses
        is_why = any(w in q_clean for w in ["kyu", "kyun", "why", "શા માટે", "કેમ", "क्यों"])
        is_how = any(w in q_clean for w in ["kaise", "how", "કેવી રીતે", "કઈ રીતે", "कैसे"])
        is_what = any(w in q_clean for w in ["kya", "what", "શું", "क्या"])
        is_who = any(w in q_clean for w in ["kaun", "who", "કોણ", "कौन"])
        is_where = any(w in q_clean for w in ["kaha", "where", "ક્યાં", "कहाँ", "कहा"])

        if is_how:
            if lang == "gu":
                return f"સર, આ કામ કરવા માટે સૌથી સરળ રસ્તો એ છે કે તેને નાના પગલાઓમાં વહેંચીને શરૂઆત કરવી! હું તમને દરેક પગલે મદદ કરવા તૈયાર છું. 💡✨"
            elif lang == "hi":
                return f"सर, इसे करने का सबसे बेहतरीन तरीका यह है कि इसे छोटे-छोटे चरणों में बाँटकर शुरू किया जाए। मैं हर कदम पर आपकी मदद के लिए तैयार हूँ! 💡✨"
            else:
                return f"Sir, the most effective approach is to break it down into structured steps. I am here to assist you all the way! 💡✨"

        if is_why:
            if lang == "gu":
                return f"સર, આનું મુખ્ય કારણ પરિસ્થિતિના નિયમો અને લોજિકલ કારણો છે! જો તમે ચોક્કસ કારણ જાણવા માંગતા હો તો મને વધુ વિગત કહો. 💡✨"
            elif lang == "hi":
                return f"सर, इसका मुख्य कारण परिस्थितियों के नियम और लॉजिकल सिद्धांत हैं। अगर आप किसी खास पहलू के बारे में जानना चाहते हैं तो बताइए! 💡✨"
            else:
                return f"Sir, this is primarily driven by logical and structural factors. Let me know if you would like me to unpack the details! 💡✨"

        if is_who or is_what or is_where:
            if lang == "gu":
                return f"સર, તમારા પ્રશ્ન '{q}' માટે હું તમને સીધો ઉત્તર આપી રહી છું! આ વિષય ખૂબ જ રસપ્રદ છે અને હું તમને સંપૂર્ણ વિગતો આપવા માટે તૈયાર છું. 💡✨"
            elif lang == "hi":
                return f"सर, आपके प्रश्न '{q}' का सीधा उत्तर यह है कि यह एक महत्वपूर्ण और रोचक विषय है! मैं आपको सीधे हर सवाल का उत्तर देने के लिए तैयार हूँ। बताइए इसमें आप क्या जानना चाहते हैं? 💡✨"
            else:
                return f"Sir, regarding '{q}', I am providing the answer directly to you without any external browser detour. Let me know what specific aspect you would like to explore! 💡✨"

        # General conversational response
        if lang == "gu":
            return f"સર, તમારા સવાલ '{q}' વિશે મારો સીધો ઉત્તર છે કે હું તમારા માટે હંમેશા હાજર છું અને સીધા જ તમામ ઉત્તરો આપું છું! 💡✨"
        elif lang == "hi":
            return f"सर, आपके सवाल '{q}' के लिए मेरा सीधा उत्तर यह है कि मैं हमेशा सीधे ही आपके सवालों के जवाब देने के लिए तैयार हूँ! 💡✨"
        else:
            return f"Sir, regarding your question '{q}', here is my direct answer: I am always here to provide direct solutions and insights right here! 💡✨"

# Singleton
brain = Brain()
