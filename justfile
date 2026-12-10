# VGraph task runner. `just` with no arguments lists every recipe.
#
#     build    → compile the engine (WASM, cli), no tests
#     test     → build + swift test + wasm smoke + editor browser tests
#     release  → the next engine version on main, pushed for CI to check
#     publish  → once CI has passed: tag, GitHub release, npm
#
#   The engine's consumers (vgraph-mcp, the editor plugins, mapping-skills) are
#   repositories of their own, each with this same release and publish (ADR 0036).
#   Recipes that publish refuse to start unless VITHANCO_MAINTAINER=1 is set:
#   publishing needs the maintainer's own logins anyway, so the guard only stops
#   accidents.

set positional-arguments

# ── Overridable variables ───────────────────────────────────────────────────
# Build configuration: "debug" (default, fast) or "release" (optimized).
# e.g. `just config=release build`.
config        := "debug"
# Where the Vithanco Publish website lives (used by `publish-converter`).
website_dir   := env_var_or_default("VITHANCO_WEBSITE_DIR", justfile_directory() / "../VithancoWebsite")
# Where the legacy-document converter lives (used by the `converter-*` recipes).
converter_dir := env_var_or_default("VITHANCO_CONVERTER_DIR", justfile_directory() / "../vithancoDataModel")
# Signing identity and notarisation profile for the converter's release binary.
# No defaults: they name a developer account, so the maintainer sets them.
signing_id     := env_var_or_default("VITHANCO_SIGNING_ID", "")
notary_profile := env_var_or_default("VITHANCO_NOTARY_PROFILE", "")

# Default: show the menu.
default:
    @just --list

# ═══════════════════════════════════════════════════════════════════════════
# Build / test
# ═══════════════════════════════════════════════════════════════════════════

# Compile the engine (WASM + cli) in {{config}} config. No tests.
[group('build')]
build: _wasm-build cli
    @echo "✓ build complete ({{config}}, no tests)"

# Build + deploy the WASM package. FLAGS: --release / --use-cdn / --skip-smoke.
[group('build')]
wasm *flags:
    ./build-wasm.sh {{flags}}

# Internal: WASM build for `build` (no smoke tests here; `--release` when config=release).
_wasm-build:
    ./build-wasm.sh --skip-smoke {{ if config == "release" { "--release" } else { "" } }}

# Build the native CLI. FLAGS: --release.
[group('build')]
cli *flags:
    swift build --product vgraph-cli -c {{ if flags == "" { config } else if flags == "--release" { "release" } else { error("unknown flag: " + flags + " (only --release)") } }}

# Rebuild fonts/ — the DM Sans faces the rasterisers need.
[group('build')]
fonts:
    # Rarely needed: only when the charset or the set of weights changes. Fetches
    # from Google Fonts, so it needs network, and it rewrites committed binaries.
    ./scripts/build-fonts.sh
    just font-widths

# Rebuild the character widths text is measured with, from fonts/ and macOS's own fonts.
[group('build')]
[macos]
font-widths:
    swift scripts/build-font-widths.swift

# build + run the full test suite (format + swift + wasm smoke + editor browser). FILTER scopes swift test.
[group('test')]
test filter='': build
    just lint
    swift test {{ if filter == "" { "" } else { "--filter " + filter } }}
    just test-wasm
    just test-editor
    ./scripts/check-wasm-optimized.test.sh
    ./scripts/justfile-hygiene.test.sh
    ./scripts/doctor-kegs.test.sh
    ./scripts/doctor-sdk.test.sh
    ./scripts/embedded-unicode.test.sh
    ./scripts/engine-version.test.sh
    ./scripts/changelog.test.sh
    ./scripts/stage-npm-package.test.sh
    ./scripts/publish-engine.test.sh
    ./scripts/codeowners.test.sh
    ./scripts/licence.test.sh
    ./scripts/audit-public.test.sh
    ./scripts/ci-status.test.sh
# Node WASM smoke tests (vitest) against the deployed website/Package.
[group('test')]
test-wasm:
    cd VGraphWasm/Tests-JS && [ -d node_modules ] || npm install --silent; npm test

# Editor browser tests (Playwright) against the deployed website/. FILTER is a -g pattern.
[group('test')]
test-editor filter='':
    #!/usr/bin/env bash
    # A real browser, not jsdom: the inline label editor is positioned from
    # getBoundingClientRect and, for edges, getScreenCTM — jsdom has neither.
    # See VGraphWasm/Tests-Browser/README.md.
    set -euo pipefail
    cd VGraphWasm/Tests-Browser
    [ -d node_modules ] || npm install --silent
    npx playwright install --with-deps chromium >/dev/null
    npx playwright test {{ if filter == "" { "" } else { "-g " + quote(filter) } }}

# Fail on any formatting deviation. `--strict` is load-bearing: without it the
# linter prints its warnings and still exits 0, so nothing would ever go red.
[group('test')]
lint:
    swift format lint -r --strict --configuration .swift-format \
        Sources Tests VGraphWasm/Sources VGraphWasm/VGraphEditor

# Format all Swift sources in place — what to run when `just lint` goes red.
[group('test')]
format:
    swift-format -r -i --configuration .swift-format .

# Clean Swift build artifacts (root + VGraphWasm).
clean:
    swift package clean
    cd VGraphWasm && swift package clean

# ═══════════════════════════════════════════════════════════════════════════
# Run / dev
# ═══════════════════════════════════════════════════════════════════════════

# Run the native CLI (pass args after --, e.g. `just run-cli -- --help`).
[group('run')]
run-cli *args:
    VGRAPH_LOG_LEVEL=debug swift run vgraph-cli {{args}}

# Serve website/ locally for manual preview (ES modules need a real server).
[group('run')]
serve port='8000':
    cd website && python3 -m http.server {{port}}

# ═══════════════════════════════════════════════════════════════════════════
# Publish (outward-facing — the only irreversible recipes)
# ═══════════════════════════════════════════════════════════════════════════

# Put the engine's release number on main and push it, so CI checks the release commit. VERSION: X.Y.Z, default the current version without -dev.
[group('publish')]
release version='': _require-maintainer _require-vgraph-main
    #!/usr/bin/env bash
    set -euo pipefail
    if [ "$(git branch --show-current)" != main ] || [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]; then
        echo "Error: VGraph must be on main at origin/main — 'git switch main && git pull' first." >&2
        exit 1
    fi
    V=$(./scripts/engine-version.sh release {{version}})
    if [ "$(./scripts/engine-version.sh current)" = "$V" ]; then
        echo "· main already carries $V"
    else
        ./scripts/changelog.sh release "$V"
        ./scripts/engine-version.sh set "$V"
        git add CHANGELOG.md Sources/VGraph/Domain/Identity/EngineVersion.swift
        git commit -q -m "chore: release engine $V"
        git push -q origin main
        echo "✓ main carries $V."
    fi
    echo "Next, once CI has passed on it:  just publish"

# Publish the release on main: tag it, GitHub release with the npm package, npm publish, then main moves to the next -dev. Each step is skipped once done.
[group('publish')]
publish: _require-maintainer _require-vgraph-main
    #!/usr/bin/env bash
    set -euo pipefail
    V=$(./scripts/engine-version.sh current)
    case "$V" in *-dev)
        echo "Error: main carries $V, which is not a release — run 'just release' first." >&2
        exit 1 ;;
    esac
    if [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]; then
        echo "Error: publish from origin/main's tip, where the release commit is." >&2
        exit 1
    fi
    ./scripts/ci-status.sh || { echo "Error: wait until CI has passed on the release commit." >&2; exit 1; }
    ./build-wasm.sh --release
    ./scripts/stage-npm-package.sh .build/npm-package
    TGZ=$(cd .build/npm-package && npm pack --silent --pack-destination ..)
    ./scripts/publish-engine.sh "$V" ".build/$TGZ"
    just begin-dev
    echo "✓ engine $V published: tag, GitHub release, npm."

# After a release, move main to the next patch marked -dev. Does nothing when main has moved already.
[group('publish')]
begin-dev: _require-maintainer _require-vgraph-main
    #!/usr/bin/env bash
    set -euo pipefail
    V=$(./scripts/engine-version.sh current)
    case "$V" in *-dev) echo "· main already carries $V"; exit 0 ;; esac
    git ls-remote --exit-code --tags origin "refs/tags/$V" >/dev/null \
        || { echo "Error: $V has no tag on origin — publish it before moving on." >&2; exit 1; }
    N=$(./scripts/engine-version.sh next-dev "$V")
    ./scripts/engine-version.sh set "$N"
    git add Sources/VGraph/Domain/Identity/EngineVersion.swift
    git commit -q -m "chore: begin $N"
    git push -q origin main
    echo "✓ main carries $N."

# Everything that ships the engine ships it from this checkout, so it must hold
# only what origin/main holds.
_require-vgraph-main:
    #!/usr/bin/env bash
    set -uo pipefail
    FAIL=0
    # A failed `git status` prints nothing, which would read as clean.
    if ! STATUS=$(git status --porcelain 2>&1); then
        echo "Preflight: could not read VGraph's git status: $STATUS" >&2
        FAIL=1
    elif [ -n "$STATUS" ]; then
        echo "Preflight: VGraph has uncommitted changes — the engine would ship from code no commit holds." >&2
        echo "           'just release' commits and pushes the version bump itself." >&2
        FAIL=1
    fi
    if ! git fetch -q origin main 2>/dev/null; then
        echo "Preflight: could not fetch VGraph's origin/main to check against." >&2
        FAIL=1
    elif ! git merge-base --is-ancestor HEAD origin/main 2>/dev/null; then
        echo "Preflight: VGraph $(git rev-parse --short HEAD) is not on origin/main — push and merge it first." >&2
        FAIL=1
    fi
    exit "$FAIL"

_require-maintainer:
    #!/usr/bin/env bash
    if [ "${VITHANCO_MAINTAINER:-}" != "1" ]; then
        echo "This recipe publishes under the Vithanco accounts and is for the maintainer." >&2
        echo "If that is you: export VITHANCO_MAINTAINER=1 in the shell that publishes." >&2
        exit 1
    fi

# ═══════════════════════════════════════════════════════════════════════════
# Misc
# ═══════════════════════════════════════════════════════════════════════════

# First-run setup: git hooks + npm deps.
setup:
    #!/usr/bin/env bash
    set -euo pipefail
    git config core.hooksPath .githooks
    for d in VGraphWasm/Tests-JS VGraphWasm/Tests-Browser .; do
        if [ -f "$d/package.json" ]; then
            echo "npm install in $d"
            ( cd "$d" && npm install --silent )
        fi
    done
    echo "✓ setup complete"

# Check that the toolchain this repo needs is installed.
doctor:
    #!/usr/bin/env bash
    have() { command -v "$1" >/dev/null 2>&1 && echo "  ✅ $1" || { echo "  ❌ $1 — $2"; MISSING=1; }; }
    # Optional: reported, but never fails the check — these gate one fallback
    # recipe, not the build.
    want() { command -v "$1" >/dev/null 2>&1 && echo "  ✅ $1" || echo "  ·  $1 (optional) — $2"; }
    MISSING=0
    # wasm-strip and wasm-opt may be installed but unlinked; look where the release build looks.
    . scripts/brew-kegs.sh
    append_brew_kegs wabt binaryen
    echo "Toolchain:"
    have swift     "install Xcode / swiftly"
    have swiftly   "needed to pin the Embedded WASM toolchain"
    have node      "brew install node"
    have npm       "comes with node"
    have jq        "brew install jq"
    have wasm-opt  "brew install binaryen"
    have wasm-strip "brew install wabt"
    want gitleaks  "only for the maintainer's public export (brew install gitleaks)"
    have python3   "brew install python (just serve)"
    # Optional: only the wasm build, its smoke tests and the editor's browser
    # tests need the SDK; native `swift build` and `swift test` do not.
    . scripts/wasm-sdk.sh
    NO_SDK=0
    if command -v swift >/dev/null 2>&1; then
        if swift sdk list 2>/dev/null | grep -qx "$SWIFT_SDK_ID"; then
            echo "  ✅ $SWIFT_SDK_ID"
        else
            echo "  ·  $SWIFT_SDK_ID (optional) — only for the wasm build; see README.md#building"
            NO_SDK=1
        fi
    fi
    if [ "$MISSING" = 1 ]; then
        echo ""
        echo "Some tools are missing — recipes that need them will fail until installed."
        exit 1
    fi
    if [ "$NO_SDK" = 1 ]; then
        echo "WASM build unavailable without SDK. Install: https://swift.org/documentation/articles/wasm-getting-started.html"
        exit 0
    fi
    echo "All good."

# ═══════════════════════════════════════════════════════════════════════════
# vithanco2vgl — the converter that reads documents from the old Mac app
# ═══════════════════════════════════════════════════════════════════════════
# It lives in its own repo ({{converter_dir}}) because it carries the legacy
# Core Data model, which nothing else here should depend on.

# Build + sign the converter for distribution. Nothing leaves the machine.
[group('build')]
converter-release:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ ! -d "{{converter_dir}}" ]; then
        echo "Error: converter dir '{{converter_dir}}' not found." >&2
        echo "  Set VITHANCO_CONVERTER_DIR or pass it: just converter_dir=/path converter-release" >&2
        exit 1
    fi
    if [ -z "{{signing_id}}" ]; then
        echo "Error: set VITHANCO_SIGNING_ID to your 'Developer ID Application: …' identity." >&2
        exit 1
    fi
    if ! security find-identity -v -p codesigning | grep -qF "{{signing_id}}"; then
        echo "Error: no signing identity '{{signing_id}}' in the keychain." >&2
        echo "  Xcode → Settings → Accounts → Manage Certificates → + → Developer ID Application" >&2
        exit 1
    fi
    cd "{{converter_dir}}"

    # --build-system swiftbuild is not optional: only that one runs momc, and
    # without a compiled model the tool dies on its first document.
    echo "=== Building (release, swiftbuild) ==="
    swift build -c release --build-system swiftbuild --arch arm64 --arch x86_64
    OUT=".build/out/Products/Release"
    for arch in arm64 x86_64; do
        lipo "$OUT/vithanco2vgl" -verify_arch "$arch" || {
            echo "Error: the converter was not built for $arch." >&2; exit 1; }
    done
    test -d "$OUT/VithancoDataModel_VithancoDataModel.bundle/Contents/Resources/Document.momd" || {
        echo "Error: the Core Data model was not compiled — wrong build system?" >&2; exit 1; }

    DIST=".build/dist"
    rm -rf "$DIST" && mkdir -p "$DIST/vithanco2vgl"
    cp -R "$OUT/vithanco2vgl" "$OUT/VithancoDataModel_VithancoDataModel.bundle" "$DIST/vithanco2vgl/"

    # The bundle is signed first: signing the executable afterwards is what seals it.
    echo "=== Signing ==="
    codesign --force --options runtime --timestamp --sign "{{signing_id}}" \
        "$DIST/vithanco2vgl/VithancoDataModel_VithancoDataModel.bundle"
    codesign --force --options runtime --timestamp --sign "{{signing_id}}" \
        "$DIST/vithanco2vgl/vithanco2vgl"
    codesign --verify --strict "$DIST/vithanco2vgl/vithanco2vgl"

    ditto -c -k --keepParent "$DIST/vithanco2vgl" "$DIST/vithanco2vgl.zip"
    echo ""
    echo "✓ Signed: $(cd "{{converter_dir}}" && pwd)/$DIST/vithanco2vgl.zip"
    echo "  $(lipo -archs "$DIST/vithanco2vgl/vithanco2vgl")  •  not yet notarised"
    echo "  Next: just publish-converter"

# Notarise the signed converter and stage it into the website. Uploads to Apple.
[group('publish')]
publish-converter: _require-maintainer converter-release
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -z "{{notary_profile}}" ]; then
        echo "Error: set VITHANCO_NOTARY_PROFILE to your notarytool keychain profile." >&2
        exit 1
    fi
    cd "{{converter_dir}}"
    ZIP=".build/dist/vithanco2vgl.zip"

    echo "=== Notarising (uploads to Apple, usually a couple of minutes) ==="
    xcrun notarytool submit "$ZIP" --keychain-profile "{{notary_profile}}" --wait

    # The ticket binds to the binary's cdhash and is served from Apple's CDN, so
    # this asks the real question — is it notarised? — rather than trusting the
    # submission's exit code. A zip cannot be stapled; only .app/.pkg/.dmg can.
    codesign --check-notarization --test-requirement="=notarized" --verify --verbose=1 \
        ".build/dist/vithanco2vgl/vithanco2vgl"

    if [ -d "{{website_dir}}" ]; then
        cp "$ZIP" "{{website_dir}}/Resources/tools/vithanco2vgl.zip"
        echo ""
        echo "Staged into {{website_dir}}/Resources/tools. Finish in the website repo:"
        echo "    cd {{website_dir}} && swift run    # preview, then deploy as usual"
    else
        echo ""
        echo "Website dir '{{website_dir}}' not found — zip left at $ZIP"
    fi
