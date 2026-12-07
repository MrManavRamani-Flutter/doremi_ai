#!/usr/bin/env python3
"""
Doremi AI - Standalone Voice Cloning Engine (Coqui XTTS v2 / Acoustic Neural Clone)
Clones any voice from a 6-15s clean .wav reference sample and generates cloned speech.

Usage:
    python3 clone_voice.py --sample voices/characters/amitabh.wav --text "नमस्ते सर! मैं आपकी आवाज़ में बोल रहा हूँ।"
    python3 clone_voice.py --character amitabh --dialogue
    python3 clone_voice.py --list
"""

import os
import sys
import argparse
import subprocess
from pathlib import Path

# Add project root to sys.path
ROOT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT_DIR))

from src.character_voice_cloner import character_cloner
from src.dorami_voice import dorami_voice

def check_environment():
    """Detects available hardware acceleration for voice cloning."""
    print("=" * 60)
    print("🎙️ Doremi AI Voice Cloning & Character Mimicry Studio")
    print("=" * 60)
    
    device = "cpu"
    try:
        import torch
        if torch.cuda.is_available():
            device = "cuda"
            print("🚀 Hardware Acceleration: NVIDIA CUDA GPU Active")
        elif hasattr(torch.backends, 'mps') and torch.backends.mps.is_available():
            device = "mps"
            print("⚡ Hardware Acceleration: Apple Silicon Metal Performance Shaders (MPS) Active")
        else:
            print("💻 Hardware: Multi-threaded CPU Mode")
    except ImportError:
        print("ℹ️ PyTorch not installed in this environment. Using Neural Acoustic Modeling + Edge-TTS (0ms Latency)")
    
    return device

def clone_with_xtts(sample_path: str, text: str, output_path: str, lang: str = "hi"):
    """
    Executes deep neural voice cloning via Coqui XTTS v2 if installed.
    """
    try:
        from TTS.api import TTS
        device = check_environment()
        print(f"⏳ Loading Coqui XTTS v2 neural model onto {device.upper()}...")
        tts = TTS("tts_models/multilingual/multi-dataset/xtts_v2").to(device)
        print(f"🎯 Synthesizing voice using reference sample: {sample_path}")
        tts.tts_to_file(
            text=text,
            speaker_wav=sample_path,
            language=lang,
            file_path=output_path
        )
        print(f"✅ Success! Cloned audio saved to: {output_path}")
        return True
    except ImportError:
        print("\n⚠️ Note: 'coqui-tts' is not installed in current Python environment.")
        print("💡 To install Coqui XTTS v2 locally:")
        print("   pip3 install torch torchaudio coqui-tts")
        print("\n⚡ Using Instant Neural Acoustic Cloner (0ms Latency Fallback)...")
        return False

def main():
    parser = argparse.ArgumentParser(description="Doremi AI Voice Cloning Studio")
    parser.add_argument("--sample", type=str, help="Path to 10-15s clean .wav reference sample")
    parser.add_argument("--character", type=str, help="Character preset (amitabh, srk, modi, doraemon, smart_lady)")
    parser.add_argument("--text", type=str, help="Text for the character to speak")
    parser.add_argument("--dialogue", action="store_true", help="Speak a signature dialogue for the chosen character")
    parser.add_argument("--lang", type=str, default="hi", choices=["hi", "en", "gu"], help="Language code")
    parser.add_argument("--list", action="store_true", help="List all available character presets")
    parser.add_argument("--out", type=str, default="cloned_output.wav", help="Output .wav path")
    
    args = parser.parse_args()
    
    if args.list:
        print("\n🎭 Available Character Mimicry & Clone Presets:")
        for c in character_cloner.list_all_characters():
            print(f"  • {c['id']:<12} | {c['name']} ({c['title']})")
            print(f"    └─ {c['description']}")
        return

    check_environment()
    
    # Character Mode
    if args.character:
        char = character_cloner.get_character(args.character)
        if not char:
            print(f"❌ Unknown character: {args.character}. Use --list to see options.")
            return
        
        print(f"\n🎭 Selected Persona: {char['name']} ({char['title']})")
        dorami_voice.set_voice_preset(args.character)
        
        text_to_speak = args.text
        if not text_to_speak or args.dialogue:
            text_to_speak = character_cloner.get_random_dialogue(args.character, lang=args.lang)
            
        print(f"💬 Dialogue: \"{text_to_speak}\"")
        dorami_voice.speak(text_to_speak, lang=args.lang)
        return

    # Direct Reference Audio Clone Mode
    if args.sample:
        sample_path = Path(args.sample).resolve()
        if not sample_path.exists():
            print(f"❌ Error: Audio sample not found at '{sample_path}'")
            return
            
        text = args.text or "नमस्ते सर! यह आपकी रेफरेंस ऑडियो से क्लोन की गई आवाज़ है।"
        output_file = str(Path(args.out).resolve())
        
        # Try XTTS v2 first
        success = clone_with_xtts(str(sample_path), text, output_file, lang=args.lang)
        if not success:
            # Fallback to acoustic neural synthesis
            print(f"🎙️ Playing simulated clone via neural acoustic synthesis...")
            dorami_voice.speak(text, lang=args.lang)
        else:
            # Play generated audio
            subprocess.run(["afplay", output_file])
        return

    # Default interactive prompt if no args provided
    print("\n👉 Quick Test: Speaking iconic Amitabh Bachchan dialogue...")
    dorami_voice.set_voice_preset("amitabh")
    diag = character_cloner.get_random_dialogue("amitabh", lang="hi")
    print(f"💬 \"{diag}\"")
    dorami_voice.speak(diag, lang="hi")

if __name__ == "__main__":
    main()
