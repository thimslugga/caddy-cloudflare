# Changelog

This file records user-facing project changes.

## Unreleased

### Added

- Registered the `secp256r1mlkem768` and `secp384r1mlkem1024` TLS curve names
  through a local `patches/curves` module until Caddy supports them upstream.

### Changed

- Updated the project image to Caddy 2.11.9.
- Pinned Caddy modules and base image manifests.
- Added separate CI and tag driven release workflows.
- Repaired and documented Compose, Caddyfile, Containerfile, and Quadlet examples.
- Added image scanning, SBOM generation, and provenance attestations.
- Separated the Caddy version from revisioned image release tags.
- Stopped building and publishing the `linux/arm64` image. The image is now built
  for `linux/amd64` only.
- Moved image builds and CI to Podman and Buildah. `just build` uses Podman, and
  `CONTAINER_ENGINE=docker` selects Docker.
- Renamed the Dockerfiles to Containerfiles and moved the primary one to
  `container/Containerfile`.
- Raised Go dependencies with published security advisories to their fixed
  versions in the image build.

## 2.8.4 - 2024-12-21

- Initial release.
