#!/bin/bash
# Builds the companion app into companion/app/: "MeebSuite.exe" and its copy "GoomSuite.exe" (LÖVE 11.5, 64-bit, fused with the app in
# companion/src/, Meeble as its icon) and the DLLs and licences it runs with, beside it. The build is reproducible:
# with src/ unchanged the exe comes out the same, so commit whatever git shows changed. (app/README.md is not
# built: it says what each file there is.)
# Needs bash, sha256sum, tar, python3 and Node.js (Linux or WSL). What it builds from is in deps/ (deps/README.md), pinned by
# SHA-256: no other server is asked. Only a file missing or changed there is downloaded, pinned the same way.
set -euo pipefail
B="$(cd "$(dirname "$0")" && pwd)"
C="$(dirname "$B")"
D="$B/downloads"
DEPS="$B/deps"
W="$B/work"
APP="MeebSuite"
OLD="GoomSuite" # the name before: the same build again, for apps that update from before the rename (src/exe.lua)
LOVE_URL=https://github.com/love2d/love/releases/download/11.5/love-11.5-win64.zip
LOVE_SHA=ba6e56be2685e53c817749c4a5007f51137136fe5a3ab64920508babc2e74369
CIMGUI_URL=https://codeberg.org/apicici/cimgui-love/releases/download/1.92-0-1/cimgui-love-windows-x64-1.92.0-1.zip
CIMGUI_SHA=1e64bb291965b89fbc966bfcaef5fe8e8c037c6de7b665570a6ecdcfef7298cc

fetch() { # url sha256 file: downloaded once, checked every time
    if ! { [ -f "$3" ] && echo "$2  $3" | sha256sum -c --status; }; then
        # (a server that cuts the download off is asked again, 0.99.22's release run failed on that; a part of a file is never kept)
        rm -f "$3" "$3.part"
        curl -fsSL --http1.1 --retry 6 --retry-delay 5 --retry-all-errors --connect-timeout 20 --max-time 300 -o "$3.part" "$1" ||
            { rm -f "$3.part"; echo "::error::Download failed, run it again in a few minutes: $1" >&2; exit 1; }
        echo "$2  $3.part" | sha256sum -c --status || { rm -f "$3.part"; echo "::error::Checksum mismatch: $1" >&2; exit 1; }
        mv "$3.part" "$3"
    fi
}
mkdir -p "$D"
rm -rf "$W"
mkdir -p "$W/game/shim" "$W/app"
kept() { # path in deps/: its files are all there and as SHA256SUMS has them
    (cd "$DEPS" 2>/dev/null && grep "  $1" SHA256SUMS | sha256sum -c --status) || { echo "deps/$1 is missing or changed: downloading it" >&2; return 1; }
}
LOVE_ZIP="$DEPS/love-11.5-win64.zip"
kept love-11.5-win64.zip || { fetch "$LOVE_URL" "$LOVE_SHA" "$D/love-win64.zip"; LOVE_ZIP="$D/love-win64.zip"; }
CIMGUI="$DEPS/cimgui-love"
kept cimgui-love/ || {
    fetch "$CIMGUI_URL" "$CIMGUI_SHA" "$D/cimgui-love-win64.zip"
    CIMGUI="$W/cimgui-love"
    python3 -I -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$D/cimgui-love-win64.zip" "$CIMGUI"
}
if kept npm/; then
    rm -rf "$B/node_modules"
    for m in pe-library-1.0.1 resedit-2.0.3; do
        mkdir -p "$B/node_modules/${m%-*}"
        tar -xzf "$DEPS/npm/$m.tgz" -C "$B/node_modules/${m%-*}" --strip-components=1
    done
else
    (cd "$B" && npm ci --silent)
fi

# the app (game.love): src/ and cimgui-love's Lua side; LÖVE's DLLs and licence and cimgui-love's beside the exe
cp "$C"/src/main.lua "$C"/src/conf.lua "$C"/src/exe.lua "$C"/src/link.lua "$C"/src/hotbars.lua "$C"/src/hbshare.lua "$C"/src/hbpalops.lua "$C"/src/update.lua "$C"/src/verify.lua "$C"/src/setup.lua "$C"/src/shorthand.lua "$C"/src/shxml.lua "$C"/src/bg_apple.jpg "$C"/src/bg_meeble.jpg "$C"/src/bg_grape.jpg "$C"/src/bg_forest.jpg "$W/game/"
# the mascots (Home): from common\, as the game has them
for f in meeble.png meeble_sit.png daifuku.png daifuku_body.png; do cp "$(dirname "$C")/common/$f" "$W/game/"; done
# the release this app is (the updater compares it with GitHub's newest): common\gcinclude.lua's gcinclude.Version
sed -n "s/^gcinclude\.Version = '\([^']*\)'.*/\1/p" "$(dirname "$C")"/common/gcinclude.lua > "$W/game/version.txt"
[ -s "$W/game/version.txt" ] || { echo "No gcinclude.Version in common/gcinclude.lua" >&2; exit 1; }
# the link's two files are the game's own, so both ends always speak the same
cp "$(dirname "$C")"/common/gcserial.lua "$(dirname "$C")"/common/gclinkauth.lua "$W/game/"
cp "$C"/src/shim/*.lua "$W/game/shim/"
python3 -I - "$CIMGUI" "$W" "$LOVE_ZIP" <<'EOF'
import os, shutil, sys, zipfile
cimgui, work, love = sys.argv[1:4]
app = os.path.join(work, 'app')
for root, dirs, files in os.walk(os.path.join(cimgui, 'cimgui')):
    for f in files:
        if not f.endswith('.txt'):
            p = os.path.join(work, 'game', os.path.relpath(os.path.join(root, f), cimgui))
            os.makedirs(os.path.dirname(p), exist_ok=True)
            shutil.copyfile(os.path.join(root, f), p)
shutil.copyfile(os.path.join(cimgui, 'cimgui.dll'), os.path.join(app, 'cimgui.dll'))
shutil.copyfile(os.path.join(cimgui, 'LICENSE.md'), os.path.join(app, 'cimgui-love-LICENSE.md'))
# game.love with fixed dates and order: the same sources make the same exe
g = zipfile.ZipFile(os.path.join(work, 'game.love'), 'w', zipfile.ZIP_DEFLATED)
base = os.path.join(work, 'game')
for root, dirs, files in os.walk(base):
    dirs.sort()
    for f in sorted(files):
        p = os.path.join(root, f)
        info = zipfile.ZipInfo(os.path.relpath(p, base).replace(os.sep, '/'), date_time=(2026, 1, 1, 0, 0, 0))
        info.compress_type, info.external_attr = zipfile.ZIP_DEFLATED, 0o644 << 16
        g.writestr(info, open(p, 'rb').read())
g.close()
z = zipfile.ZipFile(love)
for n in z.namelist():
    name = n.split('/', 1)[1] if '/' in n else n
    if not name or n.endswith('/'):
        continue
    if name == 'love.exe':
        open(os.path.join(work, 'love.exe'), 'wb').write(z.read(n))
    elif name == 'license.txt':
        open(os.path.join(app, 'LOVE-license.txt'), 'wb').write(z.read(n))
    elif name.endswith('.dll'):
        open(os.path.join(app, name), 'wb').write(z.read(n))
EOF

# the exe: Meeble as its icon, then the app inside it (a fused LÖVE game); all of it into companion/app/
node "$B/seticon.mjs" "$W/love.exe" "$B/meeble.ico" "$W/love-meeble.exe" >/dev/null
cat "$W/love-meeble.exe" "$W/game.love" > "$W/app/$APP.exe"
cp "$W/app/$APP.exe" "$W/app/$OLD.exe"
mkdir -p "$C/app"
cp "$W/app/"* "$C/app/"
rm -rf "$W"
echo "Built $C/app/$APP.exe and its copy $OLD.exe (with their DLLs beside them)"
