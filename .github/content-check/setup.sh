#!/usr/bin/env bash
# Checks out both engines and installs the three gem sets.
set -euo pipefail
cd "$(dirname "$0")/../.."
# Merges the open fix pull requests of fixes.txt, at the commits listed there. Nothing is pushed.
merge_fixes() { # repository directory base number=sha...
  local repo=$1 dir=$2 base=$3 pr
  shift 3
  [ -d "$dir" ] || git clone -q "https://github.com/metanorma/$repo" "$dir"
  (
    cd "$dir"
    git checkout -qf "$base"
    echo "$repo: base $base"
    for pr in "$@"; do
      git fetch -q origin "${pr#*=}"
      git -c user.name=content-check -c user.email=content-check@invalid merge -q --no-edit "${pr#*=}" || {
        echo "::error::merge conflict: $repo#${pr%=*} (${pr#*=}) in: $(git diff --name-only --diff-filter=U | tr '\n' ' ')"
        exit 1
      }
      echo "$repo: merged #${pr%=*} ${pr#*=}"
    done
  )
}
while read -r repo base prs <&3; do
  case "$repo" in "" | \#*) continue ;; esac
  dir="fixes/$repo"
  if [ "$repo" = metanorma ]; then dir=engine base=$AFTER_REF; fi
  # shellcheck disable=SC2086 # one argument per pull request
  merge_fixes "$repo" "$dir" "$base" $prs
done 3< .github/content-check/fixes.txt
[ -d engine-before ] || (cd engine && git worktree add -q --detach ../engine-before "$BEFORE_REF")
# The engine is the metanorma gem itself; its Gemfile is evaluated by the new bundle.
for bundle in new legacy30 legacy25; do
  BUNDLE_GEMFILE="$PWD/.github/content-check/$bundle/Gemfile" bundle install --jobs 4 --retry 3
done
