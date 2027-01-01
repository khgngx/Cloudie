# Additional AI Tool Providers Research (#10)

Cloudie supports **Claude Code**, **Antigravity** and **Codex**. Below is a feasibility assessment for additional candidates.

## Summary

| Provider | Local quota source | Read-only feasible? | Status |
| --- | --- | --- | --- |
| **Codex CLI** | `codex app-server`, method `account/rateLimits/read` | Yes | **Supported** (checked with codex-cli 0.178.0) |
| **Gemini CLI** | `~/.gemini/oauth_creds.json` | No public local quota percentage endpoint | Not currently feasible |
| **Cursor** | Local SQLite/state DB (`state.vscdb`) + web session token | Fragile / requires undocumented web endpoint | Deferred |

## Findings

### Codex CLI
- `codex app-server` is the JSON-RPC interface the CLI ships for other apps. Cloudie starts it, sends
  `initialize` and `account/rateLimits/read`, and stops it again (about 2 seconds).
- Codex uses its own sign-in, so Cloudie never reads `~/.codex/auth.json`. The request calls no model.
- Window lengths depend on the plan: 5 hours and 7 days, or a single 30-day window on the free plan.
- Implemented in `CodexUsageProvider`.

### Gemini CLI
- Stores OAuth credentials locally under `~/.gemini/`, but does not expose a local quota server or cached percentage file.
- Wait for an official local stats/quota endpoint before implementing a provider.

### Cursor
- Stores IDE state locally inside Application Support SQLite databases.
- Usage percentages are typically fetched by the Cursor client from private web APIs using session cookies, which are fragile and unsuitable for a read-only menu bar monitor without explicit user opt-in.

## Next Steps
- When any candidate exposes a stable, read-only local quota source, implement it conforming to `UsageProvider` in `CloudieCore` with unit-tested parsers.
