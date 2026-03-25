#!/bin/zsh
DAY_DIR="$HOME/Documents/standups/$(date +%Y-%m-%d)"
PID_FILE="$DAY_DIR/standup.pid"

if [ ! -f "$PID_FILE" ]; then
    echo "No recording in progress."
    exit 0
fi

MAIN_PID=$(cat "$PID_FILE")

if ! kill -0 "$MAIN_PID" 2>/dev/null; then
    echo "Recording process ($MAIN_PID) is no longer running. Cleaning up PID file."
    rm -f "$PID_FILE"
    exit 0
fi

pkill -INT -P "$MAIN_PID" ffmpeg 2>/dev/null

echo "Stop signal sent. Recording will finalize, then transcription will begin automatically."
