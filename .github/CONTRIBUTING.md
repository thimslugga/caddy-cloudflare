# Contributing

Before starting a change, search existing [issues][issues] and
[pull requests][pull-requests]. Open an issue when a change needs design or
scope discussion.

## Development checks

Install the pinned project tools, the Vale styles, and the Git hooks, then run
the complete local check:

```shell
mise install
uv sync --frozen
vale sync
prek install --hook-type pre-commit --hook-type commit-msg --hook-type pre-push
just check
```

Write commit messages in the [Conventional Commits](https://www.conventionalcommits.org/)
format, such as `fix(ci): invoke caddy explicitly in image tests`. The
commit-msg hook checks them. See [the development guide](../docs/DEVELOPMENT.md)
for the hook stages and tool configuration.

Container changes should also pass `just build` on a host with Podman. Pull
requests build the primary image, verify its Caddy version and
modules, validate the example Caddyfile, run a smoke test, and scan the image.

Keep `CADDY_VERSION`, dependency pins, and documentation synchronized. Do not
add secrets, Cloudflare tokens, or private hostnames to examples or test data.

[issues]: https://github.com/thimslugga/caddy-cloudflare/issues
[pull-requests]: https://github.com/thimslugga/caddy-cloudflare/pulls
