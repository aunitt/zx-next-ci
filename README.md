# ZX Next CI

[![Alpine build](https://github.com/aunitt/zx-next-ci/actions/workflows/test.yml/badge.svg)](https://github.com/aunitt/zx-next-ci/actions/workflows/test.yml)

Build ZX Spectrum Next programs with [z88dk](https://github.com/z88dk/z88dk), run them in [JNEXT](https://github.com/jorgegv/jnext) and check screenshots with ImageMagick. The [workflow](.github/workflows/test.yml) builds and tests Linux images on native AMD64 and ARM64 runners. It does not publish images.

## Try it

From this checkout with Docker running, run

```sh
docker build -t zx-next-ci:test .
docker run --rm --network none -v "$PWD/tests:/tests:ro" zx-next-ci:test sh /tests/smoke.sh
```

The build needs internet access. Use `--build-arg JOBS=2` to reduce compiler memory use on smaller machines.

The [smoke test](tests/smoke.sh) compiles a [small C program](tests/smoke.c) with ZSDCC, loads the resulting NEX in headless JNEXT without an SD card and captures frame 12. ImageMagick checks every pixel against a green screen with a black border. Zero differing pixels and exit status 0 mean it passed.

To run your own project, mount its directory at the image's working directory, `/src`. For a project with a Makefile that runs its tests via `make test`, run this from the project root. The container will write build outputs there.

```sh
docker run --rm --network none --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$PWD:/src" zx-next-ci:test make test
```

## Build inputs

- The [Dockerfile](Dockerfile) pins the multi-platform z88dk image by digest (revision `3e7b1f9af0`, Alpine 3.25.1).
- The builder verifies the SHA-256 of the [JNEXT 1.5.46 source archive](https://github.com/jorgegv/jnext/releases/tag/v1.5.46), which includes its submodules. It builds the SDL version without the Qt UI or interactive debugger. Scripted screenshots work through the headless interface.
- The final stage starts from the same z88dk image, installs ImageMagick and runtime libraries, and copies the emulator and its licence notices. CMake and the JNEXT source tree stay in the builder.
- Alpine package revisions can change between builds. For repeatable downstream runs, pin a tested image by its digest once one is published.
