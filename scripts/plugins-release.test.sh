#!/usr/bin/env bash
# `just plugins-release` only decides the next version: `just release` builds
# what ships, so a build here was thrown away. It commits its VGraph half
# (plugins.json) and pushes it to main rather than leaving changes that
# `just release` then refuses. Each consumer's own half,
# vgraph-mcp's included, stays uncommitted in its checkout until it is published.
set -uo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(mktemp -d) || exit 1
trap 'rm -rf "$ROOT"' EXIT
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

mkdir "$ROOT/bin"
# GH_DEPENDABOT is what `gh pr list` prints for each repo; GH_FAIL makes it fail.
cat > "$ROOT/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$GH_LOG"
[ "$1 $2" = "pr list" ] || exit 0
[ -z "${GH_FAIL:-}" ] || { echo "gh: not logged in" >&2; exit 1; }
[ -z "${GH_DEPENDABOT:-}" ] || echo "$GH_DEPENDABOT"
EOF
chmod +x "$ROOT/bin/gh"
export PATH="$ROOT/bin:$PATH"
export VITHANCO_MAINTAINER=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

# A engine consumer's release.sh that only accepts being asked to bump: anything else
# would build, and the log says what it was asked.
stub_release_sh() { # dir
    cat > "$1/release.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "$(basename "$PWD") $*" >> "$RELEASE_LOG"
[[ " $* " == *" --bump-only "* ]] || { echo "release.sh asked to build" >&2; exit 1; }
F=package.json; [ -f "$F" ] || F=plugin.json
CURRENT=$(node -p "require('./$F').version")
NEW=$(node -p "const [a,b,c]='$CURRENT'.split('.').map(Number); [a,b,c+1].join('.')")
node -e "const fs=require('fs');const j=require('./$F');j.version='$NEW';fs.writeFileSync('$F',JSON.stringify(j)+'\n')"
[ ! -f manifest.json ] || cp package.json manifest.json
EOF
    chmod +x "$1/release.sh"
}

given_everything_at() { # version, in a fresh WORK standing in for a merged VGraph
    WORK=$(mktemp -d "$ROOT/work.XXXXXX") || exit 1
    export GH_LOG="$WORK/gh.log" RELEASE_LOG="$WORK/release.log"
    : > "$GH_LOG"; : > "$RELEASE_LOG"
    cp "$REPO_ROOT/release-plugins.sh" "$WORK/"
    printf '#!/bin/sh\necho built >> "%s/built.log"\n' "$WORK" > "$WORK/build-wasm.sh"
    chmod +x "$WORK/build-wasm.sh"
    for p in obsidian-vithanco vscode-vithanco vgraph-mcp mapping-skills; do
        git init -q --bare -b main "$WORK/$p.git"
        git init -q -b main "$WORK/$p"
        git -C "$WORK/$p" remote add origin "$WORK/$p.git"
        printf '{"version":"%s"}\n' "$1" > "$WORK/$p/package.json"
        stub_release_sh "$WORK/$p"
        git -C "$WORK/$p" add . && git -C "$WORK/$p" commit -qm "at $1"
    done
    cp "$WORK/obsidian-vithanco/package.json" "$WORK/obsidian-vithanco/manifest.json"
    git -C "$WORK/obsidian-vithanco" add . && git -C "$WORK/obsidian-vithanco" commit -qm manifest
    # The agent plugin has no package.json: each agent reads its own manifest.
    git -C "$WORK/mapping-skills" mv package.json plugin.json && git -C "$WORK/mapping-skills" commit -qm plugin.json
    printf '{"plugins":[{"path":"obsidian-vithanco","version":"%s"},{"path":"vscode-vithanco","version":"%s"},{"path":"vgraph-mcp","version":"%s"},{"path":"mapping-skills","version":"%s"}]}\n' \
        "$1" "$1" "$1" "$1" > "$WORK/plugins.json"
    printf '%s\n' '*.git/' obsidian-vithanco/ vscode-vithanco/ vgraph-mcp/ mapping-skills/ out gh.log release.log built.log > "$WORK/.gitignore"
    git init -q --bare -b main "$WORK/vgraph.git"
    git -C "$WORK" init -q -b main
    git -C "$WORK" remote add origin "$WORK/vgraph.git"
    git -C "$WORK" add . && git -C "$WORK" commit -qm "at $1"
    git -C "$WORK" push -q origin main
}
bump() { just --justfile "$REPO_ROOT/justfile" --working-directory "$WORK" plugins-release "$@" >"$WORK/out" 2>&1; }
nothing_bumped() { # why
    [ -s "$RELEASE_LOG" ] && fail "$1: a engine consumer was bumped: $(cat "$RELEASE_LOG")"
    [ "$(git -C "$WORK/vgraph.git" log -1 --format=%s main)" = "at 1.2.3" ] || fail "$1: main on origin moved"
}

# Given every engine consumer at 1.2.3 and VGraph merged, when bumping a patch, then
# every engine consumer is bumped without building anything, VGraph's half is committed
# and pushed to main with nothing else, no PR is opened, and the checkout is clean.
given_everything_at 1.2.3
bump patch || fail "plugins-release patch failed: $(cat "$WORK/out")"
[ "$(wc -l < "$RELEASE_LOG" | tr -d ' ')" = 4 ] || fail "wanted all four engine consumers bumped: $(cat "$RELEASE_LOG")"
git -C "$WORK/vgraph.git" show main:plugins.json | node -e "
    const p = JSON.parse(require('fs').readFileSync(0, 'utf8')).plugins.find(p => p.path === 'mapping-skills');
    process.exit(p.version === '1.2.4' ? 0 : 1)" || fail "the agent plugin's bump, read from its plugin.json, is not in plugins.json"
[ -f "$WORK/built.log" ] && fail "plugins-release built the engine"
git -C "$WORK/vgraph.git" show main:plugins.json 2>/dev/null | grep -q '1.2.4' \
    || fail "main on origin does not carry the bumped plugins.json"
[ "$(git -C "$WORK/vgraph.git" diff --name-only main~1 main)" = plugins.json ] \
    || fail "the bump commit carries more than plugins.json: $(git -C "$WORK/vgraph.git" diff --name-only main~1 main)"
[ "$(git -C "$WORK/vgraph.git" branch --list | wc -l | tr -d ' ')" = 1 ] \
    || fail "a branch besides main was pushed: $(git -C "$WORK/vgraph.git" branch --list)"
git -C "$WORK/vgraph-mcp" diff --quiet -- package.json \
    && fail "vgraph-mcp's bump is not waiting uncommitted in its checkout"
grep -q '^pr create' "$GH_LOG" && fail "a PR was opened: $(cat "$GH_LOG")"
[ "$(git -C "$WORK" branch --show-current)" = main ] || fail "left VGraph on $(git -C "$WORK" branch --show-current)"
[ -z "$(git -C "$WORK" status --porcelain)" ] || fail "left VGraph dirty: $(git -C "$WORK" status --porcelain)"
grep -q 'just release' "$WORK/out" || fail "does not say 'just release' comes next: $(cat "$WORK/out")"

# Given an explicit version, when bumping, then the branch is named after it.
given_everything_at 1.2.3
bump 2.0.0 || fail "plugins-release 2.0.0 failed: $(cat "$WORK/out")"
grep -q -- '--bump-only 2.0.0' "$RELEASE_LOG" || fail "engine consumers were not asked for 2.0.0: $(cat "$RELEASE_LOG")"

# Given VGraph with uncommitted changes, when bumping, then nothing is bumped:
# the commit would sweep them into the release PR.
given_everything_at 1.2.3
echo 'change' > "$WORK/stray.txt"
bump patch && fail "bumped over an uncommitted VGraph"
grep -q 'uncommitted' "$WORK/out" || fail "does not say VGraph is uncommitted: $(cat "$WORK/out")"
nothing_bumped "uncommitted VGraph"

# Given a VGraph commit not on origin/main, when bumping, then nothing is bumped:
# the push would carry that commit along.
given_everything_at 1.2.3
git -C "$WORK" commit -qm "local only" --allow-empty
bump patch && fail "bumped on top of a commit that is not on origin/main"
grep -q 'origin/main' "$WORK/out" || fail "does not name origin/main: $(cat "$WORK/out")"
nothing_bumped "unpushed VGraph"

# Given an open Dependabot PR, when bumping, then nothing is bumped and the PR is
# named: a dependency change main lacks would ship unreleased.
given_everything_at 1.2.3
GH_DEPENDABOT="  https://example.invalid/pull/31  bump vsce" bump patch && fail "bumped with a Dependabot PR open"
grep -q 'pull/31' "$WORK/out" || fail "does not name the open Dependabot PR: $(cat "$WORK/out")"
nothing_bumped "open Dependabot PR"

# Given an open Dependabot PR and IGNORE_DEPENDABOT=1, when bumping, then it bumps.
given_everything_at 1.2.3
GH_DEPENDABOT="  https://example.invalid/pull/31  bump vsce" IGNORE_DEPENDABOT=1 bump patch \
    || fail "IGNORE_DEPENDABOT=1 did not release past the open PR: $(cat "$WORK/out")"

# Given gh unable to list PRs, when bumping, then nothing is bumped: an unchecked
# release is not a checked one.
given_everything_at 1.2.3
GH_FAIL=1 bump patch && fail "bumped without knowing which Dependabot PRs are open"
grep -q 'could not list Dependabot PRs' "$WORK/out" || fail "does not say the check failed: $(cat "$WORK/out")"
nothing_bumped "gh failing"

# Given VGraph behind origin/main, when bumping, then nothing is bumped: the push
# would be refused after every consumer had been bumped.
given_everything_at 1.2.3
OTHER=$(mktemp -d "$ROOT/other.XXXXXX") && git clone -q "$WORK/vgraph.git" "$OTHER/vgraph"
git -C "$OTHER/vgraph" commit -qm "pushed elsewhere" --allow-empty && git -C "$OTHER/vgraph" push -q origin main
bump patch && fail "bumped behind origin/main"
grep -q 'git pull' "$WORK/out" || fail "does not say to pull: $(cat "$WORK/out")"
[ -s "$RELEASE_LOG" ] && fail "behind origin/main: a engine consumer was bumped: $(cat "$RELEASE_LOG")"

# The real engine consumers' release.sh, asked only to bump: the version moves and
# nothing is built, installed or copied in. Skips a plugin that is not cloned.
REAL=$(mktemp -d "$ROOT/real.XXXXXX") || exit 1
cat > "$ROOT/bin/npm" <<'EOF'
#!/bin/sh
echo "npm $*" >> "$TOOL_LOG"; exit 1
EOF
cp "$ROOT/bin/npm" "$ROOT/bin/npx" && sed -i.bak 's/npm \$\*/npx $*/' "$ROOT/bin/npx"
chmod +x "$ROOT/bin/npm" "$ROOT/bin/npx"
export TOOL_LOG="$REAL/tools.log"
mkdir -p "$REAL/website/Package" "$REAL/fonts"
printf '\0asm' > "$REAL/website/Package/VGraphWasm.wasm"
cp "$REPO_ROOT/LICENSE" "$REPO_ROOT/NOTICE" "$REAL/"
for spec in "obsidian-vithanco:manifest.json package.json versions.json scripts/set-version.mjs" \
            "vscode-vithanco:package.json" \
            "vgraph-mcp:package.json server.json" \
            "mapping-skills:plugin.json .claude-plugin/plugin.json gemini-extension.json"; do
    p=${spec%%:*}
    [ -f "$REPO_ROOT/$p/release.sh" ] || { echo "· skipping $p: not cloned"; continue; }
    for f in release.sh ${spec#*:}; do mkdir -p "$(dirname "$REAL/$p/$f")"; cp "$REPO_ROOT/$p/$f" "$REAL/$p/$f"; done
    : > "$TOOL_LOG"
    ( cd "$REAL/$p" && VGRAPH_REPO="$REAL" ./release.sh --bump-only 9.8.7 ) >"$REAL/out" 2>&1 \
        || fail "$p: release.sh --bump-only failed: $(cat "$REAL/out")"
    for f in ${spec#*:}; do
        [ "$(node -p "'version' in require('$REPO_ROOT/$p/$f')" 2>/dev/null)" = true ] || continue
        [ "$(node -p "require('$REAL/$p/$f').version")" = 9.8.7 ] || fail "$p: $f was not bumped"
    done
    [ -s "$TOOL_LOG" ] && fail "$p: bump-only ran $(cat "$TOOL_LOG")"
    [ -e "$REAL/$p/VGraphWasm.wasm" ] && fail "$p: bump-only copied the engine in"
    [ -e "$REAL/$p/vendor" ] && fail "$p: bump-only vendored the engine"
    [ -e "$REAL/$p/skills" ] && fail "$p: bump-only copied the engine into the skills"
done

[ "$FAILED" -eq 0 ] && echo "✓ plugins-release"
exit "$FAILED"
