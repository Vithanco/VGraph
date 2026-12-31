#!/usr/bin/env bash
# Publishing is three outward steps (tag, GitHub release, npm), any of which can
# fail half-way, so a re-run has to pick up where the last one stopped. 1.3.0's
# first run lost GitHub mid-way: the tag was made locally but never pushed, and
# the re-run then failed on creating it again.
set -uo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(mktemp -d) || exit 1
trap 'rm -rf "$ROOT"' EXIT
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

mkdir "$ROOT/bin"
cat > "$ROOT/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >> "$CALLS"
[ "$1 $2" = "release view" ] && { [ -n "${GH_RELEASED:-}" ]; exit; }
case " $* " in *" --notes-file - "*) cat > "$CALLS.notes" ;; esac
exit 0
EOF
cat > "$ROOT/bin/npm" <<'EOF'
#!/usr/bin/env bash
echo "npm $*" >> "$CALLS"
[ "$1" = view ] && [ -n "${NPM_PUBLISHED:-}" ] && echo "$NPM_PUBLISHED"
exit 0
EOF
chmod +x "$ROOT/bin/gh" "$ROOT/bin/npm"
export PATH="$ROOT/bin:$PATH"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

given_release_commit() { # in a fresh clone WORK whose origin holds the release commit
    WORK=$(mktemp -d "$ROOT/work.XXXXXX") || exit 1
    export CALLS="$WORK/calls"
    : > "$CALLS"
    unset GH_RELEASED NPM_PUBLISHED
    git init -q --bare -b main "$WORK/origin.git"
    git init -q -b main "$WORK/clone"
    git -C "$WORK/clone" remote add origin "$WORK/origin.git"
    git -C "$WORK/clone" commit -q --allow-empty -m "chore: release engine 1.3.0"
    git -C "$WORK/clone" push -q origin main
    echo package > "$WORK/vithanco-vgraph-1.3.0.tgz"
    export CHANGELOG_FILE="$WORK/CHANGELOG.md"
    printf '%s\n' "## Unreleased" "" "## 1.3.0" "" "- Wider." "" "## 1.2.0" "" "- Older." > "$CHANGELOG_FILE"
}
publish() { (cd "$WORK/clone" && "$REPO_ROOT/scripts/publish-engine.sh" 1.3.0 "$WORK/vithanco-vgraph-1.3.0.tgz") >"$WORK/log" 2>&1; }
on_origin() { git -C "$WORK/clone" ls-remote --exit-code --tags origin refs/tags/1.3.0 >/dev/null 2>&1; }
called() { grep -q "$1" "$CALLS"; }

# Given nothing published yet, when published, then the tag reaches origin, and
# the GitHub release and npm both get the one tarball.
given_release_commit
publish || fail "a first publish failed: $(cat "$WORK/log")"
on_origin || fail "the tag did not reach origin"
called "gh release create 1.3.0 .*vithanco-vgraph-1.3.0.tgz" || fail "no GitHub release with the tarball: $(cat "$CALLS")"
called "npm publish .*vithanco-vgraph-1.3.0.tgz" || fail "npm did not get the tarball: $(cat "$CALLS")"
[ "$(cat "$CALLS.notes" 2>/dev/null)" = "- Wider." ] || fail "the GitHub release does not carry 1.3.0's changelog entries: $(cat "$CALLS")"

# Given a version before this one that never got a tag, when published, then the
# GitHub release describes it too, and stops at the last one that did.
given_release_commit
printf '%s\n' "## 1.3.0" "" "- Wider." "" "## 1.2.1" "" "- Skipped." "" "## 1.2.0" "" "- Older." > "$CHANGELOG_FILE"
git -C "$WORK/clone" push -q origin HEAD:refs/tags/1.2.0
publish || fail "publishing after a skipped version failed: $(cat "$WORK/log")"
grep -q "Skipped" "$CALLS.notes" || fail "the GitHub release leaves out a version that was never published"
grep -q "Older" "$CALLS.notes" && fail "the GitHub release repeats a published version"

# Given no changelog entries for the version, when published, then nothing is made.
given_release_commit
printf '%s\n' "## Unreleased" "" "- Wider." > "$CHANGELOG_FILE"
publish && fail "published a version the changelog does not describe"
on_origin && fail "tagged a version the changelog does not describe"
called "gh release create" && fail "made a GitHub release without notes"
called "npm publish" && fail "published to npm without notes"

# Given a tag made locally whose push failed, when re-run, then the tag is pushed
# and publishing goes on.
given_release_commit
git -C "$WORK/clone" tag -a 1.3.0 -m "Engine 1.3.0"
publish || fail "a re-run after a failed tag push failed: $(cat "$WORK/log")"
on_origin || fail "the re-run did not push the local tag"
called "npm publish" || fail "the re-run stopped before npm"

# Given origin cannot be reached, when published, then nothing is made: no
# local tag for the next run to trip over, no release, no npm.
given_release_commit
git -C "$WORK/clone" remote set-url origin "$WORK/nowhere.git"
publish && fail "published while origin was unreachable"
git -C "$WORK/clone" rev-parse -q --verify refs/tags/1.3.0 >/dev/null && fail "made a local tag while origin was unreachable"
called "gh release create" && fail "made a GitHub release while origin was unreachable"
called "npm publish" && fail "published to npm while origin was unreachable"

# Given a local tag 1.3.0 on another commit, when published, then it is refused
# rather than pushed: the tag must name the release commit.
given_release_commit
git -C "$WORK/clone" tag -a 1.3.0 -m "Engine 1.3.0" HEAD
git -C "$WORK/clone" commit -q --allow-empty -m "later"
git -C "$WORK/clone" push -q origin main
publish && fail "pushed a tag that names another commit"
grep -q "another commit" "$WORK/log" || fail "refused without saying the tag names another commit: $(cat "$WORK/log")"
on_origin && fail "a tag naming another commit reached origin"

# Given everything already published, when re-run, then nothing is made again.
given_release_commit
publish >/dev/null
: > "$CALLS"
export GH_RELEASED=1 NPM_PUBLISHED=1.3.0
publish || fail "a re-run after a full publish failed: $(cat "$WORK/log")"
called "gh release create" && fail "made the GitHub release twice"
called "npm publish" && fail "published to npm twice"

[ "$FAILED" -eq 0 ] && echo "✓ publish-engine"
exit "$FAILED"
