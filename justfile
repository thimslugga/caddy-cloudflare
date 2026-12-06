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

[doc("Verify a built image: version, modules, labels, Caddyfiles, and a smoke test")]
[script("bash")]
verify-image image=dev_tag image_version="dev" revision="":
    set -Eeuo pipefail

    # Unquoted on purpose, so a value such as "sudo podman" splits into words.
    engine="{{ container_engine }}"
    image="{{ image }}"
    expected_release="{{ caddy_version }}"
    workdir="$(mktemp -d)"
    container_id=""
    cleanup() {
      if [[ -n "${container_id}" ]]; then
        ${engine} rm --force "${container_id}" >/dev/null 2>&1 || true
      fi
      rm -rf -- "${workdir}"
    }
    trap cleanup EXIT

    fail() {
      printf 'FAIL: %s\n' "$1" >&2
      exit 1
    }

    printf '== binary version and modules\n'
    actual_version="$(${engine} run --rm --entrypoint caddy "${image}" version)"
    [[ "${actual_version}" == "v${expected_release}"* ]] \
      || fail "expected v${expected_release}, got ${actual_version}"

    build_info="$(${engine} run --rm --entrypoint caddy "${image}" build-info)"
    cloudflare_version="$(sed -n 's/^ARG CLOUDFLARE_PLUGIN_VERSION=//p' container/Containerfile)"
    security_version="$(sed -n 's/^ARG CADDY_SECURITY_VERSION=//p' container/Containerfile)"
    grep -Eq "github.com/caddy-dns/cloudflare[[:space:]]+${cloudflare_version//./\\.}" \
      <<< "${build_info}" || fail "cloudflare ${cloudflare_version} is missing"
    grep -Eq "github.com/greenpau/caddy-security[[:space:]]+${security_version//./\\.}" \
      <<< "${build_info}" || fail "caddy-security ${security_version} is missing"
    grep -Eq 'github.com/thimslugga/caddy-cloudflare/patches/curves[[:space:]]' \
      <<< "${build_info}" || fail "the curves patch is missing"

    printf '== OCI labels\n'
    label() {
      ${engine} image inspect --format "{{{{ index .Config.Labels \"$1\" }}" "${image}"
    }
    [[ "$(label org.opencontainers.image.version)" == "{{ image_version }}" ]] \
      || fail "image version label is not {{ image_version }}"
    [[ "$(label io.caddy.version)" == "${expected_release}" ]] \
      || fail "io.caddy.version label is not ${expected_release}"
    [[ -n "$(label org.opencontainers.image.created)" ]] \
      || fail "created label is empty"
    if [[ -n "{{ revision }}" ]]; then
      [[ "$(label org.opencontainers.image.revision)" == "{{ revision }}" ]] \
        || fail "revision label is not {{ revision }}"
    fi

    printf '== Caddyfiles\n'
    validate() {
      local output
      if ! output="$(${engine} run --rm --entrypoint caddy "${@:2}" \
        --volume "$1:/etc/caddy/Caddyfile:ro,z" "${image}" \
        validate --config /etc/caddy/Caddyfile --adapter caddyfile 2>&1)"; then
        printf '%s\n' "${output}" >&2
        return 1
      fi
    }
    cat > "${workdir}/curves.Caddyfile" <<'CADDYFILE'
    :8443 {
      tls internal {
        curves secp384r1mlkem1024 secp256r1mlkem768 x25519mlkem768 secp384r1
      }
      respond ok
    }
    CADDYFILE
    chmod 644 "${workdir}/curves.Caddyfile"
    validate "${workdir}/curves.Caddyfile" || fail "the curves Caddyfile is invalid"
    validate "${PWD}/docs/examples/caddy/Caddyfile" \
      --env CF_API_TOKEN=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA \
      || fail "the supported example Caddyfile is invalid"

    printf '== HTTP smoke test\n'
    container_id="$(${engine} run --detach --entrypoint caddy \
      --publish 127.0.0.1::8080 "${image}" respond --listen :8080 --body ok)"
    host_port="$(${engine} port "${container_id}" 8080/tcp | head -n 1 | sed 's/.*://')"
    for _ in {1..15}; do
      if [[ "$(curl --fail --silent "http://127.0.0.1:${host_port}" || true)" == "ok" ]]; then
        printf 'all checks passed\n'
        exit 0
      fi
      sleep 1
    done
    ${engine} logs "${container_id}" >&2
    fail "Caddy did not return the expected response"

[doc("Scan a built image with Trivy, using .trivyignore")]
[script("bash")]
scan-image image=dev_tag:
    set -Eeuo pipefail

    workdir="$(mktemp -d)"
    trap 'rm -rf -- "${workdir}"' EXIT
    {{ container_engine }} save --output "${workdir}/image.tar" "{{ image }}"
    trivy image \
      --exit-code 1 \
      --ignore-unfixed \
      --no-progress \
      --scanners vuln \
      --severity HIGH,CRITICAL \
      --input "${workdir}/image.tar"

[doc("Verify a built example image; name is alpine or rootless")]
[script("bash")]
verify-example name image:
    set -Eeuo pipefail

    # Unquoted on purpose, so a value such as "sudo podman" splits into words.
    engine="{{ container_engine }}"
    expected_release="{{ caddy_version }}"
    workdir="$(mktemp -d)"
    container_id=""
    cleanup() {
      if [[ -n "${container_id}" ]]; then
        ${engine} rm --force "${container_id}" >/dev/null 2>&1 || true
      fi
      rm -rf -- "${workdir}"
    }
    trap cleanup EXIT

    actual_version="$(${engine} run --rm --entrypoint caddy "{{ image }}" version)"
    if [[ "${actual_version}" != "v${expected_release}"* ]]; then
      printf 'FAIL: expected v%s, got %s\n' "${expected_release}" "${actual_version}" >&2
      exit 1
    fi

    if [[ "{{ name }}" != "rootless" ]]; then
      printf 'example {{ name }}: version ok\n'
      exit 0
    fi

    printf '%s\n' 'https://localhost {' '  respond "ok"' '}' > "${workdir}/Caddyfile"
    chmod 644 "${workdir}/Caddyfile"
    container_id="$(${engine} run --detach \
      --publish 127.0.0.1::80 --publish 127.0.0.1::443 \
      --volume "${workdir}/Caddyfile:/etc/caddy/Caddyfile:ro,z" "{{ image }}")"
    http_port="$(${engine} port "${container_id}" 80/tcp | head -n 1 | sed 's/.*://')"
    https_port="$(${engine} port "${container_id}" 443/tcp | head -n 1 | sed 's/.*://')"
    for _ in {1..20}; do
      http_status="$(curl --output /dev/null --silent \
        --resolve "localhost:${http_port}:127.0.0.1" \
        --write-out '%{http_code}' "http://localhost:${http_port}" || true)"
      https_response="$(curl --fail --insecure --silent \
        --resolve "localhost:${https_port}:127.0.0.1" \
        "https://localhost:${https_port}" || true)"
      if [[ "${http_status}" == "308" && "${https_response}" == "ok" ]]; then
        printf 'example rootless: listeners ok\n'
        exit 0
      fi
      sleep 1
    done
    ${engine} logs "${container_id}" >&2
    printf 'FAIL: the rootless listeners did not respond\n' >&2
    exit 1

[doc("Create or update the main branch ruleset from .github/rulesets/main.json")]
[script("bash")]
apply-ruleset:
    set -Eeuo pipefail

    file=".github/rulesets/main.json"
    repo="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
    name="$(jq -r .name "${file}")"
    id="$(gh api "repos/${repo}/rulesets" --jq ".[] | select(.name == \"${name}\") | .id")"
    if [[ -n "${id}" ]]; then
      printf 'Updating ruleset %s (%s) in %s\n' "${name}" "${id}" "${repo}"
      gh api --method PUT "repos/${repo}/rulesets/${id}" --input "${file}" --silent
    else
      printf 'Creating ruleset %s in %s\n' "${name}" "${repo}"
      gh api --method POST "repos/${repo}/rulesets" --input "${file}" --silent
    fi
