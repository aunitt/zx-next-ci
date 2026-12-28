# z88dk 3e7b1f9af0, Alpine 3.25.1 (amd64 and arm64)
FROM z88dk/z88dk@sha256:59feb03408d239f04ca91e8538eed8b9debf4f13e6e72678b7adedfb1e8d5dea AS toolchain

FROM toolchain AS build
WORKDIR /build
RUN apk add --no-cache cmake ninja-build curl curl-dev libpng-dev openssl-dev sdl3-dev unzip zlib-dev

# The release archive includes the submodules needed for an offline build.
ARG JNEXT_VERSION=1.5.46
ARG JNEXT_SHA256=7adec24f0a976600f42952e21eec4ac716b165e1a87abd6af97e3b7a8b55dc64
RUN curl -fsSL --retry 3 -o src.zip \
      "https://github.com/jorgegv/jnext/releases/download/v${JNEXT_VERSION}/jnext-${JNEXT_VERSION}-src.zip" \
    && echo "$JNEXT_SHA256  src.zip" | sha256sum -c - \
    && unzip -q src.zip && mv "jnext-$JNEXT_VERSION" source

# SDL-only release for headless scripts. No Qt, debugger or SD card required.
RUN cmake -S source -B out -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DENABLE_QT_UI=OFF -DENABLE_DEBUGGER=OFF -DENABLE_TESTS=OFF \
      -DJNEXT_WERROR=OFF -DJNEXT_ENABLE_LTO=OFF
ARG JOBS=4
RUN cmake --build out --target jnext --parallel "$JOBS" \
    && cmake --install out --prefix /stage --strip

FROM toolchain
RUN apk add --no-cache imagemagick libcurl libpng sdl3
COPY --from=build /stage/bin/jnext /usr/local/bin/
COPY --from=build /stage/share/doc/jnext/LICENSE /usr/local/share/doc/jnext/
COPY --from=build /stage/share/doc/jnext/licenses/ /usr/local/share/doc/jnext/licenses/
RUN jnext --version && compare -version
