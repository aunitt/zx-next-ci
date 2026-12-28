# z88dk 28293, Alpine 3.25.1 (amd64 and arm64)
FROM z88dk/z88dk@sha256:7c886a2dff2c7d10312ac7c13d852608cf4ce0fb6f20e1d8f08add34b41d3589 AS toolchain
RUN zcc 2>&1 | head -n 1 | grep -F 'v28293-fb660b8914-'

FROM toolchain AS build
WORKDIR /build
RUN apk add --no-cache cmake curl curl-dev libpng-dev openssl-dev sdl3-dev unzip zlib-dev

# The release archive includes the submodules needed for an offline build.
ARG JNEXT_VERSION=1.5.46
ARG JNEXT_SHA256=7adec24f0a976600f42952e21eec4ac716b165e1a87abd6af97e3b7a8b55dc64
RUN curl -fsSL --retry 3 -o src.zip \
      "https://github.com/jorgegv/jnext/releases/download/v${JNEXT_VERSION}/jnext-${JNEXT_VERSION}-src.zip" \
    && echo "$JNEXT_SHA256  src.zip" | sha256sum -c - \
    && unzip -q src.zip && mv "jnext-$JNEXT_VERSION" source

RUN apk add --no-cache bash coreutils
# The source archive pins the official NextZXOS zip and its SHA-256.
# Actions supplies the cached download. Local builds use the same upstream fetcher.
RUN --mount=type=bind,target=/inputs \
    export JNEXT_SD_DISTRO_DIR=/build/downloads && mkdir -p "$JNEXT_SD_DISTRO_DIR" \
    && if [ -f /inputs/nextzxos.zip ]; then cp /inputs/nextzxos.zip "$JNEXT_SD_DISTRO_DIR/sn-emulator-26.11a.zip"; fi \
    && bash source/tools/sd-distro-fetch.sh

# Train headless without audio workloads or the interactive MOD player.
RUN sed -i -e '/^    "ay-128k|/d' -e '/^    "beanbros-ay|/d' -e '/^    "tape-realtime|/d' \
    -e '/^mod_args=()/,/^    die "training run .*modplayer/d' source/tools/pgo-train.sh \
    && ! grep -Eq 'run modplayer|ay-128k\||beanbros-ay\||tape-realtime\|' source/tools/pgo-train.sh

ARG JOBS=4
RUN --network=none HOME=/build/training JNEXT_PGO_NO_GUI=1 \
    JNEXT_SDCARD_DISTRO_URL=file:///build/downloads/sn-emulator-26.11a.zip \
    bash source/tools/pgo-build.sh /build/out -- cmake -S /build/source \
      -DCMAKE_BUILD_TYPE=Release -DENABLE_QT_UI=OFF -DENABLE_DEBUGGER=OFF \
      -DENABLE_TESTS=OFF -DJNEXT_WERROR=OFF -DJNEXT_ENABLE_LTO=ON \
    && rm -rf /build/training

# The 18 headless cases and DMA check must reach the emulator. Check flags
# for both passes because CMake can silently fall back when LTO is unavailable.
RUN test -f out-pgo-profile/.trained \
    && gcov-dump out-pgo-profile/*emulator.cpp.gcda | grep -E 'OBJECT_SUMMARY runs=19, sum_max=[1-9]'
RUN set -e; for pass in generate use; do \
      dir=out; if [ "$pass" = generate ]; then dir=out-pgo-gen; fi; \
      flags="$dir/src/core/CMakeFiles/jnext_core.dir/flags.make"; \
      link="$dir/CMakeFiles/jnext.dir/link.txt"; \
      grep -E '^CXX_FLAGS = .* -flto(=[^ ]+)?( |$)' "$flags"; \
      grep -oE ' -flto(=[^ ]+)?( |$)' "$link"; \
      grep -E "emulator[.]cpp[.]o_OPTIONS = .*-fprofile-$pass=/build/out-pgo-profile;" "$flags"; \
      grep -oF -- "-fprofile-$pass=/build/out-pgo-profile" "$link"; \
    done
RUN cmake --install out --prefix /stage --strip

FROM toolchain
RUN apk add --no-cache imagemagick libcurl libpng sdl3
COPY --from=build /stage/bin/jnext /usr/local/bin/
COPY --from=build /stage/share/doc/jnext/LICENSE /usr/local/share/doc/jnext/
COPY --from=build /stage/share/doc/jnext/licenses/ /usr/local/share/doc/jnext/licenses/
RUN jnext --version && compare -version
