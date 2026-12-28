# ZX Next CI

[![Alpine build](https://github.com/aunitt/zx-next-ci/actions/workflows/test.yml/badge.svg)](https://github.com/aunitt/zx-next-ci/actions/workflows/test.yml)

Build ZX Spectrum Next programs with [z88dk](https://github.com/z88dk/z88dk), run them in [JNEXT](https://github.com/jorgegv/jnext) and check screenshots with ImageMagick. Docker selects Linux AMD64 or ARM64 automatically from the same [GHCR package](https://github.com/users/aunitt/packages/container/package/zx-next-ci).

## Use a release

```sh
image=ghcr.io/aunitt/zx-next-ci:0.1.2
docker run --rm --network none "$image" jnext --version
docker buildx imagetools inspect "$image" --format '{{.Manifest.Digest}}'
```

For reproducible CI runs, replace `:0.1.2` with `@sha256:…` using the full index digest printed by the last command. The index covers both architectures.

## Build and test locally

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

- The [Dockerfile](Dockerfile) pins the multi-platform z88dk image by digest and checks for build 28293 (revision [`fb660b8914`](https://github.com/z88dk/z88dk/commit/fb660b891432ad15f865be9f0302b5c4a501e866), Alpine 3.25.1).
- The builder verifies the SHA-256 of the [JNEXT 1.5.46 source archive](https://github.com/jorgegv/jnext/releases/tag/v1.5.46), which includes its submodules. It builds the SDL version without the Qt UI or interactive debugger. Scripted screenshots work through the headless interface.
- The Dockerfile requires link-time optimisation (LTO) for the JNEXT core and final executable. It also trains a profile per architecture for profile-guided optimisation (PGO). The published 0.1.2 image has both optimisations off.
- The final stage starts from the same z88dk image, installs ImageMagick and runtime libraries, and copies the emulator and its licence notices. CMake and the JNEXT source tree stay in the builder.
- Alpine package revisions can change between builds. Use a new release version for a rebuild.

## Headless PGO training

Each native builder runs [JNEXT’s PGO build](https://github.com/jorgegv/jnext/blob/v1.5.46/tools/pgo-build.sh) with the same SDL Release settings for both passes. GCC instruments the first binary, then uses the resulting profiles to optimise the second. The build checks for an emulator profile and verifies the compiler and linker flags.

The builder fetches the official NextZXOS 26.11a ZIP using [JNEXT’s pinned distribution and checksum](https://github.com/jorgegv/jnext/blob/v1.5.46/src/core/sdcard_provisioner.cpp). A single Actions job caches the ZIP by SHA-256 for both native runners and retries failed downloads or checksum mismatches. Each builder verifies the ZIP again using JNEXT’s own fetcher. Docker caches the download layer locally. Training runs offline with a disposable SD card created by JNEXT. No personal card is needed.

The [upstream trainer](https://github.com/jorgegv/jnext/blob/v1.5.46/tools/pgo-train.sh) runs headless with `JNEXT_PGO_NO_GUI=1`. We omit the AY, BeanBros audio, beeper tape and MOD player workloads. The build checks for 19 profiled runs, including boot, graphics and a checked DMA run. The seven examples are reserved for benchmarking. The distribution, SD card, profiles and instrumented binary stay out of the runtime image and release artifacts.

## Publish a release

Push a new `vMAJOR.MINOR.PATCH` tag on a commit already on `main`. For example, to release version 0.2.0 from the current main branch, run

```sh
git fetch origin main --tags
git tag v0.2.0 origin/main
git push origin refs/tags/v0.2.0
```

The [release workflow](.github/workflows/publish.yml) calls the [same tests](.github/workflows/test.yml) as a pull request. Native runners build each architecture and save the tested images. Only the publish job has package write access. It uses the repository token, verifies the labels and pushes the two platform tags, then combines them into `0.2.0`. It records the index digest in the run summary.

Two fresh native runners pull that digest anonymously and repeat the smoke test. If verification fails after publication, the tag already exists. Retry the failed verification jobs for a transient failure or publish a fix under a new version.

The workflow rejects an existing release version. There is no floating `latest` tag. Ordinary branch pushes, pull requests and manual test runs cannot publish.
