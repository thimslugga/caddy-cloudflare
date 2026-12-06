# Rootless example

This Containerfile builds the image with a non-root user. Caddy runs as UID and
GID 443 and keeps its state in `/config` and `/data`. The Caddy binary has the
`NET_BIND_SERVICE` capability set, which lets the user bind ports 80 and 443. It is
built by CI on demand and is not published as a supported tag.

Build it from the repository root. The build context is the repository root,
because the Containerfile copies `patches/`:

```shell
podman build \
  --build-arg CADDY_RELEASE="$(<CADDY_VERSION)" \
  --build-arg IMAGE_VERSION=example-rootless \
  --file docs/examples/rootless/Containerfile \
  --tag caddy-cloudflare:rootless \
  .
```

Check the result with `just verify-example rootless caddy-cloudflare:rootless`.
That recipe also confirms that HTTP redirects to HTTPS and that HTTPS answers.
