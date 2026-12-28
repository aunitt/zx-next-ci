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

# SDL-only release for headless scripts. No Qt, debugger or SD card required.
RUN cmake -S source -B out -DCMAKE_BUILD_TYPE=Release \
      -DENABLE_QT_UI=OFF -DENABLE_DEBUGGER=OFF -DENABLE_TESTS=OFF \
      -DJNEXT_WERROR=OFF -DJNEXT_ENABLE_LTO=ON
# CMake can fall back to a non-LTO build. Require LTO on the core and final link.
RUN grep -E '^CXX_FLAGS = .* -flto(=[^ ]+)?( |$)' out/src/core/CMakeFiles/jnext_core.dir/flags.make \
    && grep -E ' -flto(=[^ ]+)?( |$)' out/CMakeFiles/jnext.dir/link.txt
ARG JOBS=4
RUN cmake --build out --target jnext --parallel "$JOBS" \
    && cmake --install out --prefix /stage --strip

FROM toolchain
RUN apk add --no-cache imagemagick libcurl libpng sdl3
COPY --from=build /stage/bin/jnext /usr/local/bin/
COPY --from=build /stage/share/doc/jnext/LICENSE /usr/local/share/doc/jnext/
COPY --from=build /stage/share/doc/jnext/licenses/ /usr/local/share/doc/jnext/licenses/
RUN jnext --version && compare -version
