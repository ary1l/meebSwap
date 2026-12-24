#!/usr/bin/env python3
"""The set editor (common/gcedit*.lua) runs in the game and in the app, where only what companion/src/shim/imgui.lua maps
exists: a call to anything else is nil there and closes the editor (dev 12-24: IsKeyPressed, SetNextItemWidth). This lists
such calls and fails the check. A function the editor does without when it is nil goes in OPTIONAL."""
import glob
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OPTIONAL = {'GetForegroundDrawList'}  # gceditguide.lua's Mark: the window's own draw list instead


def read(path):
    with open(path, encoding='utf-8', errors='replace') as f:
        return f.read()


shim = read(os.path.join(ROOT, 'companion', 'src', 'shim', 'imgui.lua'))
has = set(re.findall(r'function A\.(\w+)', shim))
draws = set(re.findall(r'^\s+(\w+) = function\(_', shim, re.M))
bad = 0
files = sorted(glob.glob(os.path.join(ROOT, 'common', 'gcedit*.lua')))
files += [os.path.join(ROOT, 'common', n) for n in ('gchelp.lua', 'gcbug.lua', 'gcpackerlist.lua')]
for path in files:
    if not os.path.exists(path):
        continue
    for n, line in enumerate(read(path).split('\n'), 1):
        code = re.sub(r'--(?!\[).*$', '', line)
        missing = [m for m in re.findall(r'\bimgui\.([A-Z]\w*)', code) if m not in has and m not in OPTIONAL]
        missing += [m for m in re.findall(r':(Add(?:Rect|Line|Circle|Text|Image|Triangle|Quad|Poly|Bezier)\w*|\w+ClipRect|Path[A-Z]\w+)\(', code)
                    if m not in draws]
        for m in sorted(set(missing)):
            bad += 1
            print(f'::error file=common/{os.path.basename(path)},line={n}::{m} is not in companion/src/shim/imgui.lua: nil in the app')
print(f'{len(files)} editor files, {len(has)} imgui functions in the app, {bad} missing')
sys.exit(1 if bad else 0)
