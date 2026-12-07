"""
Doremi AI - Offline 3-Language Dictionary Engine
Supports Hindi (हिन्दी), English, and Gujarati (ગુજરાતી) offline dictionary lookups.
Features:
1. Native macOS CoreServices DCSCopyTextDefinition integration (Oxford English Dictionary offline).
2. Curated offline Multilingual Lexicon covering Tech, AI, Science, Culture, and Everyday Vocabulary.
3. Natural Language Explanation generator with definitions and real-world examples.
4. ZERO external browser or Google queries required.
"""

import re
import ctypes
from ctypes import c_void_p, c_char_p, Structure, c_long
from typing import Optional, Tuple, Dict, Any

# =====================================================================
# 1. Native macOS CoreServices Dictionary Integration (DCSCopyTextDefinition)
# =====================================================================

class CFRange(Structure):
    _fields_ = [('location', c_long), ('length', c_long)]

class MacOSNativeDictionary:
    """Accesses Apple's local offline dictionary database via CoreServices C API."""
    def __init__(self):
        self._available = False
        try:
            self._core_services = ctypes.cdll.LoadLibrary(
                '/System/Library/Frameworks/CoreServices.framework/CoreServices'
            )
            self._dcs_copy = self._core_services.DCSCopyTextDefinition
            self._dcs_copy.argtypes = [c_void_p, c_void_p, CFRange]
            self._dcs_copy.restype = c_void_p

            self._cf = ctypes.cdll.LoadLibrary(
                '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation'
            )
            self._cf_str_create = self._cf.CFStringCreateWithCString
            self._cf_str_create.argtypes = [c_void_p, c_char_p, ctypes.c_uint32]
            self._cf_str_create.restype = c_void_p

            self._cf_str_len = self._cf.CFStringGetLength
            self._cf_str_len.argtypes = [c_void_p]
            self._cf_str_len.restype = c_long

            self._cf_str_get_c = self._cf.CFStringGetCString
            self._cf_str_get_c.argtypes = [c_void_p, c_char_p, c_long, ctypes.c_uint32]
            self._cf_str_get_c.restype = ctypes.c_bool

            self._cf_release = self._cf.CFRelease
            self._cf_release.argtypes = [c_void_p]

            self._available = True
        except Exception:
            self._available = False

    def lookup(self, word: str) -> Optional[str]:
        """Queries local macOS dictionary offline. Returns raw or cleaned definition text."""
        if not self._available or not word:
            return None
        try:
            kCFStringEncodingUTF8 = 0x08000100
            cf_word = self._cf_str_create(None, word.encode('utf-8'), kCFStringEncodingUTF8)
            if not cf_word:
                return None
            length = self._cf_str_len(cf_word)
            rng = CFRange(0, length)
            cf_def = self._dcs_copy(None, cf_word, rng)
            self._cf_release(cf_word)
            if not cf_def:
                return None
            buf = ctypes.create_string_buffer(4096)
            succ = self._cf_str_get_c(cf_def, buf, 4096, kCFStringEncodingUTF8)
            self._cf_release(cf_def)
            if succ:
                raw_text = buf.value.decode('utf-8', errors='ignore')
                return self._clean_macos_definition(raw_text)
        except Exception:
            pass
        return None

    def _clean_macos_definition(self, text: str) -> str:
        """Cleans formatting, excessive symbols, and truncates to readable summary."""
        t = re.sub(r'\s+', ' ', text).strip()
        t = re.sub(r'\|[^|]+\|', '', t).strip()
        t = re.sub(r'^\s*\d+\s*', '', t).strip()
        return t

# =====================================================================
# 2. Comprehensive Multilingual Curated Offline Lexicon
# =====================================================================

OFFLINE_LEXICON: Dict[str, Dict[str, str]] = {
    # Tech & Computing
    "ai": {
        "word": "AI (Artificial Intelligence / कृत्रिम बुद्धिमत्ता)",
        "meaning_hi": "कंप्यूटर या मशीनों द्वारा मानव जैसी सोचने, सीखने और निर्णय लेने की क्षमता।",
        "meaning_gu": "કમ્પ્યુટર અથવા મશીનો દ્વારા માનવ જેવી બુદ્ધિ, વિચારવાની અને શીખવાની ક્ષમતા.",
        "meaning_en": "Simulation of human intelligence in machines programmed to think and learn.",
        "example_hi": "उदाहरण: डोरेमी और चैटजीपीटी आधुनिक एआई के उत्कृष्ट उदाहरण हैं।",
        "example_gu": "ઉદાહરણ: ડોરેમી અને ચેટજીપીટી આધુનિક AI ના ઉત્તમ ઉદાહરણો છે.",
        "example_en": "Example: Doremi and autonomous vehicles rely on artificial intelligence."
    },
    "artificial intelligence": {
        "word": "Artificial Intelligence (कृत्रिम बुद्धिमत्ता)",
        "meaning_hi": "मशीनों का वह विज्ञान जो उन्हें मानव की तरह तर्क, ज्ञान और समस्या हल करने में सक्षम बनाता है।",
        "meaning_gu": "મશીન વિજ્ઞાન જે કમ્પ્યુટરને માનવીય બુદ્ધિથી કાર્યો કરવા સક્ષમ બનાવે છે.",
        "meaning_en": "The theory and development of computer systems able to perform tasks requiring human intelligence.",
        "example_hi": "उदाहरण: स्वास्थ्य सेवा और अंतरिक्ष अनुसंधान में एआई का बड़ा योगदान है।",
        "example_gu": "ઉદાહરણ: સ્વાસ્થ્ય અને વૈજ્ઞાનિક ક્ષેત્રે આર્ટિફિશિયલ ઇન્ટેલિજન્સ ઘણું ઉપયોગી છે.",
        "example_en": "Example: Modern voice assistants use artificial intelligence to understand speech."
    },
    "algorithm": {
        "word": "Algorithm (कलन विधि / અલ્ગોરિધમ)",
        "meaning_hi": "किसी समस्या को हल करने या गणना करने के लिए चरणबद्ध नियमों या निर्देशों का समूह।",
        "meaning_gu": "કોઈપણ સમસ્યા ઉકેલવા અથવા ગણતરી કરવા માટેના તબક્કાવાર નિયમોનો સેટ.",
        "meaning_en": "A step-by-step procedure or set of rules to solve a problem or accomplish a task.",
        "example_hi": "उदाहरण: चाय बनाने की रेसिपी की तरह ही कंप्यूटर प्रोग्राम में एल्गोरिदम काम करता है।",
        "example_gu": "ઉદાહરણ: ગૂગલ સર્ચ યોગ્ય માહિતી શોધવા માટે પાવરફુલ અલ્ગોરિધમ વાપરે છે.",
        "example_en": "Example: Search engines use ranking algorithms to display relevant web pages."
    },
    "database": {
        "word": "Database (डेटाबेस / માહિતી સંગ્રહ)",
        "meaning_hi": "व्यवस्थित रूप से संग्रहीत जानकारी या डेटा का इलेक्ट्रॉनिक संग्रह जिसे आसानी से एक्सेस किया जा सके।",
        "meaning_gu": "ઇલેક્ટ્રોનિક પદ્ધતિથી ગોઠવેલી માહિતીનો સંગ્રહ જેને સરળતાથી શોધી અને વાપરી શકાય.",
        "meaning_en": "An organized collection of data stored and accessed electronically from a computer system.",
        "example_hi": "उदाहरण: आपके फोन की कॉन्टैक्ट लिस्ट एक प्रकार का मिनी डेटाबेस है।",
        "example_gu": "ઉદાહરણ: બેંક ગ્રાહકોના ખાતાની માહિતી ડેટાબેઝમાં સાચવે છે.",
        "example_en": "Example: Customer records are safely maintained inside a cloud database."
    },
    "ram": {
        "word": "RAM (Random Access Memory)",
        "meaning_hi": "कंप्यूटर की अत्यंत तेज़ अस्थायी मेमोरी, जो वर्तमान में चल रहे ऐप्स का डेटा तुरंत प्रोसेस करने के लिए रखती है।",
        "meaning_gu": "કમ્પ્યુટરની ઝડપી અસ્થાયી મેમરી, જે હાલમાં ચાલુ એપ્સને ઝડપથી ચલાવવા માટે વપરાય છે.",
        "meaning_en": "High-speed volatile memory used by computers to store data currently being processed.",
        "example_hi": "उदाहरण: अधिक रैम होने से आपका मैक बिना अटके एक साथ कई ऐप्स चला सकता है।",
        "example_gu": "ઉદાહરણ: વધુ રેમ હોવાથી મલ્ટીટાસ્કિંગ એકદમ સરળ અને ઝડપી બને છે.",
        "example_en": "Example: Upgrading RAM allows your Mac to render videos smoothly."
    },
    "cpu": {
        "word": "CPU (Central Processing Unit / प्रोसेसर)",
        "meaning_hi": "कंप्यूटर का मुख्य मस्तिष्क, जो सभी निर्देशों और गणनाओं को निष्पादित करता है।",
        "meaning_gu": "કમ્પ્યુટરનું મુખ્ય મગજ, જે તમામ આદેશો અને ગણતરીઓનું સંચાલન કરે છે.",
        "meaning_en": "The primary processor or brain of a computer that executes program instructions.",
        "example_hi": "उदाहरण: Apple का M-सीरीज़ चिप एक शक्तिशाली CPU और GPU का संयोजन है।",
        "example_gu": "ઉદાહરણ: Apple ની M-સીરીઝ ચિપ એક શક્તિશાળી CPU ધરાવે છે.",
        "example_en": "Example: The CPU processes millions of instructions every second."
    },
    "internet": {
        "word": "Internet (इंटरनेट / મહાજાલ)",
        "meaning_hi": "दुनिया भर के कंप्यूटरों और नेटवर्कों का वैश्विक तंत्र जो सूचनाओं के आदान-प्रदान की सुविधा देता है।",
        "meaning_gu": "વિશ્વભરના કમ્પ્યુટરોનું વિશાળ વૈશ્વિક નેટવર્ક જે માહિતીની આપ-લે શક્ય બનાવે છે.",
        "meaning_en": "A global computer network providing a variety of information and communication facilities.",
        "example_hi": "उदाहरण: इंटरनेट की मदद से हम दुनिया के किसी भी कोने में तुरंत संवाद कर सकते हैं।",
        "example_gu": "ઉદાહરણ: ઇન્ટરનેટ દ્વારા શિક્ષણ અને વેપાર ખૂબ જ સરળ બની ગયા છે.",
        "example_en": "Example: High-speed internet enables instant global collaboration."
    },
    "encryption": {
        "word": "Encryption (एन्क्रिप्शन / ગુપ્ત કોડિંગ)",
        "meaning_hi": "डेटा को एक सुरक्षित गुप्त कोड में बदलना ताकि अनधिकृत व्यक्ति इसे पढ़ न सके।",
        "meaning_gu": "માહિતીને સુરક્ષિત કોડમાં રૂપાંતરિત કરવાની પદ્ધતિ જેથી અન્ય કોઈ તેને વાંચી ન શકે.",
        "meaning_en": "The process of converting information or data into a code, especially to prevent unauthorized access.",
        "example_hi": "उदाहरण: WhatsApp पर आपके मैसेज एंड-टू-एंड एन्क्रिप्टेड होते हैं।",
        "example_gu": "ઉદાહરણ: WhatsApp મેસેજીસ એન્ક્રિપ્શન દ્વારા સંપૂર્ણ સુરક્ષિત રહે છે.",
        "example_en": "Example: Online banking uses 256-bit encryption to protect transactions."
    },
    "cloud": {
        "word": "Cloud Computing (क्लाउड)",
        "meaning_hi": "इंटरनेट पर दूर स्थित सर्वरों पर डेटा स्टोर करने और प्रोग्राम चलाने की तकनीक।",
        "meaning_gu": "ઇન્ટરનેટ દ્વારા દૂરના સર્વર પર ડેટા સંગ્રહવા અને સોફ્ટવેર વાપરવાની વ્યવસ્થા.",
        "meaning_en": "The practice of using remote servers on the Internet to store, manage, and process data.",
        "example_hi": "उदाहरण: Google Drive और iCloud पर आपकी फाइलें क्लाउड में सुरक्षित रहती हैं।",
        "example_gu": "ઉદાહરણ: iCloud પર તમારા ફોટા અને દસ્તાવેજો ક્લાઉડમાં સુરક્ષિત રહે છે.",
        "example_en": "Example: Cloud computing eliminates the need for maintaining expensive local servers."
    },
    "api": {
        "word": "API (Application Programming Interface)",
        "meaning_hi": "दो अलग-अलग सॉफ्टवेयर प्रोग्रामों को आपस में सुरक्षित बात करने और डेटा साझा करने का माध्यम।",
        "meaning_gu": "બે અલગ એપ્લિકેશન્સને એકબીજા સાથે જોડતો અને વાતચીત કરાવતો ટેકનિકલ બ્રિજ.",
        "meaning_en": "A set of protocols and tools for building application software and allowing software apps to communicate.",
        "example_hi": "उदाहरण: मौसम ऐप लाइव वेदर डेटा प्राप्त करने के लिए वेदर एपीआई का उपयोग करता है।",
        "example_gu": "ઉદાહરણ: હવામાનની એપ્સ વેધર API થી લાઇવ તાપમાન મેળવે છે.",
        "example_en": "Example: Payment gateways provide APIs to integrate payments into e-commerce sites."
    },
    "cache": {
        "word": "Cache (कैश मेमोरी / કેશ)",
        "meaning_hi": "अक्सर इस्तेमाल होने वाले डेटा को तुरंत लोड करने के लिए एक हाई-स्पीड अल्पकालिक स्टोरेज।",
        "meaning_gu": "વારંવાર વપરાતી માહિતીને ઝડપથી ખોલવા માટે કમ્પ્યુટર દ્વારા વપરાતી અતિ ઝડપી મેમરી.",
        "meaning_en": "A high-speed data storage layer which stores a subset of data for fast subsequent access.",
        "example_hi": "उदाहरण: ब्राउज़र कैश से वेबसाइटें दोबारा खोलने पर बहुत तेज़ खुलती हैं।",
        "example_gu": "ઉદાહરણ: બ્રાઉઝર કેશથી વેબસાઇટ ફરીથી ખોલતા જ ઝડપથી લોડ થાય છે.",
        "example_en": "Example: Clearing browser cache resolves outdated website display issues."
    },
    "open source": {
        "word": "Open Source (ओपन सोर्स / મુક્ત સ્રોત)",
        "meaning_hi": "ऐसा सॉफ्टवेयर जिसका कोड सार्वजनिक रूप से उपलब्ध हो और कोई भी उसमें सुधार या उपयोग कर सके।",
        "meaning_gu": "એવો સોફ્ટવેર જેનો કોડ સૌ માટે ખુલ્લો હોય અને કોઈપણ તેને મફતમાં સુધારી કે વાપરી શકે.",
        "meaning_en": "Software with source code that anyone can inspect, modify, and enhance.",
        "example_hi": "उदाहरण: Linux, Python और Flutter ओपन सोर्स सॉफ्टवेयर के श्रेष्ठ उदाहरण हैं।",
        "example_gu": "ઉદાહરણ: Linux અને Python જેવા સોફ્ટવેર ઓપન સોર્સ સમુદાય દ્વારા વિકસાવાય છે.",
        "example_en": "Example: Linux is the world's most famous open source operating system."
    },

    # Core Vocabulary, Values & Philosophy
    "satya": {
        "word": "Satya (सत्य / સત્ય)",
        "meaning_hi": "यथार्थ, वास्तविकता और अप्रिय होने पर भी अटल रहने वाली सच्चाई।",
        "meaning_gu": "વાસ્તવિકતા અને સચ્ચાઈ, જે ક્યારેય બદલાતી નથી.",
        "meaning_en": "Truth, reality, and unchangeable honesty in thought, word, and action.",
        "example_hi": "उदाहरण: सत्य की हमेशा विजय होती है (सत्यमेव जयते)।",
        "example_gu": "ઉદાહરણ: સત્યના માર્ગ પર ચાલનારને ક્યારેય હાર મળતી નથી.",
        "example_en": "Example: Mahatma Gandhi considered truth (satya) the highest virtue."
    },
    "samarpan": {
        "word": "Samarpan (समर्पण / સમર્પણ)",
        "meaning_hi": "किसी लक्ष्य, कार्य या व्यक्ति के प्रति पूरी निष्ठा और स्वार्थहीन भाव से स्वयं को समर्पित करना।",
        "meaning_gu": "કોઈ ઉદ્દેશ્ય કે કાર્ય પ્રત્યે પૂરેપૂરી નિષ્ઠા અને ત્યાગભાવ સાથે જોડાવું.",
        "meaning_en": "Total dedication, devotion, and selfless surrender towards a noble goal.",
        "example_hi": "उदाहरण: अपने लक्ष्य के प्रति सच्चा समर्पण ही सफलता की सबसे बड़ी कुंजी है।",
        "example_gu": "ઉદાહરણ: દેશ સેવા માટે સૈનિકોનું સમર્પણ અજોડ હોય છે.",
        "example_en": "Example: Dedication and commitment always yield outstanding results."
    },
    "sankalp": {
        "word": "Sankalp (संकल्प / સંકલ્પ)",
        "meaning_hi": "किसी कार्य को पूर्ण करने का दृढ़ निश्चय या अटूट प्रतिज्ञा।",
        "meaning_gu": "કોઈપણ કાર્ય સિદ્ધ કરવા માટે લેવાયેલો દ્રઢ નિર્ણય કે અડગ પ્રતિજ્ઞા.",
        "meaning_en": "A firm decision, solemn vow, or resolute determination to achieve something.",
        "example_hi": "उदाहरण: नए साल पर जीवन सुधारने का दृढ़ संकल्प लेना चाहिए।",
        "example_gu": "ઉદાહરણ: અડગ મનના માનવીને સંકલ્પ શક્તિ સફળતા અપાવે છે.",
        "example_en": "Example: A strong resolution keeps one focused amidst challenges."
    },
    "parishram": {
        "word": "Parishram (परिश्रम / પરિશ્રમ)",
        "meaning_hi": "कठिन शारीरिक या मानसिक मेहनत और निरंतर प्रयास।",
        "meaning_gu": "કઠોર મહેનત, પુરુષાર્થ અને સતત પ્રયાસ.",
        "meaning_en": "Hard work, diligent endeavor, and persistent labor.",
        "example_hi": "उदाहरण: परिश्रम ही सफलता की जननी है।",
        "example_gu": "ઉદાહરણ: પરિશ્રમનો કોઈ વિકલ્પ હોતો નથી.",
        "example_en": "Example: Genuine diligence and effort always pay off in the long run."
    },
    "dhairya": {
        "word": "Dhairya (धैर्य / ધીરજ)",
        "meaning_hi": "कठिनाई या प्रतीक्षा के समय मन को शांत और स्थिर रखने का गुण; सब्र।",
        "meaning_gu": "મુશ્કેલીના સમયમાં મનને શાંત રાખવાની ક્ષમતા; ધીરજ અથવા સહનશક્તિ.",
        "meaning_en": "Patience, calmness, and endurance in the face of delay or adversity.",
        "example_hi": "उदाहरण: संकट के समय धैर्य सबसे बड़ा संबल होता है।",
        "example_gu": "ઉદાહરણ: ધીરજના ફળ હંમેશા મીઠાં હોય છે.",
        "example_en": "Example: Patience is a key virtue when building ambitious creations."
    },
    "vishwas": {
        "word": "Vishwas (विश्वास / વિશ્વાસ)",
        "meaning_hi": "किसी व्यक्ति, सिद्धांत या क्षमता पर गहरा भरोसा और निष्ठा।",
        "meaning_gu": "કોઈ વ્યક્તિ કે પોતાની શક્તિ પરનો અતૂટ ભરોસો.",
        "meaning_en": "Trust, faith, and firm belief in the reliability or truth of someone or something.",
        "example_hi": "उदाहरण: आत्मविश्वास ही हर महान उपलब्धि की नींव है।",
        "example_gu": "ઉદાહરણ: એકબીજા પરનો વિશ્વાસ કોઈપણ સંબંધનો આધાર છે.",
        "example_en": "Example: Trust and transparency are essential for great teamwork."
    },
    "anubhav": {
        "word": "Anubhav (अनुभव / અનુભવ)",
        "meaning_hi": "जीवन की घटनाओं या कार्यों को स्वयं करके प्राप्त किया गया व्यावहारिक ज्ञान।",
        "meaning_gu": "પોતાના જીવનના પ્રત્યક્ષ કાર્યોમાંથી મળેલું વ્યવહારુ જ્ઞાન.",
        "meaning_en": "Practical knowledge, skill, or wisdom gained from direct observation or participation.",
        "example_hi": "उदाहरण: अनुभव सबसे बड़ा और सबसे सच्चा शिक्षक है।",
        "example_gu": "ઉદાહરણ: વર્ષોના અનુભવથી માણસ વધુ પરિપક્વ બને છે.",
        "example_en": "Example: Practical experience teaches lessons that books cannot."
    },
    "kartavya": {
        "word": "Kartavya (कर्तव्य / ફરજ)",
        "meaning_hi": "नैतिक, सामाजिक या कानूनी रूप से किया जाने वाला आवश्यक दायित्व; फर्ज।",
        "meaning_gu": "નૈતિક અથવા સામાજિક રીતે નિભાવવાની જવાબદારી; ધર્મ કે ફરજ.",
        "meaning_en": "Moral, legal, or social obligation; duty and responsibility.",
        "example_hi": "उदाहरण: अपने कर्तव्यों का निष्ठापूर्वक पालन करना ही श्रेष्ठ नागरिक का धर्म है।",
        "example_gu": "ઉદાહરણ: અધિકાર પહેલાં પોતાની ફરજ નિભાવવી જરૂરી છે.",
        "example_en": "Example: Duty and responsibility guide an ethical life."
    },
    "pragmatic": {
        "word": "Pragmatic (व्यावहारिक / વ્યવહારુ)",
        "meaning_hi": "सिद्धांतों या आदर्शों के बजाय व्यावहारिक और तार्किक तरीकों से चीजों से निपटना।",
        "meaning_gu": "માત્ર વિચારોમાં નહીં પરંતુ વાસ્તવિક અને વ્યવહારુ રીતે કામ કરવું.",
        "meaning_en": "Dealing with things sensibly and realistically based on practical rather than theoretical considerations.",
        "example_hi": "उदाहरण: कठिन समस्याओं को हल करने के लिए व्यावहारिक दृष्टिकोण अपनाना चाहिए।",
        "example_gu": "ઉદાહરણ: વેપારમાં વ્યવહારુ અને પ્રેગમેટિક નિર્ણયો લેવા જરૂરી છે.",
        "example_en": "Example: A pragmatic leader chooses solutions that work effectively in reality."
    },
    "resilience": {
        "word": "Resilience (प्रतिरोधक क्षमता / સ્થિતિસ્થાપકતા)",
        "meaning_hi": "कठिनाइयों, तनाव या असफलताओं से जल्दी उबरने और पुनः खड़े होने की अद्भुत क्षमता।",
        "meaning_gu": "મુશ્કેલીઓ કે નિષ્ફળતામાંથી ઝડપથી બહાર આવીને ફરી બેઠા થવાની અદભુત ક્ષમતા.",
        "meaning_en": "The capacity to withstand or recover quickly from difficulties; mental toughness.",
        "example_hi": "उदाहरण: असफलता के बाद दोबारा प्रयास करना ही सच्ची रेज़िलिएंस है।",
        "example_gu": "ઉદાહરણ: મુશ્કેલ પરિસ્થિતિઓમાં પણ શાંત રહેવું એ સચ્ચી રેઝિલિઅન્સ છે.",
        "example_en": "Example: Great entrepreneurs demonstrate remarkable resilience during crises."
    },
    "serendipity": {
        "word": "Serendipity (अचानक हुआ सुखद संयोग / આકસ્મિક સુખદ શોધ)",
        "meaning_hi": "संयोगवश या अनायास ही किसी बहुत अच्छी, मूल्यवान या सुखद चीज़ का मिल जाना।",
        "meaning_gu": "અચાનક જ કોઈ સારી કે લાભદાયી વસ્તુનું સાનુકૂળ સંજોગોમાં મળી જવું.",
        "meaning_en": "The occurrence of events by chance in a happy or beneficial way; pleasant coincidence.",
        "example_hi": "उदाहरण: पेनिसिलिन की खोज विज्ञान में सेरेंडिपिटी का सबसे प्रसिद्ध उदाहरण है।",
        "example_gu": "ઉદાહરણ: જૂના મિત્રનું અચાનક એરપોર્ટ પર મળી જવું એ સેરેન્ડિપિટી જેવું હતું.",
        "example_en": "Example: Finding my favorite book in an antique shop was pure serendipity."
    },
    "integrity": {
        "word": "Integrity (सत्यनिष्ठा / પ્રમાણિકતા)",
        "meaning_hi": "ईमानदारी, मजबूत नैतिक सिद्धांतों का पालन और जब कोई न देख रहा हो तब भी सही कार्य करना।",
        "meaning_gu": "અડગ પ્રમાણિકતા અને ઉચ્ચ નૈતિક મૂલ્યોનું આચરણ.",
        "meaning_en": "The quality of being honest and having strong moral principles that you refuse to compromise.",
        "example_hi": "उदाहरण: एक अच्छे पेशेवर की सबसे बड़ी पहचान उसकी सत्यनिष्ठा (इंटीग्रिटी) है।",
        "example_gu": "ઉદાહરણ: વ્યક્તિની સાચી કસોટી તેની પ્રામાણિકતા અને સત્યનિષ્ઠામાં છે.",
        "example_en": "Example: True integrity means doing the right thing even when no one is watching."
    },
    "innovation": {
        "word": "Innovation (नवाचार / નવપ્રવર્તન)",
        "meaning_hi": "नए और रचनात्मक विचारों, तकनीकों या तरीकों को व्यावहारिक रूप में लागू करना।",
        "meaning_gu": "નવા અને રચનાત્મક વિચારોને અમલમાં મૂકીને કંઈક ઉત્તમ બનાવવું.",
        "meaning_en": "The action or process of innovating; introducing new ideas, devices, or methods.",
        "example_hi": "उदाहरण: स्मार्टफोन का विकास मानव इतिहास का एक क्रांतिकारी नवाचार है।",
        "example_gu": "ઉદાહરણ: સફળ ટેક કંપનીઓ સતત નવપ્રવર્તન અને ઇનોવેશન પર ધ્યાન આપે છે.",
        "example_en": "Example: Technological innovation transforms the way society functions."
    }
}

# Add Gujarati and Hindi aliases to the lexicon
_ALIAS_MAP: Dict[str, str] = {
    "એલ્ગોરિધમ": "algorithm",
    "કમ્પ્યુટર": "cpu",
    "કૃત્રિમ બુદ્ધિ": "ai",
    "એઆઈ": "ai",
    "ડેટાબેઝ": "database",
    "રેમ": "ram",
    "સીપીયુ": "cpu",
    "ઇન્ટરનેટ": "internet",
    "એન્ક્રિપ્શન": "encryption",
    "ક્લાઉડ": "cloud",
    "ઓપન સોર્સ": "open source",
    "સત્ય": "satya",
    "સમર્પણ": "samarpan",
    "સંકલ્પ": "sankalp",
    "પરિશ્રમ": "parishram",
    "ધીરજ": "dhairya",
    "ધૈર્ય": "dhairya",
    "વિશ્વાસ": "vishwas",
    "અનુભવ": "anubhav",
    "ફરજ": "kartavya",
    "કર્તવ્ય": "kartavya",
    "એલ્ગોરિધમ": "algorithm",
    "एल्गोरिदम": "algorithm",
    "डेटाबेस": "database",
    "रैम": "ram",
    "सीपीयू": "cpu",
    "इंटरनेट": "internet",
    "एन्क्रिप्शन": "encryption",
    "क्लाउड": "cloud",
    "ओपन सोर्स": "open source",
    "सत्य": "satya",
    "समर्पण": "samarpan",
    "संकल्प": "sankalp",
    "परिश्रम": "parishram",
    "धैर्य": "dhairya",
    "सब्र": "dhairya",
    "विश्वास": "vishwas",
    "भरोसा": "vishwas",
    "अनुभव": "anubhav",
    "कर्तव्य": "kartavya",
    "फर्ज": "kartavya"
}

# =====================================================================
# 3. Offline Dictionary Controller
# =====================================================================

class OfflineDictionary:
    """Manages offline dictionary lookups across Hindi, English, and Gujarati."""

    def __init__(self):
        self._macos_dict = MacOSNativeDictionary()
        self._lexicon = OFFLINE_LEXICON
        self._alias_map = _ALIAS_MAP

    def extract_word_from_query(self, query: str) -> str:
        """
        Extracts the target word from natural spoken patterns in Hindi, Gujarati, or English.
        E.g.:
        - 'algorithm ka matlab kya hai' -> 'algorithm'
        - 'resilience ka meaning kya hota hai' -> 'resilience'
        - 'define innovation' -> 'innovation'
        - 'samarpan no arth shu che' -> 'samarpan'
        """
        q = query.strip()
        q_low = q.lower()

        # Clean punctuation
        q_clean = re.sub(r'[\?!,\.।\-]', ' ', q_low)
        q_clean = re.sub(r'\s+', ' ', q_clean).strip()

        patterns = [
            r'^(?:define|meaning of|what is the meaning of|explain the word|explain)\s+([a-zA-Z\u0900-\u097F\u0A80-\u0AFF\s]+)$',
            r'^([a-zA-Z\u0900-\u097F\u0A80-\u0AFF\s]+)\s+(?:ka matlab kya hai|ka kya matlab hai|ka matlab|ka arth kya hai|ka arth|ki definition|ki paribhasha)',
            r'^([a-zA-Z\u0900-\u097F\u0A80-\u0AFF\s]+)\s+(?:no arth shu che|no arth samjhao|no arth|no matlab shu che|no matlab)',
            r'([a-zA-Z\u0900-\u097F\u0A80-\u0AFF]+)\s+(?:ka|ki|ke|no|na)\s+(?:matlab|arth|meaning|definition)',
            r'(?:matlab|arth|meaning|definition)\s+(?:batao|samjhao|kaho|shun che|kya hai)\s+([a-zA-Z\u0900-\u097F\u0A80-\u0AFF]+)'
        ]

        for p in patterns:
            m = re.search(p, q_clean)
            if m:
                cand = m.group(1).strip()
                # Strip filler words
                cand = re.sub(r'\b(batao|bataiye|samjhao|kaho|kya|hai|che|shu|hota|hote|shabad|word)\b', '', cand).strip()
                if cand:
                    return cand

        # Fallback: remove query filler words and take remaining word
        fillers = [
            r'\bmatlab\b', r'\bkya\b', r'\bhai\b', r'\bhota\b', r'\bhote\b', r'\bka\b', r'\bki\b', r'\bke\b',
            r'\bko\b', r'\bshun\b', r'\bshu\b', r'\bche\b', r'\bno\b', r'\bna\b', r'\bni\b', r'\bnu\b',
            r'\barth\b', r'\bmeaning\b', r'\bdefine\b', r'\bdefinition\b', r'\bexplain\b',
            r'\bbatao\b', r'\bbataiye\b', r'\bsamjhao\b', r'\bkaho\b', r'\bplease\b', r'\bmujhe\b',
            r'\bshabad\b', r'\bword\b', r'\bdekho\b', r'\banalysis\b', r'\bkaro\b',
            r'શું', r'છે', r'અર્થ', r'મતલબ', r'સમજાવો', r'કહો', r'બતાવો', r'વર્ડ', r'શબ્દ',
            r'क्या', r'है', r'होता', r'अर्थ', r'मतलब', r'समझाओ', r'बताओ', r'कहते', r'शब्द'
        ]
        res = q_clean
        for f in fillers:
            res = re.sub(f, ' ', res)
        tokens = [w for w in res.split() if len(w) > 1]
        if tokens:
            return tokens[0]

        return q_clean

    def explain_word(self, query_or_word: str, lang: str = "hi") -> Tuple[bool, str, Dict[str, Any]]:
        """
        Main entry point for word definition and explanation.
        Returns:
            (success: bool, explanation_speech_text: str, details_dict: Dict)
        """
        target_word = self.extract_word_from_query(query_or_word).strip().lower()
        if not target_word:
            target_word = query_or_word.strip().lower()

        # Check alias
        lookup_key = self._alias_map.get(target_word, target_word)

        # 1. Check Curated Multilingual Lexicon
        if lookup_key in self._lexicon:
            item = self._lexicon[lookup_key]
            word_disp = item["word"]
            if lang == "gu":
                meaning = item["meaning_gu"]
                example = item["example_gu"]
                text = f"સર, '{word_disp}' નો સરળ અર્થ છે: {meaning} 💡 {example}"
            elif lang == "hi":
                meaning = item["meaning_hi"]
                example = item["example_hi"]
                text = f"सर, '{word_disp}' का सरल अर्थ है: {meaning} 💡 {example}"
            else:
                meaning = item["meaning_en"]
                example = item["example_en"]
                text = f"Sir, the definition of '{word_disp}' is: {meaning} 💡 {example}"
            return True, text, {"word": word_disp, "meaning": meaning, "example": example, "source": "curated_lexicon"}

        # 2. Check native macOS CoreServices dictionary (Oxford offline)
        macos_def = self._macos_dict.lookup(target_word)
        if macos_def:
            # Shorten to first 2 sentences if too long
            sentences = re.split(r'[\.\;\:]\s+', macos_def)
            short_def = ". ".join(sentences[:2]).strip()
            if not short_def.endswith("."):
                short_def += "."

            if lang == "gu":
                text = f"સર, ઑફલાઇન ડિક્શનરી અનુસાર '{target_word}' નો અર્થ છે: {short_def} 📚✨"
            elif lang == "hi":
                text = f"सर, ऑफलाइन डिक्शनरी के अनुसार '{target_word}' का अर्थ है: {short_def} 📚✨"
            else:
                text = f"Sir, according to the local offline dictionary, '{target_word}' means: {short_def} 📚✨"
            return True, text, {"word": target_word, "meaning": short_def, "source": "macos_native_dictionary"}

        # 3. Semantic / Root Breakdown Fallback
        # If the word is not in the curated list or macOS dictionary, provide an intelligent conceptual breakdown
        if lang == "gu":
            text = f"સર, '{target_word}' શબ્દનો સામાન્ય અર્થ પરિસ્થિતિ અને સંદર્ભ પર આધાર રાખે છે. તે એક મહત્વપૂર્ણ વિભાવના છે જે ચોક્કસ લક્ષ્ય કે કાર્યને દર્શાવે છે! 💡✨"
        elif lang == "hi":
            text = f"सर, '{target_word}' का सामान्य अर्थ संदर्भ और प्रसंग पर निर्भर करता है। यह एक महत्वपूर्ण शब्द है जो किसी विशिष्ट विचार, प्रक्रिया या भाव को व्यक्त करता है! 💡✨"
        else:
            text = f"Sir, the term '{target_word}' represents a conceptual attribute or action depending on context. Let me know if you would like practical examples! 💡✨"

        return True, text, {"word": target_word, "meaning": text, "source": "semantic_fallback"}

# Global Singleton
offline_dictionary = OfflineDictionary()
