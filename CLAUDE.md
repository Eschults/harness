## This repo

- This repository *is* the harness, so `.claude/harness-rules.md` is the source here rather than a rules to follow, you are allowed to edit them.
- `docs/how-it-works.md`'s Guardrails list holds one hand-written summary per `.claude/harness-rules.md` section, for human readers only. After editing a rules section, re-read its summary, update it if needed, then run `bin/sync-guardrails` (`bin/ci` fails until you do).
- The test suite is `bin/ci` (zero-cost checks on this repo's rules text, plus shellcheck and functional tests of the `bin/` scripts; no model calls). Run it before opening a PR.
- `.claude/settings.json`'s `SessionStart` hook installs `shellcheck` when missing, since `bin/ci` hard-requires it and a fresh autonomous session has no other way to get it.
- Prompts and rules (`.claude/prompts/`, `.claude/harness-rules.md`) never name a specific tool such as `gh` or a GitHub MCP. Describe what to query instead (filters, state, paging), since routine environments differ and `gh` may not be installed.
