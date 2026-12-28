#!/bin/sh
set -eu

cd "$(mktemp -d)"
cp /tests/smoke.c .
zcc +zxn -clib=sdcc_iy -SO3 -Cs--Werror smoke.c -o smoke -subtype=nex -create-app -Cz--clean
test -s smoke.nex
jnext --headless --no-sdcard --no-nextpi --no-esp --load smoke.nex \
    --script /tests/smoke.jds --delayed-automatic-exit-frames 15
test -s screen.png
identify screen.png
# The centre of the screen should contain only bright green paper.
magick screen.png -gravity center -crop 32x32+0+0 +repage centre.png
magick -size 32x32 xc:lime green.png
compare -metric AE green.png centre.png null:
echo
