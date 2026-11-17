#!/bin/sh
# Cut a release from the conventional commits since the last vX.Y.Z tag:
#   feat -> minor, fix -> patch, anything else (chore, ci, docs, ...) -> no release.
# Renovate commits Go module updates as fix(deps) and CI-only updates as chore(deps).
# A breaking change ("type!:" or "BREAKING CHANGE:") needs a new /vN module path, so it is never tagged automatically.
# DRY_RUN=1 only prints what would be released.
set -eu

# The checked-out commit: under workflow_run, GITHUB_SHA is the branch tip, not the tested commit.
target=$(git rev-parse HEAD)
last=$(git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*' "$target" 2>/dev/null || true)
range="${last:+$last..}$target"

# Merge commits ("Merge pull request ...") carry no type, the merged commits do.
subjects=$(git log --no-merges --format=%s "$range")
if [ -z "$subjects" ]; then
  echo "No new commits since ${last:-the beginning}, nothing to release"
  exit 0
fi

if printf '%s\n' "$subjects" | grep -qE '^[a-z]+(\([^)]*\))?!:' ||
  git log --no-merges --format=%B "$range" | grep -qE '^BREAKING[ -]CHANGE:'; then
  echo "::error::Breaking change since ${last:-the beginning}: move the module to a new /vN path and tag the major release by hand"
  exit 1
elif printf '%s\n' "$subjects" | grep -qE '^feat(\([^)]*\))?:'; then
  bump=minor
elif printf '%s\n' "$subjects" | grep -qE '^fix(\([^)]*\))?:'; then
  bump=patch
else
  echo "No feat/fix commits since ${last:-the beginning}, nothing to release"
  exit 0
fi

version="${last#v}"
version="${version:-0.0.0}"
major="${version%%.*}"
rest="${version#*.}"
minor="${rest%%.*}"
patch="${rest#*.}"
case "$bump" in
  minor) minor=$((minor + 1)); patch=0 ;;
  patch) patch=$((patch + 1)) ;;
esac
next="v$major.$minor.$patch"
notes=$(git log --no-merges --format='- %s (%h)' "$range")

echo "Releasing $next ($bump) at $target"
printf '%s\n' "$notes"
[ "${DRY_RUN:-}" = "1" ] && exit 0

gh release create "$next" --target "$target" --title "$next" --notes "$notes"

# Ask the Go module proxy for the new version so it shows up on pkg.go.dev right away.
# The proxy wants upper-case letters escaped as "!" + lower case.
module=$(sed -n 's/^module[[:space:]]*//p' go.mod)
escaped=$(printf '%s' "$module" | sed 's/[A-Z]/!&/g' | tr '[:upper:]' '[:lower:]')
curl -fsS "https://proxy.golang.org/$escaped/@v/$next.info" ||
  echo "::warning::proxy.golang.org does not have $module@$next yet, it will fetch it on first use"
