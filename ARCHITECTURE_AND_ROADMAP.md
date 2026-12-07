# 🎙️ macOS AI Voice Assistant (Siri-like Personal Assistant)
> **Codename:** Doremi AI  
> **Platform:** macOS (Apple Silicon / Intel)  
> **Target:** System Management, Voice Commands, Intelligent Guidance & Auto-start on Boot

---

## 1. Programming Language Selection & Analysis

Aapne pucha ki **Python, Flutter, Java, C, C++** me se konsi language best rahegi:

| Language | AI & Voice Ecosystem | macOS System Control | Dev Speed & Flexibility | Verdict |
| :--- | :--- | :--- | :--- | :--- |
| **Python** 🏆 | ⭐⭐⭐⭐⭐ (Whisper, Gemini, Ollama, Edge-TTS) | ⭐⭐⭐⭐⭐ (`osascript`, AppleScript, PyObjC, `open -a`, `killall`) | ⭐⭐⭐⭐⭐ (Fastest, modular, huge community) | **RECOMMENDED (#1 Choice)** |
| **Swift** | ⭐⭐⭐ (Native Speech API, limited LLM libs) | ⭐⭐⭐⭐⭐ (100% Native macOS API) | ⭐⭐⭐ (Strict, complex for fast prototyping) | Best for Pure Native UI later |
| **Flutter** | ⭐⭐ (Requires native bridge for AI/voice) | ⭐⭐ (Needs custom Swift/Objective-C channels) | ⭐⭐⭐ (Great for UI, poor for deep OS hooks) | UI ke liye theek hai, system control ke liye complex |
| **Java** | ⭐⭐ (Heavy, memory hungry) | ⭐⭐ (OS commands cumbersome) | ⭐⭐ (Slow development) | Not Recommended |
| **C / C++** | ⭐⭐⭐ (Fast inference with llama.cpp) | ⭐⭐⭐ (Low level C APIs) | ⭐ (High development overhead for scripting) | Overkill for desktop scripting |

### 🎯 Final Decision: **Python**
* **Reason 1 (AI & Voice)**: Speech-to-Text (Whisper), AI Reasoning (Gemini/OpenAI/Ollama), aur Text-to-Speech (Edge-TTS / macOS `say`) Python me best supported hain.
* **Reason 2 (macOS Control)**: macOS ke kisi bhi app ko open karne (`open -a "Google Chrome"`), close karne (`killall "Google Chrome"` ya AppleScript `quit app`), brightness, volume, window control Python se 1-line script me ho jata hai.
* **Reason 3 (Lightweight Daemon)**: Background service ya menu-bar icon ke roop me smoothly run ho sakta hai bina heavy battery drain ke.

---

## 2. System Architecture

```mermaid
graph TD
    Boot[Mac Starts / User Logs In] --> LaunchAgent[macOS LaunchAgent plist]
    LaunchAgent --> AssistantDaemon[Doremi AI Engine (Python)]
    
    AssistantDaemon --> Greet[Greeting Module: Voice & TTS 'Welcome Manav!']
    AssistantDaemon --> Listener[Voice Listener / Wake Word / STT]
    
    Listener --> SpeechInput[User Speaks Command]
    SpeechInput --> Brain[AI Decision & Intent Engine]
    
    Brain -->|Direct System Command| SystemExec[macOS System Controller]
    Brain -->|General Question / Query| LLM[LLM Brain (Gemini / Local AI)]
    
    SystemExec -->|Open/Close App, Volume, Brightness| OSAction[macOS Apps & Settings]
    LLM --> TTS[Voice Response Engine (TTS)]
    SystemExec --> TTS
    TTS --> Speaker[Mac Audio Output]
```

---

## 3. Core Modules Breakdown

### Module 1: Auto-Start & Greeting (On Boot / Login)
- **macOS LaunchAgent**: Ek `.plist` file `~/Library/LaunchAgents/com.doremi.assistant.plist` me configure ki jayegi.
- **Boot Workflow**:
  1. Mac on hoga aur aap login karoge.
  2. LaunchAgent automatically background me AI engine ko start karega.
  3. System time check karke dynamic greeting play karega:
     - Morning: *"Good morning! All systems initialized. How can I help you today?"*
     - Afternoon/Evening: *"Good evening! Doremi AI is ready."*
  4. Background listening mode activate ho jayega.

### Module 2: Voice Input & Speech-to-Text (STT)
- **Wake Word Detection**: Background me lightweight listen karega (e.g., *"Hey Doremi"* ya key shortcut / push-to-talk).
- **Speech Recognition Engine**:
  - Offline / Fast: `faster-whisper` ya Apple Native Speech Recognition.
  - Quick commands: `speech_recognition` module.

### Module 3: macOS Controller (Apps & System Management)
Aapke demand ke hisab se macOS pe fully control:
- **App Management**:
  - Open Apps: `open -a "Slack"`, `open -a "Visual Studio Code"`, `open -a "Safari"`.
  - Close / Quit Apps: `osascript -e 'quit app "Safari"'` (graceful exit) ya `killall "App"`.
  - List running apps.
- **System Settings**:
  - Volume control (mute, unmute, set volume level).
  - Screen brightness adjustment.
  - Battery percentage check & report.
  - Wi-Fi status check.
  - Sleep Mac, lock screen, empty trash.
- **Productivity & Web**:
  - Search on Google / YouTube.
  - Take screenshot.
  - Open specific websites or projects.

### Module 4: The Brain (AI Intent Engine & Guide)
- Fast Rule-Based Regex: Simple commands jaise "Open Chrome", "Close Slack", "Mute volume" instantly execute honge (0.1 second latency).
- LLM / Conversational Engine: Jab aap koi complex sawal ya guidance mangenge ("Explain this code", "Summarize today's plan", "Help me organize my files"), toh AI smart guide ban kar detailed and friendly jawab dega.

### Module 5: Text-to-Speech (TTS Voice Output)
- **macOS Native `say`**: Zero latency, completely offline, battery-friendly.
- **Neural TTS (Edge-TTS / Kokoro)**: Human-like, natural voice (English + Hindi/Hinglish accent support).

---

## 4. Implementation Roadmap

### Phase 1: Foundation & macOS Controller (Immediate)
- [x] Architecture Blueprint & Tech Stack Finalization.
- [ ] Python Environment setup with essential dependencies (`SpeechRecognition`, `pyobjc`, `psutil`, etc.).
- [ ] Core macOS Controller (`macos_controller.py`) — app launch, app quit, system sound, battery status.
- [ ] TTS Voice module (`speaker.py`) using macOS native voice engine.

### Phase 2: Speech Recognition & AI Brain
- [ ] Microphone listener & STT pipeline (`listener.py`).
- [ ] Command router & Intent parser (`brain.py`).
- [ ] Interactive conversational mode.

### Phase 3: Auto-Start on System Boot & Startup Greeting
- [ ] Startup greet script (`greeting.py`) with dynamic time-based greetings and system health check.
- [ ] LaunchAgent `.plist` creation and registration into macOS `launchctl`.
- [ ] End-to-end testing on macOS desktop.

---

## 5. Security & Permissions (macOS Specifics)
macOS me background audio aur app automation ke liye 3 permissions chahiye hoti hain:
1. **Microphone Access**: Python/Terminal ko Terminal Settings me mic access dena.
2. **Accessibility Access**: System events aur windows manage karne ke liye.
3. **Automation (Apple Events)**: Apps ko open/close aur control karne ke liye.
In sabke configuration steps code ke sath automated provide kiye jayenge.
