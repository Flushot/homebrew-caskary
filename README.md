# homebrew-caskary

Homebrew tap for packages served from [caskary](https://caskary.dev).

The tap is a git repository because `brew tap` is a `git clone` — caskary serves
the artifacts, not the tap.

## Install

```sh
brew tap flushot/caskary
brew install lyrics-plus-genius
```

## Packages

### `lyrics-plus-genius`

Genius annotations layered onto Spotify's synced lyrics, as a drop-in replacement
for spicetify's bundled `lyrics-plus` custom app. An annotation appears when the
active line matches one, and nothing otherwise.

Source: [`Flushot/spicetify-cli`, branch `genius-sync`](https://github.com/Flushot/spicetify-cli/tree/genius-sync).

Full setup — requirements, pointing spicetify at it, enabling translation, the
development loop, and removal — is in
[`INSTALL.md`](https://github.com/Flushot/spicetify-cli/blob/genius-sync/CustomApps/lyrics-plus/INSTALL.md)
beside the app.

Installing does not modify spicetify — the package lands in `share/` and you point
spicetify at it. A user-level custom app shadows the one bundled with the CLI, so
stock `spicetify-cli` stays installed and untouched. `brew info lyrics-plus-genius`
prints the exact commands.

## Releasing

`script/release.sh` is the single source of truth. CI calls the same script, so a
CI build and a local build cannot drift.

### Setup

Credentials load through [direnv](https://direnv.net). `.envrc` is committed and
holds non-secret config; it sources `.envrc-personal`, which is gitignored and
holds the tokens.

```sh
cp .envrc-personal.example .envrc-personal
$EDITOR .envrc-personal
direnv allow
```

Two tokens, easy to confuse — both are caskary credentials but they address
different planes:

| Variable | Prefix | Used by |
|---|---|---|
| `CASKARY_TOKEN` | `csk_c_` | the `caskary` CLI, for repo administration |
| `CASKARY_PUBLISH_TOKEN` | `csk_` | `script/release.sh`, to PUT the tarball |

Mint the publish token scoped to the one repository it needs:
`caskary auth token --repo <repo>`.

### Running

```sh
# build only — prints the sha256, leaves the formula alone
./script/release.sh 0.1.0 genius-sync

# publish and point the formula at it (env comes from direnv)
./script/release.sh 0.1.0 genius-sync --commit
```

Dry run by default; `--commit` records the formula change.

In CI, run the **Release** workflow (`workflow_dispatch`) with a version and a fork
ref. It needs the `CASKARY_PUBLISH_TOKEN` secret and the `CASKARY_REPO` variable.

### Reproducibility

The tarball is byte-reproducible, so rebuilding an unchanged ref yields the same
`sha256` and the formula does not churn. Two things have to be pinned for that to
hold, and both were found by rebuilding and comparing rather than by reading:

- **`--mtime`.** `<commit>:<subtree>` resolves to a *tree*, and `git archive` stamps
  tree entries with the **current time** — committer time is only used when the
  argument is a commit or tag. The script pins entries to the commit's own timestamp.
- **`gzip -n`.** gzip writes wall-clock time into its header otherwise.

Verify with two runs a few seconds apart; the `sha256` must match. Check across a
second boundary — back-to-back runs can agree by accident and hide the problem.
