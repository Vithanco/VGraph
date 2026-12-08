# 40. The MCP servers live in their own repository

Date: 2026-11-22

## Status

Accepted. Amended on 2026-12-08, when [0036](./0036-each-package-releases-on-its-own.md)
gave every package its own release: vgraph-mcp now depends on VGraph by URL and
builds on its own.

## Context

The MCP servers (stdio, the HTTP server behind `mcp.vithanco.com`, and the npm
host) mostly changed on their own, and they brought swift-nio and the MCP SDK into
VGraph's `Package.swift`, which every package depending on VGraph resolves. The
npm host was already an engine consumer like the plugins, but the only one
living inside VGraph.

## Decision

They move to `Vithanco/vgraph-mcp`. The Swift servers and the npm host move
together, because the host's `tools.json` is generated from the Swift server.

Its `Package.swift` depends on VGraph by URL at one released engine version, the
same one its `package.json` pins as `@vithanco/vgraph`. VGraph exports its
`TestSupport` target as `VGraphTestSupport`, so the servers' tests use the same
wiring as VGraph's.

## Consequences

VGraph's CI no longer sees a change that breaks the servers. They meet a new
engine when they move their pins, in their own tests.

The Cloud Run image is built from this repository's tracked sources; it fetches
the VGraph release that `Package.resolved` pins.

## Alternatives considered

- **A path dependency on a VGraph checkout around it**, as at first. Every
  consumer then shipped one engine build, but the repository could not build
  alone; it went with the lockstep (0036).
- **Moving only the npm host.** `tools.json` would then be generated across
  repositories.
