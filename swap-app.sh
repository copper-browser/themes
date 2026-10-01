#!/bin/zsh
# Swaps /Applications/Copper.app for a freshly built one, keeping the profile
# exactly as it is (tabs, folders, themes, pictures). Backs up the app and the
# two profile files first, quits Copper, swaps, relaunches.
#   swap-app.sh /path/to/Copper.app
set -euo pipefail
APP_NEW="$1"
SUPPORT="$HOME/Library/Application Support/Copper"
BACKUP="$HOME/Documents/copper-backups/$(date +%Y%m%d-%H%M)"

osascript -e 'tell application "Copper" to quit' 2>/dev/null || true
for i in {1..20}; do pgrep -f "/Applications/Copper.app/Contents/MacOS" >/dev/null || break; sleep 1; done
if pgrep -f "/Applications/Copper.app/Contents/MacOS" >/dev/null; then echo "Copper is still running" >&2; exit 1; fi

mkdir -p "$BACKUP"
cp "$SUPPORT/session.json" "$BACKUP/"
[ -f "$SUPPORT/groups.json" ] && cp "$SUPPORT/groups.json" "$BACKUP/"
[ -d /Applications/Copper.app ] && ditto /Applications/Copper.app "$BACKUP/Copper.app"
echo "backup: $BACKUP"

rm -rf /Applications/Copper.app
ditto "$APP_NEW" /Applications/Copper.app
# The three.js scenes ship in the SwiftPM resource bundle; make sure it came along.
ls /Applications/Copper.app/Contents/Resources/Search_Search.bundle >/dev/null
defaults read /Applications/Copper.app/Contents/Info.plist CFBundleShortVersionString
open -a /Applications/Copper.app
