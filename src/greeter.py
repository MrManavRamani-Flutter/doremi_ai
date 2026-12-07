"""
Multilingual macOS Boot & Login Greeting Module
Supports English, Hindi, and Gujarati greeting output.
"""

from datetime import datetime
import config
from src.macos_controller import controller
from src.speaker import speaker

def get_time_based_salutation(lang: str = "en") -> str:
    """Returns time-aware salutation in selected language."""
    hour = datetime.now().hour
    if 5 <= hour < 12:
        period = "morning"
    elif 12 <= hour < 17:
        period = "afternoon"
    else:
        period = "evening"

    if lang == "gu":
        if period == "morning":
            return "શુભ સવાર"
        elif period == "afternoon":
            return "નમસ્તે"
        else:
            return "શુભ સાંજ"
    elif lang == "hi":
        if period == "morning":
            return "शुभ प्रभात"
        elif period == "afternoon":
            return "नमस्ते"
        else:
            return "शुभ संध्या"
    else:
        if period == "morning":
            return "Good morning"
        elif period == "afternoon":
            return "Good afternoon"
        else:
            return "Good evening"

def greet_user(lang: str = config.DEFAULT_LANGUAGE) -> str:
    """Greets the user via voice and desktop banner."""
    salutation = get_time_based_salutation(lang)
    user = config.USER_NAME
    assistant = config.ASSISTANT_NAME

    # Battery
    battery_info = controller.get_battery_status()
    battery_short = battery_info.split(",")[0] if "," in battery_info else battery_info

    if lang == "gu":
        greeting_msg = f"{salutation}, {user}! {assistant} એઆઈ ઓનલાઈન છે અને તૈયાર છે."
    elif lang == "hi":
        greeting_msg = f"{salutation}, {user}! {assistant} एआई ऑनलाइन है और तैयार है।"
    else:
        greeting_msg = f"{salutation}, {user}! Welcome back. {assistant} is online and ready. {battery_short}."

    # 1. Desktop Notification
    controller.show_notification(
        title=f"{assistant} AI Online",
        subtitle=f"Desktop Assistant ({lang.upper()})",
        message=greeting_msg
    )

    # 2. Voice Greeting
    print("=" * 60)
    print(f"✨ [Doremi AI Startup Greeting - {lang.upper()}] ✨")
    print(f"Time: {datetime.now().strftime('%I:%M %p | %A, %B %d, %Y')}")
    print(f"Status: {greeting_msg}")
    print("=" * 60)

    speaker.speak(greeting_msg, lang=lang, block=True)
    return greeting_msg

if __name__ == "__main__":
    greet_user()
