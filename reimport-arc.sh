#!/bin/zsh
# Fresh Arc import into the real Copper profile, keeping what Copper has that
# Arc doesn't: tabs only in Copper (as Today in their space) and custom themes
# (a picture or an animated scene). Optionally swaps in a new app first.
#   reimport-arc.sh DIR_WITH_arc-import [NEW_Copper.app]
set -euo pipefail
TOOLS="$1"; APP_NEW="${2:-}"
SUPPORT="$HOME/Library/Application Support/Copper"
BACKUP="$HOME/Documents/copper-backups/$(date +%Y%m%d-%H%M%S)-reimport"

osascript -e 'tell application "Copper" to quit' 2>/dev/null || true
for i in {1..20}; do pgrep -f "/Applications/Copper.app/Contents/MacOS" >/dev/null || break; sleep 1; done
pgrep -f "/Applications/Copper.app/Contents/MacOS" >/dev/null && { echo "Copper still running" >&2; exit 1; }

mkdir -p "$BACKUP"
cp "$SUPPORT/session.json" "$BACKUP/"; [ -f "$SUPPORT/groups.json" ] && cp "$SUPPORT/groups.json" "$BACKUP/"
echo "backup: $BACKUP"
if [ -n "$APP_NEW" ]; then
  ditto /Applications/Copper.app "$BACKUP/Copper.app"
  rm -rf /Applications/Copper.app && ditto "$APP_NEW" /Applications/Copper.app
fi

"$TOOLS/arc-import" | tail -2
python3 - "$BACKUP/session.json" "$SUPPORT/session.json" <<'EOF'
import json, sys, time
old = json.load(open(sys.argv[1])); new = json.load(open(sys.argv[2]))
oldname = {s['id']: s['name'] for s in old.get('spaces', [])}
oldtheme = {s['name']: s.get('theme') for s in old.get('spaces', [])}
newid = {s['name']: s['id'] for s in new['spaces']}
have = {e['url'] for e in new['tabs']}
kept = 0
for e in old['tabs']:
    if e['url'] in have or e.get('pin'): continue
    sid = newid.get(oldname.get(e.get('space')))
    if not sid: continue
    new['tabs'].append({'url': e['url'], 'title': e.get('title', ''), 'space': sid, 'saved': False, 'seen': time.time()})
    have.add(e['url']); kept += 1
themes = 0
for s in new['spaces']:
    t = oldtheme.get(s['name'])
    if t and (t.get('image') or t.get('motion')):
        s['theme'] = t; themes += 1
json.dump(new, open(sys.argv[2], 'w'))
print(f"kept {kept} Copper-only tabs and {themes} custom themes; {len(new['tabs'])} tabs in {len(new['spaces'])} spaces")
EOF
