# VGraph task runner — the single front door to this repo.
#
#   The command ladder (each rung includes the one below):
#     build    → compile the engine (WASM, cli), NO tests, NO plugins
#     test     → build + swift test + wasm smoke + editor browser tests + plugin lint
#     release  → test + optimized WASM + plugins + release binaries + .vsix  (nothing pushed)
#
#   The plugins bundle only the optimized WASM, which `build` does not make, so
#   `plugins-build` and `release` build them. The MCP servers live in vgraph-mcp/,
#   another engine consumer with its own justfile; `just mcp <recipe>` runs one.
#     publish-*→ actually ship one target (outward-facing / irreversible)
#
#   `release` is the safety line: reproducible and reversible. Everything below
#   `publish-*` leaves the building, and refuses to start unless
#   VITHANCO_MAINTAINER=1 is set: publishing needs the maintainer's own logins
#   anyway, so the guard only stops accidents.
#
# Run `just` (no args) for the full menu.

set positional-arguments

# ── Overridable variables ───────────────────────────────────────────────────
# Build configuration: "debug" (default, fast) or "release" (optimized).
# `just release` sets this to release for the whole build; override directly with
# e.g. `just config=release build`.
config        := "debug"
# Where the Vithanco Publish website lives (used by `stage-website`).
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
# Build / test / release (decomposed from the old build.sh monolith)
# ═══════════════════════════════════════════════════════════════════════════

# Compile the engine (WASM + cli) in {{config}} config. No tests, no plugins (see plugins-build).
[group('build')]
build: _wasm-build cli
    @echo "✓ build complete ({{config}}, no tests)"

# Build the plugins that are cloned (they need the optimized WASM: `just config=release plugins-build`). A clone without them skips.
[group('build')]
plugins-build:
    #!/usr/bin/env bash
    set -euo pipefail
    for pair in obsidian-vithanco:obsidian-build vscode-vithanco:vscode-build; do
        dir=${pair%%:*}; recipe=${pair##*:}
        if [ -d "$dir" ]; then
            just config={{config}} "$recipe"
        else
            echo "· skipping $recipe: $dir/ is not cloned (just plugins-setup)"
        fi
    done

_if-cloned plugin recipe:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -d {{plugin}} ]; then
        just {{recipe}}
    else
        echo "· skipping {{recipe}}: {{plugin}}/ is not cloned (just plugins-setup)"
    fi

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

# build + run the full test suite (format + swift + wasm smoke + editor browser + plugin lint). FILTER scopes swift test.
[group('test')]
test filter='': build
    just lint
    swift test {{ if filter == "" { "" } else { "--filter " + filter } }}
    just test-wasm
    just test-editor
    just plugin-api
    ./scripts/check-wasm-optimized.test.sh
    ./scripts/justfile-hygiene.test.sh
    ./scripts/doctor-kegs.test.sh
    ./scripts/doctor-sdk.test.sh
    ./scripts/embedded-unicode.test.sh
    ./scripts/record-engine-build.test.sh
    ./scripts/engine-version.test.sh
    ./scripts/stage-npm-package.test.sh
    ./scripts/check-engine-build.test.sh
    ./scripts/codeowners.test.sh
    ./scripts/licence.test.sh
    ./scripts/audit-public.test.sh
    ./scripts/publish-plugins.test.sh
    ./scripts/publish-skills.test.sh
    ./scripts/plugins-release.test.sh
    ./scripts/release-stamp.test.sh
    ./scripts/ci-status.test.sh
    just _if-cloned obsidian-vithanco obsidian-lint
    just _if-cloned vscode-vithanco vscode-preview
    just _if-cloned vgraph-mcp "mcp test"
    just _if-cloned mapping-skills skills-test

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

# The built obsidian-vithanco plugin inside a real Obsidian (separate instance, throwaway vault).
[group('test')]
obsidian-smoke:
    #!/usr/bin/env bash
    # Lint and build never load main.js into Obsidian; this does, in the light
    # and dark theme. Opens a window. See VGraphWasm/Tests-Browser/README.md.
    set -euo pipefail
    BIN="${OBSIDIAN_BIN:-/Applications/Obsidian.app/Contents/MacOS/Obsidian}"
    if [ ! -x "$BIN" ]; then
        echo "· skipping obsidian-smoke: Obsidian is not installed ($BIN)"; exit 0
    fi
    if [ ! -d obsidian-vithanco ]; then
        echo "· skipping obsidian-smoke: obsidian-vithanco/ is not cloned (just plugins-setup)"; exit 0
    fi
    if [ ! -f obsidian-vithanco/main.js ]; then
        echo "obsidian-vithanco/main.js is missing — run 'just obsidian-build'." >&2; exit 1
    fi
    # The spec kills its instance; this covers an interrupted run. The pattern
    # names only the smoke's temp dirs, never the maintainer's Obsidian.
    trap "pkill -f 'user-data-dir=.*/vithanco-obsidian-smoke-' || true" EXIT
    cd VGraphWasm/Tests-Browser
    [ -d node_modules ] || npm install --silent
    npx playwright test -c obsidian/playwright.config.js

# The extension's zoom inside VS Code's Markdown preview, which no test can open:
# its markup, preview script and styles loaded into Chromium and WebKit instead.
[group('test')]
vscode-preview: (_require-plugin "vscode-vithanco")
    #!/usr/bin/env bash
    set -euo pipefail
    ( cd vscode-vithanco && npm run --silent build:preview )
    cd VGraphWasm/Tests-Browser
    [ -d node_modules ] || npm install --silent
    npx playwright install chromium webkit >/dev/null
    npx playwright test -c vscode/playwright.config.js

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

# test + produce all shippable artifacts (optimized WASM, release binaries, .vsix). Nothing is pushed. FULL=full reruns the tests CI already passed.
[group('build')]
release full='': _release-preflight
    #!/usr/bin/env bash
    set -euo pipefail
    case "{{full}}" in ""|full) ;; *) echo "unknown argument: {{full}} (only 'full')" >&2; exit 2 ;; esac
    # Everything in RELEASE config: the optimized WASM flows into the plugins via
    # the binary embed. Single build — no debug detour.
    # The tests CI ran on this very commit are not run again: they take the
    # longest and prove nothing new. What CI cannot see still runs here: the
    # optimized engine that ships, and the plugin checkouts.
    if [ -z "{{full}}" ] && ./scripts/ci-status.sh; then
        just config=release build
        just test-wasm
        just plugin-api
        just _if-cloned obsidian-vithanco obsidian-lint
        just _if-cloned vscode-vithanco vscode-preview
    else
        [ -n "{{full}}" ] || echo "· CI has not passed on this commit, so the full test gate runs here."
        just config=release test
    fi
    just config=release plugins-build
    just skills-build
    just skills-test
    ( cd vscode-vithanco && npm run package --silent )
    just mcp release
    ./scripts/release-stamp.sh record
    echo ""
    echo "✓ release artifacts ready (nothing pushed)."
    echo ""
    # `release` builds the CURRENT version — it never bumps. If that version is
    # already tagged, publish-plugins cannot run, so say which step comes next
    # rather than always naming publish and letting it fail.
    V=$(node -p "require('./obsidian-vithanco/manifest.json').version" 2>/dev/null || echo "")
    if [ -n "$V" ] && git -C obsidian-vithanco rev-parse -q --verify "refs/tags/$V" >/dev/null 2>&1; then
        echo "  v$V is already published — bump before publishing:"
        echo "    just plugins-release patch     # bump + push to main, then just release"
    else
        echo "  just publish-plugins             # tag + push + GitHub releases at v$V"
    fi
    echo "    just mcp publish / just publish-skills / just stage-website"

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

# Inner loop: rebuild WASM once, then watch-build the Obsidian plugin.
[group('run')]
dev: _wasm-build
    cd obsidian-vithanco && npm run dev

# ═══════════════════════════════════════════════════════════════════════════
# Plugins (separate git repos, driven by plugins.json)
# ═══════════════════════════════════════════════════════════════════════════

# Run a recipe of vgraph-mcp's own justfile (the MCP servers): `just mcp`, `just mcp test`, `just mcp publish`.
[group('plugins')]
mcp *args: (_require-plugin "vgraph-mcp")
    just --justfile vgraph-mcp/justfile "$@"

# Clone any missing plugin repos listed in plugins.json.
[group('plugins')]
plugins-setup:
    ./setup-plugins.sh

# git pull existing plugin repos (and clone missing ones).
[group('plugins')]
plugins-pull:
    ./setup-plugins.sh --pull

# Bump every engine consumer, commit VGraph's half and push it to main. Builds nothing. BUMP: patch|minor|major or a version. PLUGIN: optional path.
[group('plugins')]
plugins-release bump='patch' plugin='': _require-maintainer _release-preflight
    #!/usr/bin/env bash
    set -euo pipefail
    # `patch`/`minor`/`major` are flags to the driver; an explicit version is a
    # bare argument. Normalising here means `just plugins-release 1.2.0` works
    # as well as `just plugins-release minor`, without anyone needing to know
    # release-plugins.sh exists.
    case "{{bump}}" in
        patch|minor|major) ARG="--{{bump}}" ;;
        *)                 ARG="{{bump}}" ;;
    esac
    # The bump is pushed straight to main, so check that push will land before
    # any consumer is bumped. (_release-preflight fetched origin/main.)
    if [ "$(git branch --show-current)" != main ] || [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]; then
        echo "Error: VGraph must be on main at origin/main — 'git switch main && git pull' first." >&2
        exit 1
    fi
    # An open Dependabot PR is a dependency change main does not have yet: that is
    # how a stale lockfile once reached publish-plugins. Merge or close them first,
    # or release anyway with IGNORE_DEPENDABOT=1.
    if [ "${IGNORE_DEPENDABOT:-}" != 1 ]; then
        OPEN="" NL=$'\n'
        for REPO in VGraph $(node -p "require('./plugins.json').plugins.map(p => 'Vithanco/' + p.path).join(' ')"); do
            ARGS=(pr list --app dependabot --state open --json url,title --jq '.[] | "  \(.url)  \(.title)"')
            [ "$REPO" = VGraph ] || ARGS+=(--repo "$REPO")
            if ! FOUND=$(gh "${ARGS[@]}" 2>&1); then
                echo "Error: could not list Dependabot PRs in $REPO: ${FOUND%%$NL*}" >&2
                exit 1
            fi
            OPEN="${OPEN}${FOUND:+$FOUND$NL}"
        done
        if [ -n "$OPEN" ]; then
            echo "Error: Dependabot PRs are open — merge or close them first, or IGNORE_DEPENDABOT=1 to release anyway:" >&2
            printf '%s' "$OPEN" >&2
            exit 1
        fi
    fi
    ./release-plugins.sh "$ARG" {{plugin}}
    V=$(node -p "const r = require('./plugins.json').plugins; (r.find(p => p.path === process.argv[1]) || r[0]).version" "{{plugin}}")
    # VGraph's half of the bump (plugins.json) goes straight to main: it holds
    # only version fields, and CI checks main after the push. main's ruleset asks
    # for a PR, which the maintainer bypasses. _release-preflight left the
    # checkout clean, so this commit holds the bump and nothing else. Each
    # consumer's half is committed when it is published: by publish-plugins with
    # the engine it ships, and by `just mcp publish`.
    git add plugins.json
    git commit -q -m "chore: release $V"
    git push -q origin main
    echo ""
    echo "✓ $V committed and pushed to main. Nothing built. Next:"
    echo "    just release          # builds and tests what publish-plugins ships"
    echo "    just publish-plugins  # tags, GitHub releases, and the Marketplace when a credential is found"

# Copy the engine `just release` built into the agent plugin, with its NOTICE and VGL guides.
[group('build')]
skills-build: (_require-plugin "mapping-skills")
    mapping-skills/dev/update-engine.sh .

# The agent plugin's own tests, on the engine it carries.
[group('test')]
skills-test: (_require-plugin "mapping-skills")
    cd mapping-skills && node --test tests/*.test.mjs

# Internal: fail with a helpful hint if a plugin repo isn't cloned.
_require-plugin name:
    #!/usr/bin/env bash
    if [ ! -d "{{name}}" ]; then
        echo "Error: {{name}}/ not found — run 'just plugins-setup' to clone it." >&2
        exit 1
    fi

[group('plugins')]
obsidian-build: (_require-plugin "obsidian-vithanco")
    cd obsidian-vithanco && npm run build

[group('plugins')]
obsidian-dev: (_require-plugin "obsidian-vithanco")
    cd obsidian-vithanco && npm run dev

[group('plugins')]
obsidian-lint: (_require-plugin "obsidian-vithanco")
    cd obsidian-vithanco && npm run lint

[group('plugins')]
vscode-build: (_require-plugin "vscode-vithanco")
    cd vscode-vithanco && npm run build

[group('plugins')]
vscode-watch: (_require-plugin "vscode-vithanco")
    cd vscode-vithanco && npm run watch

[group('plugins')]
vscode-package: (_require-plugin "vscode-vithanco")
    cd vscode-vithanco && npm run package

# Every `exports.X` the plugins call must still be an @JS function in the engine.
# `parity` compares the plugins to each other; this compares them to the engine,
# which is the direction a removed export actually breaks. Skips absent plugins.
[group('test')]
plugin-api:
    ./scripts/check-plugin-api.sh

# Review aid (NOT a gate): diff the shared render core and src/zoom.ts between the two plugins.
[group('plugins')]
parity: (_require-plugin "obsidian-vithanco") (_require-plugin "vscode-vithanco")
    #!/usr/bin/env bash
    set -uo pipefail
    OBS=obsidian-vithanco/src/vgraph-loader.ts
    VSC=vscode-vithanco/src/renderer.ts
    # Extract the marked region, then normalise away the legitimate differences:
    # left-trim each line (the two blocks sit at different nesting depths) and
    # drop blank + full-line-comment lines (comments re-wrap differently). What
    # remains is the actual code, so a diff flags real logic drift only.
    norm() {
        awk '/BEGIN SHARED CORE/{f=1;next} /END SHARED CORE/{f=0} f' "$1" \
            | sed -E 's/^[[:space:]]+//' \
            | grep -vE '^(//|$)'
    }
    a=$(norm "$OBS"); b=$(norm "$VSC")
    if [ -z "$a" ] || [ -z "$b" ]; then
        echo "Error: SHARED CORE markers not found in one of the plugin files." >&2
        echo "  Wrap the shared render block in '// BEGIN SHARED CORE' / '// END SHARED CORE' in both:" >&2
        echo "    $OBS" >&2
        echo "    $VSC" >&2
        exit 2
    fi
    status=0
    if diff <(echo "$a") <(echo "$b") >/dev/null; then
        echo "✓ parity OK — the shared render core is identical in both plugins (ignoring indentation/comments)."
    else
        echo "⚠ DRIFT — the shared render core differs between the plugins:"
        echo "  (< $OBS   > $VSC)"
        diff <(echo "$a") <(echo "$b") || true
        status=1
    fi
    # Zoom is one whole file in each, so any difference at all is drift.
    if diff obsidian-vithanco/src/zoom.ts vscode-vithanco/src/zoom.ts; then
        echo "✓ parity OK — src/zoom.ts is identical in both plugins."
    else
        echo "⚠ DRIFT — src/zoom.ts differs between the plugins (< obsidian   > vscode)."
        status=1
    fi
    exit $status

# ═══════════════════════════════════════════════════════════════════════════
# Publish (outward-facing — the only irreversible recipes)
# ═══════════════════════════════════════════════════════════════════════════

# Tag + GitHub release for VGraph at the engine's commit, then commit + push + tag + GitHub release for BOTH plugins (parity-guarded), then the VS Code Marketplace when a credential is found. MARKETPLACE: now|defer.
[group('publish')]
publish-plugins marketplace='now': _require-maintainer _release-preflight
    #!/usr/bin/env bash
    set -euo pipefail
    case "{{marketplace}}" in
        now|defer) ;;
        *) echo "Error: MARKETPLACE is 'now' or 'defer', got '{{marketplace}}'." >&2; exit 1 ;;
    esac
    OBS_V=$(node -p "require('./obsidian-vithanco/manifest.json').version")
    VSC_V=$(node -p "require('./vscode-vithanco/package.json').version")
    if [ "$OBS_V" != "$VSC_V" ]; then
        echo "Parity guard: plugin versions differ (obsidian $OBS_V vs vscode $VSC_V)." >&2
        echo "Run 'just plugins-release <bump>' to bump both together first." >&2
        exit 1
    fi
    # Preflight: every check that can fail, before anything is mutated. Without
    # this the recipe discovers problems halfway through — and since Obsidian is
    # published first, a late failure leaves one plugin released and the other not.
    FAIL=0
    # Both plugins ship the engine, so a release must name the VGraph commit it was
    # built from: the one build-wasm.sh recorded. (_release-preflight has checked
    # VGraph and the plugin branches, and fetched origin/main.)
    BUILT=$(./scripts/check-engine-build.sh obsidian-vithanco vscode-vithanco) || FAIL=1
    ENGINE="VGraph ${BUILT:0:12}"
    for spec in "obsidian-vithanco:main.js" "vscode-vithanco:vithanco-${OBS_V}.vsix"; do
        DIR=${spec%%:*}; ASSET=${spec#*:}
        if git -C "$DIR" rev-parse -q --verify "refs/tags/$OBS_V" >/dev/null; then
            echo "Preflight: $DIR already has tag $OBS_V — bump before publishing." >&2
            FAIL=1
        fi
        if gh release view "$OBS_V" --repo "Vithanco/$DIR" >/dev/null 2>&1; then
            echo "Preflight: $DIR already has a GitHub release $OBS_V." >&2
            FAIL=1
        fi
        if [ ! -f "$DIR/$ASSET" ]; then
            echo "Preflight: $DIR/$ASSET is missing — run 'just release' to build it." >&2
            FAIL=1
        fi
        # The tag carries the committed lockfile, and Obsidian's attest workflow
        # runs `npm ci` on it: 1.0.15 shipped unattested because that failed.
        LOCK_CHECK=$(mktemp -d)
        cp "$DIR/package.json" "$LOCK_CHECK/"
        if ! git -C "$DIR" show HEAD:package-lock.json > "$LOCK_CHECK/package-lock.json" 2>/dev/null \
           || ! ( cd "$LOCK_CHECK" && npm ci --dry-run --ignore-scripts --no-audit --no-fund >/dev/null 2>&1 ); then
            echo "Preflight: $DIR/package-lock.json as committed fails 'npm ci' — run 'npm install' there and commit it." >&2
            FAIL=1
        fi
        rm -rf "$LOCK_CHECK"
    done
    if git rev-parse -q --verify "refs/tags/$OBS_V" >/dev/null \
       || [ -n "$(git ls-remote --tags origin "refs/tags/$OBS_V")" ]; then
        echo "Preflight: VGraph already has tag $OBS_V — bump before publishing." >&2
        FAIL=1
    fi
    if gh release view "$OBS_V" --repo Vithanco/VGraph >/dev/null 2>&1; then
        echo "Preflight: VGraph already has a GitHub release $OBS_V." >&2
        FAIL=1
    fi
    # A debug engine is ~20x oversized. Check the copy each plugin embeds, not
    # just website/Package: that is what shipped as a 115 MB main.js in 1.0.9.
    ./scripts/check-wasm-optimized.sh website/Package/VGraphWasm.wasm \
        obsidian-vithanco/VGraphWasm.wasm vscode-vithanco/VGraphWasm.wasm || FAIL=1
    # main.js carries the engine gzipped, so this also catches a bundle built
    # before the engine was replaced. Obsidian Sync's Standard plan skips files over 5 MB.
    MAIN_BYTES=$(wc -c < obsidian-vithanco/main.js)
    if [ "$MAIN_BYTES" -gt 5000000 ]; then
        echo "Preflight: obsidian-vithanco/main.js is $MAIN_BYTES bytes, over 5 MB — a debug engine, or an old bundle. Rebuild it." >&2
        FAIL=1
    fi
    if [ "$FAIL" -ne 0 ]; then
        echo "" >&2
        echo "Nothing was published." >&2
        exit 1
    fi

    echo "Publishing VGraph and both plugins at v$OBS_V."
    echo ""
    # VGraph, at the commit that built the engine the plugins ship, so a Swift
    # package can depend on the same version.
    git tag -a "$OBS_V" "$BUILT" -m "Release $OBS_V"
    git push origin "refs/tags/$OBS_V"
    gh release create "$OBS_V" --repo Vithanco/VGraph --verify-tag --title "$OBS_V" --generate-notes
    # Obsidian
    ( cd obsidian-vithanco
      # main.js is gitignored in this repo — it ships as a GitHub release asset (below), not a commit.
      # vendor/Package is the engine's glue for that wasm: Obsidian's directory
      # builds this repo alone, and new wasm with old glue would not run.
      git add manifest.json package.json versions.json styles.css VGraphWasm.wasm vendor/Package
      # The bump may already be committed; then there is nothing to add.
      git diff --cached --quiet || git commit -m "chore: release $OBS_V"
      git tag "$OBS_V"
      git push origin HEAD "$OBS_V"
      gh release create "$OBS_V" --title "$OBS_V" --notes "Release $OBS_V, engine $ENGINE" main.js manifest.json styles.css )
    # VS Code
    ( cd vscode-vithanco
      VSIX="vithanco-${VSC_V}.vsix"
      # package.json only: unlike the Obsidian plugin, this repo gitignores
      # VGraphWasm.wasm, and `git add` on an ignored path exits non-zero — which
      # aborted the whole recipe under `set -e`, after Obsidian had already
      # published. The engine ships to users inside the .vsix asset below.
      git add package.json
      git diff --cached --quiet || git commit -m "chore: release $VSC_V"
      git tag "$VSC_V"
      git push origin HEAD "$VSC_V"
      gh release create "$VSC_V" --title "$VSC_V" --notes "Release $VSC_V, engine $ENGINE" "$VSIX" )
    echo ""
    echo "✓ VGraph and plugins tagged + GitHub releases created at v$OBS_V."
    # Obsidian reads the GitHub release, so it is finished here. VS Code does
    # not: its release only attaches the .vsix. The Marketplace comes last, after
    # both releases, so an expired token cannot leave one plugin released and
    # the other not. publish-all defers it to the end of its own run.
    if [ "{{marketplace}}" = now ]; then
        ./scripts/vscode-marketplace.sh
    fi

# Commit the engine and version `just release` put into the agent plugin, and tag its main: agents install from git.
[group('publish')]
publish-skills: _require-maintainer _release-preflight
    #!/usr/bin/env bash
    set -euo pipefail
    V=$(node -p "require('./mapping-skills/plugin.json').version")
    # Resumable, like the other publish recipes: a tag on origin means it is done.
    if [ -n "$(git -C mapping-skills ls-remote --tags origin "refs/tags/$V")" ]; then
        echo "· mapping-skills already published at $V — skipping"
        exit 0
    fi
    ENGINE=mapping-skills/skills/vgraph/scripts/engine
    if ! BUILT=$(./scripts/check-engine-build.sh "$ENGINE") \
       || ! ./scripts/check-wasm-optimized.sh "$ENGINE/VGraphWasm.wasm"; then
        echo "Nothing was published." >&2
        exit 1
    fi
    ( cd mapping-skills
      git add skills/vgraph NOTICE plugin.json .claude-plugin gemini-extension.json
      git diff --cached --quiet || git commit -q -m "chore: release $V, engine VGraph ${BUILT:0:12}"
      git rev-parse -q --verify "refs/tags/$V" >/dev/null || git tag "$V"
      git push -q origin HEAD "refs/tags/$V" )
    echo "✓ mapping-skills $V committed, tagged and pushed to main."

# Publish the VS Code extension to the Marketplace (irreversible; needs a publisher token).
[group('publish')]
publish-vscode-marketplace: _require-maintainer (_require-plugin "vscode-vithanco")
    #!/usr/bin/env bash
    set -euo pipefail
    V=$(node -p "require('./vscode-vithanco/package.json').version")
    cd vscode-vithanco && npx vsce publish --packagePath "vithanco-${V}.vsix" --no-dependencies

# Release the engine: put the release number on main and push it, so CI checks the release commit. VERSION: X.Y.Z, default the current version without -dev.
[group('publish')]
release-engine version='': _require-maintainer _require-vgraph-main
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
        ./scripts/engine-version.sh set "$V"
        git add Sources/VGraph/Domain/Identity/EngineVersion.swift
        git commit -q -m "chore: release engine $V"
        git push -q origin main
        echo "✓ main carries $V."
    fi
    echo "Next, once CI has passed on it:  just publish-engine"

# Publish the release on main: tag it, GitHub release with the npm package, npm publish, then main moves to the next -dev. Each step is skipped once done.
[group('publish')]
publish-engine: _require-maintainer _require-vgraph-main
    #!/usr/bin/env bash
    set -euo pipefail
    V=$(./scripts/engine-version.sh current)
    case "$V" in *-dev)
        echo "Error: main carries $V, which is not a release — run 'just release-engine' first." >&2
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
    if git ls-remote --exit-code --tags origin "refs/tags/$V" >/dev/null; then
        echo "· tag $V is on origin"
    else
        git tag -a "$V" -m "Engine $V"
        git push -q origin "refs/tags/$V"
    fi
    if gh release view "$V" >/dev/null 2>&1; then
        echo "· GitHub release $V exists"
    else
        gh release create "$V" --verify-tag --title "$V" --generate-notes ".build/$TGZ"
    fi
    if [ "$(npm view "@vithanco/vgraph@$V" version 2>/dev/null)" = "$V" ]; then
        echo "· @vithanco/vgraph@$V is on npm"
    else
        ( cd .build/npm-package && npm publish --access public )
    fi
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

# Stage the JS dist into the VithancoWebsite repo, then print the manual finish steps.
[group('publish')]
stage-website:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ ! -d "{{website_dir}}" ]; then
        echo "Error: website dir '{{website_dir}}' not found." >&2
        echo "  Set VITHANCO_WEBSITE_DIR or pass it: just website_dir=/path stage-website" >&2
        exit 1
    fi
    # deploy.sh already copies the docs (README, VGL_GUIDE).
    ./deploy.sh "{{website_dir}}/Resources/vgraph" --absolute-path "/vgraph/Package" \
        --canonical "https://vithanco.com/editor/"
    echo ""
    echo "Staged into {{website_dir}}/Resources/vgraph. Finish in the website repo:"
    echo "    cd {{website_dir}} && swift run    # preview, then deploy as usual"

# Stage, generate and deploy the website, then commit the staged engine.
[group('publish')]
publish-website: _require-maintainer _require-vgraph-main (cli "--release") stage-website
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v publish >/dev/null 2>&1; then
        echo "Error: the Publish CLI is not on PATH — the website cannot be generated." >&2
        exit 1
    fi
    VER=$(node -p "require('./plugins.json').plugins[0].version")
    REPO="$(pwd)"
    cd "{{website_dir}}"

    # `publish deploy` pushes Output/ to Vithanco/vithanco.github.io (see
    # Sources/Vithanco/main.swift). That is what makes the site live; the commit
    # below is the source repo's own record of what changed.
    #
    # VGRAPH_REPO is required: the site renders `vgl-render` blocks at build
    # time by calling this engine, and generation aborts outright without it.
    VGRAPH_REPO="$REPO" publish generate
    publish deploy

    # Scoped deliberately. The repo's push.sh does `git add .`, which right now
    # would sweep .agents/, .claude/skills/ and skills-lock.json into the
    # website repo. Only the staged engine and the prose belong here.
    git add Resources/vgraph Content
    if git diff --cached --quiet; then
        echo "Nothing staged changed — no commit."
    else
        git commit -m "content: site update, engine at v$VER"
        git push origin main
    fi
    echo "✓ website generated, deployed, and committed"

# Generic deploy of the dist to any target dir. FLAGS: --absolute-path <p>.
[group('publish')]
deploy target *flags:
    ./deploy.sh {{target}} {{flags}}

# First dependency of every recipe that publishes under the maintainer's accounts.
# What must already hold before a release is built or published, checked in
# seconds: `just release` runs this first, so a version bump that is not yet
# pushed stops it here, not after its tests and builds.
_release-preflight: _require-vgraph-main (_require-plugin "obsidian-vithanco") (_require-plugin "vscode-vithanco") (_require-plugin "vgraph-mcp") (_require-plugin "mapping-skills")
    #!/usr/bin/env bash
    set -uo pipefail
    FAIL=0
    for DIR in obsidian-vithanco vscode-vithanco vgraph-mcp mapping-skills; do
        BRANCH=$(git -C "$DIR" branch --show-current)
        if [ "$BRANCH" != main ]; then
            echo "Preflight: $DIR is on '$BRANCH', not main — the release would tag and push that branch." >&2
            FAIL=1
        fi
    done
    exit "$FAIL"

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
        echo "           'just plugins-release' commits and pushes a version bump itself." >&2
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

# Coordinated release across all surfaces. Builds, then confirms before anything ships.
[group('publish')]
publish-all: _require-maintainer
    #!/usr/bin/env bash
    set -euo pipefail
    # A resume after a network failure must not cost another release run.
    if ./scripts/release-stamp.sh check; then
        echo "· 'just release' already passed on exactly this content — not running it again"
    else
        just release
    fi
    # Parity across every engine consumer in plugins.json, not a hardcoded pair. The
    # npm host joined the lockstep and this guard did not notice it, so all
    # three could be bumped together and only two published — the exact drift
    # the shared version exists to prevent.
    VERSIONS=$(node -p "
        require('./plugins.json').plugins.map(p => p.path + ' ' + p.version).join('\n')
    ")
    DISTINCT=$(echo "$VERSIONS" | awk '{print $2}' | sort -u | wc -l | tr -d ' ')
    if [ "$DISTINCT" -ne 1 ]; then
        echo "Parity guard: engine-consumer versions differ — aborting." >&2
        echo "$VERSIONS" | sed 's/^/  /' >&2
        echo "Run 'just plugins-release <bump>' to move them together." >&2
        exit 1
    fi
    VER=$(echo "$VERSIONS" | head -1 | awk '{print $2}')

    # npm auth is checked here rather than inside vgraph-mcp's own publish
    # because by then two plugins are already out — the same reason
    # publish-plugins preflights before it mutates anything.
    if ! npm whoami >/dev/null 2>&1; then
        echo "Preflight: not logged in to npm — run 'npm login'." >&2
        echo "  (aborting now rather than after the plugins are already released)" >&2
        exit 1
    fi

    # The Marketplace is opportunistic: pushed when a credential is reachable,
    # otherwise everything else ships and it says what is left. It runs last,
    # because a credential that exists can still have expired.
    VSCE_AUTO=0
    if ./scripts/vscode-marketplace.sh --has-credential; then
        VSCE_AUTO=1
    fi

    echo ""
    echo "About to PUBLISH, all at v$VER:"
    echo "  • VGraph+plugins → push + tag + GitHub release"
    echo "  • npm + registry → @vithanco/vgraph-mcp and com.vithanco/vgraph-mcp"
    echo "  • Agent plugin   → commit the engine, tag and push mapping-skills"
    echo "  • Website        → generate + deploy to vithanco.github.io, commit + push"
    echo "  • Cloud Run      → new revision of the hosted MCP server"
    if [ "$VSCE_AUTO" -eq 1 ]; then
        echo "  • VS Code Mktpl  → vsce publish"
    else
        echo "  • VS Code Mktpl  → SKIPPED, no credential; upload the .vsix by hand"
    fi
    echo ""
    read -r -p "Type 'publish' to proceed: " ans
    if [ "$ans" != "publish" ]; then echo "Aborted."; exit 1; fi
    # Resumable. The first run of this shipped two GitHub releases and then died
    # on npm auth — and could not simply be re-run, because publish-plugins
    # refuses to overwrite the tag it had just created. Each surface is skipped
    # if it already carries this version, so a half-finished release can be
    # finished rather than unpicked.
    if gh release view "$VER" --repo Vithanco/obsidian-vithanco >/dev/null 2>&1 \
       && gh release view "$VER" --repo Vithanco/vscode-vithanco >/dev/null 2>&1; then
        echo "· plugins already released at $VER — skipping"
    else
        just publish-plugins defer
    fi

    # Tag and push, npm, the MCP Registry and Cloud Run; each skips once done.
    just mcp publish
    just publish-skills
    just publish-website

    ./scripts/vscode-marketplace.sh
    echo ""
    echo "✓ publish-all done. Live at v$VER:"
    echo "    Obsidian  → GitHub release (clients update from it)"
    if [ "$VSCE_AUTO" -eq 1 ]; then
        echo "    VS Code   → GitHub release + Marketplace"
    else
        echo "    VS Code   → GitHub release only. Marketplace still needs you:"
        echo "                upload vscode-vithanco/vithanco-$VER.vsix at"
        echo "                https://marketplace.visualstudio.com/manage/publishers/vithanco"
    fi
    echo "    npm       → @vithanco/vgraph-mcp"
    echo "    registry  → com.vithanco/vgraph-mcp"
    echo "    agents    → Vithanco/mapping-skills, tag $VER"
    echo "    website   → vithanco.github.io"
    echo "    Cloud Run → mcp.vithanco.com"

# ═══════════════════════════════════════════════════════════════════════════
# Misc
# ═══════════════════════════════════════════════════════════════════════════

# First-run setup: clone plugins + install npm deps.
setup: plugins-setup
    #!/usr/bin/env bash
    set -euo pipefail
    git config core.hooksPath .githooks
    for d in obsidian-vithanco vscode-vithanco vgraph-mcp VGraphWasm/Tests-JS VGraphWasm/Tests-Browser .; do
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
# Core Data model, which nothing else here should depend on. The recipes are
# front-doored from this justfile so a release is one ladder, not two.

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
    swift build -c release --build-system swiftbuild
    OUT=".build/out/Products/Release"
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
    codesign --test-requirement="=notarized" --verify --verbose=1 \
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
