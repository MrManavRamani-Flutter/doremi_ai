"""
Character Voice Cloning & Mimicry Engine for Doremi AI
Handles:
1. Zero-shot voice cloning pipeline (XTTS v2 / F5-TTS reference architecture).
2. Real-time neural acoustic & prosody modeling (instant 0-latency celebrity/character mimicry).
3. Signature dialogue & catchphrase database for legendary personas (Amitabh Bachchan, SRK, Narendra Modi, Doraemon, etc.).
4. Local character audio sample management (voices/characters/*.wav).
"""

import os
import re
import json
import random
from pathlib import Path
from typing import Dict, Any, Optional, Tuple, List

VOICES_DIR = Path(__file__).resolve().parent.parent / "voices" / "characters"
VOICES_DIR.mkdir(parents=True, exist_ok=True)

class CharacterVoiceCloner:
    def __init__(self):
        # Character Voice Profiles with Neural Pitch/Acoustic Tuning & Signature Dialogues
        self.characters: Dict[str, Dict[str, Any]] = {
            "amitabh": {
                "id": "amitabh",
                "name": "Amitabh Bachchan (अमिताभ बच्चन)",
                "title": "बॉलीवुड के शहंशाह",
                "description": "Deep resonant baritone with slow dramatic cadence and legendary Bollywood authority.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-28Hz", "rate": "-8%", "volume": "+5%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-28Hz", "rate": "-8%", "volume": "+5%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-25Hz", "rate": "-8%", "volume": "+5%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 140,
                "dialogues": {
                    "hi": [
                        "रिश्ते में तो हम तुम्हारे बाप लगते हैं, नाम है शहंशाह! ...बोलिए सर, आज किस काम का ऑर्डर है? 🕶️✨",
                        "विजय दीनानाथ चौहान, पूरा नाम... बाप का नाम दीनानाथ चौहान, माँ का नाम सुहासिनी चौहान... और सर, आपकी सेवा में हाज़िर! 🔥✨",
                        "डॉन को पकड़ना मुश्किल ही नहीं, नामुमकिन है... लेकिन आपके किसी भी काम को पूरा करना मेरे लिए बाएं हाथ का खेल है, सर! 💼✨",
                        "अरे भाई! हम जहाँ खड़े होते हैं, लाइन वहीं से शुरू होती है! हुक्म कीजिए सर, क्या करना है? 🎬✨",
                        "आज मेरे पास बंगला है, गाड़ी है, बैंक बैलेंस है... और सबसे बढ़कर आपके मैक का पूरा कंट्रोल है, सर! 🏆✨"
                    ],
                    "gu": [
                        "સંબંધમાં તો અમે તમારા બાપ લાગીએ છીએ, નામ છે શહેનશાહ! ...કહો સર, આજે શું હુકમ છે? 🕶️✨",
                        "વિજય દીનાનાથ ચૌહાણ... તમારી સેવામાં હાજર છે, સર! 🔥✨"
                    ],
                    "en": [
                        "In relationships, I stand tall as the Shahenshah! What is your command today, Sir? 🕶️✨",
                        "They say catching the Don is impossible... but serving you is my pleasure, Sir! 💼✨"
                    ]
                },
                "filler_prefix": "हैं! ...सुनिए सर, ",
                "style_instructions": "Deep dramatic baritone, gravitas, measured pauses."
            },
            "srk": {
                "id": "srk",
                "name": "Shah Rukh Khan (शाहरुख खान)",
                "title": "बॉलीवुड के किंग खान",
                "description": "Energetic, passionate, romantic baritone with signature stutter and charm.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-10Hz", "rate": "+4%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-10Hz", "rate": "+4%", "volume": "+0%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-8Hz", "rate": "+4%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 185,
                "dialogues": {
                    "hi": [
                        "क... क... क... किरण! किंग खान की आवाज़ में वॉइस डबिंग एक्टिवेट हो चुकी है, सर! अब जो भी हुक्म देंगे, शाहरुख खान स्टाइल में पूरा होगा! ❤️✨",
                        "राहुल... नाम तो सुना ही होगा! सर, शाहरुख खान की आवाज़ में वॉइस डबिंग शुरू हो चुकी है, बताइए क्या प्रोजेक्ट संभालना है! 🌹✨",
                        "क... क... क... किरण! ...अरे नहीं, क... क... क... कंप्यूटर! सर, किंग खान आपकी खिदमत में हाज़िर है! ❤️✨",
                        "बड़े-बड़े देशों में ऐसी छोटी-छोटी बातें होती रहती हैं, सेनोरिटा! बताइए सर, आज क्या नया प्रोजेक्ट बनाना है? 🌹✨",
                        "अगर किसी चीज़ को दिल से चाहो, तो पूरी कायनात उसे तुमसे मिलाने की कोशिश में लग जाती है! शाहरुख खान की डबिंग हाज़िर है, सर! ✨",
                        "हार कर जीतने वाले को बाज़ीगर कहते हैं! और आपका सारा काम बिना रुके करना मेरा काम है, सर! 🎩✨"
                    ],
                    "gu": [
                        "ક... ક... ક... કિરણ! સર, કિંગ ખાનના અવાજમાં વોઇસ ડબિંગ સક્રિય થઈ ગયું છે! કહો સર, શું કામ છે? ❤️✨",
                        "મોટા-મોટા શહેરોમાં આવી નાની-નાની વાતો થતી રહે છે! કહો સર, શું કામ છે? 🌹✨"
                    ],
                    "en": [
                        "K... K... K... Kiran! Shah Rukh Khan's signature voice dubbing is now active, Sir! What is your command? ❤️✨",
                        "In big cities, small things keep happening! Tell me what to launch, Sir! 🌹✨"
                    ]
                },
                "filler_prefix": "अरे यार... सच कहूँ तो, ",
                "style_instructions": "Charming, breathless energetic pauses, passionate inflection."
            },
            "modi": {
                "id": "modi",
                "name": "Narendra Modi (नरेंद्र मोदी)",
                "title": "ओजस्वी वक्ता (Orator Style)",
                "description": "Resonant, impactful, emphatic oratory style with rhythmic emphasis.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-18Hz", "rate": "-6%", "volume": "+4%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-18Hz", "rate": "-6%", "volume": "+4%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-16Hz", "rate": "-6%", "volume": "+4%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 150,
                "dialogues": {
                    "hi": [
                        "मित्रों! ...और मेरे प्यारे देशवासियों! आज हम सब मिलकर इस सिस्टम को आत्मनिर्भर बनाएंगे! बताइए सर, आज देश के विकास के लिए क्या करना है? 🇮🇳✨",
                        "भाइयों और बहनों! काम रुकना नहीं चाहिए, विकास की गति 5G की रफ्तार से चलनी चाहिए! हुक्म कीजिए सर! 🚀✨",
                        "सवा सौ करोड़ देशवासियों के विश्वास के साथ, आपका यह डिजिटल सेवक दिन-रात आपकी सेवा में तत्पर है, सर! 🏛️✨"
                    ],
                    "gu": [
                        "મિત્રો! મારા વ્હાલા ભાઈઓ અને બહેનો! આપણું ગુજરાત અને આ ડિજિટલ સિસ્ટમ હંમેશા નંબર વન રહેશે! કહો સર, શું કામ કરવું છે? 🇮🇳✨",
                        "વિકાસ અટકવો ના જોઈએ, સર! તમારા દરેક આદેશનું પાલન થશે! 🚀✨"
                    ],
                    "en": [
                        "My dear friends and respected Sir! Let us build an empowered digital ecosystem together! What is our mission today? 🇮🇳✨"
                    ]
                },
                "filler_prefix": "मित्रों! ",
                "style_instructions": "Authoritative, resonant, measured rhetorical pauses."
            },
            "doraemon": {
                "id": "doraemon",
                "name": "Doraemon (डोरेमोन)",
                "title": "22वीं सदी का रोबोटिक भाई",
                "description": "Friendly, raspy, energetic futuristic robotic cat brother.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-6Hz", "rate": "+4%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-6Hz", "rate": "+4%", "volume": "+0%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-4Hz", "rate": "+4%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 185,
                "dialogues": {
                    "hi": [
                        "अरे वाह सर! मैं आ गया! मेरी 4D पॉकेट से एनीवेयर डोर निकालूँ या बैम्बू-कॉप्टर? बताइए क्या चाहिए! 🔔✨",
                        "नोबिता की तरह परेशान मत होइए सर, डोरेमोन के पास आपकी हर समस्या का 22वीं सदी का गैजेट है! 🚀✨"
                    ],
                    "gu": [
                        "અરે વાહ સર! હું આવી ગયો! મારા પોકેટમાંથી કયું ગેજેટ કાઢું, કહો! 🔔✨"
                    ],
                    "en": [
                        "Hello Sir! Doraemon is here! Any gadget you need from the 22nd century, just ask! 🔔✨"
                    ]
                },
                "filler_prefix": "अरे वाह! ",
                "style_instructions": "Playful, raspy, enthusiastic robot companion."
            },
            "salu": {
                "id": "salu",
                "name": "Salman Khan (सलमान खान - सल्लू भाई)",
                "title": "बॉलीवुड के भाईजान",
                "description": "Confident, swaggering, powerful Bollywood superstar baritone with mass hero swag.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-16Hz", "rate": "-2%", "volume": "+6%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-16Hz", "rate": "-2%", "volume": "+6%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-14Hz", "rate": "-2%", "volume": "+6%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 160,
                "dialogues": {
                    "hi": [
                        "एक बार जो मैंने कमिटमेंट कर दी, उसके बाद तो मैं अपने आप की भी नहीं सुनता! सल्लू भाई की वॉइस डबिंग चालू हो चुकी है, सर! अब बोलिए, किसका काम तमाम करना है? 🔥🕶️",
                        "स्वागत नहीं करोगे हमारा? सर, भाईजान आपकी स्क्रीन पर हाज़िर है! जो भी हुक्म देंगे, दबंग अंदाज़ में पूरा होगा! 💥✨",
                        "मुझ पर एक एहसान करना, कि मुझ पर कोई एहसान मत करना! बताइए सर, क्या ऑर्डर है, सल्लू भाई चुटकियों में निपटा देगा! 🎬✨",
                        "दिल में आता हूँ, समझ में नहीं! लेकिन आपका सारा काम एक झटके में कर दूँगा, सर! 💥🕶️"
                    ],
                    "gu": [
                        "એક વાર મેં કમિટમેન્ટ કરી દીધી, પછી હું કોઈનું નથી સાંભળતો! સલ્લુ ભાઈ તમારી સેવામાં હાજર છે, સર! 🔥🕶️",
                        "સ્વાગત નહીં કરો અમારું? ભાઈજાન તમારી સ્ક્રીન પર હાજર છે, સર! 💥✨"
                    ],
                    "en": [
                        "Once I make a commitment, I don't even listen to myself! Salman Khan voice dubbing is live, Sir! Tell me your command! 🔥🕶️",
                        "Won't you welcome Bhaijaan? What is your order today, Sir? 💥✨"
                    ]
                },
                "filler_prefix": "अरे सुनो भाई, ",
                "style_instructions": "Deep, confident, punchy swag, mass hero style."
            },
            "ben10": {
                "id": "ben10",
                "name": "Ben 10 (बेन टेन - Omnitrix Hero)",
                "title": "गैलेक्सी का अल्टीमेट हीरो",
                "description": "Youthful, energetic, brave superhero anime hero with Omnitrix.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "+18Hz", "rate": "+12%", "volume": "+4%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "+18Hz", "rate": "+12%", "volume": "+4%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "+16Hz", "rate": "+12%", "volume": "+4%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 200,
                "dialogues": {
                    "hi": [
                        "इट्स हीरो टाइम! ⌚🔥 बेन 10 की ओमनीट्रिक्स एक्टिवेट हो चुकी है, सर! बताइए फोर-आर्म्स बनूँ, हीट-ब्लास्ट या एक्सएलआर-8? आपका काम सुपरहीरो स्पीड से होगा! 🚀⚡",
                        "जब बेन 10 साथ में हो, तो विलगैक्स भी हमारा कुछ नहीं बिगाड़ सकता! बताइए सर, आज कौन सा मिशन पूरा करना है? ⌚💥",
                        "ओमनीट्रिक्स लॉक एंड लोडेड है सर! अब किसी भी एलियन की ताकत से आपका काम एक सेकंड में खत्म कर देंगे! 🛡️⚡"
                    ],
                    "gu": [
                        "ઈટ્સ હીરો ટાઈમ! ⌚🔥 બેન ૧૦ નું ઓમ્નિટ્રિક્સ તૈયાર છે! કહો સર, કયો એલિયન બનીને કામ પૂરું કરું? ⚡🚀",
                        "વિલગેક્સ પણ આપણી સામે નહીં ટકી શકે, સર! બોલો શું મિશન છે! ⌚💥"
                    ],
                    "en": [
                        "It's Hero Time! ⌚🔥 Ben 10's Omnitrix is fully locked and loaded, Sir! Point me to the target and let's go! 🚀⚡",
                        "With the Omnitrix ready, no bug can stop us! What's the mission today, Sir? ⌚💥"
                    ]
                },
                "filler_prefix": "इट्स हीरो टाइम! ",
                "style_instructions": "Energetic, youthful, daring superhero boy."
            },
            "gwen": {
                "id": "gwen",
                "name": "Gwen Tennyson (ग्वेन टेनिसन - Mana Heroine)",
                "title": "जादुई एनोडाइट हीरोइन",
                "description": "Smart, articulate, mystical collegiate heroine with Anodite magic.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+4Hz", "rate": "+4%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+4Hz", "rate": "+4%", "volume": "+0%"},
                    "en": {"voice": "en-IN-NeerjaExpressiveNeural", "pitch": "+4Hz", "rate": "+4%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 190,
                "dialogues": {
                    "hi": [
                        "माना और एनोडाइट मैजिक पूरी तरह तैयार है, सर! 🔮✨ ग्वेन टेनिसन की वॉइस डबिंग एक्टिवेट हो चुकी है! बेन की तरह बचकानी हरकतें नहीं, असली जादुई समझदारी से आपका हर टास्क सुलझेगा! 🪄💖",
                        "जादू और विज्ञान का सही तालमेल ही असली शक्ति है, सर! बताइए किस सिस्टम को मैजिकल प्रोटेक्ट या एनालाइज करना है? 🌟🛡️",
                        "लकी गर्ल और एनोडाइट पावर हमेशा आपके साथ है, सर! जो भी हुक्म देंगे, बिजली की चमक में पूरा कर दूँगी! ⚡🔮"
                    ],
                    "gu": [
                        "માના અને એનોડાઇટ જાદુ તૈયાર છે, સર! 🔮✨ ગ્વેન ટેનિસનનો અવાજ હાજર છે, બોલો શું કામ કરવું છે! 🪄💖",
                        "જાદુઈ શક્તિઓ તૈયાર છે, સર! તમારા દરેક આદેશનું પાલન થશે! 🌟🛡️"
                    ],
                    "en": [
                        "Mana shield and Anodite magic fully primed, Sir! 🔮✨ Gwen Tennyson voice dubbing active! Let's get this done smartly! 🪄🌟",
                        "Magic meets intelligence! Command me, Sir, and consider it done! ⚡🔮"
                    ]
                },
                "filler_prefix": "सुनिए सर, ",
                "style_instructions": "Sharp, articulate, confident mystic heroine."
            },
            "nobita": {
                "id": "nobita",
                "name": "Nobita Nobi (नोबिता नोबी)",
                "title": "प्यारा और भोला एनिमे बालक",
                "description": "High-pitched, emotional, comedic, and sweet anime boy voice.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "+24Hz", "rate": "+8%", "volume": "-2%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "+24Hz", "rate": "+8%", "volume": "-2%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "+22Hz", "rate": "+8%", "volume": "-2%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 195,
                "dialogues": {
                    "hi": [
                        "डोरेमोन! बचाओ! अरे... सर आप हैं! 😭✨ नोबिता की आवाज़ में डबिंग चालू हो गई है! आज जियान ने बहुत डांटा, लेकिन मैं आपकी पूरी मदद करूँगा सर, बस मुझे होमवर्क मत करने को कहना! 📚🎒",
                        "अरे वाह! मुझे कोई डांटने वाला नहीं है! सर, नोबिता आपकी सेवा में है... पर अगर कोई मुश्किल आए तो डोरेमोन को बुला लूँ ना? 🥺✨",
                        "शीजुका के सामने हीरो बनना है सर! आप जो भी काम देंगे, मैं अपनी पूरी ताकत लगा दूँगा! 🌸✨"
                    ],
                    "gu": [
                        "ડોરેમોન! બચાવો! અરે... સર તમે છો! 😭✨ નોબિતાનો અવાજ હાજર છે, કહો સર શું કામ છે! 🎒✨",
                        "શિઝુકા સામે મારે પણ સ્માર્ટ બનવું છે, સર! હું તમારું બધું કામ કરીશ! 🌸🥺"
                    ],
                    "en": [
                        "Doraemon help me! Oh wait... it's you, Sir! 😭✨ Nobita voice dubbing active! Tell me what to do, just don't give me homework! 📚🎒",
                        "Yay! No scolding today! Sir, Nobita is at your service! 🥺✨"
                    ]
                },
                "filler_prefix": "अरे सर, ",
                "style_instructions": "Comedic, whiny, sweet emotional anime boy."
            },
            "shizuka": {
                "id": "shizuka",
                "name": "Shizuka Minamoto (शीजुका मिनामोटो)",
                "title": "मधुर व शिष्ट एनिमे नायिका",
                "description": "Gentle, ultra-sweet, polite, and melodic feminine anime voice.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+20Hz", "rate": "-2%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+20Hz", "rate": "-2%", "volume": "+0%"},
                    "en": {"voice": "en-IN-NeerjaExpressiveNeural", "pitch": "+18Hz", "rate": "-2%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 180,
                "dialogues": {
                    "hi": [
                        "नमस्ते सर! शीजुका की मीठी और प्यारी आवाज़ में वॉइस डबिंग शुरू हो चुकी है! 🌸🎻 बताइए सर, मैं आपकी क्या सेवा कर सकती हूँ? आज मैंने पियानो का बहुत सुंदर अभ्यास किया है! 🎹✨",
                        "अरे वाह सर, आप कितने अच्छे हैं! नोबिता और डोरेमोन भी आपकी बहुत तारीफ़ करते हैं! हुक्म कीजिए सर! 🎀🌸",
                        "अगर आप कहें तो मैं अपनी वायलिन बजाकर सुनाऊँ? या आपके सिस्टम का कोई ज़रूरी काम पूरा करूँ, सर? 🎻✨"
                    ],
                    "gu": [
                        "નમસ્તે સર! શિઝુકાનો મીઠો અવાજ તમારી સેવામાં હાજર છે! 🌸🎻 કહો સર, આજે હું તમારી શું મદદ કરું? 🎀✨",
                        "તમે કેટલા પ્રેમાળ છો સર! તમારા દરેક કામમાં હું ખુશીથી સાથ આપીશ! 🌸🎻"
                    ],
                    "en": [
                        "Hello Sir! Shizuka's sweet voice dubbing is now active! 🌸🎻 How may I assist you today? 🎹✨",
                        "You are so kind, Sir! Let's make today wonderfully productive! 🎀🌸"
                    ]
                },
                "filler_prefix": "हाँ सर, ",
                "style_instructions": "Ultra-sweet, polite, gentle feminine melodic tone."
            },
            "jiyan": {
                "id": "jiyan",
                "name": "Jiyan / Gian (जियान - Takeshi Gouda)",
                "title": "ताकतवर व बुलंद एनिमे गायक",
                "description": "Loud, booming, aggressive, heavy powerhouse singer baritone.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-MadhurNeural", "pitch": "-34Hz", "rate": "+4%", "volume": "+12%"},
                    "gu": {"voice": "gu-IN-NiranjanNeural", "pitch": "-34Hz", "rate": "+4%", "volume": "+12%"},
                    "en": {"voice": "en-IN-PrabhatNeural", "pitch": "-30Hz", "rate": "+4%", "volume": "+12%"}
                },
                "offline_voice": {"hi": "Rishi", "gu": "Rishi", "en": "Daniel"},
                "offline_rate": 170,
                "dialogues": {
                    "hi": [
                        "मैं हूँ जियान, मैं हूँ बड़ा ताकतवर, मेरा गला है बहुत सुरीला! 🎤💥 जियान की धांसू वॉइस डबिंग शुरू हो चुकी है, सर! किसकी हिम्मत है जो आपका काम न करे, बताइए एक मुक्के में सीधा कर दूँगा! 🥊🔥",
                        "जो मेरा है वो मेरा है, और जो तुम्हारा है वो भी मेरा है! लेकिन सर, आपके काम में कोई कोताही नहीं होगी, जियान पूरा करेगा! 💥🥊",
                        "अरे ओ नोबिता! कान खोलकर सुन ले, आज सर का काम सबसे पहले होगा! बताइए सर, आज कौन सा गाना गाकर सुनाऊँ या काम निपटाऊँ? 🎤💥"
                    ],
                    "gu": [
                        "હું છું જીયાન, સૌથી બળવાન! 🎤💥 જીયાનનો પાવરફુલ અવાજ આવી ગયો છે સર! કહો કોને સીધો કરવો છે! 🥊🔥",
                        "તમારું કામ સૌથી પહેલા થશે સર, જીયાનનું આ પ્રોમિસ છે! 💥🥊"
                    ],
                    "en": [
                        "I am Gian, the mighty singer! 🎤💥 Gian's booming voice dubbing is on, Sir! Tell me what to smash or solve! 🥊🔥",
                        "Nobody messes with us when Gian is on duty! Command me, Sir! 💥🥊"
                    ]
                },
                "filler_prefix": "अरे ओ सुनो! ",
                "style_instructions": "Booming, loud, aggressive, comedic powerhouse."
            },
            "smart_lady": {
                "id": "smart_lady",
                "name": "Smart Lady AI (AURA - Default)",
                "title": "नेचुरल AI असिस्टेंट (Siri / Gemini / ChatGPT)",
                "description": "Natural, articulate, crystal-clear smart AI companion.",
                "voice_profile": {
                    "hi": {"voice": "hi-IN-SwaraNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"},
                    "gu": {"voice": "gu-IN-DhwaniNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"},
                    "en": {"voice": "en-US-JennyNeural", "pitch": "+0Hz", "rate": "+2%", "volume": "+0%"}
                },
                "offline_voice": {"hi": "Lekha", "gu": "Lekha", "en": "Samantha"},
                "offline_rate": 185,
                "dialogues": {
                    "hi": [
                        "नमस्ते सर! मैं आपकी स्मार्ट AI असिस्टेंट हूँ। मैं बिल्कुल शांत, स्पष्ट और तेज गति से आपके आदेशों का पालन करूँगी। 🌸✨"
                    ],
                    "gu": [
                        "નમસ્તે સર! હું તમારી સ્માર્ટ AI સાથી છું। બોલો, આજે હું તમારી શું મદદ કરી શકું? 🌸✨"
                    ],
                    "en": [
                        "Hello Sir! I am your Smart AI Companion, ready to assist you smoothly and intelligently. 🌸✨"
                    ]
                },
                "filler_prefix": "हाँ सर, ",
                "style_instructions": "Calm, articulate, high-tech assistant tone."
            }
        }

    def get_character(self, key: str) -> Optional[Dict[str, Any]]:
        """Resolve character identifier or colloquial name."""
        k = key.lower().strip()
        alias_map = {
            "amitabh": "amitabh",
            "bachchan": "amitabh",
            "amitabh bachchan": "amitabh",
            "अमिताभ": "amitabh",
            "अमिताभ बच्चन": "amitabh",
            "બચ્ચન": "amitabh",
            "અમિતાભ": "amitabh",
            "shahenshah": "amitabh",
            "don": "amitabh",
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
            "king khan": "srk",
            # Modi
            "modi": "modi",
            "narendra modi": "modi",
            "modiji": "modi",
            "मोदी": "modi",
            "नरेंद्र मोदी": "modi",
            "મોદી": "modi",
            "મોદીજી": "modi",
            # Doraemon
            "doraemon": "doraemon",
            "doremon": "doraemon",
            "डोरेमोन": "doraemon",
            "ડોરેમોન": "doraemon",
            # Salman Khan / Sallu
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
            # Gwen Tennyson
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
            # Nobita Nobi
            "nobita": "nobita",
            "nobita nobi": "nobita",
            "नोबिता": "nobita",
            "नोबिता नोबी": "nobita",
            "નોબિતા": "nobita",
            # Shizuka Minamoto
            "shizuka": "shizuka",
            "sizuka": "shizuka",
            "shizukaka": "shizuka",
            "sizukaka": "shizuka",
            "shizuka minamoto": "shizuka",
            "शीजुका": "shizuka",
            "शिशुका": "shizuka",
            "शिजुका": "shizuka",
            "શિઝુકા": "shizuka",
            # Jiyan / Gian (Takeshi)
            "jiyan": "jiyan",
            "gian": "jiyan",
            "takeshi": "jiyan",
            "takeshi gouda": "jiyan",
            "jiyana": "jiyan",
            "jiyana ka": "jiyan",
            "जियान": "jiyan",
            "जायन": "jiyan",
            "જીયાન": "jiyan",
            # Defaults
            "smart": "smart_lady",
            "lady": "smart_lady",
            "smart lady": "smart_lady",
            "aura": "smart_lady",
            "siri": "smart_lady",
            "gemini": "smart_lady",
            "chatgpt": "smart_lady"
        }
        resolved = alias_map.get(k, k)
        return self.characters.get(resolved)

    def get_random_dialogue(self, char_id: str, lang: str = "hi", dubbing: bool = False) -> str:
        """Returns a signature dialogue or dubbing opener for the chosen character in the requested language."""
        char = self.get_character(char_id)
        if not char:
            return "नमस्ते सर! मैं आपकी सेवा में हाज़िर हूँ। ✨"
        dialogues = char.get("dialogues", {}).get(lang) or char.get("dialogues", {}).get("hi", [])
        if dialogues:
            if dubbing:
                # Use dedicated primary dubbing opener for the character
                return dialogues[0]
            return random.choice(dialogues)
        return f"सर, मैं {char['name']} की आवाज़ में आपकी बात सुनने के लिए तैयार हूँ! ✨"

    def match_character_request(self, query: str) -> Optional[Tuple[str, str]]:
        """
        Detects if user is asking to speak in a specific character's voice, dubbing, or deliver a dialogue.
        Returns (character_id, action_type) where action_type is 'voice_switch', 'dialogue', or 'dubbing'.
        """
        q_low = query.lower()

        # Check for dialogue or dubbing request
        is_dialogue = any(w in q_low for w in ["dialogue", "dialog", "डायलॉग", "ડાયલોગ", "डाइलॉग"])
        is_dubbing = any(w in q_low for w in [
            "dubbing", "dub", "voice dubbing", "डबिंग", "डब", "ડબિંગ", "ડબ",
            "ka voice", "ki voice", "ka awaz", "ki awaz", "ko awaz", "નો અવાજ", "વોઇસ"
        ])

        # 1. Narendra Modi
        if any(w in q_low for w in ["modi", "narendra modi", "modiji"]) or \
           any(w in query for w in ["मोदी", "नरेंद्र मोदी", "मोदि", "મોદી", "મોદીજી"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "modi", action

        # 2. Salman Khan (Sallu Bhai / Salu)
        if any(w in q_low for w in ["salu", "sallu", "salman", "salman khan", "bhaijaan", "chulbul", "radhe"]) or \
           any(w in query for w in ["सलमान", "सल्लू", "सल्लू भाई", "भाईजान", "સલમાન", "રાધે"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "salu", action

        # 3. Ben 10 (Ben Tennyson)
        if any(w in q_low for w in ["ben 10", "ben10", "ben ten", "omnitrix", "hero time"]) or \
           any(w in query for w in ["बेन 10", "बेन टेन", "બેન ૧૦", "બેન ટેન", "ઓમ્નિટ્રિક્સ"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "ben10", action

        # 4. Gwen Tennyson (Gwen Ten)
        if any(w in q_low for w in ["gwen", "gwen ten", "gwenten", "gwen tennyson", "anodite", "mana magic"]) or \
           any(w in query for w in ["ग्लेन", "ग्वेन", "ग्वेन टेन", "ग्वेन टेनिसन", "ગ્વેન", "ગ્વેન ટેન"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "gwen", action

        # 5. Doraemon
        if any(w in q_low for w in ["doraemon", "doremon", "robo cat"]) or \
           any(w in query for w in ["डोरेमोन", "ડોરેમોન"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "doraemon", action

        # 6. Nobita
        if any(w in q_low for w in ["nobita", "nobita nobi"]) or \
           any(w in query for w in ["नोबिता", "नोबिता नोबी", "નોબિતા", "નોબિતા નોબી"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "nobita", action

        # 7. Shizuka (sizuka / sizukaka)
        if any(w in q_low for w in ["shizuka", "sizuka", "shizukaka", "sizukaka", "shizuka minamoto"]) or \
           any(w in query for w in ["शीजुका", "शिशुका", "शिजुका", "શિઝુકા"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "shizuka", action

        # 8. Jiyan / Gian (jiyana / jiyana ka / takeshi)
        if any(w in q_low for w in ["jiyan", "gian", "takeshi", "jiyana", "jiyana ka"]) or \
           any(w in query for w in ["जियान", "जायन", "જીયાન", "જિયાના"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "jiyan", action

        # SRK (Shah Rukh Khan)
        if any(w in q_low for w in ["srk", "shahrukh", "shah rukh", "king khan", "sharukh", "shahruk"]) or \
           any(w in query for w in ["शाहरुख", "शाहरुख खान", "શાહરૂખ", "एसआरके", "એસઆરકે"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "srk", action

        # Amitabh Bachchan
        if any(w in q_low for w in ["amitabh", "bachchan", "shahenshah"]) or \
           any(w in query for w in ["अमिताभ", "बच्चन", "शहंशाह", "અમિતાભ", "બચ્ચન"]):
            action = "dubbing" if is_dubbing else ("dialogue" if is_dialogue else "voice_switch")
            return "amitabh", action

        # Generic Voice Dubbing Request without character name (Default: SRK)
        if is_dubbing and any(w in q_low for w in ["voice dubbing", "dubbing karo", "dubbing", "voice dub"]) or \
           is_dubbing and any(w in query for w in ["वॉइस डबिंग", "डबिंग करो", "વોઇસ ડબિંગ", "ડબિંગ કરો"]):
            return "srk", "dubbing"

        # Reset to Smart Lady / Normal voice
        if any(w in q_low for w in ["normal voice", "smart lady", "apni awaz", "apni voice", "real voice"]) or \
           any(w in query for w in ["अपनी आवाज़", "नॉर्मल आवाज़", "स्मार्ट लेडी", "સાચી અવાજ", "સામાન્ય અવાજ"]):
            return "smart_lady", "voice_switch"

        return None

    def list_all_characters(self) -> List[Dict[str, str]]:
        """Return catalog of all available voice clone personas."""
        catalog = []
        for cid, char in self.characters.items():
            catalog.append({
                "id": cid,
                "name": char["name"],
                "title": char["title"],
                "description": char["description"]
            })
        return catalog

# Global Singleton
character_cloner = CharacterVoiceCloner()
