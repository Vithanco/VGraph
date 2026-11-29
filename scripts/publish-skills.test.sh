#!/usr/bin/env bash
# Agents install the plugin straight from git, so publishing it is committing
# the engine `just release` copied in, with the bump, and tagging that on main.
set -uo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(mktemp -d) || exit 1
trap 'rm -rf "$ROOT"' EXIT
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

export VITHANCO_MAINTAINER=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
ENGINE=skills/vgraph/scripts/engine

given_a_release_at() { # version, built and copied in, in a fresh WORK standing in for VGraph
    WORK=$(mktemp -d "$ROOT/work.XXXXXX") || exit 1
    mkdir -p "$WORK/website/Package" "$WORK/scripts" "$WORK/Sources"
    cp "$REPO_ROOT/scripts/check-engine-build.sh" "$REPO_ROOT/scripts/check-wasm-optimized.sh" "$WORK/scripts/"
    echo 'engine' > "$WORK/Sources/engine.swift"
    printf '\0asm\1\0\0\0' > "$WORK/website/Package/VGraphWasm.wasm"
    for p in obsidian-vithanco vscode-vithanco vgraph-mcp; do
        git init -q -b main "$WORK/$p" && git -C "$WORK/$p" commit -q --allow-empty -m init
    done
    printf '%s\n' '*.git/' obsidian-vithanco/ vscode-vithanco/ vgraph-mcp/ mapping-skills/ website/Package/ out > "$WORK/.gitignore"
    git init -q --bare -b main "$WORK/vgraph.git"
    git -C "$WORK" init -q -b main
    git -C "$WORK" remote add origin "$WORK/vgraph.git"
    git -C "$WORK" add . && git -C "$WORK" commit -qm engine && git -C "$WORK" push -q origin main
    ( cd "$WORK" && "$REPO_ROOT/scripts/record-engine-build.sh" website/Package )
    # The plugin as published last time, then the bump and engine `just release` left uncommitted.
    S="$WORK/mapping-skills"
    git init -q --bare -b main "$S.git"
    git init -q -b main "$S" && git -C "$S" remote add origin "$S.git"
    mkdir -p "$S/$ENGINE" "$S/.claude-plugin"
    echo old > "$S/$ENGINE/VGraphWasm.wasm"
    for m in plugin.json .claude-plugin/plugin.json gemini-extension.json; do echo '{"version":"0.0.1"}' > "$S/$m"; done
    git -C "$S" add . && git -C "$S" commit -qm "at 0.0.1" && git -C "$S" push -q origin main
    for m in plugin.json .claude-plugin/plugin.json gemini-extension.json; do printf '{"version":"%s"}\n' "$1" > "$S/$m"; done
    cp "$WORK/website/Package/VGraphWasm.wasm" "$WORK/website/Package/VGRAPH_BUILD" "$S/$ENGINE/"
    echo notice > "$S/NOTICE"
}
publish() { just --justfile "$REPO_ROOT/justfile" --working-directory "$WORK" publish-skills >"$WORK/out" 2>&1; }
origin_tag() { git -C "$WORK/mapping-skills.git" rev-parse -q --verify "refs/tags/$1^{commit}"; }

# Given the engine and the bump copied in, when publishing, then both are committed
# on main, main is pushed, and the tag on origin names that commit.
given_a_release_at 1.2.3
publish || fail "publish-skills failed: $(cat "$WORK/out")"
TAG=$(origin_tag 1.2.3) || fail "origin has no tag 1.2.3"
[ "$TAG" = "$(git -C "$WORK/mapping-skills.git" rev-parse main)" ] || fail "the tag is not main on origin"
git -C "$WORK/mapping-skills.git" show "1.2.3:$ENGINE/VGraphWasm.wasm" | cmp -s - "$WORK/website/Package/VGraphWasm.wasm" \
    || fail "the tag does not carry the engine VGraph built"
for m in plugin.json .claude-plugin/plugin.json gemini-extension.json NOTICE; do
    git -C "$WORK/mapping-skills" diff --quiet 1.2.3 -- "$m" || fail "$m is not committed under the tag"
done

# Given the version already tagged on origin, when publishing again (a resumed
# publish-all), then it says so and pushes nothing.
given_a_release_at 1.2.3
publish || fail "first publish failed: $(cat "$WORK/out")"
BEFORE=$(git -C "$WORK/mapping-skills.git" rev-parse main)
echo later > "$WORK/mapping-skills/NOTICE"
publish || fail "publishing a published version failed: $(cat "$WORK/out")"
grep -q 'already' "$WORK/out" || fail "does not say it is already published: $(cat "$WORK/out")"
[ "$(git -C "$WORK/mapping-skills.git" rev-parse main)" = "$BEFORE" ] || fail "pushed again"

# Given the plugin carrying another engine than the one VGraph recorded, when
# publishing, then nothing is committed or tagged.
given_a_release_at 1.2.3
printf '\0asm\1\0\0\0\2' > "$WORK/mapping-skills/$ENGINE/VGraphWasm.wasm"
publish && fail "published a plugin carrying another engine"
grep -q "mapping-skills/$ENGINE/VGraphWasm.wasm" "$WORK/out" || fail "does not name the mismatched wasm: $(cat "$WORK/out")"
origin_tag 1.2.3 >/dev/null && fail "tagged a plugin carrying another engine"
[ "$(git -C "$WORK/mapping-skills" rev-list --count HEAD)" = 1 ] || fail "committed a plugin carrying another engine"

# Given the plugin on another branch, when a release starts, then it refuses:
# publishing tags and pushes whatever is checked out.
given_a_release_at 1.2.3
git -C "$WORK/mapping-skills" switch -qc some-pr
publish && fail "published the plugin from a branch"
grep -q 'mapping-skills is on .some-pr.' "$WORK/out" || fail "does not name the plugin's branch: $(cat "$WORK/out")"
origin_tag 1.2.3 >/dev/null && fail "tagged the plugin from a branch"

[ "$FAILED" -eq 0 ] && echo "✓ publish-skills"
exit "$FAILED"
