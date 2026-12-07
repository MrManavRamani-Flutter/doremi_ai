"""
Doremi AI - Asynchronous Python AI Backend Service
Provides high-performance WebSocket & REST API gateway for Flutter & Swift macOS client.
"""

import os
import sys
import json
import asyncio
import threading
import time
from typing import Set, Dict, Any, Optional
from aiohttp import web
import psutil

# Ensure project root is in sys.path
PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

import config
from src.brain import brain
from src.speaker import speaker
from src.listener import listener
from src.macos_controller import controller as macos_ctrl
from src.diagnostics import SelfDiagnosticEngine

HOST = "127.0.0.1"
PORT = 8765

class DoremiBackendServer:
    def __init__(self):
        self.app = web.Application()
        self.active_websockets: Set[web.WebSocketResponse] = set()
        self.diagnostics = SelfDiagnosticEngine()
        self.current_state = "idle"  # idle, listening, thinking, speaking
        self.active_voice = speaker.get_active_preset() or "smart_lady"
        self.active_lang = brain.active_language or "hi"
        self._is_listening = False
        self.auto_listen_enabled = False
        self._is_processing_turn = False
        self._loop: Optional[asyncio.AbstractEventLoop] = None

        # Setup audio engine state callbacks
        self._setup_engine_callbacks()

        # Setup Routes
        self._setup_routes()

    def _setup_engine_callbacks(self):
        """Binds speaker and listener callbacks to broadcast to Flutter client."""
        def on_speech_start():
            self.current_state = "speaking"
            self.broadcast_event_threadsafe({
                "event": "state_change",
                "state": "speaking",
                "message": "बोल रही हूँ... (Speaking)"
            })

        def on_speech_stop():
            self.current_state = "idle"
            self.broadcast_event_threadsafe({
                "event": "state_change",
                "state": "idle",
                "message": "तैयार हूँ Sir (Ready)"
            })

        def on_listener_status(status: str, message: str):
            if status == "listening":
                self.current_state = "listening"
            elif status == "processing":
                self.current_state = "thinking"
            elif status == "ready":
                self.current_state = "idle"

            self.broadcast_event_threadsafe({
                "event": "state_change",
                "state": self.current_state,
                "message": message
            })

        speaker.on_speech_start = on_speech_start
        speaker.on_speech_stop = on_speech_stop
        listener.on_status_change = on_listener_status

    def _setup_routes(self):
        # WebSocket Endpoint
        self.app.router.add_get("/ws", self.handle_websocket)

        # REST API Endpoints
        self.app.router.add_get("/api/status", self.handle_status)
        self.app.router.add_post("/api/chat", self.handle_chat)
        self.app.router.add_post("/api/voice/preset", self.handle_voice_preset)
        self.app.router.add_post("/api/language", self.handle_language)
        self.app.router.add_post("/api/action", self.handle_action)
        self.app.router.add_post("/api/app_quit", self.handle_app_quit)
        self.app.router.add_get("/api/app_quit", self.handle_app_quit)

        # CORS options preflight
        self.app.router.add_route("OPTIONS", "/{tail:.*}", self.handle_cors_options)

    # -------------------------------------------------------------
    # CORS Helpers
    # -------------------------------------------------------------
    def _add_cors_headers(self, response: web.Response) -> web.Response:
        response.headers["Access-Control-Allow-Origin"] = "*"
        response.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
        response.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
        return response

    async def handle_cors_options(self, request: web.Request) -> web.Response:
        resp = web.Response(status=204)
        return self._add_cors_headers(resp)

    # -------------------------------------------------------------
    # Broadcast Helpers
    # -------------------------------------------------------------
    def broadcast_event_threadsafe(self, payload: Dict[str, Any]):
        """Safely dispatches async broadcast from synchronous callback threads."""
        if self._loop and self._loop.is_running():
            asyncio.run_coroutine_threadsafe(self.broadcast(payload), self._loop)

    async def broadcast(self, payload: Dict[str, Any]):
        """Sends JSON payload to all connected Flutter/Swift clients."""
        if not self.active_websockets:
            return

        message = json.dumps(payload)
        stale = set()
        for ws in self.active_websockets:
            try:
                await ws.send_str(message)
            except Exception:
                stale.add(ws)

        for dead_ws in stale:
            self.active_websockets.discard(dead_ws)

    # -------------------------------------------------------------
    # WebSocket Connection Handler
    # -------------------------------------------------------------
    async def handle_websocket(self, request: web.Request) -> web.WebSocketResponse:
        ws = web.WebSocketResponse(heartbeat=15.0)
        await ws.prepare(request)

        self.active_websockets.add(ws)
        client_ip = request.remote or "localhost"
        print(f"🔌 [WebSocket] Flutter client connected from {client_ip}")

        # Send initial handshake state & stats
        initial_stats = self._get_system_stats()
        await ws.send_str(json.dumps({
            "event": "system_stats",
            "data": initial_stats
        }))
        await ws.send_str(json.dumps({
            "event": "state_change",
            "state": self.current_state,
            "message": f"नमस्ते Sir! {config.ASSISTANT_NAME} कनेक्ट हो गई है।"
        }))

        try:
            async for msg in ws:
                if msg.type == web.WSMsgType.TEXT:
                    try:
                        data = json.loads(msg.data)
                        await self._process_client_action(data, ws)
                    except json.JSONDecodeError:
                        await ws.send_str(json.dumps({"event": "error", "message": "Invalid JSON format"}))
                    except Exception as e:
                        print(f"⚠️ [WebSocket] Error processing action: {e}")
                        await ws.send_str(json.dumps({"event": "error", "message": str(e)}))
        finally:
            self.active_websockets.discard(ws)
            print("🔌 [WebSocket] Client disconnected")
            if not self.active_websockets:
                print("🛑 [WebSocket] All Flutter UI clients disconnected - Stopping all voice playback immediately!")
                speaker.stop()

        return ws

    async def handle_app_quit(self, request: web.Request) -> web.Response:
        print("🛑 [App Quit] API request received - Stopping voice playback immediately!")
        speaker.stop()
        return self._add_cors_headers(web.json_response({"status": "stopped"}))

    async def _process_client_action(self, data: Dict[str, Any], ws: web.WebSocketResponse):
        action = data.get("action", "")

        if action == "app_quit":
            print("🛑 [App Quit] Action received - Stopping voice playback immediately!")
            speaker.stop()
            return

        elif action == "send_message":
            text = data.get("text", "").strip()
            if not text:
                return
            await self._handle_text_query(text)

        elif action == "toggle_mic":
            await self._toggle_voice_listener()

        elif action == "set_voice":
            preset = data.get("voice", "doremi_anime")
            speaker.set_voice_preset(preset)
            self.active_voice = preset
            voice_label = "Doremi Anime (426Hz)" if "doremi" in preset else "Doraemon (268Hz)"
            await self.broadcast({
                "event": "voice_changed",
                "voice": preset,
                "label": voice_label,
                "message": f"आवाज़ बदली गई: {voice_label}"
            })
            await self.broadcast({
                "event": "system_stats",
                "data": self._get_system_stats()
            })

        elif action == "set_language":
            lang = data.get("lang", "hi")
            brain.active_language = lang
            self.active_lang = lang
            lang_names = {"hi": "हिंदी (Hindi)", "gu": "ગુજરાતી (Gujarati)", "en": "English"}
            await self.broadcast({
                "event": "language_changed",
                "lang": lang,
                "label": lang_names.get(lang, lang),
                "message": f"भाषा बदली गई: {lang_names.get(lang, lang)}"
            })
            await self.broadcast({
                "event": "system_stats",
                "data": self._get_system_stats()
            })

        elif action == "screen_analyze":
            await self._handle_screen_analysis()

        elif action == "gadget_action":
            # Play gadget sound and produce gadget dialogue
            await self.broadcast({
                "event": "animation_trigger",
                "animation": "gadget"
            })
            await self._handle_text_query("एनीवेयर डोर गैजेट निकालो")

        elif action == "clap_action":
            await self.broadcast({
                "event": "animation_trigger",
                "animation": "clap"
            })
            speaker.speak("शाबाश Sir! बहुत बढ़िया!", lang=self.active_lang, block=False)

        elif action == "clear_chat":
            if hasattr(brain, "conversation_memory") and isinstance(brain.conversation_memory, list):
                brain.conversation_memory.clear()
            await self.broadcast({
                "event": "chat_cleared",
                "message": "चैट मेमोरी साफ कर दी गई है।"
            })

        elif action == "system_action":
            cmd = data.get("command", "")
            if cmd == "vol_up":
                macos_ctrl.set_volume(min(100, macos_ctrl.get_volume() + 10))
            elif cmd == "vol_down":
                macos_ctrl.set_volume(max(0, macos_ctrl.get_volume() - 10))
            elif cmd == "mute":
                macos_ctrl.mute_volume()
            elif cmd == "finder":
                macos_ctrl.open_app("Finder")
            elif cmd == "chrome":
                macos_ctrl.open_app("Google Chrome")

    async def _handle_text_query(self, query: str):
        # 0. Reject invalid queries, static character runs (e.g. 'पुsssssss...ष्')
        from src.listener import is_valid_speech_query
        if not is_valid_speech_query(query):
            print(f"🛡️ [Server Shield] Ignored hallucinated mic input: {query[:30]}...")
            self.current_state = "idle"
            await self.broadcast({
                "event": "state_change",
                "state": "idle",
                "message": "तैयार हूँ Sir"
            })
            return

        # 1. Broadcast user message
        await self.broadcast({
            "event": "message",
            "role": "user",
            "text": query,
            "timestamp": time.time()
        })

        # 2. Broadcast thinking state
        self.current_state = "thinking"
        await self.broadcast({
            "event": "state_change",
            "state": "thinking",
            "message": "सोच रही हूँ... (Processing with Gemini AI)"
        })

        # Check for window mode voice triggers (Deskboard Studio vs Desktop Pet)
        q_low = query.strip().lower()
        if any(w in q_low for w in ["open deskboard", "show deskboard", "open studio", "show dashboard", "डेस्कबोर्ड दिखाओ", "स्टूडियो खोलो", "ડેશબોર્ડ બતાવો", "ડેસ્કબોર્ડ ખોલો"]):
            await self.broadcast({
                "event": "window_mode",
                "mode": "studio"
            })
        elif any(w in q_low for w in ["pop out", "desktop pet", "bahar aao", "बाहर आओ", "डेस्कटॉप पर आओ", "પાલતુ બનો", "બહાર આવો"]):
            await self.broadcast({
                "event": "window_mode",
                "mode": "pet"
            })

        # 3. Execute brain reasoning in background thread
        def _execute():
            return brain.process_command(query, lang=self.active_lang)

        response_text, should_exit, anim = await asyncio.to_thread(_execute)

        # Sync active_voice if preset changed inside brain (e.g., SRK dubbing / celebrity voice clone)
        current_preset = speaker.get_active_preset()
        if current_preset != self.active_voice:
            self.active_voice = current_preset
            await self.broadcast({
                "event": "voice_changed",
                "voice": current_preset,
                "label": current_preset.upper(),
                "message": f"वॉइस बदली गई: {current_preset}"
            })
            await self.broadcast({
                "event": "system_stats",
                "data": self._get_system_stats()
            })

        # 4. Broadcast assistant response
        await self.broadcast({
            "event": "message",
            "role": "assistant",
            "text": response_text,
            "animation": anim,
            "timestamp": time.time()
        })

        # 5. Reset to idle after speech completes
        self.current_state = "idle"
        await self.broadcast({
            "event": "state_change",
            "state": "idle",
            "message": "तैयार हूँ Sir (Ready)"
        })

    async def _toggle_voice_listener(self):
        if self._is_listening:
            self._is_listening = False
            self.current_state = "idle"
            await self.broadcast({
                "event": "state_change",
                "state": "idle",
                "message": "माइक बंद किया गया (Mic Off)"
            })
            return

        self._is_listening = True
        self.current_state = "listening"
        await self.broadcast({
            "event": "state_change",
            "state": "listening",
            "message": "🎙️ सुन रही हूँ... बोलिए Sir!"
        })

        # Run listener in background thread
        def _listen_worker():
            try:
                text = listener.get_input(mode="voice", language=self.active_lang)
                return text
            except Exception as e:
                print(f"⚠️ Listener error: {e}")
                return ""
            finally:
                self._is_listening = False

        recognized_text = await asyncio.to_thread(_listen_worker)
        if recognized_text and recognized_text.strip():
            await self._handle_text_query(recognized_text)
        else:
            self.current_state = "idle"
            await self.broadcast({
                "event": "state_change",
                "state": "idle",
                "message": "आवाज़ नहीं सुनाई दी Sir"
            })

    def _start_continuous_voice_loop(self):
        """Autonomous real-time voice loop that continuously listens and responds."""
        def _loop():
            time.sleep(2.5)
            while True:
                if not self.auto_listen_enabled or speaker.is_speaking or self._is_processing_turn or not self.active_websockets:
                    time.sleep(0.3)
                    continue

                try:
                    text = listener.listen_voice(
                        language=self.active_lang,
                        timeout=5.0,
                        phrase_time_limit=12,
                        verbose=False
                    )
                    if text and text.strip() and not speaker.is_speaking and not self._is_processing_turn:
                        self._is_processing_turn = True
                        if self._loop and self._loop.is_running():
                            asyncio.run_coroutine_threadsafe(self._handle_voice_turn(text.strip()), self._loop)
                except Exception:
                    time.sleep(0.4)

        threading.Thread(target=_loop, daemon=True).start()

    async def _handle_voice_turn(self, spoken_text: str):
        try:
            await self._handle_text_query(spoken_text)
        finally:
            self._is_processing_turn = False

    async def _handle_screen_analysis(self):
        self.current_state = "thinking"
        await self.broadcast({
            "event": "state_change",
            "state": "thinking",
            "message": "🖥️ स्क्रीन का विश्लेषण किया जा रहा है..."
        })

        def _analyze_worker():
            try:
                # Capture screen and pass to multimodal brain
                return brain.process_command("स्क्रीन पर क्या दिख रहा है बताओ", lang=self.active_lang)
            except Exception as e:
                return f"स्क्रीन विश्लेषण में त्रुटि: {e}", False, "idle"

        resp, _, anim = await asyncio.to_thread(_analyze_worker)
        await self.broadcast({
            "event": "message",
            "role": "assistant",
            "text": resp,
            "animation": anim,
            "timestamp": time.time()
        })
        self.current_state = "idle"
        await self.broadcast({
            "event": "state_change",
            "state": "idle",
            "message": "तैयार हूँ Sir"
        })

    # -------------------------------------------------------------
    # REST API Handlers
    # -------------------------------------------------------------
    async def handle_status(self, request: web.Request) -> web.Response:
        data = self._get_system_stats()
        return self._add_cors_headers(web.json_response(data))

    async def handle_chat(self, request: web.Request) -> web.Response:
        try:
            body = await request.json()
            query = body.get("text", "").strip()
            lang = body.get("lang", self.active_lang)
            if not query:
                return self._add_cors_headers(web.json_response({"error": "text is required"}, status=400))

            resp, should_exit, anim = await asyncio.to_thread(brain.process_command, query, lang)
            return self._add_cors_headers(web.json_response({
                "reply": resp,
                "animation": anim,
                "should_exit": should_exit
            }))
        except Exception as e:
            return self._add_cors_headers(web.json_response({"error": str(e)}, status=500))

    async def handle_voice_preset(self, request: web.Request) -> web.Response:
        try:
            body = await request.json()
            preset = body.get("preset", "doremi_anime")
            speaker.set_voice_preset(preset)
            self.active_voice = preset
            return self._add_cors_headers(web.json_response({"success": True, "active_voice": preset}))
        except Exception as e:
            return self._add_cors_headers(web.json_response({"error": str(e)}, status=500))

    async def handle_language(self, request: web.Request) -> web.Response:
        try:
            body = await request.json()
            lang = body.get("language", "hi")
            brain.active_language = lang
            self.active_lang = lang
            return self._add_cors_headers(web.json_response({"success": True, "active_language": lang}))
        except Exception as e:
            return self._add_cors_headers(web.json_response({"error": str(e)}, status=500))

    async def handle_action(self, request: web.Request) -> web.Response:
        try:
            body = await request.json()
            action = body.get("action", "")
            if action == "analyze_screen":
                asyncio.create_task(self._handle_screen_analysis())
                return self._add_cors_headers(web.json_response({"status": "processing"}))
            return self._add_cors_headers(web.json_response({"status": "unknown_action"}))
        except Exception as e:
            return self._add_cors_headers(web.json_response({"error": str(e)}, status=500))

    # -------------------------------------------------------------
    # System Stats & Background Monitor
    # -------------------------------------------------------------
    def _get_system_stats(self) -> Dict[str, Any]:
        try:
            battery = psutil.sensors_battery()
            battery_pct = battery.percent if battery else 100
            is_charging = battery.power_plugged if battery else True
        except Exception:
            battery_pct = 100
            is_charging = True

        return {
            "name": config.ASSISTANT_NAME,
            "version": config.APP_VERSION,
            "state": self.current_state,
            "active_voice": speaker.get_active_preset() or self.active_voice,
            "active_language": brain.active_language or self.active_lang,
            "cpu_percent": round(psutil.cpu_percent(), 1),
            "ram_percent": round(psutil.virtual_memory().percent, 1),
            "battery_percent": int(battery_pct),
            "is_charging": is_charging,
            "has_internet": self.diagnostics.check_internet(),
            "has_llm_key": self.diagnostics.check_llm_api_key(),
            "active_clients": len(self.active_websockets)
        }

    async def _system_stats_heartbeat(self):
        """Periodically pushes fresh hardware stats to all Flutter clients."""
        while True:
            await asyncio.sleep(2.5)
            if self.active_websockets:
                try:
                    stats = self._get_system_stats()
                    await self.broadcast({
                        "event": "system_stats",
                        "data": stats
                    })
                except Exception as e:
                    print(f"⚠️ Error in stats heartbeat: {e}")

    # -------------------------------------------------------------
    # Server Lifecycle
    # -------------------------------------------------------------
    async def start(self):
        self._loop = asyncio.get_running_loop()

        # 0. Auto-discover all installed macOS applications on startup
        try:
            from src.app_indexer import app_indexer
            app_count = await asyncio.to_thread(app_indexer.scan_and_index)
            print(f"📱 [App Discovery] Indexed {app_count} macOS applications on startup.")
        except Exception as e:
            from src.issue_tracker import issue_tracker
            issue_tracker.record_issue("AppIndexingError", str(e), exc=e)

        # Start background heartbeat
        asyncio.create_task(self._system_stats_heartbeat())
        # Start autonomous continuous voice loop for live microphone conversation
        self._start_continuous_voice_loop()

        runner = web.AppRunner(self.app)
        await runner.setup()
        site = web.TCPSite(runner, HOST, PORT)
        await site.start()
        print(f"🚀 [Doremi Backend] Python AI Server running on http://{HOST}:{PORT}")
        print(f"📡 [Doremi Backend] WebSocket ready at ws://{HOST}:{PORT}/ws")

        # Keep server running
        while True:
            await asyncio.sleep(3600)

def run_backend_server():
    """Entry point for standalone or background server process."""
    server = DoremiBackendServer()
    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)
    try:
        loop.run_until_complete(server.start())
    except KeyboardInterrupt:
        print("\n👋 Doremi Backend Server stopped.")
    finally:
        loop.close()

if __name__ == "__main__":
    run_backend_server()
