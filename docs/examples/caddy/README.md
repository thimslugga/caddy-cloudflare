# Caddyfile example

The supported example uses the Cloudflare DNS module included in the image.
Set `CADDY_SITE_ADDRESS` to a hostname in a Cloudflare managed zone and set
`CF_API_TOKEN` to a scoped Cloudflare API token.

Validate it with the project image:

```shell
docker run --rm \
  --env CF_API_TOKEN \
  --env CADDY_SITE_ADDRESS \
  --volume "${PWD}/Caddyfile:/etc/caddy/Caddyfile:ro" \
  ghcr.io/thimslugga/caddy-cloudflare:2.11.9-r1 \
  validate --config /etc/caddy/Caddyfile --adapter caddyfile
```

## Post-quantum key exchange

The image accepts two hybrid curve names that stock Caddy rejects. Use them in
a `tls` block:

```caddyfile
tls {
  curves secp384r1mlkem1024 secp256r1mlkem768 x25519mlkem768 secp384r1
}
```

If the list contains only hybrid curves, every connection uses post-quantum key
exchange, and clients without support cannot connect. Keep a classical curve
such as `secp384r1` in the list unless every client supports hybrid groups.

The Cloudflare Origin CA issuer example was removed because it needs a module
that is absent from this image and has a certificate renewal limitation.
