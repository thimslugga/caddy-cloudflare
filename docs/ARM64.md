# Restore the arm64 image

The image is built for `linux/amd64` only. The arm64 build was removed because
it was slow. This guide records what was removed, so it can be added back.

## What was removed

| File | Removed |
| --- | --- |
| `.github/workflows/release.yml` | The QEMU install step, `platforms: linux/amd64,linux/arm64`, and `linux/arm64` in the release notes |
| `.github/workflows/ci.yml` | The QEMU install step and the `Verify multi-platform build` step |
| `.github/workflows/examples.yml` | The QEMU install step and the `Verify multi-platform example build` step |
| `README.md`, `docs/RELEASING.md`, `docs/DEVELOPMENT.md` | Text that named arm64 as a published or tested platform |
| `CHANGELOG.md` | An entry that says the arm64 image is no longer built |

The removals are in commits `e1377cc` (CI and examples) and `87e9d61` (release
and docs). The earlier files are in git history:

```shell
git show a206f08:.github/workflows/ci.yml
```

The Containerfiles, the `patches/` module, and the `--replace` pins stay as
they are. The base images are pinned by manifest list digest, which covers both
architectures.

## Restore the release build

1. In `.github/workflows/release.yml`, add this step before `Generate image
   metadata`:

   ```yaml
   - name: Install QEMU user emulation
     shell: bash
     run: |
       sudo apt-get update
       sudo apt-get install --yes qemu-user-binfmt
   ```

2. In the `Build image` step, add `platforms: linux/amd64,linux/arm64` between
   `oci: true` and `squash: false`.

3. In the `Create GitHub Release` step, change the platforms line in the release
   notes to `- Platforms: linux/amd64, linux/arm64`.

## Restore the CI check

1. In `.github/workflows/ci.yml`, add the QEMU install step from the previous
   section to the `image` job, after `Install project tools`.

2. Add this step at the end of the `image` job:

   ```yaml
   - name: Verify multi-platform build
     uses: redhat-actions/buildah-build@719e3c40d8af9790c23eca13f7daa339f2867034 # v3.1.0
     with:
       build-args: |
         BUILD_DATE=${{ steps.build.outputs.created }}
         CADDY_RELEASE=${{ steps.build.outputs.caddy_version }}
         IMAGE_VERSION=${{ steps.build.outputs.image_version }}
         VCS_REF=${{ github.sha }}
       containerfiles: container/Containerfile
       context: .
       image: caddy-cloudflare
       oci: true
       platforms: linux/amd64,linux/arm64
       squash: false
       tags: multiarch
   ```

The examples workflow had the same step, with `containerfiles:
docs/examples/${{ matrix.name }}/Containerfile`, `image: caddy-example`, and
`tags: ${{ matrix.name }}-multiarch`. Before the examples moved into their own
directories, the path was `docs/examples/dockerfile/${{ matrix.containerfile }}`.

## Restore the documentation

1. In `README.md`, change the first sentence back to "A multi-architecture Caddy
   container image" and add `linux/arm64` to the platforms line.
2. In `docs/RELEASING.md`, add `linux/arm64` to the published platforms.
3. In `docs/DEVELOPMENT.md`, update the paragraph about CI building for amd64
   only.
4. Add a `CHANGELOG.md` entry that says the arm64 image is published again.

## Problems to expect

- **`qemu-user-static` is gone.** The `ubuntu-latest` runner is Ubuntu 26.04, and
  `apt install qemu-user-static` fails there with no installation candidate. The
  static emulators now come in the `qemu-user`, and `qemu-user-binfmt` registers them
  with the kernel.
- **Emulation inside Podman is untested.** The `qemu-user-binfmt` package has not
  been run in this project's CI. Builds inside containers need the kernel to load
  the emulator when the binfmt entry is registered. If the arm64 build fails with
  `exec format error` or a missing interpreter, `docker/setup-qemu-action`
  registers the emulators that way. An earlier version of the workflow used
  `docker/setup-qemu-action@99012661954931238ded8c8b007157a8430204e1` (v4.4.0)
  with `platforms: arm64`. It also was not run to completion here.
- **Native runners avoid emulation.** GitHub offers arm64 runners that build
  without QEMU. Check the current runner label in GitHub's documentation before
  using one.
- **The publish step is untested.** `push-to-registry` pushing a manifest list,
  and `skopeo copy --all` copying it for the stable tags, have not been run with a
  two-architecture image.
- **Scans cover one architecture.** `just scan-image` scans the image for the
  host architecture. A published manifest list holds an image for each
  architecture, and each can have different findings.
