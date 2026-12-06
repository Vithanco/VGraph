#!/usr/bin/env bash
# Stage @vithanco/vgraph into <out-dir>, ready for `npm pack` or `npm publish`:
# the library, the engine, the editor page, the fonts and their docs. The package version
# is the engine version, and the built engine must report that same version, so
# a wasm left over from before the version moved cannot be published under it.
#
#   scripts/stage-npm-package.sh <out-dir>
set -euo pipefail

OUT=${1:?usage: $0 <out-dir>}
SCRIPTS=$(cd "$(dirname "$0")" && pwd)
VGRAPH_DIR=${VGRAPH_DIR:-$(dirname "$SCRIPTS")}
PKG="$VGRAPH_DIR/website/Package"

"$SCRIPTS/check-wasm-optimized.sh" "$PKG/VGraphWasm.wasm"

VERSION=$(ENGINE_VERSION_FILE="$VGRAPH_DIR/Sources/VGraph/Domain/Identity/EngineVersion.swift" \
    "$SCRIPTS/engine-version.sh" current)
REPORTED=$(cd "$PKG" && node --input-type=module -e "
    const { instantiate } = await import('./instantiate.js');
    const { defaultNodeSetup } = await import('./platforms/node.js');
    const { exports } = await instantiate(await defaultNodeSetup({}));
    console.log(exports.engineVersion());")
if [ "$REPORTED" != "$VERSION" ]; then
    echo "✗ the built engine reports $REPORTED, the source says $VERSION — rebuild it (just release)." >&2
    exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT"
cp "$VGRAPH_DIR"/website/dist/{package.json,vgraph.js,vgraph.d.ts,README.md,LICENSE,NOTICE} "$OUT/"
cp "$VGRAPH_DIR/website/index.html" "$VGRAPH_DIR/docs/VGL_GUIDE.md" "$OUT/"
cp -R "$PKG" "$OUT/Package"
rm -f "$OUT/Package/VGRAPH_BUILD"
# Rasterisers cannot fetch the DM Sans the SVGs ask for (fonts/README.md).
mkdir "$OUT/fonts"
cp "$VGRAPH_DIR"/fonts/{*.ttf,OFL.txt} "$OUT/fonts/"
SHIM=$(node -p "require('$VGRAPH_DIR/package.json').dependencies['@bjorn3/browser_wasi_shim']")
( cd "$OUT" && npm pkg set version="$VERSION" "peerDependencies.@bjorn3/browser_wasi_shim=$SHIM" )
echo "✓ @vithanco/vgraph $VERSION staged in $OUT"
