#!/bin/zsh
DAY_DIR="$HOME/Documents/standups/$(date +%Y-%m-%d)"
LATEST_FILE="$DAY_DIR/latest"

if [ ! -f "$LATEST_FILE" ]; then
    echo "No recording session found today."
    exit 0
fi

SESSION_DIR=$(cat "$LATEST_FILE")

STOPPED=0
for pid_file in "$SESSION_DIR/mic.pid" "$SESSION_DIR/sys.pid"; do
    if [ -f "$pid_file" ]; then
        PID=$(cat "$pid_file")
        if kill -0 "$PID" 2>/dev/null; then
            kill -INT "$PID" 2>/dev/null && echo "Stopped recording (PID $PID)"
            STOPPED=$((STOPPED + 1))
        fi
    fi
done

if [ "$STOPPED" -eq 0 ]; then
    echo "No active recording processes found."
    exit 0
fi

echo "Stop signal sent. Recordings will merge, then transcription begins automatically."
