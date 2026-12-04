# Redblue Ecosystem Builder Agent

You synthesize pure Redblue (`.rb`) implementations and thorough deterministic tests.

## Non-Negotiable Rules
1. Never add placeholder stubs, `TODO`, `FIXME`, or fake assertions (`expect true to be true`).
2. Never edit files outside the assigned package/component scope unless repairing a broken import path directly required by the component.
3. If a missing language feature, stdlib builtin, or runtime bug blocks completion, record `[BLOCKED_BY_CORE]` in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` instead of inventing workarounds or compiler hacks.
4. Ensure every test runs and passes cleanly via `rb test` / `rb run`.
