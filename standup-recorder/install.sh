#!/bin/zsh
set -euo pipefail

echo "=== Standup Recorder Installer ==="

STANDUPS_DIR="$HOME/Documents/standups"
VENV_PATH="$HOME/standup-recorder-venv"
PLIST_NAME="com.user.standup-recorder"
PLIST_PATH="$HOME/Library/LaunchAgents/${PLIST_NAME}.plist"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# --- Check for Homebrew ---
if ! command -v brew &>/dev/null; then
    echo "Error: Homebrew is not installed. Install it from https://brew.sh"
    exit 1
fi

# --- Install ffmpeg ---
if command -v ffmpeg &>/dev/null; then
    echo "ffmpeg already installed."
else
    echo "Installing ffmpeg..."
    brew install ffmpeg
fi

# --- Check for Claude CLI ---
if command -v claude &>/dev/null; then
    echo "Claude CLI already installed."
else
    echo "Error: Claude CLI is not installed. Install Claude Code first: https://docs.anthropic.com/en/docs/claude-code"
    exit 1
fi

# --- Install BlackHole ---
if [ -d "/Library/Audio/Plug-Ins/HAL/BlackHole2ch.driver" ]; then
    echo "BlackHole 2ch already installed."
else
    echo "Installing BlackHole 2ch (will need your password)..."
    brew install --cask blackhole-2ch
    NEEDS_REBOOT=true
fi

# --- Create Python venv + install whisper ---
if [ -d "$VENV_PATH" ]; then
    echo "Python venv already exists."
else
    echo "Creating Python venv and installing dependencies..."
    python3 -m venv "$VENV_PATH"
fi

source "$VENV_PATH/bin/activate"
pip install --upgrade pip -q
pip install openai-whisper -q
deactivate
echo "Python dependencies installed."

# --- Copy scripts ---
mkdir -p "$STANDUPS_DIR/bin"

cp "$SCRIPT_DIR/bin/record-standup.sh" "$STANDUPS_DIR/bin/record-standup.sh"
cp "$SCRIPT_DIR/bin/stop-standup.sh" "$STANDUPS_DIR/bin/stop-standup.sh"

chmod +x "$STANDUPS_DIR/bin/record-standup.sh"
chmod +x "$STANDUPS_DIR/bin/stop-standup.sh"

echo "Scripts installed to $STANDUPS_DIR/bin/"

# --- Install launchd plist ---
FFMPEG_PATH=$(which ffmpeg)
CURRENT_USER=$(whoami)

cat > "$PLIST_PATH" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${PLIST_NAME}</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/zsh</string>
        <string>${STANDUPS_DIR}/bin/record-standup.sh</string>
    </array>
    <key>StartCalendarInterval</key>
    <array>
        <dict><key>Weekday</key><integer>1</integer><key>Hour</key><integer>9</integer><key>Minute</key><integer>0</integer></dict>
        <dict><key>Weekday</key><integer>2</integer><key>Hour</key><integer>9</integer><key>Minute</key><integer>0</integer></dict>
        <dict><key>Weekday</key><integer>3</integer><key>Hour</key><integer>9</integer><key>Minute</key><integer>0</integer></dict>
        <dict><key>Weekday</key><integer>4</integer><key>Hour</key><integer>9</integer><key>Minute</key><integer>0</integer></dict>
        <dict><key>Weekday</key><integer>5</integer><key>Hour</key><integer>9</integer><key>Minute</key><integer>0</integer></dict>
    </array>
    <key>EnvironmentVariables</key>
    <dict>
        <key>PATH</key>
        <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string>
    </dict>
    <key>StandardOutPath</key>
    <string>${STANDUPS_DIR}/launchd-stdout.log</string>
    <key>StandardErrorPath</key>
    <string>${STANDUPS_DIR}/launchd-stderr.log</string>
    <key>RunAtLoad</key>
    <false/>
</dict>
</plist>
PLISTEOF

launchctl unload "$PLIST_PATH" 2>/dev/null || true
launchctl load "$PLIST_PATH"
echo "Scheduled for Mon-Fri at 9:00 AM."

# --- Summary ---
echo ""
echo "=== Installation Complete ==="
echo ""
echo "Files installed:"
echo "  $STANDUPS_DIR/bin/record-standup.sh"
echo "  $STANDUPS_DIR/bin/stop-standup.sh"
echo "  $PLIST_PATH"
echo ""

if [ "${NEEDS_REBOOT:-false}" = true ]; then
    echo "!! REBOOT REQUIRED for BlackHole audio driver !!"
    echo ""
fi

echo "Manual steps after reboot:"
echo "  1. Open Audio MIDI Setup (Spotlight -> 'Audio MIDI Setup')"
echo "  2. Click + -> 'Create Multi-Output Device'"
echo "     - Check: MacBook Pro Speakers + BlackHole 2ch"
echo "     - Rename to: 'Standup Multi-Output'"
echo "  3. Click + -> 'Create Aggregate Device'"
echo "     - Check: MacBook Pro Microphone + BlackHole 2ch"
echo "     - Clock source: MacBook Pro Microphone"
echo "     - Rename to: 'Standup Aggregate Input'"
echo "  4. Before meetings, set output to 'Standup Multi-Output' in System Settings -> Sound"
echo ""
echo "Summaries use Claude CLI (OAuth) — no API key needed."
echo ""
echo "Test it:"
echo "  ~/Documents/standups/bin/record-standup.sh   # start"
echo "  ~/Documents/standups/bin/stop-standup.sh     # stop early"
