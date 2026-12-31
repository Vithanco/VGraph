#!/usr/bin/env bash
# Tag the release commit (HEAD), then give the GitHub release and npm the same tarball.
#
#   scripts/publish-engine.sh <version> <tarball>
set -euo pipefail
V=$1
TGZ=$2
# Whoever updates also gets the versions that were released and never published.
PUBLISHED=$(git ls-remote --tags --refs origin | sed 's|.*refs/tags/||') || {
    echo "Error: could not reach origin to look for the published versions." >&2
    exit 1
}
# shellcheck disable=SC2086 # one argument per version
NOTES=$("$(dirname "$0")/changelog.sh" notes "$V" $PUBLISHED)
# --exit-code answers 2 for "no such tag"; anything else means origin was not reached.
REMOTE=0
git ls-remote --exit-code --tags origin "refs/tags/$V" >/dev/null || REMOTE=$?
case $REMOTE in
0) echo "· tag $V is on origin" ;;
2)
    if git rev-parse -q --verify "refs/tags/$V" >/dev/null; then
        if [ "$(git rev-parse "$V^{commit}")" != "$(git rev-parse HEAD)" ]; then
            echo "Error: the local tag $V names another commit than HEAD." >&2
            exit 1
        fi
    else
        git tag -a "$V" -m "Engine $V"
    fi
    git push -q origin "refs/tags/$V" ;;
*)
    echo "Error: could not reach origin to look for tag $V." >&2
    exit 1 ;;
esac
if gh release view "$V" >/dev/null 2>&1; then
    echo "· GitHub release $V exists"
else
    gh release create "$V" --verify-tag --title "$V" --notes-file - "$TGZ" <<< "$NOTES"
fi
if [ "$(npm view "@vithanco/vgraph@$V" version 2>/dev/null)" = "$V" ]; then
    echo "· @vithanco/vgraph@$V is on npm"
else
    npm publish "$TGZ" --access public
fi
