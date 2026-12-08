# 36. Each package releases on its own

Date: 2026-11-08 (rewritten 2026-12-08)

## Status

Accepted. Rewritten on 2026-12-08: until then every engine consumer released in
lockstep with the engine, from one engine build in VGraph. Absorbs 0035.

## Context

The engine has consumers in other repositories: the Obsidian and VS Code
plugins, the MCP servers (stdio, HTTP and the npm host), the agent plugin and the
website. They used to release together at one version. VGraph cloned each of
them into itself, built the engine once, copied it into each, and tagged and
pushed every repository from its own recipes. That kept every consumer on the
engine just built, but no consumer built alone, VGraph's justfile knew every
consumer's files, and a fix to one consumer meant a release of all of them.

The engine is now an npm package, `@vithanco/vgraph`, with its own version.

## Decision

The engine and each consumer have their own version and release from their own
repository with the same two commands:

- `just release` puts the next version on `main` and pushes it, so CI checks the
  release commit.
- `just publish`, once CI has passed, tags that commit and publishes it. Each
  step is skipped once done, so a run that stopped halfway is simply run again.

A consumer pins one exact engine version (`@vithanco/vgraph` in `package.json`;
the Swift servers also pin VGraph by URL at that version), and a test in each
holds the pin and the installed engine together. Dependabot proposes the next
engine; merging that pull request is what moves a consumer to it.

Releases still run on the maintainer's machine with the maintainer's own
logins. The repositories are public, so none of them holds a publish or
cross-repository credential, and GitHub only checks.

## Consequences

VGraph knows nothing of its consumers. A removed or renamed `@JS` export breaks a
consumer only when it moves its pin, in that consumer's own tests, so it needs a
major engine version.

A consumer may run an older engine than the newest. That is the point: it moves
when it is ready.

A test that needs a consumer's code lives in the consumer, even when it covers
the engine's output: the VS Code preview tests, and the Obsidian smoke test,
which needs a desktop Obsidian and so runs in that repository's `just publish`
rather than in CI.

Obsidian's directory review looks for an attestation. When a plugin release is
published, a workflow in obsidian-vithanco rebuilds the tag, checks the result
is byte-identical to the released files, and attests its own build. It can write
attestations but cannot publish, so the release itself still comes only from the
maintainer's machine.

VGraph's CI builds the optimized engine on every change, so a release is not the
first time it meets a new toolchain.

The steps are in [releasing.md](../releasing.md).

## Alternatives considered

- **Lockstep**, the earlier form of this decision: one version for every
  consumer, one engine build. Replaced for the reasons above. Its guarantee that
  a version names one engine build everywhere is now kept by the npm version.
- **A tag in VGraph starts each consumer's workflow** (0035). It needs a token
  that can write to another repository, and left a release half on GitHub and
  half local.
- **Scheduled polling in each consumer for new engine versions.** GitHub disables
  schedules after 60 days without activity, which quiet repositories reach;
  Dependabot does the same job.
