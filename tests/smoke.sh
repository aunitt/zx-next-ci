#!/bin/sh
set -eu

tests=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
cp "$tests/smoke.c" .
zcc +zxn -clib=sdcc_iy -SO3 -Cs--Werror smoke.c -o smoke -subtype=nex -create-app -Cz--clean
test -s smoke.nex
jnext --headless --no-sdcard --no-nextpi --no-esp --load smoke.nex \
    --script "$tests/smoke.jds" --delayed-automatic-exit-frames 15
test -s screen.png
test "$(magick identify -format %wx%h screen.png)" = 640x512

# A 256x192 ULA screen rendered at 2x, with a 64-pixel border on each side.
magick -size 512x384 xc:lime -bordercolor black -border 64 expected.png
compare -metric AE expected.png screen.png null:
echo
