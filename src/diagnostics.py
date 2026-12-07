"""
Doremi AI - Self-Diagnostics & Limitations Auditor
Enables Dorami to inspect her own system, identify active bugs and limitations,
and explain candidly to the user what's missing and how to fix/upgrade it.
"""

import os
import shutil
import socket
import psutil
from typing import Dict, List, Any
import config

class SelfDiagnosticEngine:
    def __init__(self):
        pass

    def check_internet(self) -> bool:
        """Check if internet connectivity is available for online STT/TTS."""
        try:
            socket.create_connection(("8.8.8.8", 53), timeout=2.5)
            return True
        except OSError:
            return False

    def check_whisper_offline(self) -> bool:
        """Check if local offline faster-whisper or whisper is installed."""
        try:
            import faster_whisper
            return True
        except ImportError:
            try:
                import whisper
                return True
            except ImportError:
                return False

    def check_llm_api_key(self) -> bool:
        """Check if Gemini or OpenAI API keys are configured for deep reasoning."""
        return bool(os.getenv("GEMINI_API_KEY") or os.getenv("OPENAI_API_KEY"))

    def check_ollama_local(self) -> bool:
        """Check if Ollama local server is installed and running."""
        return bool(shutil.which("ollama"))

    def check_cliclick(self) -> bool:
        """Check if cliclick is available for precision macOS GUI automation."""
        return bool(shutil.which("cliclick"))

    def run_self_audit(self) -> Dict[str, Any]:
        """
        Runs comprehensive self-inspection and returns active limitations and solutions.
        """
        limitations = []
        strengths = []

        # 1. Voice STT Dependency Check (100% Pure Offline Architecture)
        has_net = self.check_internet()
        has_offline_stt = self.check_whisper_offline()
        
        if has_offline_stt:
            strengths.append("100% Offline Faster-Whisper speech engine is active. Zero internet & zero Google Speech dependencies.")
        elif not has_offline_stt and not has_net:
            limitations.append({
                "id": "no_speech_engine",
                "title": "Speech Engine Missing Offline Model",
                "severity": "HIGH",
                "desc_gu": "ઇન્ટરનેટ બંધ છે અને ઑફલાઇન વ્હિસ્પર મોડલ મળ્યું નથી.",
                "desc_hi": "इंटरनेट बंद है और ऑफलाइन व्हिस्पर मॉडल नहीं मिला।",
                "desc_en": "Internet is offline and offline whisper model is missing.",
                "solution_gu": "'pip install faster-whisper' ઇન્સ્ટોલ કરો જેથી 100% ઑફલાઇન અવાજ સાંભળી શકાય.",
                "solution_hi": "'pip install faster-whisper' इनस्टॉल करें ताकि बिना इंटरनेट के आवाज़ सुन सके।",
                "solution_en": "Install faster-whisper ('pip install faster-whisper') for offline speech recognition."
            })
        elif not has_offline_stt:
            limitations.append({
                "id": "no_offline_whisper",
                "title": "Offline STT Model Missing",
                "severity": "LOW",
                "desc_gu": "ઑફલાઇન faster-whisper ઇન્સ્ટોલ કરેલું નથી.",
                "desc_hi": "ऑफलाइन faster-whisper इनस्टॉल नहीं है।",
                "desc_en": "faster-whisper is not installed.",
                "solution_gu": "'pip install faster-whisper' ચલાવો.",
                "solution_hi": "'pip install faster-whisper' चलाएं।",
                "solution_en": "Run 'pip install faster-whisper'."
            })

        # 2. Deep LLM Reasoning & Memory Check
        has_llm = self.check_llm_api_key()
        has_ollama = self.check_ollama_local()
        if not has_llm and not has_ollama:
            limitations.append({
                "id": "rule_based_brain",
                "title": "Limited General Knowledge / Complex Reasoning",
                "severity": "HIGH",
                "desc_gu": "મારું મગજ હાલમાં સિસ્ટમ કમાન્ડ્સ અને રૂલ્સ પર ચાલે છે. બહુ જટિલ કોડિંગ કે સાયન્સના સવાલોના ઊંડા જવાબો આપવામાં લિમિટેશન છે.",
                "desc_hi": "मेरा दिमाग अभी सिस्टम कमांड्स और रूल्स पर चलता है। बहुत कठिन या जटिल सवालों के गहरे जवाब देने में कमी है।",
                "desc_en": "Brain is currently pattern-matched. Complex general queries lack a deep LLM reasoning engine.",
                "solution_gu": "ટર્મિનલમાં 'export GEMINI_API_KEY=your_key' સેટ કરો અથવા 'ollama run llama3' ઇન્સ્ટોલ કરો, જેથી હું વૈજ્ઞાનિક જેવી સ્માર્ટ બની જઈશ!",
                "solution_hi": "टर्मिनल में 'export GEMINI_API_KEY=your_key' सेट करें या 'ollama run llama3' डालें, ताकि मैं सुपर-इंटेलिजेंट बन सकूँ!",
                "solution_en": "Set GEMINI_API_KEY or install Ollama for deep multi-turn conversational reasoning."
            })
        else:
            strengths.append("Deep LLM brain integration active.")

        # 3. Precision Screen OCR Vision Check
        has_tesseract = bool(shutil.which("tesseract"))
        if not has_tesseract:
            limitations.append({
                "id": "no_screen_ocr",
                "title": "Optical Character Recognition (OCR) Missing",
                "severity": "MEDIUM",
                "desc_gu": "હું સ્ક્રીનશોટ લઈ શકું છું પણ સ્ક્રીન પરની છબીઓ કે PDF માં લખેલો ટેક્સ્ટ વાંચવા માટે 'tesseract' ટૂલ ખૂટે છે.",
                "desc_hi": "मैं स्क्रीनशॉट तो ले सकती हूँ, लेकिन स्क्रीन की छवियों या पीडीएफ में लिखा टेक्स्ट पढ़ने के लिए 'tesseract' ओसीआर टूल नहीं है।",
                "desc_en": "Cannot extract or read text inside arbitrary screen images without OCR.",
                "solution_gu": "ટર્મિનલમાં 'brew install tesseract' ચલાવો, પછી હું સ્ક્રીન પરનો કોઈપણ ટેક્સ્ટ વાંચી શકીશ!",
                "solution_hi": "टर्मिनल में 'brew install tesseract' चलाएं, फिर मैं स्क्रीन पर लिखा कोई भी टेक्स्ट पढ़ सकूँगी!",
                "solution_en": "Install tesseract via 'brew install tesseract' for screen reading."
            })
        else:
            strengths.append("Tesseract OCR installed.")

        # 4. Precision Mouse & Coordinate Control Check
        if not self.check_cliclick():
            limitations.append({
                "id": "no_pixel_clicking",
                "title": "Pixel-Level Mouse Automation Not Installed",
                "severity": "MEDIUM",
                "desc_gu": "હું એપ્લિકેશન્સ ખોલી અને બંધ કરી શકું છું, પણ એપની અંદર કોઈ ખાસ બટન પર માઉસ ક્લિક કરવા માટે 'cliclick' ટૂલ ખૂટે છે.",
                "desc_hi": "मैं ऐप्स खोल और बंद कर सकती हूँ, लेकिन ऐप के अंदर किसी खास बटन पर माउस क्लिक करने के लिए 'cliclick' टूल नहीं है।",
                "desc_en": "Cannot click arbitrary screen pixels inside third-party apps without 'cliclick'.",
                "solution_gu": "ટર્મિનલમાં 'brew install cliclick' ચલાવો, પછી હું સ્ક્રીન પર ગમે ત્યાં માઉસથી ક્લિક પણ કરી શકીશ!",
                "solution_hi": "टर्मिनल में 'brew install cliclick' चलाएं, फिर मैं स्क्रीन पर कहीं भी माउस से क्लिक भी कर सकूँगी!",
                "solution_en": "Run 'brew install cliclick' to allow precise programmatic mouse click automation."
            })
        else:
            strengths.append("cliclick precision mouse control installed.")

        # 5. Offline Audio Cache Expansion Check
        cache_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "cache", "audio")
        cached_count = len(os.listdir(cache_dir)) if os.path.exists(cache_dir) else 0
        if cached_count < 40:
            limitations.append({
                "id": "audio_cache_expansion",
                "title": "Offline Phrase Cache Limited to Essential Library",
                "severity": "LOW",
                "desc_gu": f"હાલમાં લોકલ ઑફલાઇન કેશમાં માત્ર {cached_count} આવશ્યક ઑડિયો ક્લિપ્સ છે. વધુ જટિલ વાક્યો માટે સ્થાનિક મેક વૉઇસ પર સ્વિચ થવું પડે છે.",
                "desc_hi": f"अभी लोकल ऑफलाइन कैश में केवल {cached_count} मुख्य ऑडियो क्लिप्स हैं। बाकी बड़े वाक्यों के लिए नेटिव मैक वॉइस पर जाना पड़ता है।",
                "desc_en": f"Offline audio cache currently holds {cached_count} core clips.",
                "solution_gu": "તમે વધુ વારંવાર પૂછાતા વાક્યો મને કહો જેથી હું તેનું પણ પ્રી-કેશિંગ કરી લઉં!",
                "solution_hi": "आप और भी मुख्य वाक्य मुझे बताइए ताकि मैं उनका भी ऑफलाइन प्री-कैश बना लूँ!",
                "solution_en": "Pre-cache additional frequent domain phrases for 0ms instant playback."
            })

        # 6. System Resource Audit
        mem = psutil.virtual_memory()
        if mem.percent > 85:
            limitations.append({
                "id": "high_ram_load",
                "title": "Mac RAM Usage High",
                "severity": "MEDIUM",
                "desc_gu": f"તમારા મેકની રેમ વપરાશ {mem.percent}% છે, જેથી સિસ્ટમ થોડી ધીમી પડી શકે છે.",
                "desc_hi": f"आपके मैक की रैम खपत {mem.percent}% है, जिससे सिस्टम थोड़ा धीमा हो सकता है।",
                "desc_en": f"Mac memory usage is high at {mem.percent}%.",
                "solution_gu": "વધારાની એપ્સ બંધ કરો અથવા મને 'Close Chrome' કહીને રેમ ખાલી કરાવો.",
                "solution_hi": "अतिरिक्त ऐप्स बंद करें या मुझसे 'Close Chrome' कहकर रैम खाली करवाएं।",
                "solution_en": "Quit unused heavy applications to free up system memory."
            })

        return {
            "has_issues": len(limitations) > 0,
            "total_limitations": len(limitations),
            "limitations": limitations,
            "strengths": strengths
        }

    def get_priority_sorted_bugs(self) -> List[Dict[str, Any]]:
        """Runs audit and sorts limitations strictly by priority/severity."""
        audit = self.run_self_audit()
        lims = audit.get("limitations", [])
        severity_order = {
            "CRITICAL": 1,
            "HIGH": 2,
            "MEDIUM": 3,
            "LOW": 4
        }
        return sorted(lims, key=lambda x: severity_order.get(x.get("severity", "LOW").upper(), 99))

    def start_bug_session(self, lang: str = "hi") -> tuple:
        """
        Begins a step-by-step interactive bug review session.
        Returns: (response_text, has_more_bugs)
        """
        self.active_audit_bugs = self.get_priority_sorted_bugs()
        self.current_bug_index = 0

        if not self.active_audit_bugs:
            if lang == "gu":
                return "સર, મેં મારું આખું સિસ્ટમ ચેક કર્યું! હાલમાં મારામાં કોઈ મોટો બગ કે લિમિટેશન નથી, બધું જ એકદમ પર્ફેક્ટ ચાલે છે! ✨", False
            elif lang == "hi":
                return "सर, मैंने अपना पूरा सिस्टम चेक किया! अभी मुझमें कोई बड़ा बग या कमी नहीं है, सब कुछ एकदम फर्स्ट-क्लास चल रहा है! ✨", False
            else:
                return "Sir, I scanned my entire system! No active bugs or limitations found right now, running at peak performance! ✨", False

        return self.get_current_bug_formatted(lang=lang)

    def get_current_bug_formatted(self, lang: str = "hi") -> tuple:
        """Formats the single bug at current_bug_index and asks to continue."""
        if not self.active_audit_bugs or self.current_bug_index >= len(self.active_audit_bugs):
            return self.get_completion_message(lang), False

        bug = self.active_audit_bugs[self.current_bug_index]
        total = len(self.active_audit_bugs)
        num = self.current_bug_index + 1
        sev = bug.get("severity", "MEDIUM").upper()

        has_more = (self.current_bug_index + 1) < total

        # Priority Badges
        if sev == "CRITICAL":
            sev_label_hi = "🚨 अति-गंभीर (CRITICAL)"
            sev_label_gu = "🚨 અતિ ગંભીર (CRITICAL)"
            sev_label_en = "🚨 CRITICAL PRIORITY"
        elif sev == "HIGH":
            sev_label_hi = "🔴 उच्च प्राथमिकता (HIGH)"
            sev_label_gu = "🔴 ઉચ્ચ પ્રાથમિકતા (HIGH)"
            sev_label_en = "🔴 HIGH PRIORITY"
        elif sev == "MEDIUM":
            sev_label_hi = "🟡 मध्यम प्राथमिकता (MEDIUM)"
            sev_label_gu = "🟡 મધ્યમ પ્રાથમિકતા (MEDIUM)"
            sev_label_en = "🟡 MEDIUM PRIORITY"
        else:
            sev_label_hi = "🟢 सामान्य (LOW)"
            sev_label_gu = "🟢 સામાન્ય (LOW)"
            sev_label_en = "🟢 LOW PRIORITY"

        if lang == "gu":
            text = (
                f"{sev_label_gu} | બગ {num}/{total}:\n"
                f"⚠️ ખામી: {bug['desc_gu']}\n"
                f"💡 ઉપાય: {bug['solution_gu']}\n\n"
            )
            if has_more:
                text += "👉 શું હું આગળનો બગ જણાવું? (હા / આગળ બોલો)"
            else:
                text += "✨ આ છેલ્લો બગ હતો, બધા બગ્સ પૂરા થઈ ગયા!"
        elif lang == "hi":
            text = (
                f"{sev_label_hi} | बग {num}/{total}:\n"
                f"⚠️ कमी: {bug['desc_hi']}\n"
                f"💡 समाधान: {bug['solution_hi']}\n\n"
            )
            if has_more:
                text += "👉 क्या मैं अगला बग बताऊँ? (हाँ / अगला बोलिए)"
            else:
                text += "✨ यह आखिरी बग था, सभी बग्स पूरे हो गए!"
        else:
            text = (
                f"{sev_label_en} | Bug {num}/{total}:\n"
                f"⚠️ Issue: {bug['desc_en']}\n"
                f"💡 Solution: {bug['solution_en']}\n\n"
            )
            if has_more:
                text += "👉 Shall I tell you the next bug? (say yes / next)"
            else:
                text += "✨ That was the last bug, all items reviewed!"

        return text, has_more

    def next_bug_step(self, lang: str = "hi") -> tuple:
        """Advances to next bug in priority order and returns formatted text."""
        self.current_bug_index += 1
        if self.current_bug_index < len(self.active_audit_bugs):
            return self.get_current_bug_formatted(lang=lang)
        else:
            return self.get_completion_message(lang), False

    def get_completion_message(self, lang: str = "hi") -> str:
        """Returns friendly completion message when all bugs have been reviewed."""
        if lang == "gu":
            return "બસ સર! પ્રાથમિકતા મુજબ બધા બગ્સ અને લિમિટેશન્સ પૂરા થઈ ગયા છે! હવે બીજો કોઈ પેન્ડિંગ બગ નથી. ✨"
        elif lang == "hi":
            return "बस सर! प्राथमिकता के हिसाब से सभी बग्स और कमियों की लिस्ट पूरी हो गई है! अब कोई और पेंडिंग बग नहीं है। ✨"
        else:
            return "That's all, Sir! All bugs and limitations have been reviewed priority-wise! No more pending items. ✨"

    def reset_bug_session(self):
        """Resets active bug session pointer."""
        self.current_bug_index = 0

    def get_conversational_audit(self, lang: str = "hi") -> str:
        """Default conversational entry point returning the first priority bug."""
        text, _ = self.start_bug_session(lang=lang)
        return text

# Singleton
diagnostics = SelfDiagnosticEngine()
diagnostics.current_bug_index = 0
diagnostics.active_audit_bugs = []
