#!/bin/bash
# One-off comparison on a single AMD64 runner and parity check on ARM64.
set -Eeuo pipefail
export LC_ALL=C
root=$RUNNER_TEMP/seven
current=ghcr.io/aunitt/zx-next-ci@sha256:6858b2d934554ca92cec13c0c6729c1f104aac2e3e8ad2c296f411d2036fbed1
clock() { date +%s%N; }
measure() {
    local label=$1 t
    shift
    t=$(clock)
    "$@"
    echo "BENCH $label $(( ($(clock) - t) / 1000000 )) ms"
}
if [[ $1 == setup ]]; then
    lscpu | sed -n '1,24p'
    git init -q "$root"
    git -C "$root" fetch -q --depth=1 https://github.com/aunitt/zx-next-examples.git 48b8b4f1f1199175ef8fe1431bdcb98541a850fa
    git -C "$root" checkout -q --detach 48b8b4f1f1199175ef8fe1431bdcb98541a850fa
    if [[ $ARCH == amd64 ]]; then
        measure pull.proxy docker pull "$current"
    fi
    exit
fi

if [[ $ARCH == amd64 ]]; then
    for img in "$current" zx-next-ci:lto zx-next-ci:amd64; do
        echo "JNEXT size in $img (raw then gzip)"
        docker run --rm --network none "$img" sh -c 'wc -c /usr/local/bin/jnext; gzip -c /usr/local/bin/jnext | wc -c'
    done
fi
cd "$root"
cat > timed <<'TIMER'
#!/bin/sh
set -eu
tool=${0##*/time-}
read -r begin _ < /proc/uptime
"$tool" "$@"
read -r end _ < /proc/uptime
echo "$tool $begin $end ${PWD##*/}" >> "$WORK/times"
TIMER
chmod +x timed
for tool in jnext zcc compare; do ln -sf timed "time-$tool"; done
cat > suite <<'SUITE'
#!/bin/sh
set -eu
export WORK=$PWD
make test JNEXT="$PWD/time-jnext" ZCC="$PWD/time-zcc" COMPARE="$PWD/time-compare"
read -r begin _ < /proc/uptime
make collect
read -r end _ < /proc/uptime
echo "collect $begin $end all" >> times
SUITE
trial() {
    local id=$1 mode=$2 img log="$RUNNER_TEMP/$1-$2.log"
    make clean > /dev/null
    echo "TRIAL $id.$mode"
    : > "times"
    img=zx-next-ci:$ARCH
    if [[ $mode = lto ]]; then img=zx-next-ci:lto; fi
    measure "$id.$mode" docker run --rm --network none --user "$(id -u):$(id -g)" -e HOME=/tmp \
        -v "$PWD:/src" "$img" sh suite > "$log" 2>&1
    grep -E 'BENCH|CTC ticks per column exchange' "$log"
    grep -q "CTC ticks per column exchange: memcpy 66, DMA 19 " "$log"
    test "$(grep -c '^Comparing ' "$log")" -eq 50
    test "$(grep -c '^jnext ' times)" -eq 7
    test "$(grep -c '^compare ' times)" -eq 50
    test "$(grep -c '^zcc ' times)" -eq 7
    test "$(find build/programs -name '*.nex' | wc -l)" -eq 7
    test "$(find examples -path '*/build/*.png' | wc -l)" -eq 50
    sha256sum build/programs/*.nex examples/*/build/*.png > actual
    # Combined hash of the seven NEX files and 50 PNGs from the previous main job.
    echo 'c8173022d4f56a506f74509b5cde048a053dff6351bc0ec4f7e4291d330e094b  actual' | sha256sum -c -
    awk '{s[$1]+=$3-$2; if ($1=="jnext") printf "%s %.2f\n",$4,$3-$2} END {for(k in s)printf "%s %.2f\n", k,s[k]}' times
}
trap 'if [[ -f ${log:-} ]]; then tail -20 "$log" >&2; fi' ERR
if [[ $ARCH == arm64 ]]; then
    trial 1 pgo
    exit
fi
for row in 'lto pgo' 'pgo lto' 'lto pgo' 'pgo lto'; do
    round=$(( ${round:-0} + 1 ))
    for mode in $row; do trial "$round" "$mode"; done
    measure "warm.pull.$round" docker pull "$current"
done
