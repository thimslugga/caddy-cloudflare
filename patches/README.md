# Patches

Go modules that work around gaps in upstream Caddy. These are not diff files.
The Containerfiles copy this directory into the builder stage and pass each module
to `xcaddy build` with `--with <module>=<path>`.

Each module links to the upstream change that makes it unnecessary. Delete a
module and its `--with` flag when a stable Caddy release includes that change.

- `curves/`: accepts the `secp256r1mlkem768` and `secp384r1mlkem1024` names in
  the Caddyfile `curves` option (caddyserver/caddy#8497).
