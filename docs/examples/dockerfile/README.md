# Containerfile examples

The project `container/Containerfile` defines the published image. These Containerfiles
show Alpine based and non-root variants and are built by CI as examples. They
are not published as separate supported tags.

Build an example from the repository root:

```shell
podman build \
  --build-arg CADDY_RELEASE="$(<CADDY_VERSION)" \
  --build-arg IMAGE_VERSION=example-rootless \
  --file docs/examples/dockerfile/Containerfile.rootless \
  --tag caddy-cloudflare:rootless \
  .
```
