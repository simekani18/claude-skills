#!/bin/zsh

STANDUPS_DIR="$HOME/Documents/standups"
DAY_DIR="$STANDUPS_DIR/$(date +%Y-%m-%d)"
SESSION_ID=$(date +%H%M%S)
SESSION_DIR="$DAY_DIR/$SESSION_ID"
PID_FILE="$SESSION_DIR/standup.pid"
VENV_PATH="$HOME/standup-recorder-venv"
RECORD_DURATION=3600
SWITCH_AUDIO="/opt/homebrew/bin/SwitchAudioSource"
FFMPEG="/opt/homebrew/bin/ffmpeg"

MIC_DEVICE="MacBook Pro Microphone"
BLACKHOLE_DEVICE="BlackHole 2ch"
MULTI_OUTPUT="Standup Multi Output"

mkdir -p "$SESSION_DIR" 2>/dev/null

LOG_FILE="$SESSION_DIR/standup.log"
exec > "$LOG_FILE" 2>&1 </dev/null

CLAUDE_PATH="$(command -v claude || echo "/usr/local/bin/claude")"

echo $$ > "$PID_FILE"
echo "$SESSION_DIR" > "$DAY_DIR/latest"

echo "=== Standup recording started at $(date) ==="
echo "Session: $SESSION_ID"

ORIGINAL_OUTPUT=$("$SWITCH_AUDIO" -c -t output)
echo "Saved original output device: $ORIGINAL_OUTPUT"

restore_audio() {
    echo "Restoring audio output to: $ORIGINAL_OUTPUT"
    "$SWITCH_AUDIO" -s "$ORIGINAL_OUTPUT" -t output 2>/dev/null || true
}
trap restore_audio EXIT

echo "Switching output to $MULTI_OUTPUT"
"$SWITCH_AUDIO" -s "$MULTI_OUTPUT" -t output

DEVICE_LIST=$("$FFMPEG" -f avfoundation -list_devices true -i "" 2>&1 || true)
MIC_INDEX=$(echo "$DEVICE_LIST" | grep "$MIC_DEVICE" | grep -oE '\[[0-9]+\]' | tr -d '[]')
BH_INDEX=$(echo "$DEVICE_LIST" | grep "$BLACKHOLE_DEVICE" | grep -oE '\[[0-9]+\]' | tr -d '[]')

if [ -z "$MIC_INDEX" ] || [ -z "$BH_INDEX" ]; then
    echo "ERROR: Could not find mic ($MIC_INDEX) or BlackHole ($BH_INDEX)"
    echo "Device list:"
    echo "$DEVICE_LIST"
    rm -f "$PID_FILE"
    exit 1
fi

echo "Recording mic (index $MIC_INDEX) and system audio (index $BH_INDEX)"

"$FFMPEG" -nostdin -f avfoundation -i ":${MIC_INDEX}" \
    -t "$RECORD_DURATION" \
    -acodec pcm_s16le -ar 16000 -ac 1 \
    -y "$SESSION_DIR/mic.wav" &
MIC_PID=$!

"$FFMPEG" -nostdin -f avfoundation -i ":${BH_INDEX}" \
    -t "$RECORD_DURATION" \
    -acodec pcm_s16le -ar 16000 -ac 1 \
    -y "$SESSION_DIR/system.wav" &
SYS_PID=$!

echo "Mic recording PID: $MIC_PID"
echo "System recording PID: $SYS_PID"
echo "$MIC_PID" > "$SESSION_DIR/mic.pid"
echo "$SYS_PID" > "$SESSION_DIR/sys.pid"

wait $MIC_PID $SYS_PID 2>/dev/null || true

echo "=== Recording complete at $(date) ==="

echo "Merging mic and system audio..."
"$FFMPEG" -i "$SESSION_DIR/mic.wav" -i "$SESSION_DIR/system.wav" \
    -filter_complex "[0:a][1:a]amix=inputs=2:duration=longest" \
    -acodec pcm_s16le -ar 16000 -ac 1 \
    -y "$SESSION_DIR/recording.wav"

echo "=== Merge complete at $(date) ==="

source "$VENV_PATH/bin/activate"

whisper "$SESSION_DIR/recording.wav" \
    --model base \
    --output_format txt \
    --output_dir "$SESSION_DIR"

mv "$SESSION_DIR/recording.txt" "$SESSION_DIR/transcript.txt"

echo "=== Transcription complete at $(date) ==="

TRANSCRIPT_CONTENT=$(cat "$SESSION_DIR/transcript.txt")
unset CLAUDECODE
"$CLAUDE_PATH" -p "Summarize this standup meeting transcript into three sections:

## What was accomplished (yesterday)
## What is planned (today)
## Blockers / Issues

Be concise. Use bullet points. If a section has nothing relevant, write 'Nothing mentioned.'

Transcript:
$TRANSCRIPT_CONTENT" > "$SESSION_DIR/summary.txt"

echo "=== Summary complete at $(date) ==="

rm -f "$PID_FILE" "$SESSION_DIR/mic.pid" "$SESSION_DIR/sys.pid"
echo "=== Done at $(date) ==="
