# AGENTS.md - Guidelines for AI agents

## Overview

This repository builds `ghcr.io/thimslugga/caddy-cloudflare`. It is a Caddy
container image for `linux/amd64` with the Cloudflare DNS and caddy-security
modules and one local patch. Podman and Buildah build it. A workflow publishes
it to GHCR when a tag named `vX.Y.Z-rN` is pushed.

Run `just check` before you commit. Commits follow Conventional Commits, and a
hook checks them. `main` is protected, so changes go through a pull request.

## Project Layout

- `container/Containerfile`: the primary image build
- `patches/curves/`: a Go module that registers two TLS curve names until
  caddyserver/caddy#8497 is released
- `CADDY_VERSION`: the Caddy version that the build and the release workflow read
- `justfile`: recipes for checks, builds, image verification, and the ruleset
- `prek.toml`: the Git hooks and the only mapping from files to checkers
- `scripts/`: the Caddy release lookup script and its tests
- `.github/workflows/`: the CI, examples, and release workflows
- `.github/rulesets/main.json`: the branch ruleset, applied with
  `just apply-ruleset`
- `docs/`: the development, release, arm64, and issue notes

`docs/DEVELOPMENT.md` lists the tools and where each one is configured.

## Examples

- Alpine Containerfile: `docs/examples/alpine`
- Rootless Containerfile: `docs/examples/rootless`
- Podman Quadlet: `docs/examples/quadlet`
- Docker compose: `docs/examples/compose`
- Caddy config: `docs/examples/caddy`
