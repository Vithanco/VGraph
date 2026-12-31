#!/usr/bin/env bash
# Reads and moves the release notes in CHANGELOG.md.
#
#   changelog.sh release X.Y.Z  # the entries under Unreleased become X.Y.Z's
#   changelog.sh notes X.Y.Z [PUBLISHED...]
#                               # X.Y.Z's entries, for the GitHub release, and those of the
#                               # versions before it down to the first one that is PUBLISHED
set -euo pipefail

FILE=${CHANGELOG_FILE:-$(cd "$(dirname "$0")/.." && pwd)/CHANGELOG.md}

die() { echo "changelog: $*" >&2; exit 1; }
section() { awk -v heading="## $1" '/^## /{inside = ($0 == heading); next} inside && (NF || begun) {begun = 1; print}' "$FILE"; }

since_published() {
    awk -v heading="## $1" -v published=" ${*:2} " '
        /^## / && inside { if (published == "  " || index(published, " " $2 " ")) exit; held = held $0 "\n"; next }
        /^## / { inside = ($0 == heading); next }
        inside && NF { print held $0; held = ""; begun = 1; next }
        inside && begun { held = held "\n" }' "$FILE"
}

V=${2:-}
case "${1:-}${V:+ V}" in
    "release V")
        [ -n "$(section Unreleased)" ] || die "nothing under '## Unreleased' in $FILE: say what $V changes for its users"
        awk -v v="$V" '{print} $0 == "## Unreleased" {print "\n## " v}' "$FILE" > "$FILE.new"
        mv "$FILE.new" "$FILE"
        ;;
    "notes V")
        [ -n "$(section "$V")" ] || die "no entries for $V in $FILE"
        since_published "${@:2}"
        ;;
    *) echo "usage: $0 release X.Y.Z | notes X.Y.Z [PUBLISHED...]" >&2; exit 2 ;;
esac
