#!/bin/bash
# Doremi AI - Flutter macOS + Swift Native + Python AI Backend Master Launcher
DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
cd "$DIR" || exit 1

mkdir -p "$DIR/logs"

echo "🚀 Starting Doremi AI Python Backend Core..."
# Check if backend server is already running on port 8765
if ! nc -z 127.0.0.1 8765 2>/dev/null; then
    /usr/bin/python3 "$DIR/src/backend_server.py" > "$DIR/logs/backend_server.log" 2>&1 &
    BACKEND_PID=$!
    echo "⚡ Backend started (PID: $BACKEND_PID)"
    sleep 1.5
else
    echo "✅ Python Backend is already active on http://127.0.0.1:8765"
fi

echo "✨ Launching Doremi Flutter + Swift Native Desktop Studio..."
FLUTTER_APP="$DIR/doremi_flutter/build/macos/Build/Products/Debug/doremi_flutter.app"
if [ -d "$FLUTTER_APP" ]; then
    open "$FLUTTER_APP"
else
    cd "$DIR/doremi_flutter" && flutter run -d macos
fi

echo "🎀 Doremi AI Studio launched successfully!"
