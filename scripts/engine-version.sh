#!/usr/bin/env bash
# Reads and moves the engine version (GLOSSARY.md: Engine version).
#
#   engine-version.sh current          # the version in the source
#   engine-version.sh release [X.Y.Z]  # the number to release: X.Y.Z, or the current one without -dev
#   engine-version.sh next-dev X.Y.Z   # the version main carries after releasing X.Y.Z
#   engine-version.sh set V            # write V into the source
set -euo pipefail

FILE=${ENGINE_VERSION_FILE:-$(cd "$(dirname "$0")/.." && pwd)/Sources/VGraph/Domain/Identity/EngineVersion.swift}
NUMBER='[0-9]+\.[0-9]+\.[0-9]+'

current() { sed -nE "s/.*static let current = \"([^\"]*)\".*/\1/p" "$FILE"; }
die() { echo "engine-version: $*" >&2; exit 1; }
is_number() { [[ "$1" =~ ^$NUMBER$ ]]; }
# True when $1 ranks at or above $2, both plain X.Y.Z.
at_least() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" = "$2" ]; }

case "${1:-}" in
    current) current ;;
    release)
        CUR=$(current)
        BASE=${CUR%-dev}
        V=${2:-$BASE}
        is_number "$V" || die "'$V' is not X.Y.Z"
        at_least "$V" "$BASE" || die "$V ranks below $CUR"
        echo "$V"
        ;;
    next-dev)
        V=${2:-}
        is_number "$V" || die "'$V' is not X.Y.Z"
        echo "${V%.*}.$((${V##*.} + 1))-dev"
        ;;
    set)
        V=${2:-}
        [[ "$V" =~ ^$NUMBER(-dev)?$ ]] || die "'$V' is neither X.Y.Z nor X.Y.Z-dev"
        sed -i.bak -E "s/(static let current = \")[^\"]*(\")/\1$V\2/" "$FILE" && rm -f "$FILE.bak"
        [ "$(current)" = "$V" ] || die "could not write $V into $FILE"
        ;;
    *) echo "usage: $0 current | release [X.Y.Z] | next-dev X.Y.Z | set V" >&2; exit 2 ;;
esac
