# What build.sh builds from

Kept here so a build needs no other server (0.99.22's and 0.99.23's release runs failed on codeberg.org). Nothing in
here goes to players by itself: releases leave out `companion/build`. `SHA256SUMS` is checked at every build.

- `love-11.5-win64.zip`: LÖVE 11.5 for Windows, unchanged from its GitHub release (licences in it, `license.txt`).
- `cimgui-love/`: from cimgui-love 1.92.0-1's Windows zip (codeberg.org/apicici/cimgui-love, MIT, `LICENSE.md`): its `cimgui.dll` and
  Lua files, taken from Dev 1361, which was built from that zip with its checksum checked.
- `npm/`: resedit 2.0.3 and pe-library 1.0.1 (MIT, `LICENSE` in each), unchanged from npm; `../package-lock.json`'s checksums match.

A new version: put its files here, then `find cimgui-love npm love-*.zip -type f | LC_ALL=C sort | xargs sha256sum > SHA256SUMS`.
