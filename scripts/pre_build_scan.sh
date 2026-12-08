#!/usr/bin/env zsh
set -e

ROOT="/Users/manavramani/Desktop/doremi_ai"
FLUTTER_DIR="$ROOT/doremi_flutter"
OUT="$ROOT/NEXT_VERSION_FIX_QUEUE.md"
ADB="/Users/manavramani/Library/Android/sdk/platform-tools/adb"

echo "# Next Version Auto-Detected Fix Queue" > "$OUT"
echo "Generated: $(date)" >> "$OUT"
echo "" >> "$OUT"

echo "## 1. Flutter Static Analysis" >> "$OUT"
echo '```' >> "$OUT"
(cd "$FLUTTER_DIR" && /Users/manavramani/flutter/bin/flutter analyze lib/ test/ >> "$OUT" 2>&1) || true
echo '```' >> "$OUT"
echo "" >> "$OUT"

echo "## 2. Connected Device Runtime Exceptions (logcat)" >> "$OUT"
echo '```' >> "$OUT"
SERIAL=$("$ADB" devices | awk 'NR>1 && $2=="device" {print $1; exit}')
if [ -n "$SERIAL" ]; then
  "$ADB" -s "$SERIAL" logcat -d -t 250 | grep -iE "FATAL|AndroidRuntime|flutter|doremi_flutter" | grep -iE "Exception|Error|crash" | tail -n 40 >> "$OUT" || echo "No runtime crashes detected in logcat." >> "$OUT"
else
  echo "No ADB device connected during pre-build scan." >> "$OUT"
fi
echo '```' >> "$OUT"

echo "Pre-build scan saved to $OUT"
