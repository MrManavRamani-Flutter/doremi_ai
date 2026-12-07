"""
Multilingual Speech Engine for Doremi AI
Routes all speech through the custom Dorami Anime Neural Voice Engine.
"""

from src.dorami_voice import dorami_voice

class Speaker:
    def __init__(self):
        pass

    @property
    def is_speaking(self) -> bool:
        return dorami_voice.is_speaking

    @is_speaking.setter
    def is_speaking(self, val: bool):
        dorami_voice.is_speaking = val

    @property
    def on_speech_start(self):
        return dorami_voice.on_speech_start

    @on_speech_start.setter
    def on_speech_start(self, callback):
        dorami_voice.on_speech_start = callback

    @property
    def on_speech_stop(self):
        return dorami_voice.on_speech_stop

    @on_speech_stop.setter
    def on_speech_stop(self, callback):
        dorami_voice.on_speech_stop = callback

    def speak(self, text: str, lang: str = "hi", block: bool = True, emotion: str = None):
        """Speak using Dorami's custom anime neural voice model with dynamic emotion prosody."""
        dorami_voice.speak(text=text, lang=lang, block=block, emotion=emotion)

    def stop(self):
        """Interrupt current speech."""
        dorami_voice.stop()

    def set_voice_preset(self, preset_key: str) -> bool:
        """Switch active character voice preset."""
        return dorami_voice.set_voice_preset(preset_key)

    def get_active_preset(self) -> str:
        """Get key of current voice preset."""
        return dorami_voice.get_active_preset()

    def get_all_presets(self) -> list:
        """Get all available character voice presets."""
        return dorami_voice.get_all_presets()

    def set_custom_tuning(self, pitch: str = "+38Hz", rate: str = "+14%", lang: str = "hi"):
        """Customize pitch and tempo."""
        dorami_voice.set_custom_tuning(pitch=pitch, rate=rate, lang=lang)

# Global singleton
speaker = Speaker()
