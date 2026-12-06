#!/usr/bin/env just --justfile

set unstable
set dotenv-load
set shell := ["bash", "-euo", "pipefail", "-c"]

caddy_version := trim(read("CADDY_VERSION"))
registry := env("REGISTRY", "ghcr.io")
image_name := env("IMAGE_NAME", "thimslugga/caddy-cloudflare")
image := registry + "/" + image_name
dev_tag := image + ":dev"
container_engine := env("CONTAINER_ENGINE", "podman")

[default]
[doc("List available recipes")]
help:
    @just --list

[doc("Run all local static checks")]
check:
    uv sync --frozen
    vale sync
    prek run --all-files
    prek run --all-files --hook-stage pre-push
    just --dry-run build 2>&1 | shellcheck --shell=bash -
    git diff --check

[doc("Print the configured Caddy version")]
show-version:
    @printf '%s\n' "{{ caddy_version }}"

[doc("Print the latest stable Caddy version")]
latest-version:
    @scripts/get-caddy-release.py

[private]
[script("bash")]
validate-version candidate=caddy_version:
    set -Eeuo pipefail

    readonly candidate="{{ candidate }}"
    if [[ ! "${candidate}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      printf 'Invalid Caddy version: %s\n' "${candidate}" >&2
      exit 1
    fi

[doc("Build the primary image without publishing it")]
[script("bash")]
build tag=dev_tag: (validate-version caddy_version)
    set -Eeuo pipefail

    build_date="$(git show -s --format=%cI HEAD)"
    readonly build_date
    revision="$(git rev-parse HEAD)"
    readonly revision
    {{ container_engine }} build \
      --file container/Containerfile \
      --build-arg "BUILD_DATE=${build_date}" \
      --build-arg "CADDY_RELEASE={{ caddy_version }}" \
      --build-arg "IMAGE_VERSION=dev" \
      --build-arg "VCS_REF=${revision}" \
      --tag "{{ tag }}" \
      .
