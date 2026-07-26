#!/usr/bin/env bash
#
# Build the lyrics-plus-genius tarball, publish it to caskary, and point the
# formula at it. The single source of truth for a release — CI calls this same
# script, so a CI build and a local build cannot drift.
#
#   script/release.sh <version> <fork-ref> [--commit]
#
# Dry run by default: builds, hashes, rewrites the formula, prints the diff, and
# leaves the change uncommitted.
#
# Environment:
#   CASKARY_HOST   registry host          (default: chris.cask.caskary.dev)
#   CASKARY_REPO   generic repository     (unset → skip publish, build only)
#   CASKARY_PUBLISH_TOKEN  publish credential     (required only when publishing)
#   FORK_URL       source repo            (default: the spicetify fork)

set -euo pipefail

PKG="lyrics-plus-genius"
APP_SUBTREE="CustomApps/lyrics-plus"
FORK_URL="${FORK_URL:-https://github.com/Flushot/spicetify-cli.git}"
CASKARY_HOST="${CASKARY_HOST:-chris.cask.caskary.dev}"
CASKARY_REPO="${CASKARY_REPO:-}"

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
formula="${repo_root}/Formula/${PKG}.rb"

die() {
  echo "error: $*" >&2
  exit 1
}

usage() {
  sed -n '3,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit "${1:-1}"
}

commit=false
args=()
for arg in "$@"
do
  case "${arg}" in
    --commit) commit=true ;;
    -h | --help) usage 0 ;;
    -*) die "unknown flag: ${arg}" ;;
    *) args+=("${arg}") ;;
  esac
done

[[ ${#args[@]} -eq 2 ]] || usage
version="${args[0]}"
fork_ref="${args[1]}"

[[ -f "${formula}" ]] || die "no formula at ${formula}"

asset="${PKG}-${version}.tar.gz"

workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT

echo "==> cloning ${FORK_URL} at ${fork_ref}"
# GitHub does not serve `git archive --remote`, so this is a clone rather than a
# remote archive. Shallow: only the one ref's tree is needed.
git clone --quiet --depth 1 --branch "${fork_ref}" "${FORK_URL}" "${workdir}/src" 2>/dev/null ||
  die "could not clone ${FORK_URL} at ref '${fork_ref}'"

resolved="$(git -C "${workdir}/src" rev-parse HEAD)"
echo "    ${resolved}"

[[ -d "${workdir}/src/${APP_SUBTREE}" ]] || die "${APP_SUBTREE} missing at ${fork_ref}"

echo "==> building ${asset}"
# Two independent sources of nondeterminism, both must be pinned or the sha256
# changes on every rebuild and the formula is invalidated for no reason:
#
#   1. `<commit>:<subtree>` resolves to a *tree*, and git stamps entries with the
#      current time for a tree (committer time is only used for a commit or tag).
#      `--mtime` pins it to this commit's own timestamp.
#   2. gzip writes wall-clock time into its header unless given `-n`.
mtime="$(git -C "${workdir}/src" show -s --format=%cI HEAD)"
echo "    mtime ${mtime}"
git -C "${workdir}/src" archive \
  --format=tar \
  --mtime="${mtime}" \
  --prefix="${PKG}-${version}/" \
  "HEAD:${APP_SUBTREE}" |
  gzip -n >"${workdir}/${asset}"

sha256="$(shasum -a 256 "${workdir}/${asset}" | cut -d' ' -f1)"
size="$(wc -c <"${workdir}/${asset}" | tr -d ' ')"
echo "    sha256 ${sha256}"
echo "    ${size} bytes"

if [[ -z "${CASKARY_REPO}" ]]
then
  # Without the repository name there is no real URL to write, and a formula
  # rewritten with an empty path segment is worse than one left alone.
  echo "==> CASKARY_REPO unset — build only, formula untouched"
  echo
  echo "    set CASKARY_REPO to publish and update the formula:"
  echo "      CASKARY_REPO=<repo> CASKARY_PUBLISH_TOKEN=<token> $0 ${version} ${fork_ref}"
  exit 0
fi

url="https://${CASKARY_HOST}/${CASKARY_REPO}/generic/${PKG}/${version}/${asset}"

if [[ -n "${CASKARY_PUBLISH_TOKEN:-}" ]]
then
  echo "==> publishing to ${url}"
  code="$(curl -sS -o /dev/null -w '%{http_code}' \
    -X PUT \
    -H "Authorization: Bearer ${CASKARY_PUBLISH_TOKEN}" \
    -H "Content-Type: application/gzip" \
    --data-binary "@${workdir}/${asset}" \
    "${url}")"
  [[ "${code}" =~ ^2 ]] || die "publish failed: HTTP ${code}"
  echo "    HTTP ${code}"
else
  echo "==> no CASKARY_PUBLISH_TOKEN — skipping upload, still pointing the formula at ${url}"
fi

echo "==> updating $(basename "${formula}")"
tmp="${workdir}/formula.rb"
# Rewrite in place via temp file: `sed -i` differs between BSD and GNU, and this
# script runs on both a Mac and CI.
sed -e "s|^\(  url \).*|\1\"${url}\"|" \
  -e "s|^\(  sha256 \).*|\1\"${sha256}\"|" \
  "${formula}" >"${tmp}"
mv "${tmp}" "${formula}"

if ! git -C "${repo_root}" ls-files --error-unmatch "${formula}" >/dev/null 2>&1
then
  # An untracked formula produces no `git diff`, which would otherwise read as
  # "nothing changed" when in fact nothing is being compared.
  echo "    formula is untracked — commit it once before diffs are meaningful"
elif git -C "${repo_root}" diff --quiet -- "${formula}"
then
  echo "    no change — formula already points at this build"
else
  git -C "${repo_root}" --no-pager diff -- "${formula}"
fi

if [[ "${commit}" == true ]]
then
  if git -C "${repo_root}" diff --quiet -- "${formula}"
  then
    echo "==> nothing to commit"
  else
    git -C "${repo_root}" add "${formula}"
    git -C "${repo_root}" commit --quiet -m "${PKG} ${version} (spicetify ${fork_ref} @ ${resolved:0:12})"
    echo "==> committed"
  fi
else
  echo
  echo "dry run — re-run with --commit to record the change"
fi
