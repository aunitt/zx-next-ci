# Working on zx-next-ci

- Use a feature branch. Review the diff locally before pushing and open a PR against `main`. Leave merging, release tags and publication to the maintainer.
- Run the Docker build and offline smoke test in [README.md](README.md). Check both native AMD64 and ARM64 jobs on the PR.
- Keep downloads pinned and verified. Keep SD images, distribution archives and training profiles out of Git, release artifacts and the runtime image.
