"""
Doremi AI - macOS Voice Assistant Main Entrypoint
Modes:
- 'companion': Animated Full-Body Dorami Companion (Desktop Pet / Shimeji) [DEFAULT]
- 'trackball': Dorami Floating Trackball Orb
- 'widget': Full Dashboard Control Panel
- 'voice': Terminal Microphone Loop
- 'text': Terminal Keyboard Loop
"""

import os
import sys
# Silence macOS Tk deprecation warning before any GUI libraries are imported
os.environ["TK_SILENCE_DEPRECATION"] = "1"

import argparse
import signal
import config
from src.greeter import greet_user
from src.listener import listener
from src.brain import brain
from src.speaker import speaker

def signal_handler(sig, frame):
    print(f"\n👋 {config.ASSISTANT_NAME} shutting down safely.")
    sys.exit(0)

def main():
    signal.signal(signal.SIGINT, signal_handler)

    parser = argparse.ArgumentParser(description=f"{config.ASSISTANT_NAME} macOS Personal Voice Assistant")
    parser.add_argument(
        "--mode",
        choices=["flutter", "server", "voice", "text"],
        default="flutter",
        help="Input mode: 'flutter' (Modern Flutter + Swift Desktop UI, DEFAULT), 'server' (Python AI Backend), 'voice', or 'text'"
    )
    parser.add_argument(
        "--lang",
        choices=["hi", "gu", "en"],
        default="hi",
        help="Language: 'hi' (Hindi/Hinglish, default), 'gu' (Gujarati), 'en' (English)"
    )
    parser.add_argument(
        "--no-greet",
        action="store_true",
        help="Skip startup voice greeting"
    )
    parser.add_argument(
        "--greet-only",
        action="store_true",
        help="Only run the startup greeting and exit"
    )
    args = parser.parse_args()

    # 0. Automatically discover all macOS applications on startup
    try:
        from src.app_indexer import app_indexer
        app_indexer.scan_and_index()
    except Exception as e:
        print(f"⚠️ App discovery notice: {e}")

    # 1. Boot Greeting (if running standalone in CLI mode)
    if not args.no_greet and args.mode not in ["flutter", "server"]:
        greet_user(lang=args.lang)

    if args.greet_only:
        greet_user(lang=args.lang)
        print("✅ Startup greeting completed. Exiting.")
        return

    # 2. Launch Selected Mode
    if args.mode == "server":
        print(f"\n🚀 Launching Doremi AI Python Backend Service (WebSocket & REST API)...")
        from src.backend_server import run_backend_server
        run_backend_server()
        return

    if args.mode == "flutter":
        print(f"\n✨ Launching Doremi Flutter macOS + Swift Native Studio...")
        import subprocess
        subprocess.run(["bash", "run_flutter.sh"])
        return

    print("\n" + "=" * 60)
    print(f"🎙️ {config.ASSISTANT_NAME} is active in [{args.mode.upper()}] mode! Language: [{args.lang.upper()}]")
    print("💡 Try saying: 'Open Chrome', 'Check battery', 'Set volume to 60', 'Help', or 'Exit'")
    print("=" * 60 + "\n")

    # Terminal Loop for voice or text
    while True:
        try:
            command = listener.get_input(mode=args.mode, language=args.lang)
            if not command:
                continue

            response, should_exit, anim = brain.process_command(command, lang=args.lang)
            if should_exit:
                break

        except KeyboardInterrupt:
            print("\n👋 Exiting Doremi AI...")
            break
        except Exception as e:
            print(f"⚠️ Unexpected error: {e}")

if __name__ == "__main__":
    main()
