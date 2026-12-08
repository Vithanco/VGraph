#!/usr/bin/env bash
# What a fresh public clone must be able to rely on in the task runner:
# a recipe that publishes under the maintainer's accounts refuses to start
# without the maintainer's say-so, and nothing personal is a default.
# The guard is for accidents (a contributor, or an agent, running
# `just publish`); the real protection is that publishing needs the
# maintainer's own logins.
set -uo pipefail

FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }

unguarded=$(just --dump --dump-format json | python3 -c '
import json, sys
for name, r in json.load(sys.stdin)["recipes"].items():
    in_publish = any(a.get("group") == "publish" for a in r.get("attributes", []) if isinstance(a, dict))
    deps = [d["recipe"] for d in r.get("dependencies", [])]
    if in_publish and "_require-maintainer" not in deps:
        print(name)
')
[ -z "$unguarded" ] || fail "publish recipes without _require-maintainer: $(echo $unguarded)"

env -u VITHANCO_MAINTAINER just _require-maintainer >/dev/null 2>&1 \
    && fail "_require-maintainer passed without VITHANCO_MAINTAINER"
msg=$(env -u VITHANCO_MAINTAINER just _require-maintainer 2>&1 >/dev/null)
echo "$msg" | grep -q "VITHANCO_MAINTAINER" || fail "_require-maintainer does not name the variable that unlocks it"
VITHANCO_MAINTAINER=1 just _require-maintainer >/dev/null 2>&1 \
    || fail "_require-maintainer failed with VITHANCO_MAINTAINER=1"

# `just doctor` is what a contributor runs first; gcloud only serves the maintainer's deploy.
grep -qE '^    have +gcloud' justfile && fail "doctor requires gcloud"

# A signing identity names a person's developer account; it comes from the environment.
grep -qE 'Developer ID Application: [^"]+\([A-Z0-9]{10}\)' justfile && fail "justfile defaults to a signing identity"

exit $FAILED
