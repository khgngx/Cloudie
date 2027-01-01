# Additional AI Tool Providers Research (#10)

Cloudie currently supports **Claude Code** and **Antigravity**. Below is a feasibility assessment for additional candidates.

## Summary

| Provider | Local quota source | Read-only feasible? | Status |
| --- | --- | --- | --- |
| **Codex CLI** | `~/.codex/auth.json` (OAuth token) + backend usage endpoint | Potentially yes (depends on undocumented API stability) | Needs live verification |
| **Gemini CLI** | `~/.gemini/oauth_creds.json` | No public local quota percentage endpoint | Not currently feasible |
| **Cursor** | Local SQLite/state DB (`state.vscdb`) + web session token | Fragile / requires undocumented web endpoint | Deferred |

## Findings

### Codex CLI
- Stores authentication metadata locally under `~/.codex/`.
- Does not persist live quota percentages directly on disk; reading quota requires calling an authenticated remote endpoint.
- Before adding a `UsageProvider`, verify the endpoint schema and token-refresh behavior without triggering browser logins or Keychain prompts.

### Gemini CLI
- Stores OAuth credentials locally under `~/.gemini/`, but does not expose a local quota server or cached percentage file.
- Wait for an official local stats/quota endpoint before implementing a provider.

### Cursor
- Stores IDE state locally inside Application Support SQLite databases.
- Usage percentages are typically fetched by the Cursor client from private web APIs using session cookies, which are fragile and unsuitable for a read-only menu bar monitor without explicit user opt-in.

## Next Steps
- When any candidate exposes a stable, read-only local quota source, implement it conforming to `UsageProvider` in `CloudieCore` with unit-tested parsers.
