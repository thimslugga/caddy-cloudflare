# Development

## Set up

Install the pinned tools, the Python environment, and the Vale styles, then
install the Git hooks:

```shell
mise install
uv sync --frozen
vale sync
prek install --hook-type pre-commit --hook-type commit-msg --hook-type pre-push
```

`mise install` reads `.mise.toml`. `uv sync` reads `uv.lock`. `vale sync` reads
the package list in `.vale.ini` and writes `.github/styles`. Only
`.github/styles/config/vocabularies` is tracked, because it holds the project
terms Vale accepts.

## Run the checks

```shell
just check
```

`just check` runs `uv sync`, `vale sync`, both prek stages with `--all-files`,
a shellcheck pass over the `just build` recipe, and `git diff --check`. CI runs
the same recipe. When you run it locally, note that:

- `--all-files` covers tracked files only. Run `git add` on new files first,
  or the hooks skip them.
- Some hooks fix files in place, such as `ruff --fix` and the whitespace
  fixers. Review the result with `git diff`.

Run one hook with `prek run <hook-id> --all-files`. List the ids with
`prek list`.

## Hook stages

| Stage | Runs | Purpose |
| --- | --- | --- |
| pre-commit | Fixers, linters, staged-only gitleaks | Fast feedback on changed files |
| commit-msg | Vale on the commit message | Conventional Commits |
| pre-push | `pytest`, `vale .`, gitleaks on the working tree | Slower checks |
| CI | `just check`, then the image build, smoke tests, and scan | The gate for merging |

Hooks can be skipped with `--no-verify`, so CI is the check that counts.
`prek.toml` is the only file that maps files to tools.

## Tool configuration

Each tool keeps its rules and exclusions in its own file. Do not put them in
hook arguments or `justfile` flags.

| Tool | Checks | Configuration |
| --- | --- | --- |
| `ruff`, `ty`, `pytest` | Python in `scripts/` | `pyproject.toml` |
| `rumdl` | Markdown layout | `.rumdl.toml` |
| `vale` | Markdown prose | `.vale.ini`, `.github/styles/config` |
| `vale` | Commit messages | `.vale-commit.ini` |
| `ryl` | YAML | `.ryl.toml` |
| `actionlint` | GitHub workflows | none |
| `hadolint` | Containerfiles | none |
| `just --fmt` | The justfile | none |
| `editorconfig-checker` | Indentation, line endings, whitespace | `.editorconfig` |
| `gitleaks` | Secrets | `.gitleaks.toml` |
| `git-cliff` | Release note drafts | `cliff.toml` |

## Commit messages

Commits follow [Conventional Commits](https://www.conventionalcommits.org/).
The commit-msg hook checks the type, the imperative mood, and the blank line
after the subject. It accepts these types: `build`, `chore`, `ci`, `docs`,
`feat`, `fix`, `perf`, `refactor`, `revert`, `style`, and `test`.

```text
feat(image): register hybrid ML-KEM curve names
fix(ci): invoke caddy explicitly in image tests
docs: describe the hook stages
```

Git writes `Merge`, `Revert`, `fixup!`, and `squash!` subjects itself. The
hook skips those subjects. `git cliff --unreleased` drafts release notes from commits
that follow the format. Commits with other types do not appear in the draft.

## Build the image

Use `just build` for a local image. It builds with Podman and never pushes.
Set `CONTAINER_ENGINE=docker` to use Docker instead. Do not set
`CONTAINER_HOST`. Podman reads it as a remote connection URL.

Run the image checks that CI runs against the image you built:

```shell
just build
just verify-image
just scan-image
```

`verify-image` checks the Caddy version, the plugin and patch modules, the OCI
labels, two Caddyfiles, and an HTTP response. `scan-image` runs Trivy with
`.trivyignore`. `verify-example` does the same version check for an example
image. CI calls the same recipes. A local pass predicts the CI result, except for
the arm64 build and publishing.

CI builds and tests the primary image for amd64 only. The arm64 image is built
for the first time by the release workflow. The example Containerfiles build in
a separate workflow, `examples.yml`, on demand with
`gh workflow run examples.yml`. The Containerfile copies
`patches/` into the builder stage. Each module in `patches/` works around a gap
in upstream Caddy and names the change that makes it unnecessary. See
[`patches/README.md`](../patches/README.md).

## Branch ruleset

`.github/rulesets/main.json` defines the ruleset for the default branch. Apply it
with `just apply-ruleset`, which creates the ruleset or updates it in place. It
needs the `gh` CLI logged in with admin access to the repository.

Force pushes and deletion of the branch are blocked. Changes need a pull request,
with no approvals required, and the `Static checks` and `Build and test primary
image` jobs must pass. Repository admins can bypass these rules through a pull
request only. The `Examples` workflow is not required, because it runs only for
some changes. To change the rules, edit the file and run the recipe again.

## Dependency updates

Dependabot opens weekly pull requests for Docker images, GitHub Actions, and
Python packages in `uv.lock`. These pins have no Dependabot support and need a
manual update:

- Tool versions in `.mise.toml`
- Vale package URLs and digests in `.vale.ini`
- The Cloudflare DNS and caddy-security module versions in each Containerfile
- The `--replace` pins in each Containerfile, which raise Go dependencies to
  versions that fix published advisories
- The `.trivyignore` entries, which expire on the date written beside each one

See [`RELEASING.md`](RELEASING.md) for dependency updates, version tags,
publication, and rollback.

## References

- [Caddy Server](https://caddyserver.com/)
- [Caddy Server Releases](https://github.com/caddyserver/caddy/releases)
- [Caddy Docker Image](https://hub.docker.com/r/caddy/caddy)
- [Cloudflare DNS Plugin](https://github.com/caddy-dns/cloudflare)
- [caddy-security](https://github.com/greenpau/caddy-security)
