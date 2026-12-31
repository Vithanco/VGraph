# Releasing

The engine, swiftGraphviz under it and each of its consumers release on their own,
each from its own repository and at its own version. Why: [ADR 0036](./adr/0036-each-package-releases-on-its-own.md).

| Repository | `just publish` ships |
| --- | --- |
| swiftGraphviz | tag, which SwiftPM resolves; GitHub release |
| VGraph | tag, GitHub release, `@vithanco/vgraph` on npm |
| vscode-vithanco | tag, GitHub release with the `.vsix`, VS Code Marketplace |
| obsidian-vithanco | tag, GitHub release, which Obsidian reads |
| vgraph-mcp | tag, GitHub release, `@vithanco/vgraph-mcp` on npm, MCP Registry, Cloud Run |
| mapping-skills | tag, which agents install from; GitHub release, which Gemini CLI installs from |

## Before the first release

- `export VITHANCO_MAINTAINER=1` in the shell that publishes.
- Logged in: `gh`, and `npm` (2FA) for the engine and vgraph-mcp. vgraph-mcp also
  needs `gcloud` and `mcp-publisher`; its `just doctor` lists them.

## A release

In the repository being released, on a clean `main` at `origin/main`:

```bash
just release minor     # patch, minor, major or X.Y.Z; VGraph and swiftGraphviz take X.Y.Z only
```

This commits the version and pushes it to `main`, so CI checks the release
commit. Once CI has passed:

```bash
just publish
```

If it stops halfway, run it again: every step it already did is skipped.

Release notes are written in each repository's `CHANGELOG.md`, with each change.
GitHub's generated notes list only merged pull requests, and in the words of the
commit rather than the user's. `just release` gives the entries under
`## Unreleased` the version and refuses when there are none; `just publish` puts
them on the GitHub release; in VGraph, with those of versions that were released but
never published.

The website has no versions, so its `CHANGELOG.md` goes by the day a change went
live. The converter has none either and is downloaded from the website, so its
changes are listed there.

VGraph's `main` carries a `-dev` version between releases. Its `just release`
defaults to dropping the `-dev`, and its `just publish` refuses a commit on which
the checks `main`'s ruleset requires have not passed, then moves `main` to the
next `-dev`.

## A new engine in a consumer

Dependabot opens a pull request in each consumer for a new `@vithanco/vgraph`.
Copy what the consumer's users will notice from VGraph's changelog into its own:
they do not read the engine's.
vgraph-mcp also pins VGraph in `Package.swift`: bump it on the same pull request,
or `test/engine.test.mjs` fails. mapping-skills copies the engine in with
`just update-engine`.

To try an unreleased engine in a consumer, stage the package in VGraph
(`./build-wasm.sh --release && scripts/stage-npm-package.sh .build/npm-package`)
and `npm install` that folder in the consumer. Don't commit that.
