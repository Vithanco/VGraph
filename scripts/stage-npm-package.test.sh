#!/usr/bin/env bash
# The npm package is what every engine consumer depends on, so it has to carry
# everything a page needs (library, engine, editor page) under the engine
# version the engine itself reports.
set -uo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(mktemp -d) || exit 1
trap 'rm -rf "$ROOT"' EXIT
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

given_build() { # $1: the constant, $2: what the built engine reports, $3: extra bytes in the wasm
    SRC=$(mktemp -d "$ROOT/src.XXXXXX") || exit 1
    OUT="$SRC/out"
    mkdir -p "$SRC/website/Package/platforms" "$SRC/Sources/VGraph/Domain/Identity" "$SRC/docs"
    cp "$REPO_ROOT/docs/VGL_GUIDE.md" "$SRC/docs/VGL_GUIDE.md"
    cp -R "$REPO_ROOT/website/dist" "$SRC/website/dist"
    cp "$REPO_ROOT/website/index.html" "$SRC/website/index.html"
    cp "$REPO_ROOT/package.json" "$SRC/package.json"
    cp -R "$REPO_ROOT/fonts" "$SRC/fonts"
    sed "s/\"[0-9][^\"]*\"/\"$1\"/" "$REPO_ROOT/Sources/VGraph/Domain/Identity/EngineVersion.swift" \
        > "$SRC/Sources/VGraph/Domain/Identity/EngineVersion.swift"
    echo 'export async function init() { return { exports: {} }; }' > "$SRC/website/Package/index.js"
    echo "export async function instantiate() { return { exports: { engineVersion: () => '$2' } }; }" \
        > "$SRC/website/Package/instantiate.js"
    echo 'export async function defaultNodeSetup() { return {}; }' > "$SRC/website/Package/platforms/node.js"
    echo '// embed' > "$SRC/website/Package/embed.js"
    printf 'wasm%s' "${3:-}" > "$SRC/website/Package/VGraphWasm.wasm"
}
stage() { VGRAPH_DIR="$SRC" "$REPO_ROOT/scripts/stage-npm-package.sh" "$OUT" >"$SRC/log" 2>&1; }

# Given an engine that reports the version in the source, when staged, then the
# package carries that version and everything a page loads.
given_build 1.3.0 1.3.0
stage || fail "refused a matching release build: $(cat "$SRC/log")"
[ "$(node -p "require('$OUT/package.json').version" 2>/dev/null)" = 1.3.0 ] || fail "package.json does not carry 1.3.0"
PACKED=$(cd "$OUT" && npm pack --dry-run --json 2>/dev/null | node -e "
    let s = ''; process.stdin.on('data', d => s += d).on('end', () =>
        console.log(JSON.parse(s)[0].files.map(f => f.path).sort().join(' ')))")
for f in index.html vgraph.js vgraph.d.ts Package/index.js Package/instantiate.js Package/platforms/node.js \
         Package/VGraphWasm.wasm Package/embed.js README.md VGL_GUIDE.md LICENSE NOTICE \
         fonts/DMSans-400.ttf fonts/DMSans-400-italic.ttf fonts/DMSans-700.ttf fonts/OFL.txt; do
    case " $PACKED " in *" $f "*) ;; *) fail "the package lacks $f (it has: $PACKED)" ;; esac
done

# The shim the package asks for is the one VGraph's own tests run the engine with.
TESTED=$(node -p "require('$REPO_ROOT/package.json').dependencies['@bjorn3/browser_wasi_shim']")
PEER=$(node -p "require('$OUT/package.json').peerDependencies['@bjorn3/browser_wasi_shim']" 2>/dev/null)
[ "$PEER" = "$TESTED" ] || fail "the package asks for shim $PEER, the engine is tested with $TESTED"

# Given an engine built before the version moved, when staged, then it is refused.
given_build 1.3.0 1.3.0-dev
stage && fail "staged an engine that reports 1.3.0-dev as 1.3.0"

# Given a debug engine, when staged, then it is refused.
given_build 1.3.0 1.3.0 .debug_info
stage && fail "staged an engine with debug sections"

[ "$FAILED" -eq 0 ] && echo "✓ stage-npm-package"
exit "$FAILED"
