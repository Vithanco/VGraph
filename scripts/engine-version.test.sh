#!/usr/bin/env bash
# The engine version moves twice per release: to the release number, then to the
# next patch marked -dev. Both moves go through engine-version.sh.
set -uo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(mktemp -d) || exit 1
trap 'rm -rf "$ROOT"' EXIT
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

given_version() {
    export ENGINE_VERSION_FILE="$ROOT/EngineVersion.swift"
    sed "s/\"[0-9][^\"]*\"/\"$1\"/" "$REPO_ROOT/Sources/VGraph/Domain/Identity/EngineVersion.swift" > "$ENGINE_VERSION_FILE"
}
ev() { "$REPO_ROOT/scripts/engine-version.sh" "$@" 2>"$ROOT/err"; }
expect() { [ "$2" = "$3" ] || fail "$1: expected '$3', got '$2' $(cat "$ROOT/err")"; }

given_version 1.3.0-dev
expect "current" "$(ev current)" 1.3.0-dev

expect "a patch release drops -dev" "$(ev release)" 1.3.0

given_version 1.3.1-dev
expect "an explicit minor release" "$(ev release 1.4.0)" 1.4.0
ev release 1.3.0 >/dev/null && fail "released 1.3.0, which ranks below 1.3.1-dev"
ev release 1.4 >/dev/null && fail "released a version without a patch number"

given_version 1.3.0
expect "a release commit that already holds its number releases it again" "$(ev release)" 1.3.0

expect "the dev version after a release is the next patch" "$(ev next-dev 1.3.0)" 1.3.1-dev
expect "the dev version counts past nine" "$(ev next-dev 1.3.9)" 1.3.10-dev

given_version 1.3.0-dev
cp "$ENGINE_VERSION_FILE" "$ROOT/before"
ev set 1.3.0 || fail "could not set 1.3.0: $(cat "$ROOT/err")"
expect "set writes the number" "$(ev current)" 1.3.0
CHANGED=$(diff "$ROOT/before" "$ENGINE_VERSION_FILE" | grep -c '^[<>]')
expect "set changes one line" "$CHANGED" 2
ev set 1.3 && fail "set a version without a patch number"

[ "$FAILED" -eq 0 ] && echo "✓ engine-version"
exit "$FAILED"
