# Alpine example

This Containerfile builds the same image as `container/Containerfile` on the
Alpine variants of the upstream Caddy images. It has the same modules and the
same patch. It is built by CI on demand and is not published as a supported tag.

Build it from the repository root. The build context is the repository root,
because the Containerfile copies `patches/`:

```shell
podman build \
  --build-arg CADDY_RELEASE="$(<CADDY_VERSION)" \
  --build-arg IMAGE_VERSION=example-alpine \
  --file docs/examples/alpine/Containerfile \
  --tag caddy-cloudflare:alpine \
  .
```

Check the result with `just verify-example alpine caddy-cloudflare:alpine`.
