# web_html_sanitize — Hardening Ledger

Package: `packages/web_html_sanitize` (pkg-web-204)
Concept: `web_web_html_sanitize`
Scope: Slice 2 and specification-edge hardening of the existing pure Redblue
allowlist HTML sanitizer, followed by the Slice 3 stress and specification-edge
extension (pkg-web-206).
All existing public APIs (`sanitize_html`, `strip_tags`, `escape_attr`,
`allow_tag`) and every existing test file are preserved. No FFI shims, host
calls, placeholders or TODOs are used.

## Source

Canonical `src/web_html_sanitize.rbl` and the byte-identical `.rb` compatibility
copy contain the hardened implementation:

- Existing allowlist behavior, URL-scheme filtering, data URL raster-image
  allowlisting, `srcset`/`imagesrcset` candidate parsing, `ping` URL-list
  parsing, namespaced URL attributes, option coercion and error paths are
  unchanged.
- Named references now cover the complete ISO-8859-1 legacy set and the HTML 4
  Greek, punctuation, arrow, mathematical, set, and geometric constants,
  including `eth`, `thorn`, `iquest`, `macr`, and `sup1`–`sup3`. Lookup uses
  the tokenizer's longest-match rule and follows its attribute-context rule: a
  semicolon-less reference in an attribute value stays literal when the next
  character is alphanumeric or `=`. Query strings such as
  `href="/q?a=1&copy=2"` are therefore not silently rewritten, while
  terminated references (`&copy;`) and text-mode legacy references keep
  decoding as before. Bare non-legacy names stay literal, and unknown
  terminated names no longer fall back to a shorter non-legacy prefix, so
  `&sup9;` stays literal while `&sup1;` decodes to `¹`. The documented
  `apos`/`colon` compatibility aliases still decode without a semicolon.
- Numeric references to ASCII control bytes that `escape_attr` serializes as
  numeric references are preserved when decoded back in an attribute. URL
  checks still strip controls before examining the scheme, and text-mode
  decoding keeps its established drop behavior. This makes escaped attribute
  output byte-identical across repeated sanitize passes for bytes such as
  U+0001, U+000B, U+001F, and U+007F.
- Open-tag name scanning stops at the first character that can never belong to
  a tag name. Invalid names are rejected immediately instead of scanning the
  rest of the input, keeping adversarial runs of malformed `<` fragments linear.
- An open tag that reaches EOF without an unquoted terminator returns an
  `unterminated` marker. `sanitize_html` escapes the remaining input once rather
  than retrying every following `<` against the same unterminated tail.
- Closing-tag name scanning gets the same early-invalid guard, and a closing tag
  with no unquoted terminator returns `unterminated`.
- Closing tags and ordinary stripped tags now terminate using the HTML
  tokenizer's attribute states: a quote only opens a quoted value after `=`.
  Stray quotes inside an unquoted value, such as `</p title=it's>`, no longer
  hide the terminating `>` and can no longer cause the whole remainder of the
  input to be escaped or dropped. Quoted values still protect `>` bytes, and a
  genuinely unterminated quoted value is still escaped as text.
- Raw-text close tags (`</script ...>`, `</style ...>`) and the `textarea`/
  `title` close paths use the same value-aware terminator scan.
- DOCTYPE declarations with an internal subset are skipped through the matching
  `]` and final `>`, including quoted entity declarations that contain `>`.
  Subset bracket depth is tracked, so nested conditional sections such as
  `<![INCLUDE[ <![IGNORE[ ... ]]> ]]>` close correctly. Comments inside a
  subset may contain `[`, `]`, or `>` without ending the subset early, and all
  abrupt and normal comment terminators (`<!-->`, `<!--->`, `-->`, `--!>`) are
  honored. Conditional comments such as `<![if IE]>` are deliberately not
  treated as subsets, and processing instructions keep their existing behavior.
- The canonical `src/web_html_sanitize.rbl` and byte-identical `.rb` compatibility
  copy remain in sync, and `modules/web_html_sanitize.rbl` now resolves to the
  canonical `.rbl` alongside the existing `.rb` module link.
- An unclosed quoted attribute cannot hide or leak markup that follows it: the
  remainder is escaped as text, so a later `<script>` or event handler remains
  inert text instead of being parsed as markup.
- Ordinary raw-text and drop-content semantics are unchanged: `<script>` with a
  terminator still drops through its closing tag, while `<script` without a
  terminator is escaped as text.
- Newer embedded-content elements `fencedframe` and `portal` are added to the
  never-allow and drop-content sets so their contents are discarded and a
  custom tag allowlist cannot re-enable them.

## Tests

Twenty-three suites (275 tests) are kept and extended; no previous test was deleted:

- `tests/web_html_sanitize_test.rb` (26 tests): original nominal suite.
- `tests/web_html_sanitize_slice2_hardening_test.rbl` (22 tests).
- `tests/web_html_sanitize_slice2_edge_test.rbl` (10 tests).
- `tests/web_html_sanitize_slice2_comprehensive_test.rbl` (32 tests).
- `tests/web_html_sanitize_slice2_unterminated_test.rbl` (6 tests).
- `tests/web_html_sanitize_slice2_extra_test.rbl` (10 tests).
- `tests/web_html_sanitize_slice3_edge_test.rbl` (10 tests).
- `tests/web_html_sanitize_slice3_hardening_test.rbl` (10 tests).
- `tests/web_html_sanitize_slice3_malformed_test.rbl` (8 tests).
- `tests/web_html_sanitize_slice3_extra_test.rbl` (6 tests): URL-attribute
  policy, protocol-relative and mixed-case schemes, custom-allowed URL
  attributes, malformed markup/entity edges, `strip_tags`/`escape_attr`
  robustness, `allow_tag` and config edge inputs, and idempotence.
- `tests/web_html_sanitize_slice2_realworld_test.rbl` (14 tests): closing tags
  with stray quotes, DOCTYPE internal subsets and conditional-comment
  regressions, entity/control/Unicode scheme obfuscation, attribute-quote
  injection, mixed `srcset`/`ping` candidates, raw-text close attributes,
  idempotence for the new shapes, 1500-fragment closing-tag stress, and an
  OWASP-style XSS payload battery with active-markup assertions.
- `tests/web_html_sanitize_slice2_spec_test.rbl` (16 tests): nested DOCTYPE
  conditional sections and subset comments, abrupt comment closes, declaration
  quoting, attribute and closing-tag grammar boundaries, named/numeric entity
  boundaries, URL control and safe-scheme edges, data-URL media boundaries,
  `srcset` separators and data candidates, option aliases, namespaced URL
  attributes, `strip_tags` decoding/raw-text edges, `allow_tag` boundaries,
  catchable error paths, idempotence, bounded stress across the new parser
  paths, and an additional XSS payload battery.
- `tests/web_html_sanitize_slice2_final_edge_test.rbl` (13 tests):
  attribute-context legacy named references, terminated and text-mode entity
  boundaries, numeric references in attributes and URLs, quoted raw-text
  terminators, raw close boundaries and nested drop containers, `srcset` data
  candidates with embedded commas, duplicate attributes, comments/declarations
  around dangerous content, delimiter and control-byte escaping,
  custom-allowlist shapes, idempotence, and bounded stress on the new paths.
- `tests/web_html_sanitize_slice3_spec_entities_test.rbl` (7 tests): missing
  ISO-8859-1 legacy references with and without semicolons, HTML 4
  Greek/symbol constants, longest-match decoding for names such as `&sup1;`
  that share a legacy prefix, literal bare non-legacy names and unknown
  terminated names, attribute-context preservation, `strip_tags` decoding,
  and idempotent repeated sanitizing under bounded stress.
- `tests/web_html_sanitize_slice3_stress_test.rbl` (8 tests): the remaining
  HTML 4 punctuation/spacing/format references (`OElig`, `oelig`, `Scaron`,
  `scaron`, `Yuml`, `fnof`, `circ`, `tilde`, `lowast`, `sbquo`, `bdquo`,
  `lsaquo`, `rsaquo`, `ensp`, `emsp`, `thinsp`, `zwnj`, `zwj`, `lrm`, `rlm`),
  literal bare non-legacy names, comment/declaration terminator matrices,
  raw-text close boundaries and nested drop containers, encoded URL schemes
  and data/srcset/ping/xlink edges, attribute grammar edges, bounded stress
  over malformed `<` runs, declarations, entities, and raw-text containers,
  and an idempotence/active-markup corpus.
- `tests/web_html_sanitize_slice3_final_test.rbl` (12 tests): tokenizer-level
  unquoted-slash values and void rendering, HTML control character references
  in attributes and URL schemes, data-image media-type boundaries for mixed
  case, empty subtypes and SVG/XML, `srcset` comma/data candidates and a
  rejected unsafe candidate, whitespace/newline-separated `ping` lists,
  comment and DOCTYPE terminator shapes, self-closing raw-text and drop-content
  boundaries, mutation-XSS container/attribute shapes, `strip_tags` raw-text
  extraction with the decode option, `allow_tag` coercions and custom tag
  allowlists, duplicate-attribute first-wins behavior, attribute-context
  semicolon-less named references, and idempotent control-byte round trips.
- `tests/web_html_sanitize_slice3_edgecases_test.rbl` (9 tests): newer
  embedded-content attack surface (`fencedframe`, `portal`) dropping contents
  and resisting custom allowlists, URL-scheme control/entity splicing,
  longest-match named references and attribute-context preservation, numeric
  control and noncharacter boundaries, nested DOCTYPE conditional subsets,
  malformed declaration/raw-text containment, `srcset`/`ping` candidate
  filtering, `strip_tags` decoding boundaries, and bounded stress/idempotence
  over the newer containers.
- `tests/web_html_sanitize_slice2_overlooked_test.rbl` (9 tests): valueless,
  empty, and unquoted URL attributes; leading-zero, overflowing, and malformed
  numeric references; the named-reference run cap and unknown long names;
  raw-text close lookalikes and unterminated tails; abrupt comment and
  declaration quote boundaries; `srcset` comma tails and embedded commas;
  entity-obfuscated URL prefixes and `ping` tokens; a mutation-XSS payload
  corpus with active-markup assertions; and idempotence over the new shapes.
- `tests/web_html_sanitize_slice2_extended_edge_test.rbl` (12 tests): bogus
  and unterminated markup openers, malformed closing tags, declaration/
  comment/CDATA boundaries, control and supplementary-plane numeric
  references, named-reference contexts and longest-match decoding, the full
  safe/unsafe URL-scheme matrix with entity/control obfuscation, data-URL
  media policy, `srcset`/`imagesrcset`/`ping` candidate lists, duplicate and
  invalid attributes, namespaced URL attributes, malformed option containers,
  catchable error paths, scalar value coercion, idempotence over adversarial
  inputs, and bounded malformed-input stress.
- `tests/web_html_sanitize_slice2_adversarial_test.rbl` (11 tests): quoted and
  unquoted attribute-state boundaries, Unicode letter/line/BOM prefixes and
  backslash/delimiter scheme obfuscation, entity-encoded data/srcset/ping
  boundaries, abrupt comments, CDATA, processing instructions, DOCTYPE
  internal subsets with conditional sections, raw-text close separators and
  lookalikes, nested drop containers, text-versus-attribute entity contexts,
  malformed `strip_tags` boundaries, option and predicate coercions, catchable
  unsupported-container errors, idempotence with no-active-markup assertions,
  and bounded stress over duplicate attributes, closing-tag runs, `srcset`
  candidates, and encoded schemes.
- `tests/web_html_sanitize_slice3_compliance_test.rbl` (3 tests): the complete
  252-name HTML 4 named-reference matrix, the complete 106-name semicolon-less
  legacy reference matrix, and the attribute-context guard for every legacy
  name both terminated and followed by an alphanumeric character.
- `tests/web_html_sanitize_slice3_deep_test.rbl` (11 tests): entity terminators
  at EOF and in attribute context, Unicode and C1-control-separated URL
  schemes, data-image parameter/media boundaries, `srcset` comma/empty-candidate
  separators, `ping` whitespace/comma boundaries, quoted DOCTYPE internal
  subsets, tokenizer-level attribute grammar, option and scalar coercion error
  paths, `strip_tags` decode boundaries, idempotence for the new shapes, and
  bounded stress across entity, `srcset`, `ping`, and attribute paths.

## Slice 3 Stress Extension (pkg-web-206)

- Added the remaining HTML 4 named references to `WHS_NAMED` as terminated
  references: `OElig`, `oelig`, `Scaron`, `scaron`, `Yuml`, `fnof`, `circ`,
  `tilde`, `lowast`, `sbquo`, `bdquo`, `lsaquo`, `rsaquo`, `ensp`, `emsp`,
  `thinsp`, `zwnj`, `zwj`, `lrm`, and `rlm`. Their bare forms remain literal
  because they are not in the legacy set, so longest-match and
  attribute-context behavior are unchanged.
- Added `tests/web_html_sanitize_slice3_stress_test.rbl` with 8 tests covering
  the new references, malformed comments/declarations, raw-text close
  boundaries, encoded URL/data candidates, attribute grammar edges, bounded
  malformed-input stress, and idempotence/no-active-markup assertions.
- The canonical `src/web_html_sanitize.rbl` and byte-identical `.rb`
  compatibility copy remain synchronized.

## Slice 2 Supplemental Coverage

- Added `tests/web_html_sanitize_slice2_supplemental_test.rbl` with 10 tests:
  attribute-name casing, default global attributes, forced blocking of event
  handlers/`style`/`srcdoc` even when explicitly allowlisted, tag-scoped versus
  global custom attributes, tag allowlist option aliases (text, list,
  `valid_tags`, `validTags`), `allow_tag` predicate coercion, `strip_tags`
  decode-flag coercions, `escape_attr` scalar coercion with ignored options,
  data-image media-type/parameter boundaries, rejection of unsupported and
  obsolete URL schemes, `srcset` separator matrices, declaration/CDATA and
  conditional-comment containment, and idempotence of the new outputs.
- No production source changes were required; the existing canonical
  `src/web_html_sanitize.rbl` and its byte-identical `.rb` compatibility copy
  already satisfy every supplemental assertion.

## Slice 2 Adversarial Coverage

- Added `tests/web_html_sanitize_slice2_adversarial_test.rbl` with 11 tests:
  attribute-state boundaries for self-closing slash, stray quotes, and
  malformed `=`/`/` runs; Unicode (NEL, NBSP, line/paragraph separators, BOM)
  and backslash/delimiter URL-scheme obfuscation; entity-encoded
  `data:`/`srcset`/`ping` candidates; abrupt comments, CDATA, processing
  instructions, and DOCTYPE internal subsets with conditional sections;
  raw-text close separators and lookalike boundaries; nested drop containers;
  text-versus-attribute entity contexts; malformed `strip_tags` boundaries;
  option and predicate coercions; catchable unsupported-container errors;
  idempotence with active-markup assertions over the new corpus; and bounded
  stress over duplicate attributes, closing-tag runs, `srcset` candidates,
  and encoded schemes.
- No production source changes were required; the existing canonical
  `src/web_html_sanitize.rbl` and its byte-identical `.rb` compatibility copy
  already satisfy every adversarial assertion.

## Verification

- `ops-core/verify.sh web_html_sanitize target-repo` exits 0 and reports
  `[PASS] Package 'web_html_sanitize' passed delta verification (23 test
  file(s)).` All 23 suites pass with 275/275 tests. The wrapper is the same
  discovery/execution path as the earlier manual per-file run; the new
  `slice3_edgecases` suite adds 9 tests for newer embedded-content elements
  and additional malformed/entity/stress edges, the new
  `slice3_compliance` suite exhaustively covers the HTML 4 and legacy named
  reference sets plus the legacy attribute-context guard, and the new
  `slice3_deep` suite adds 11 entity, URL, data-image, candidate-list,
  DOCTYPE, attribute-grammar, option/error, `strip_tags`, idempotence, and
  bounded-stress edge tests.
- `rb lint packages/web_html_sanitize/src/web_html_sanitize.rbl` exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice2_realworld_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice2_spec_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice2_final_edge_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice3_spec_entities_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice3_stress_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice2_overlooked_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice2_extended_edge_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice2_supplemental_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice2_adversarial_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice3_final_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice3_edgecases_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice3_compliance_test.rbl`
  exits 0.
- `rb lint packages/web_html_sanitize/tests/web_html_sanitize_slice3_deep_test.rbl`
  exits 0.

No `[BLOCKED_BY_CORE]` items.
