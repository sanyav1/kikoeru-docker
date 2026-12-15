#!/usr/bin/env bash
# Release helper for the "-mod" images.
#
# Branch model (same in both forks, sanyav1/kikoeru-express and sanyav1/kikoeru-quasar):
#   alpha   mirror of upstream (Number178) alpha — never commit here
#   mod     our branch: upstream + our modifications; upstream releases are MERGED in
#   feat/*  optional topic branches, merged into mod
# Release tag (forks and this repo): <upstream image tag>-mod<N>, e.g. v0.6.21-20261115-mod1;
# N counts our releases on the same upstream version (mod1, mod2, ...).
#
# Usage:
#   tools/mod.sh merge   <upstream-tag> <express-upstream-commit> <quasar-upstream-commit>
#       update the alpha mirrors, merge the given upstream commits into mod in both submodules,
#       run the i18n check. Stops on conflicts: resolve, commit, re-run.
#   tools/mod.sh release <upstream-tag> <N> [notes.md]
#       tag both submodules' mod HEAD as <upstream-tag>-mod<N>, push mod + tags, commit the
#       submodule bump here, tag it, push -> GitHub Actions builds ghcr.io/<owner>/kikoeru:<tag>-mod<N>;
#       creates the GitHub release: pinned commits + image, then notes.md if given (not
#       stored in the repo; or edit the release on GitHub later), then the LLM disclosure
set -euo pipefail
cd "$(dirname "$0")/.."
SUBS=(kikoeru-express kikoeru-quasar)

die() { echo "error: $*" >&2; exit 1; }
check_tag() { [[ $1 =~ ^v[0-9]+\.[0-9]+\.[0-9]+-[0-9]{8}$ ]] || die "upstream tag must look like v0.6.21-20261115 (no -mod suffix)"; }

i18n_check() {
  docker run --rm -u "$(id -u):$(id -g)" -v "$PWD/kikoeru-quasar":/w -w /w node:12.22.12-bullseye \
    node scripts/i18n-check.js
}

cmd_merge() {
  local tag=$1; check_tag "$tag"; shift
  local -A ref=([kikoeru-express]=$1 [kikoeru-quasar]=$2)
  for s in "${SUBS[@]}"; do
    echo "== $s: merging upstream ${ref[$s]} into mod"
    git -C "$s" diff --quiet && git -C "$s" diff --cached --quiet || die "$s has uncommitted changes"
    git -C "$s" fetch --quiet origin
    git -C "$s" fetch --quiet --tags upstream
    git -C "$s" push --quiet origin "refs/remotes/upstream/alpha:refs/heads/alpha"   # keep the mirror current
    git -C "$s" checkout --quiet mod
    git -C "$s" merge --quiet --ff-only origin/mod 2>/dev/null || true
    git -C "$s" merge-base --is-ancestor "${ref[$s]}" upstream/alpha || echo "   note: ${ref[$s]} is not on upstream/alpha"
    if git -C "$s" merge-base --is-ancestor "${ref[$s]}" mod; then echo "   already merged"; continue; fi
    git -C "$s" merge --no-ff -m "Merge upstream ${ref[$s]} for $tag" "${ref[$s]}" \
      || die "conflicts in $s: resolve, 'git -C $s commit', then re-run this command"
  done
  echo "== i18n check (hard-coded Chinese added upstream shows up here)"
  i18n_check || echo "   -> translate the strings above on mod, commit, then build and test: docker build -t kikoeru-test ."
}

cmd_release() {
  local tag=$1 n=$2 notes=${3:-}; check_tag "$tag"
  [[ $n =~ ^[1-9][0-9]*$ ]] || die "N must be a positive number (release <upstream-tag> <N>)"
  local rel="$tag-mod$n"
  [ -z "$notes" ] || [ -f "$notes" ] || die "notes file not found: $notes"
  local x=(-- . ':!kikoeru-express' ':!kikoeru-quasar')   # submodule pointer changes are expected
  git diff --quiet "${x[@]}" && git diff --cached --quiet "${x[@]}" || die "kikoeru-docker has uncommitted changes"
  for s in "${SUBS[@]}"; do
    [ "$(git -C "$s" branch --show-current)" = mod ] || die "$s is not on mod"
    git -C "$s" diff --quiet && git -C "$s" diff --cached --quiet || die "$s has uncommitted changes"
    git -C "$s" rev-parse -q --verify "refs/tags/$rel" >/dev/null && die "$s already has tag $rel"
  done
  i18n_check || die "i18n check failed"
  for s in "${SUBS[@]}"; do
    git -C "$s" tag -a "$rel" -m "$rel: upstream $tag + modifications"
    git -C "$s" push --quiet origin mod "refs/tags/$rel"
    echo "== $s: $rel -> $(git -C "$s" rev-parse --short HEAD)"
  done
  git add kikoeru-express kikoeru-quasar
  git diff --cached --quiet || git commit --quiet -m "Release $rel"
  git tag -a "$rel" -m "$rel"
  git push --quiet origin HEAD "refs/tags/$rel"
  echo "== pushed $rel; GitHub Actions now builds ghcr.io/<owner>/kikoeru:$rel"
  release_notes "$tag" "$rel" "$notes" > "${TMPDIR:-/tmp}/kikoeru-$rel-notes.md"
  gh release create "$rel" --verify-tag --title "$rel" --notes-file "${TMPDIR:-/tmp}/kikoeru-$rel-notes.md"
  rm -f "${TMPDIR:-/tmp}/kikoeru-$rel-notes.md"
}

# GitHub release notes: pins + image, optional notes file, LLM disclosure (always).
release_notes() {
  local tag=$1 rel=$2 notes=${3:-} owner
  owner=$(gh repo view --json owner --jq .owner.login)
  cat <<NOTES
Based on upstream \`number17/kikoeru:$tag\`.

| Component | Commit |
|---|---|
| kikoeru-express | [\`$(git -C kikoeru-express rev-parse --short HEAD)\`](https://github.com/$owner/kikoeru-express/tree/$rel) |
| kikoeru-quasar | [\`$(git -C kikoeru-quasar rev-parse --short HEAD)\`](https://github.com/$owner/kikoeru-quasar/tree/$rel) |

Image: \`ghcr.io/$owner/kikoeru:$rel\` (linux/amd64)

NOTES
  if [ -n "$notes" ]; then cat "$notes"; echo; fi
  echo "---"
  echo "_This project was developed with the assistance of a large language model (LLM). Changes were reviewed, built and tested before release._"
}

case "${1:-}" in
  merge)   [ $# -eq 4 ] || die "usage: $0 merge <upstream-tag> <express-commit> <quasar-commit>"; cmd_merge "$2" "$3" "$4" ;;
  release) [ $# -eq 3 ] || [ $# -eq 4 ] || die "usage: $0 release <upstream-tag> <N> [notes.md]"; cmd_release "$2" "$3" "${4:-}" ;;
  *) sed -n '2,18p' "$0"; exit 2 ;;
esac
