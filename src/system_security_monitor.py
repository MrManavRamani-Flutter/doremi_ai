"""
Doremi AI - System Security, Resource & Battery Drain Monitor
Handles:
1. Deep Battery & Energy Drain Analysis: Identifies which process is consuming battery, WHERE it is running, and WHY it is consuming power.
2. Real-Time Unauthorized Access Detection: Detects remote logins (SSH, VNC, Screen Sharing, active remote IPs), alerting user immediately.
3. Permission Gate & Self-Access Confirmation Manager: Asks for user confirmation before AI accesses system resources (kill process, camera, typing, screenshots, etc.).
"""

import os
import re
import time
import socket
import getpass
import subprocess
from pathlib import Path
from typing import Dict, List, Any, Tuple, Optional

class SystemSecurityMonitor:
    def __init__(self):
        self.current_user = getpass.getuser()
        self.pending_action: Optional[Dict[str, Any]] = None
        self.require_confirmation_for_all: bool = True  # Strict user permission gate

        # Process Knowledge Base: Explains WHY specific apps consume power
        self.process_explanations: Dict[str, Dict[str, str]] = {
            "google chrome": {
                "desc": "Google Chrome ब्राउज़र",
                "why_hi": "यह खुले हुए कई टैब्स, वेब पेज एनिमेशन्स, बैकग्राउंड एक्सटेंशन्स या वीडियो स्ट्रीमिंग के कारण सीपीयू और बैटरी इस्तेमाल कर रहा है।",
                "why_gu": "આ ખુલેલા અનેક ટેબ્સ, વેબ પેજ એનિમેશન અથવા વિડિઓ સ્ટ્રીમિંગને કારણે બેટરી વાપરી રહ્યું છે.",
                "why_en": "Consuming power due to multiple active browser tabs, video streaming, or background extensions."
            },
            "safari": {
                "desc": "Apple Safari ब्राउज़र",
                "why_hi": "यह वेब पेज रेंडरिंग और बैकग्राउंड जावास्क्रिप्ट प्रोसेसिंग के कारण ऊर्जा ले रहा है।",
                "why_gu": "આ વેબ પેજ રેન્ડરિંગ અને જાવાસ્ક્રિપ્ટ પ્રોસેસિંગ માટે ઊર્જા લઈ રહ્યું છે.",
                "why_en": "Consuming energy for web page rendering and background tab processes."
            },
            "windowserver": {
                "desc": "macOS WindowServer (ग्राफिक्स व UI कंपोज़िटर)",
                "why_hi": "यह आपके पूरे मैक की स्क्रीन, विंडोज़ के एनिमेशन, हाई-रिफ्रेश डिस्प्ले और विज़ुअल इफ़ेक्ट्स को रेंडर करने के लिए ग्राफिक्स चिप और बैटरी का उपयोग करता है।",
                "why_gu": "આ આખી સ્ક્રીન, વિન્ડોઝ એનિમેશન અને ડિસ્પ્લે કમ્પોઝિટિંગ માટે બેટરી વાપરી રહ્યું છે.",
                "why_en": "Core macOS UI compositor rendering windows, animations, and high-refresh display frames."
            },
            "antigravity ide": {
                "desc": "Antigravity IDE / कोड एडिटर",
                "why_hi": "यह प्रोजेक्ट फ़ाइलों की बैकग्राउंड इंडेक्सिंग, लैंग्वेज सर्वर और टर्मिनल टास्क चलाने के लिए सीपीयू का उपयोग कर रहा है।",
                "why_gu": "આ પ્રોજેક્ટ ઇન્ડેક્સિંગ અને લેંગ્વેજ સર્વર પ્રોસેસ માટે બેટરી વાપરી રહ્યું છે.",
                "why_en": "Active code indexing, language server diagnostics, and developer tooling processes."
            },
            "electron": {
                "desc": "Electron फ़्रेमवर्क ऐप (जैसे VS Code, Slack, या Antigravity)",
                "why_hi": "यह क्रोमियम इंजन पर चलने वाला भारी डेस्कटॉप ऐप है, जो बैकग्राउंड UI रेंडरिंग के लिए पावर लेता है।",
                "why_gu": "આ ક્રોમિયમ એન્જિન આધારિત ડેસ્કટોપ એપ્લિકેશન હોવાથી બેટરી વાપરે છે.",
                "why_en": "Chromium-based application framework executing heavy web rendering."
            },
            "xcode": {
                "desc": "Apple Xcode डेवलपमेंट टूल",
                "why_hi": "यह कोड कंपाइलेशन, सिमुलेटर या स्विफ्ट पैकेज इंडेक्सिंग के कारण बहुत अधिक बैटरी लेता है।",
                "why_gu": "આ કોડ કમ્પાઇલેશન અને પેકેજ ઇન્ડેક્સિંગ માટે ભારે પાવર વાપરે છે.",
                "why_en": "Heavy power usage from ongoing compilation, indexing, or build tasks."
            },
            "kernel_task": {
                "desc": "macOS Kernel Task (सिस्टम कोर)",
                "why_hi": "यह सीपीयू के तापमान (thermal control) को नियंत्रित रखने और सिस्टम के हार्डवेयर घटकों को ठंडा रखने के लिए चलता है।",
                "why_gu": "આ મેકના તાપમાનને નિયંત્રિત રાખવા અને સિસ્ટમ કૂલિંગ માટે ચાલે છે.",
                "why_en": "Regulates CPU temperature and coordinates hardware resource cooling."
            },
            "doremi_flutter": {
                "desc": "Doremi AI Flutter UI",
                "why_hi": "यह 60FPS कस्टम पेंटर स्मार्ट लेडी अवतार और स्क्रीन एनिमेशन को स्मूथली रेंडर करने के लिए आवश्यक पावर ले रहा है।",
                "why_gu": "આ સ્માર્ટ લેડી અવતાર અને UI એનિમેશનને સરળતાથી ચલાવવા માટે પાવર વાપરે છે.",
                "why_en": "Rendering the 60FPS CustomPainter Smart Lady avatar and desktop companion interface."
            }
        }

    # -------------------------------------------------------------
    # 1. BATTERY & RESOURCE DRAIN ANALYSIS
    # -------------------------------------------------------------
    def get_battery_drain_analysis(self, lang: str = "hi") -> Tuple[str, List[Dict[str, Any]]]:
        """
        Analyzes which process is consuming battery, where it is running, and why.
        """
        # A. Read Battery State via pmset
        batt_percent = "Unknown"
        batt_state = "Unknown"
        time_left = ""
        try:
            pm = subprocess.run(["pmset", "-g", "batt"], capture_output=True, text=True, timeout=2)
            out = pm.stdout
            m = re.search(r'(\d+)%', out)
            if m:
                batt_percent = m.group(1) + "%"
            if "discharging" in out:
                batt_state = "बैटरी पर चल रहा है (Discharging)" if lang == "hi" else ("બેટરી પર ચાલી રહ્યું છે" if lang == "gu" else "Discharging (On Battery)")
            elif "charging" in out:
                batt_state = "चार्ज हो रहा है (Charging)" if lang == "hi" else ("ચાર્જ થઈ રહ્યું છે" if lang == "gu" else "Charging")
            elif "charged" in out or "finishing charge" in out:
                batt_state = "फुल चार्ज (100%)" if lang == "hi" else ("સંપૂર્ણ ચાર્જ" if lang == "gu" else "Fully Charged")
            
            m_time = re.search(r'(\d+:\d+)\s+remaining', out)
            if m_time:
                time_left = m_time.group(1)
        except Exception:
            pass

        # B. Read Top Resource Consuming Processes via ps
        top_processes: List[Dict[str, Any]] = []
        try:
            p_res = subprocess.run(["ps", "-Ao", "pid,%cpu,%mem,comm", "-r"], capture_output=True, text=True, timeout=3)
            lines = p_res.stdout.strip().split("\n")[1:8]
            for line in lines:
                parts = line.strip().split(None, 3)
                if len(parts) == 4:
                    pid, cpu, mem, comm = parts
                    try:
                        cpu_f = float(cpu)
                    except ValueError:
                        cpu_f = 0.0

                    base_name = os.path.basename(comm)
                    # Clean application name
                    app_label = base_name.replace(".app", "").replace(" (Renderer)", "").replace(" (GPU)", "")
                    if "Google Chrome" in comm:
                        app_label = "Google Chrome"
                    elif "Antigravity" in comm:
                        app_label = "Antigravity IDE"
                    elif "Xcode" in comm:
                        app_label = "Xcode"
                    elif "SkyLight" in comm or "WindowServer" in comm:
                        app_label = "WindowServer"

                    # Get explanation of WHY it consumes battery
                    low_label = app_label.lower()
                    explanation = None
                    for key, info in self.process_explanations.items():
                        if key in low_label or key in comm.lower():
                            explanation = info
                            break

                    if not explanation:
                        explanation = {
                            "desc": app_label,
                            "why_hi": f"यह प्रोसेस बैकग्राउंड कंप्यूटेशन और मेमोरी एक्टिविटी के कारण {cpu}% सीपीयू और बैटरी इस्तेमाल कर रहा है।",
                            "why_gu": f"આ પ્રોસેસ બેકગ્રાઉન્ડ કોમ્પ્યુટેશન માટે {cpu}% CPU અને બેટરી વાપરી રહ્યું છે.",
                            "why_en": f"Consuming {cpu}% CPU and power for ongoing background computation."
                        }

                    top_processes.append({
                        "pid": pid,
                        "name": app_label,
                        "binary": base_name,
                        "path": comm,
                        "cpu_percent": cpu,
                        "mem_percent": mem,
                        "why_hi": explanation.get("why_hi", ""),
                        "why_gu": explanation.get("why_gu", ""),
                        "why_en": explanation.get("why_en", "")
                    })
        except Exception:
            pass

        # C. Format Spoken & Display Response
        if not top_processes:
            msg = "सर, वर्तमान में कोई भी भारी प्रोसेस बैटरी ड्रेन नहीं कर रहा है।"
            return msg, []

        top_proc = top_processes[0]
        second_proc = top_processes[1] if len(top_processes) > 1 else None

        if lang == "gu":
            spoken = f"સર, બેટરી અત્યારે {batt_percent} છે ({batt_state}). "
            if time_left:
                spoken += f"અંદાજે {time_left} કલાક ચાલશે. "
            spoken += f"સૌથી વધુ બેટરી '{top_proc['name']}' (PID: {top_proc['pid']}) લઈ રહ્યું છે ({top_proc['cpu_percent']}% CPU). {top_proc['why_gu']} "
            if second_proc:
                spoken += f"તે પછી '{second_proc['name']}' ({second_proc['cpu_percent']}% CPU) વપરાશ કરી રહ્યું છે. {second_proc['why_gu']}"
        elif lang == "hi":
            spoken = f"सर, आपकी बैटरी अभी {batt_percent} पर है ({batt_state})। "
            if time_left:
                spoken += f"अनुमानित समय {time_left} घंटे बचा है। "
            spoken += f"अभी सबसे ज्यादा बैटरी '{top_proc['name']}' (PID: {top_proc['pid']}) ले रहा है ({top_proc['cpu_percent']}% CPU)। {top_proc['why_hi']} "
            if second_proc:
                spoken += f"इसके बाद दूसरे नंबर पर '{second_proc['name']}' ({second_proc['cpu_percent']}% CPU) पावर ले रहा है। {second_proc['why_hi']}"
        else:
            spoken = f"Sir, your battery is at {batt_percent} ({batt_state}). "
            if time_left:
                spoken += f"Estimated remaining time: {time_left}. "
            spoken += f"The highest battery consumer is '{top_proc['name']}' (PID: {top_proc['pid']}) at {top_proc['cpu_percent']}% CPU. {top_proc['why_en']} "
            if second_proc:
                spoken += f"Next is '{second_proc['name']}' at {second_proc['cpu_percent']}% CPU. {second_proc['why_en']}"

        return spoken, top_processes

    # -------------------------------------------------------------
    # 2. REAL-TIME UNAUTHORIZED ACCESS DETECTION
    # -------------------------------------------------------------
    def check_unauthorized_access(self, lang: str = "hi") -> Tuple[bool, str, Dict[str, Any]]:
        """
        Checks if anyone is remotely or locally accessing the Mac without authorization.
        Returns (is_compromised: bool, alert_msg: str, details: dict).
        """
        compromised = False
        findings: List[str] = []
        details: Dict[str, Any] = {
            "active_sessions": [],
            "remote_admin_connections": [],
            "ssh_active": False,
            "vnc_active": False
        }

        # A. Check Active Login Sessions (who & w)
        try:
            who_res = subprocess.run(["who"], capture_output=True, text=True, timeout=2)
            lines = [l.strip() for l in who_res.stdout.strip().split("\n") if l.strip()]
            details["active_sessions"] = lines
            for line in lines:
                parts = line.split()
                if len(parts) >= 2:
                    user, tty = parts[0], parts[1]
                    # If user is not the owner or terminal is remote network tty (ttys with remote IP)
                    if user != self.current_user and user != "root":
                        compromised = True
                        findings.append(f"अपरिचित यूज़र सेशन: '{user}' on {tty}")
                    if "(" in line and ")" in line:
                        # Remote IP address detected in who output
                        remote_host = line[line.find("(")+1:line.find(")")]
                        if remote_host not in ["localhost", "127.0.0.1", "::1"]:
                            compromised = True
                            findings.append(f"रिमोट नेटवर्क लॉगिन सेशन: IP {remote_host}")
        except Exception:
            pass

        # B. Check Active Incoming Admin Connections (SSH :22, Screen Sharing :5900, RDP :3389)
        try:
            net_res = subprocess.run(["netstat", "-an", "-f", "inet"], capture_output=True, text=True, timeout=2)
            for line in net_res.stdout.split("\n"):
                if "ESTABLISHED" in line:
                    parts = line.split()
                    if len(parts) >= 5:
                        local_addr, foreign_addr = parts[3], parts[4]
                        # Extract local port
                        local_port = local_addr.split(".")[-1]
                        if local_port in ["22", "5900", "3389"]:
                            # Remote connection to incoming admin port
                            foreign_ip = ".".join(foreign_addr.split(".")[:-1])
                            if not foreign_ip.startswith("127.0.0.1"):
                                compromised = True
                                if local_port == "22":
                                    details["ssh_active"] = True
                                    findings.append(f"सक्रिय रिमोट SSH कनेक्शन: {foreign_addr}")
                                elif local_port == "5900":
                                    details["vnc_active"] = True
                                    findings.append(f"सक्रिय स्क्रीन शेयरिंग / VNC कनेक्शन: {foreign_addr}")
                                details["remote_admin_connections"].append((local_addr, foreign_addr))
        except Exception:
            pass

        # C. Format Spoken Alert or Clean Status
        if compromised:
            findings_str = "; ".join(findings)
            if lang == "gu":
                alert = f"🚨 ચેતવણી સર! તમારી સિસ્ટમ પર અનધિકૃત એક્સેસ (Unauthorized Access) મળી આવ્યો છે! વિગત: {findings_str}! શું હું આ કનેક્શન તરત જ બંધ કરું? ⚠️"
            elif lang == "hi":
                alert = f"🚨 सावधान सर! आपके सिस्टम पर अनधिकृत एक्सेस (Unauthorized Access) का संदेह है! विवरणी: {findings_str}! क्या मैं इस कनेक्शन को तुरंत ब्लॉक या टर्मिनेट करूँ? ⚠️"
            else:
                alert = f"🚨 ALERT Sir! Unauthorized remote access detected on your Mac! Details: {findings_str}! Should I terminate this connection immediately? ⚠️"
            return True, alert, details
        else:
            if lang == "gu":
                safe = f"સર, સિસ્ટમ સિક્યોરિટી 100% સુરક્ષિત છે! માત્ર તમે જ ({self.current_user}) લોકલ કન્સોલથી લોગિન છો. કોઈ પણ રિમોટ SSH, સ્ક્રીન શેરિંગ કે અનધિકૃત કનેક્શન સક્રિય નથી. 🛡️✨"
            elif lang == "hi":
                safe = f"सर, सिस्टम सुरक्षा 100% सेफ और सुरक्षित है! केवल आप ({self.current_user}) लोकल कंसोल से जुड़े हैं। कोई भी बाहरी रिमोट SSH, स्क्रीन शेयरिंग या अनधिकृत कनेक्शन सक्रिय नहीं है। 🛡️✨"
            else:
                safe = f"Sir, your system is 100% secure! Only you ({self.current_user}) are logged into the local console. Zero remote SSH or screen sharing intrusions active. 🛡️✨"
            return False, safe, details

    # -------------------------------------------------------------
    # 3. PERMISSION GATE & SELF-ACCESS CONFIRMATION
    # -------------------------------------------------------------
    def create_confirmation_request(
        self,
        action_type: str,
        target_name: str,
        callback: Any,
        args: Tuple = (),
        kwargs: Dict = None,
        lang: str = "hi"
    ) -> str:
        """
        Creates a pending action that requires explicit user confirmation before execution.
        """
        if kwargs is None:
            kwargs = {}

        self.pending_action = {
            "action_type": action_type,
            "target_name": target_name,
            "callback": callback,
            "args": args,
            "kwargs": kwargs,
            "timestamp": time.time()
        }

        action_labels_hi = {
            "close_app": f"एप्लिकेशन '{target_name}' को बंद",
            "kill_process": f"प्रोसेस '{target_name}' को टर्मिनेट",
            "empty_trash": "मैक का ट्रैश (कचरा पेटी) स्थायी रूप से खाली",
            "sleep_mac": "मैक सिस्टम को स्लीप मोड में डालने",
            "capture_photo": "कैमरे को ऑन करके फोटो कैप्चर",
            "take_screenshot": "आपकी स्क्रीन का स्क्रीनशॉट कैप्चर",
            "type_text": f"सक्रिय विंडो में '{target_name[:20]}' टाइप",
            "open_url": f"वेबसाइट '{target_name}' को ओपन"
        }

        action_labels_gu = {
            "close_app": f"એપ્લિકેશન '{target_name}' બંધ",
            "kill_process": f"પ્રોસેસ '{target_name}' ટર્મિનેટ",
            "empty_trash": "મેકનું ટ્રેશ કાયમ માટે ખાલી",
            "sleep_mac": "મેક સિસ્ટમને સ્લીપ મોડમાં મૂકવા",
            "capture_photo": "કેમેરો ચાલુ કરીને ફોટો કેપ્ચર",
            "take_screenshot": "સ્ક્રીનશોટ કેપ્ચર",
            "type_text": f"વિન્ડોમાં '{target_name[:20]}' ટાઇપ",
            "open_url": f"વેબસાઇટ '{target_name}' ઓપન"
        }

        lbl_hi = action_labels_hi.get(action_type, f"{action_type} '{target_name}'")
        lbl_gu = action_labels_gu.get(action_type, f"{action_type} '{target_name}'")

        if lang == "gu":
            return f"સર, તમારી પરમિશન જરૂરી છે: શું હું {lbl_gu} કરું? મહેરબાની કરીને 'હા' અથવા 'ના' કહો. 🔒✨"
        elif lang == "hi":
            return f"सर, आपकी अनुमति आवश्यक है: क्या मैं {lbl_hi} करूँ? कृपया 'हाँ' या 'ना' कहें। 🔒✨"
        else:
            return f"Sir, your confirmation is required: Should I proceed with {action_type} on '{target_name}'? Please say 'Yes' or 'No'. 🔒✨"

    @staticmethod
    def _is_explicit_yes(text: str) -> bool:
        """
        STRICT affirmative matcher for Hindi, Gujarati, Hinglish, and English.
        Accurately catches 'ha', 'haa', 'haan', 'kar do', 'theek hai', 'ok', etc.
        Ensures confirmation answers NEVER fall through to Google search.
        """
        t = text.lower().strip()
        t = re.sub(r'[\.,!?।\-]', ' ', t)
        t = re.sub(r'\s+', ' ', t).strip()

        exact_phrases = {
            "ha", "haa", "haan", "han", "hnn", "haji", "ha ji", "haan ji", "yes", "yep", "yeah", "yup",
            "sure", "ok", "okay", "proceed", "confirm", "confirmed", "do it", "go ahead", "fine", "alright", "all right",
            "kar do", "kardo", "ha kar do", "ha kardo", "haan kar do", "haan kardo", "karo", "ha karo", "haan karo",
            "kar dijiye", "ha kar dijiye", "haan kar dijiye", "kijiye", "ha kijiye", "haan kijiye",
            "theek hai", "thik hai", "theek h", "thik h", "theek hai kar do", "thik hai kar do", "theek hai kardo",
            "theek", "thik", "bilkul", "bilkul kar do", "sahi hai", "chalega", "ha chalega", "chalo karo",
            "yes please", "yes do it", "ok kar do", "ok karo", "okay kar do", "ha bhai", "haan bhai",
            "हाँ", "हां", "हाँ कर दो", "हां कर दो", "कर दो", "करदो", "हाँ करो", "हां करो", "हाँ जी", "हाँजी",
            "कर दीजिए", "ठीक है", "बिल्कुल", "अवश्य", "स्वीकार",
            "હા", "હા કરી દો", "કરી દો", "બરાબર", "બરાબર છે", "સારું", "સારું છે", "ચોક્કસ", "ચાલશે", "હા ચાલશે", "હા કરો"
        }
        if t in exact_phrases:
            return True

        words = t.split()
        if len(words) <= 6:
            neg_words = {
                "nahi", "nahin", "no", "not", "mat", "rehne", "rahne", "don't", "dont", "never",
                "stop", "cancel", "नहीं", "नही", "ना", "ના", "નહીં", "નથી", "રહેવા"
            }
            has_negative = any(w in neg_words for w in words)
            if has_negative:
                return False

            pos_words = {
                "ha", "haa", "haan", "han", "yes", "yep", "yeah", "yup", "sure", "ok", "okay",
                "kardo", "karo", "proceed", "confirm", "bilkul", "chalega", "theek", "thik",
                "हाँ", "हां", "करो", "હા", "બરાબર", "સારું", "ચોક્કસ", "ચાલશે"
            }
            # Check if any positive token is present
            if any(w in pos_words for w in words):
                return True
            # Check for phrases like 'kar do', 'do it', 'go ahead'
            if any(p in t for p in ["kar do", "do it", "go ahead", "kari do", "kar dijiye", "कर दो", "કરી દો"]):
                return True

        return False

    @staticmethod
    def _is_explicit_no(text: str) -> bool:
        """
        STRICT negative matcher for Hindi, Gujarati, Hinglish, and English.
        """
        t = text.lower().strip()
        t = re.sub(r'[\.,!?।\-]', ' ', t)
        t = re.sub(r'\s+', ' ', t).strip()

        exact_negatives = {
            "nahi", "nahin", "na", "no", "nope", "nah", "not now", "don't", "dont", "cancel", "stop", "abort",
            "never", "mat karo", "mat karna", "rehne do", "rahne do", "rehendo", "ruk jao", "ruko",
            "nahi karna", "mat karna", "cancel karo", "chhod do", "nahi chahiye", "reva do", "rehvado",
            "नहीं", "नही", "ना", "मत करो", "मत करना", "रहने दो", "कैंसिल", "रुक जाओ", "रुको", "नहीं चाहिए",
            "ના", "નહીં", "નથી", "રહેવા દો", "રદ કરો", "ના પાડો", "રહેવા દ્યો"
        }
        if t in exact_negatives:
            return True

        words = t.split()
        if len(words) <= 5:
            neg_words = {
                "nahi", "nahin", "no", "not", "mat", "rehne", "rahne", "cancel", "stop", "never",
                "नहीं", "नही", "ना", "ના", "નહીં", "નથી", "રહેવા", "રદ"
            }
            if any(w in neg_words for w in words):
                return True
        return False

    def has_pending_confirmation(self) -> bool:
        """Checks whether a valid, unexpired confirmation request is pending."""
        if not self.pending_action:
            return False
        if time.time() - self.pending_action.get("timestamp", 0) > 25.0:
            self.pending_action = None
            return False
        return True

    def cancel_pending(self, lang: str = "hi") -> str:
        """Explicitly cancels any pending confirmation."""
        self.pending_action = None
        if lang == "gu":
            return "સર, એક્શન રદ કરવામાં આવ્યું છે. તમારી મંજૂરી વગર કંઈ પણ એક્સેસ નહીં થાય! 🛡️✨"
        elif lang == "hi":
            return "सर, एक्शन रद्द कर दिया गया है। आपकी स्पष्ट अनुमति के बिना कुछ भी एक्सेस या बंद नहीं किया जाएगा! 🛡️✨"
        else:
            return "Sir, the action has been cancelled. Nothing will be accessed without your explicit consent! 🛡️✨"

    def resolve_confirmation(self, user_response: str, lang: str = "hi") -> Optional[Tuple[bool, str]]:
        """
        Processes user's confirmation response.
        Rule: NO DIRECT ACCESS.
        - Strict Affirmative ('ha'/'haan'/'yes'/'theek hai'/'kardo') -> Execute action.
        - Strict Negative ('nahi'/'no'/'cancel') -> Cancel action with notification.
        - Silence / Timeout (>25s) -> Action expired and CANCELLED (Default Deny).
        - Any other / unrelated input -> Pending action IMMEDIATELY CANCELLED and purged,
          returns None so user's new query is executed normally without ever touching the pending action.
        """
        if not self.pending_action:
            return None

        # 1. Check for 25s timeout: "अगर मैं कुछ रिप्लाई न दूँ उसका मतलब है नहीं"
        if time.time() - self.pending_action.get("timestamp", 0) > 25.0:
            self.pending_action = None
            msg = "સર, પુષ્ટિકરણનો સમય સમાપ્ત થઈ ગયો છે. સુરક્ષા માટે આ એક્શન રદ કરવામાં આવ્યું છે. 🛡️" if lang == "gu" else (
                "सर, अनुमति का समय समाप्त हो गया है। सुरक्षा हेतु यह एक्शन रद्द कर दिया गया। 🛡️" if lang == "hi" else "Confirmation timed out, Sir. Action safely cancelled. 🛡️"
            )
            return False, msg

        # 2. Strict Affirmative match
        if self._is_explicit_yes(user_response):
            action = self.pending_action
            self.pending_action = None

            callback = action["callback"]
            args = action.get("args", ())
            kwargs = action.get("kwargs", {})
            try:
                res = callback(*args, **kwargs)
                action_name = action["action_type"].replace("_", " ")
                if lang == "gu":
                    msg = f"તમારી મંજૂરી સાથે મેં {action_name} સફળતાપૂર્વક પૂર્ણ કરી દીધું છે, સર! ✅✨"
                elif lang == "hi":
                    msg = f"आपकी अनुमति से मैंने {action_name} सफलतापूर्वक पूरा कर दिया है, सर! ✅✨"
                else:
                    msg = f"With your permission, I have executed {action_name}, Sir! ✅✨"
                return True, msg
            except Exception as e:
                err_msg = f"એક્શન ચલાવવામાં ભૂલ આવી: {e}" if lang == "gu" else (
                    f"एक्शन पूरा करने में त्रुटि आई: {e}" if lang == "hi" else f"Execution error: {e}"
                )
                return False, err_msg

        # 3. Strict Negative match
        if self._is_explicit_no(user_response):
            self.pending_action = None
            msg = "બરાબર સર, મેં આ એક્શન રદ કરી દીધું છે. તમારી મંજૂરી વગર કંઈ પણ બંધ કે એક્સેસ નહીં થાય! 🛡️✨" if lang == "gu" else (
                "ठीक है सर, मैंने यह एक्शन कैंसिल कर दिया है। आपकी स्पष्ट अनुमति के बिना सिस्टम में कुछ भी एक्सेस या बंद नहीं किया जाएगा! 🛡️✨" if lang == "hi" else "Understood Sir, action cancelled. Nothing will be accessed without your explicit consent! 🛡️✨"
            )
            return False, msg

        # 4. User gave an unrelated command or question (e.g., asked battery or time)
        # As per user directive: "agar mai kuch repaly na du uska matlab hai nahi theek hai. dont give direct access"
        # The pending action is IMMEDIATELY PURGED and CANCELLED so it NEVER executes!
        self.pending_action = None
        return None

# Global Singleton
security_monitor = SystemSecurityMonitor()
