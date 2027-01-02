# ai_prompt_tmpl ledger

## Record key admission (BLOCKED_BY_CORE)

- **Issue**: Pure Redblue has no bounded key-count query or key iterator. `keys(record)` materializes the full key list before `ai_prompt_tmpl` can enforce `MAX_RECORD_FIELDS=4096`.
- **Impact**: An adversarial record with millions of fields can force large key-list materialization before refusal, affecting `render`, `estimate_tokens`, and bounded JSON validation paths that call `_record_keys_bounded`.
- **Current mitigation**: Package refuses when observed key count exceeds `MAX_RECORD_FIELDS`; it also probes the empty-key case before traversal. Fixed-schema option records use `_validate_option_shape` (no `keys()` scan). Executable boundary coverage verifies exact 4096 acceptance and 4097 rejection across top-level and nested `render`/`estimate_tokens`/`format_chat` paths plus fixed-schema options (`ai_prompt_tmpl_fix499_review26_test.rbl`, `ai_prompt_tmpl_fix499_review31_test.rbl`).
- **Host admission contract (required until core provides bounded API)**: Hosts MUST reject any untrusted record with more than 4096 enumerable fields before passing it to `ai_prompt_tmpl.render`, `ai_prompt_tmpl.estimate_tokens`, `ai_prompt_tmpl.make_chat_prompt`, or any other public API. Hosts should also enforce a reasonable total key-byte budget consistent with `MAX_VALUE_CHARS`.
- **Requested core API**: `collections.key_count(record)` / bounded key iterator, or `collections.field_optional(record, key)` returning a found flag without throwing on missing fields.

## Optional field probe (BLOCKED_BY_CORE)

- **Issue**: No optional-field primitive exists. Missing-field detection uses exact runtime message match `"Named record has no field '<key>'"`.
- **Impact**: Runtime wording/locale/contract changes could misclassify missing fields; package fails closed on non-matching runtime errors.
- **Mitigation**: Only exact message is treated as absent; all other runtime failures refuse as `record field access failed safely`. Malformed-record/access failures are not treated as missing.
- **Requested core API**: `collections.field_optional(record, key) -> {found, value}` (or equivalent) with no exception for absent fields.
