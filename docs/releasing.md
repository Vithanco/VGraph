# Releasing

The engine and each of its consumers release on their own, each from its own
repository and at its own version. Why: [ADR 0036](./adr/0036-each-package-releases-on-its-own.md).

| Repository | `just publish` ships |
| --- | --- |
| VGraph | tag, GitHub release, `@vithanco/vgraph` on npm |
| vscode-vithanco | tag, GitHub release with the `.vsix`, VS Code Marketplace |
| obsidian-vithanco | tag, GitHub release, which Obsidian reads |
| vgraph-mcp | tag, `@vithanco/vgraph-mcp` on npm, MCP Registry, Cloud Run |
| mapping-skills | tag, which agents install from |

## Before the first release

- `export VITHANCO_MAINTAINER=1` in the shell that publishes.
- Logged in: `gh`, and `npm` (2FA) for the engine and vgraph-mcp. vgraph-mcp also
  needs `gcloud` and `mcp-publisher`; its `just doctor` lists them.

## A release

In the repository being released, on a clean `main` at `origin/main`:

```bash
just release minor     # patch, minor, major or X.Y.Z; VGraph takes X.Y.Z only
```

This commits the version and pushes it to `main`, so CI checks the release
commit. Once CI has passed:

```bash
just publish
```

If it stops halfway, run it again: every step it already did is skipped.

VGraph's `main` carries a `-dev` version between releases. Its `just release`
defaults to dropping the `-dev`, and its `just publish` refuses a commit on which
the checks `main`'s ruleset requires have not passed, then moves `main` to the
next `-dev`.

## A new engine in a consumer

Dependabot opens a pull request in each consumer for a new `@vithanco/vgraph`.
vgraph-mcp also pins VGraph in `Package.swift`: bump it on the same pull request,
or `test/engine.test.mjs` fails. mapping-skills copies the engine in with
`just update-engine`.

To try an unreleased engine in a consumer, stage the package in VGraph
(`./build-wasm.sh --release && scripts/stage-npm-package.sh .build/npm-package`)
and `npm install` that folder in the consumer. Don't commit that.
