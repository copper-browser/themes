#!/bin/zsh
# Installs the locally built Copper (feat/arc-look) over the Homebrew one and
# gives the real profile's spaces their Arc themes + icons, plus the Exowatt
# stripe picture — without re-importing any tabs.
#   install-arc-look.sh /path/to/Copper.app /path/to/exowatt-stripe.png
set -euo pipefail
APP_NEW="$1"; STRIPE="$2"
SUPPORT="$HOME/Library/Application Support/Copper"
STAMP=$(date +%Y%m%d-%H%M)
BACKUP="$HOME/Documents/copper-backups/$STAMP"

# 1. Quit Copper so it doesn't write its session over ours on the way out.
osascript -e 'tell application "Copper" to quit' 2>/dev/null || true
for i in {1..20}; do pgrep -f "/Applications/Copper.app/Contents/MacOS" >/dev/null || break; sleep 1; done
if pgrep -f "/Applications/Copper.app/Contents/MacOS" >/dev/null; then echo "Copper is still running" >&2; exit 1; fi

# 2. Back up the profile and the app.
mkdir -p "$BACKUP"
cp "$SUPPORT/session.json" "$SUPPORT/groups.json" "$BACKUP/"
ditto "/Applications/Copper.app" "$BACKUP/Copper.app"
echo "backed up to $BACKUP"

# 3. The new app.
rm -rf "/Applications/Copper.app"
ditto "$APP_NEW" "/Applications/Copper.app"
defaults read /Applications/Copper.app/Contents/Info.plist CFBundleShortVersionString

# 4. Themes and icons from Arc onto the existing spaces, by name; the stripe for Exowatt.
mkdir -p "$SUPPORT/themes"
cp "$STRIPE" "$SUPPORT/themes/exowatt-stripe.png"
python3 - "$SUPPORT/session.json" <<'EOF'
import json, os, sys, glob
path = sys.argv[1]
arc = os.path.expanduser('~/Library/Application Support/Arc/StorableSidebar.json')
def arc_spaces(file):
    containers = json.load(open(file))['sidebar']['containers']
    best = max((c for c in containers if isinstance(c, dict) and 'spaces' in c),
               key=lambda c: sum(1 for s in c['spaces'] if isinstance(s, dict)))
    return [s for s in best['spaces'] if isinstance(s, dict) and s.get('title')]
spaces = arc_spaces(arc)
if len(spaces) < 2:  # Arc mid-reset: fall back to its newest backup
    for f in sorted(glob.glob(os.path.expanduser('~/Library/Application Support/Arc/StorableSidebar.2*.json')), reverse=True):
        spaces = arc_spaces(f)
        if len(spaces) >= 2: break
def theme(t):
    try: colour = t['background']['single']['_0']['style']['color']['_0']
    except (KeyError, TypeError): return None
    def stop(raw):
        if not isinstance(raw, dict) or raw.get('alpha', 1) <= 0.05: return None
        return {k[0]: min(1, max(0, raw[k])) for k in ('red', 'green', 'blue')}
    if 'blendedSingleColor' in colour:
        body = colour['blendedSingleColor']['_0']; stops = [stop(body.get('color'))]
    elif 'blendedGradient' in colour:
        body = colour['blendedGradient']['_0']; stops = [stop(c) for c in body.get('baseColors', []) + body.get('overlayColors', [])]
    else: return None
    stops = [s for s in stops if s][:3]
    if not stops: return None
    m = body.get('modifiers', {})
    return {'colors': stops, 'intensity': m.get('intensityFactor', 0.8), 'grain': m.get('noiseFactor', 0)}
by_name = {s['title']: s for s in spaces}
session = json.load(open(path))
for sp in session.get('spaces', []):
    a = by_name.get(sp['name'])
    if not a: continue
    info = a.get('customInfo') or {}
    look = theme(info.get('windowTheme'))
    if look: sp['theme'] = look
    emoji = (info.get('iconType') or {}).get('emoji_v2')
    if emoji: sp['icon'] = emoji
    if sp['name'] == 'Exowatt':
        sp.setdefault('theme', {'colors': [{'r': 1, 'g': 0.34, 'b': 0.21}], 'intensity': 0.8, 'grain': 0})
        sp['theme']['image'] = 'exowatt-stripe.png'
    print(sp['name'], sp.get('icon'), 'theme' if sp.get('theme') else '-', sp.get('theme', {}).get('image', ''))
json.dump(session, open(path, 'w'))
EOF

# 5. Launch.
open -a /Applications/Copper.app
