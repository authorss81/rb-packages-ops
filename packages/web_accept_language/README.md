# web_accept_language

Pure Redblue Accept-Language header parser and language negotiator.

## API

- `parse_accept_language(header)` - parses an `Accept-Language` header into a list of records `{tag, q, order, specificity}`. Malformed entries are skipped; invalid `q` values (`q>1`, `q<0`, non-numeric, >3 decimals) cause the entry to be rejected. Default `q` is `1.0`. Enforces an 8192-byte header limit.
- `parse_quality(value)` - parses a qvalue string into thousandths (`0..1000`), returns `-1` for invalid.
- `normalize_language_tag(tag)` - lowercases/validates a language tag (RFC 5646-style token shape), returns `""` for invalid. `*` is preserved.
- `matches_language(range_tag, language_tag)` - RFC 4647 basic filtering (case-insensitive, subtag prefix fallback, `*` wildcard).
- `rank_languages(entries)` - sorts parsed entries by `q` desc, specificity desc, original order asc (stable); returns deep-copied records (including nested lists, records, and map records) so caller entries are not aliased or mutated. Tags are validated and normalized, invalid/unsafe tags are skipped, and returned `q`/`specificity`/`order` fields are sanitized to the coerced numeric values used for ordering. Invalid tags are skipped and numeric fields are sanitized; any copy-depth, cycle/ancestor, call-wide node-budget (4096 nodes across the entire call), key-scan/key-field cap, or construction failure fails closed and returns `[]` rather than a silently truncated ranking. No caller records or rejection state are retained across calls. `rank_languages_status(entries)` exposes the same logic with an explicit `{ok, entries, status, truncated, error}` contract so callers can distinguish success from invalid input, entry-count overflow, copy-budget exhaustion, and copy failure; `truncated` is always `no` because failures are never returned as partial rankings.
- `best_match(header, available)` - returns the best matching tag from `available` (original casing preserved), or `""` when none match. `best_match_status(header, available)` returns `{tag, status, exhausted, work}` where `status` distinguishes `matched`, `no_match`, `invalid_input`, and defensive `exhausted` work-budget outcomes without changing the legacy `""` contract.

## Behavior notes

- Header byte length is capped at 8192 bytes, comma/semicolon part floods are capped, `available` accepts at most 256 entries, and `rank_languages` accepts at most 256 entries; oversized inputs return `""`/`[]`. `best_match` rejects incompatible first-character/length range pairs cheaply and enforces a defensive total comparison work ceiling (`4194304`) that is above the maximum work possible under the 8192-byte header and 256-available caps, so maximum legal matrices complete deterministically and a hostile header cannot force fallback by exhausting the budget. If the defensive ceiling is ever exceeded, it still fails closed with `""`.
- ASCII CTL/DEL bytes in headers are rejected, except HTAB which is accepted only as legal RFC 9110 OWS around list separators, leading/trailing OWS, and weights; embedded HTAB in tags/weights is rejected. Malformed entries, unknown or bare parameters, and duplicate/trailing weights are skipped.
- Language tags accept ASCII letters/digits only; Unicode case-folding lookalikes (for example `K`, `İ`, `ſ`, fullwidth letters) are rejected.
- Ranking numeric fields must be finite whole numbers in bounds (`q` and `specificity` 0..1000, `order` 0..1000); invalid or out-of-range fields are coerced to safe defaults (`q`/`specificity` 0, `order` 1000) and whole-valued numbers are normalized to integers before fixed-width key encoding and in returned records. Sorting is stable O(n log n).
- Quality values follow RFC 9110 qvalue grammar (`0`, `1`, `0.`, `1.`, up to 3 fractional digits) and are parsed with bounded precision (thousandths integer internally). Header weights require strict `q=` syntax with no whitespace around `=`; a leading `Accept-Language:` field label is not accepted in field-values. Tag and qvalue trimming is bounded before scanning (255 tag chars plus 64 OWS padding; 5 qvalue chars plus 64 OWS padding).
- `*` header wildcard is respected; `q=0` excludes a range. Literal `*` entries in `available` are not concrete languages and are skipped.
- Tie-breaking is stable: quality, then specificity, then original header order; for available ties, first available wins.
- Invalid q values are rejected (entry skipped); malformed tags/entries are skipped.
- RFC 4647 prefix fallback (e.g. `en` matches `en-US`) and case-insensitive matching.
- Header length limit guards against oversized input.

## Attribution

Behavior modeled on RFC 9110 and RFC 4647. Reference implementations studied: jshttp/negotiator (MIT). Implementation is original pure Redblue.
