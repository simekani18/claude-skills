#!/bin/zsh
set -euo pipefail

STANDUPS_DIR="$HOME/Documents/standups"
DAY_DIR="$STANDUPS_DIR/$(date +%Y-%m-%d)"
PID_FILE="$DAY_DIR/standup.pid"
AGGREGATE_DEVICE="Standup Aggregate Input"
VENV_PATH="$HOME/standup-recorder-venv"
RECORD_DURATION=3600
CLAUDE_PATH="$(command -v claude || echo "/usr/local/bin/claude")"

if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
    echo "Already recording (PID $(cat "$PID_FILE")). Exiting."
    exit 0
fi

mkdir -p "$DAY_DIR"
echo $$ > "$PID_FILE"

LOG_FILE="$DAY_DIR/standup.log"
exec > "$LOG_FILE" 2>&1

echo "=== Standup recording started at $(date) ==="

/opt/homebrew/bin/ffmpeg -f avfoundation -i ":${AGGREGATE_DEVICE}" \
    -t "$RECORD_DURATION" \
    -acodec pcm_s16le -ar 16000 -ac 1 \
    -y "$DAY_DIR/recording.wav"

echo "=== Recording complete at $(date) ==="

source "$VENV_PATH/bin/activate"

whisper "$DAY_DIR/recording.wav" \
    --model base \
    --output_format txt \
    --output_dir "$DAY_DIR"

mv "$DAY_DIR/recording.txt" "$DAY_DIR/transcript.txt"

echo "=== Transcription complete at $(date) ==="

TRANSCRIPT_CONTENT=$(cat "$DAY_DIR/transcript.txt")
"$CLAUDE_PATH" -p "Summarize this standup meeting transcript into three sections:

## What was accomplished (yesterday)
## What is planned (today)
## Blockers / Issues

Be concise. Use bullet points. If a section has nothing relevant, write 'Nothing mentioned.'

Transcript:
$TRANSCRIPT_CONTENT" > "$DAY_DIR/summary.txt"

echo "=== Summary complete at $(date) ==="

rm -f "$PID_FILE"
echo "=== Done at $(date) ==="
