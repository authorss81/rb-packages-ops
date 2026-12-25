# sys_glob_match — Hardening Ledger

Package: `packages/sys_glob_match` (pkg-sys-106, pkg-sys-174)
Scope: Slice 2 hardening plus review rounds 2-4, followed by Slice 3 hardening
and rounds 5-6 additive audits.
Public function names and return shapes are preserved. Two unsafe compatibility
behaviours were intentionally removed in Slice 2: subject-as-pattern argument
reversal and raw-regex compiled records.

## Slice 3 changes

Slice 3 re-audited the matcher against malformed inputs, error paths, generated
patterns and exact budget boundaries. The audit found one real correctness bug
in the direct brace compiler and fixed it in `src/sys_glob_match.rb` (exposed
through the `modules/` symlink); all other audited cases already followed the
documented contract.

The direct compiler emits a grouped regex for plain brace parts without
materialising the full cross-product. It previously guarded the special
zero-directory globstar rule only by checking whether a group part itself began
with `/`. That missed patterns where a text segment ends in `**`, the following
brace group can expand to empty (or to a value that leaves `**` immediately
before a later `/`), and a later text segment begins with `/`. For example,
`a**{,x}/b` must match `ab` because the empty alternative produces `a**/b`,
where `**/` matches zero directories. The direct compiler instead produced a
regex requiring a literal `/b`, contradicting its own recorded alternatives.
`_sgm_compile_direct()` now defers to the brace-expanding fallback whenever a
text segment ending in `**` is followed by a group, which is conservative,
correct for every expansion, and still protected by the existing expansion
budgets. No public API, manifest, module symlink or existing test was removed or
rewritten. No `[BLOCKED_BY_CORE]` issue was found.

A follow-up audit added `_sgm_has_brace()` and an early return in
`_sgm_expand_braces()` when a pattern has no unescaped `{`. Previously any
pattern that fell into the brace-expanding fallback without containing a brace,
such as a long malformed bracket run or a long literal ending in an escape,
rebuilt its literal text one character at a time. The new fast path keeps that
case linear and cannot change the returned pattern because brace expansion is
the identity when no brace group exists. The fallback's existing budgets still
guard every real brace case.

## Slice 3 hardening round 5

A further additive audit checked the matcher against an independent reference
model for brace expansion, globstar token matching, and path-mode expansion
semantics, plus Go `path.Match` and Python `fnmatch` for the shared wildcard and
positive character-class semantics. No new source defect was found; the
remaining differences are intentional, such as path-aware negated classes
excluding `/` and unsupported globstar/brace syntax in the comparison tools.

New canonical suite: `tests/sys_glob_match_slice3_hardening3_test.rbl` — 8
tests covering escaped and mixed star runs (`\*\*`, `\***`, `**\*`, `***`,
`****`, trailing `**\`), `**/` zero-directory forms, escaped backslashes beside
brace groups, nested/empty/adjacent/stray brace alternatives, a brace group
spanning a character-class body, records without a `regex` field across every
API, class range endpoints such as `[]-a]` and `[[-a]`, escaped class
delimiters, an exact 50000-step expansion boundary (accepted) with the next
group rejected by `glob_compile`, `glob_to_regex`, `glob_is_match` and
`glob_match_list`, a `glob_escape` round trip over every non-NUL ASCII byte, and
malformed nested braces/brackets with mixed wildcards. No public API, manifest,
module symlink or existing test was removed or rewritten.

New canonical test suite: `tests/sys_glob_match_slice3_test.rbl` — 15 tests:

- Property fuzz over 2500 deterministic pseudo-random patterns built from
  wildcards, brackets, braces, escapes, path separators, regex punctuation,
  control bytes and astral Unicode. For each pattern, `glob_escape` output must
  match the literal text, must not match the text with an extra suffix, must not
  be reported as a pattern, and must agree between `glob_compile` and
  `glob_to_regex`.
- Property fuzz over 800 generated patterns and a 12-subject matrix. The compiled
  regex must agree with `glob_to_regex`, the union of the recorded brace
  alternatives must agree with direct matching, and filtered single-item lists
  must agree with direct matching.
- Exhaustive 14641-case four-member character-class matrix over `]`, `\`, `!`,
  `^`, `-`, `&`, `~`, `[`, `:`, `a` and `z`, asserting that every generated
  class produces a usable regex and that a sampled subset round trips through
  `glob_escape` without being reported as a pattern.
- Exact brace-alternative budget boundary: four ten-way groups (10000
  alternatives) compile and match, while a fifth group (100000 alternatives) is
  rejected by `glob_compile`, `glob_to_regex`, `glob_is_match` and
  `glob_match_list` even with an empty item list.
- Exact sequence-node budget boundary: 2048 single-part groups compile, while
  2049 groups are rejected before materialising an oversized sequence.
- Astral Unicode (`?`, `??`, classes and path segments), combining sequences,
  and escaped literal round trips involving a 4-byte emoji.
- Control-character behaviour: literal newline patterns, tab/newline/carriage
  wildcard matching, `[[:cntrl:]]`/`[[:space:]]`, and path-mode wildcards that
  span embedded newlines.
- Path-mode separator boundaries: zero-directory `a/**/`, root `/**/*.rb`,
  repeated globstars, `**/**`, duplicate slashes, escaped slash, slash classes,
  `.` segments, and matcher-not-traversal cases such as `src/*` versus
  `src/../x`.
- Character-class delimiter/range matrix: repeated-hyphen ranges, negated
  hyphen ranges, literal `]`, escaped `]`, backslash classes, `&`/`~` members,
  POSIX classes with trailing hyphens, length-overflow POSIX names, uppercase
  POSIX names, and malformed/unclosed classes.
- Malformed argument and record matrix across every public entry point,
  including non-text scalars, booleans, lists, raw-regex records, mismatched
  regex records, missing pattern fields, non-text pattern/regex fields, NULs in
  patterns, subjects, list entries and records, stale record metadata
  normalisation, and list-shaped bad arguments.
- List filtering with duplicate items, duplicate patterns, mixed compiled/text
  pattern lists, record-in-either-position calls, empty pattern lists and the
  documented list-first bare-text ambiguity.
- Pattern detection across balanced, empty, single-part, escaped-comma,
  unclosed-brace, wildcard-plus-unclosed-brace and escaped-literal patterns, plus
  compiled-record detection.
- Stress: 120-pattern × 300-item matching, a 150-chunk escaped literal containing
  brackets, braces, regex punctuation, tabs, newlines, `é` and `😀`, and a
  single-item filter over that literal.
- Stable anchored regex vectors for empty, trailing-globstar, root-globstar,
  repeated-globstar, duplicate-slash, escaped-slash, repeated-hyphen class and
  path-mode negated class patterns, plus compiled-record path mode and
  alternatives.
- Globstar-before-brace regression: `a**{,x}/b`, `a**{}/b`, `a**{b,c}` and
  `src/**{,lib}/**/*.rb` verify zero-directory `**/` semantics, recorded
  alternatives, `glob_to_regex` agreement and direct-versus-union agreement.

The follow-up canonical suite `tests/sys_glob_match_slice3_extra_test.rbl`
adds four more tests: linear handling of 20000 unmatched brackets and a
10000-character literal ending in an escape, literal anchoring around LF/CR
(including wildcard and globstar cases), the full POSIX named-class matrix with
representative matching and non-matching characters, and zero-directory
globstar semantics for brace alternatives compiled through the fallback path
with direct-versus-union agreement.

No public API, manifest, module symlink or existing test was removed or
rewritten.

## Slice 3 hardening round 6

A final additive audit targeted transitions between wildcard-bearing text and
literal brace groups, including single-star/question/class prefixes, globstars
immediately before and after groups, escaped commas and braces inside group
parts, regex punctuation inside plain group alternatives, class bodies holding
glob or regex punctuation, and whole-pattern path mode across slash-bearing
alternatives. The matcher already handled every probed case correctly. One
small source hardening was added: `glob_match_list()` now validates every item
text before compiling any pattern, so an invalid item list fails before
potentially expensive brace compilation instead of during the filtering loop.
Valid outputs and all existing error paths are unchanged.

New canonical suite: `tests/sys_glob_match_slice3_hardening4_test.rbl` — 7
tests:

- Direct brace compiler boundaries where `*`, `?` or a character class
  immediately precedes a literal group and a slash-bearing alternative, with
  exact anchored regex vectors and positive/negative match cases.
- Globstar transitions at group edges across `a**/{/b,c}`, `{a,b}**/c`,
  `x{a,b}**`, `{**/,x}y`, `{a,b}/**` and a duplicate-alternative `a**{,}/b`
  form, including zero-directory and duplicate-slash behaviour.
- Regex punctuation (`.`, `+`, `(`, `)`, `|`, `^`, `$`) and glob metacharacters
  inside plain group alternatives, asserting escaped regex output and literal
  matching.
- Escaped commas and escaped opening braces inside alternatives, verifying
  recorded alternatives, anchored regex text and matching.
- Class bodies containing `*`, `?`, `.`, `+`, `(`, `)`, `|`, `$`, `^`, escaped
  `]`, and path-aware negated `.`/`/` membership.
- Whole-pattern path mode across `{a/b,c*}` and `{,a/b}`, proving a non-slash
  alternative still cannot cross `/`.
- List argument validation before pattern compilation, including records as
  items, mixed pattern lists, empty pattern lists with invalid items, record
  patterns without a `regex` field, and reversed record/list calls.

No public API, manifest, module symlink or existing test was removed or
rewritten.

## Slice 3 hardening round 7

A final additive audit combined an independent reference model with 12,000+
deterministic differential cases covering brace expansion, path-mode globstars,
character classes, escapes, control bytes, and malformed delimiters. No new
source defect was found. The direct record remains authoritative for matching.

The audit did pin one subtle boundary: the `alternatives` field stores raw
brace-expanded pattern text, not pre-compiled sub-records. When a pattern is
path aware, re-matching a slashless alternative derives basename mode from that
alternative alone. For example `glob_compile("{a/b,c*}")` matches `c/d` as
`no`, while the raw alternative `"c*"` matches `c/d` as `yes`. This is now
documented in the README; callers must use the compiled record for matching and
treat `alternatives` as inspection data. Brace expansion also runs before
bracket parsing, so braces inside a bracket expression expand first; the README
now states this explicitly.

New canonical suite: `tests/sys_glob_match_slice3_hardening5_test.rbl` — 10
tests covering brace-before-bracket expansion precedence and escaped brace
members, adjacent bracket expressions with stray closers and escaped `]`,
negated POSIX classes over Unicode and path slashes, escaped separators that
still select path mode, idempotent record normalization and strict missing-nil
regex fields, list validation before empty-item filtering, record error paths in
subject and item positions, line endings inside classes and brace alternatives,
the raw-alternatives path-mode boundary, and stress cases with 1024 plain
alternatives and 256 class-bearing fallback alternatives. No public API,
manifest, module symlink or existing test was removed or rewritten.

## Slice 3 hardening round 8

This additive audit targeted wildcard tokens that can be created by
concatenation across a brace-group boundary. It found one real correctness bug
in the direct brace compiler. The compiler already deferred to brace expansion
when a text segment ended in `**` and was followed by a group, but it missed the
case where two ordinary `*` wildcards are separated by one or more groups that
can expand to the empty string. For example `a*{,}*/b` expands to the single
alternative `a**/b`, and `**/` matches zero directories, so the pattern must
match `ab`. The direct compiler instead emitted `a[^/]*(?:|)[^/]*/b`, which
requires a literal separator. `_sgm_compile_direct()` now uses
`_sgm_group_can_be_empty()` and `_sgm_star_bridge()` to detect a run of
empty-capable groups between a star-ending text segment and a star-starting
segment, and defers to the budgeted expansion fallback for those patterns. When
an intervening group cannot be empty, the direct compiler is still used, so
patterns such as `a*{x,y}*/b` keep their exact direct regex.

New canonical suite: `tests/sys_glob_match_slice3_hardening7_test.rbl` — 7
tests covering the star/empty-group/star merge, bridges across many empty
groups, the non-empty-group boundary that keeps direct compilation, escaped
star bridges, literal closing-brace tails, escaped closing braces inside
alternatives, `[[]`/`[]]`/`[!]]`/`[^]]` delimiter edges, path-mode negated
slash classes, combined POSIX/literal classes, escaped separators, repeated
globstars, list-shape rejection paths and empty list filtering.

The previously added `tests/sys_glob_match_slice3_hardening6_test.rbl` suite is
also recorded here: it pins empty pattern and brace/list forms, trailing
backslash consistency, reversed and mixed pattern-list shapes, path-mode
separator semantics, large literal stability, and compiled-record mismatch error
paths.

No public API, manifest, module symlink or existing test was removed or
rewritten.

## Slice 3 hardening round 9

This additive round targets the canonical acceptance layout directly and
rechecks the star/brace boundary that round 8 fixed. No new source defect was
found: direct compilation, the budgeted brace-expansion fallback, escaped-star
adjacency, path mode, record validation and list filtering all agreed with the
documented contract.

New canonical suite: `tests/sys_glob_match_test.rbl` — 10 tests covering nominal
wildcards, character classes, globstars and brace alternatives; star merges
through empty brace groups including 256-alternative and repeated globstar
forms; escaped stars that must not merge into a globstar; the exact 8192/16384
empty-group alternative boundary; bracket/POSIX delimiter edges including the
unknown-class fallback; malformed arguments, records, both-record calls and NUL
rejection across every entry point; list order, duplicates, reversed calls and
pattern lists; a 120-round deterministic direct-versus-union property check; a
300-chunk escaped literal stress case with a 500-item filter; and path-mode
duplicate-separator, rooted-globstar and traversal-documentation cases.

No public API, manifest, module symlink or existing test was removed or
rewritten.

## Slice 3 hardening round 10

This additive round used an independent reference model over brace expansion,
path-mode globstars, bracket ranges, escapes, POSIX named classes, control
bytes and Unicode subjects. The model agreed with the matcher on every sampled
case; no new source defect was found, so only tests and documentation were
extended.

New canonical suite: `tests/sys_glob_match_slice3_hardening9_test.rbl` — 6
tests covering globstar/empty-brace path interactions such as `a**{,}/b`,
`a*{,}*/b`, `{a,}**/b`, `a{}/**`, `a/**/` and `{a/**,b}/*`; left-to-right
character-class range parsing for `[a-c-e]`, `[--a]` and `[a--c]`; the exact
six-character POSIX name boundary and unknown-name literal fallback; positive
and negated slash-bearing classes under path mode; real-world hidden-file,
extension-set, workflow and `vendor/**` path shapes; and builder-style record
normalization with stale metadata plus NUL-bearing regex, pattern and mixed
duplicate pattern-list cases.

No public API, manifest, module symlink or existing test was removed or
rewritten. No `[BLOCKED_BY_CORE]` issue was found.

## Slice 3 hardening round 11

This additive round concentrated on bracket-expression fallbacks, duplicate
separators around globstars, brace/class precedence on path patterns, and extra
record/error paths. An independent reference model again agreed with the
matcher, so no new source defect was found; only tests and documentation were
extended.

New canonical suite: `tests/sys_glob_match_slice3_hardening10_test.rbl` — 8
tests covering collating/equivalence-style bracket forms such as `[[=a=]]`,
`[[.a.]]`, `[[[]]]`, `[[.a.]-c]` and `[a-[.b.]]`; nested, leading-`]`,
negated-`]`, `[^]` and `[!]` literal forms; escaped class delimiters and
escaped/reversed hyphen endpoints; POSIX classes adjacent to hyphens; reversed
astral-Unicode ranges; duplicate separators around `**` in `**//`, `a/**//b`,
`**/**/`, `/**//` and `a//**//b`; brace-before-bracket precedence for
`[{a,b}]`; path-aware brace patterns such as `{a,b}/**/{c,d}` and
`src/{a,b}/**/*.rbl`; escaped commas and braces; a 120-round path-mode brace
direct-versus-record property check; and extra record/NUL error paths including
extra fields, nil regex metadata and non-text list entries.

No public API, manifest, module symlink or existing test was removed or
rewritten. No `[BLOCKED_BY_CORE]` issue was found.

## Review round 14 changes

The review audit reported four classes of issue: unbounded match work and
catastrophic backtracking exposure, quadratic fallback brace accumulation,
malformed UTF-8 acceptance, and unsafe path-mode/positive-class semantics. All
four were corrected without removing the existing legacy default contract.

Source (`src/sys_glob_match.rb`):

- **Bounded match work.** Added `SGM_MAX_PATTERN_BYTES` (65536),
  `SGM_MAX_SUBJECT_BYTES` (65536), `SGM_MAX_REGEX_BYTES` (262144), and
  `SGM_MAX_MATCH_WORK` (1000000). `_sgm_check_match_work()` estimates work from
  the compiled expression's star and alternation tokens multiplied by subject
  bytes and rejects over-budget work before `regex.is_match()` is called.
  `_sgm_regex_complexity()` now counts star tokens per branch on a nesting stack
  and again rejects sequential unbounded wildcard ambiguity. Generated regexes
  are size-checked incrementally during direct and fallback compilation and
  checked after both paths.
- **Linear fallback accumulation.** `_sgm_expand_braces()` now accumulates
  literal chunks in a list and joins once at chunk boundaries instead of
  repeatedly concatenating immutable strings; all cross-product paths remain
  covered by the expansion work/step/byte/node budgets. Existing malformed
  no-brace and long-literal fast paths remain linear.
- **UTF-8 validation.** `_sgm_require_text()` now validates the byte structure
  of every text argument with `_sgm_utf8_valid()`, rejecting truncated,
  overlong, surrogate, out-of-range, and stray-continuation sequences as well as
  NUL. `_sgm_char_stop()` validates continuation bytes, overlong prefixes, and
  scalar limits before returning a character width; all parser callers receive
  validated text and remain safe if invoked directly.
- **Explicit separator-safe path mode.** Added `glob_compile_path()`,
  `glob_is_match_path()`, and `glob_match_list_path()` (`glob_to_regex_path`
  was later removed because raw path-regex text is inherently bypassable). Compiled records now carry `path_safe: yes/no`.
  Path-safe patterns force path mode even without `/`, reject absolute paths,
  empty interior segments, and `.`/`..` segments (including escaped dot segments
  and brace expansions), and unsafe subjects return `no`. Positive character
  classes, POSIX classes, and ranges crossing `/` exclude the separator without
  lookaround; slash ranges are split around `/`, and empty positive path
  classes become never-match. Default APIs keep legacy slashless basename and
  permissive traversal semantics for compatibility and document the opt-in safe
  API. Updated prior slash-bearing class expectations in `hardening9`,
  `sys_glob_match_slice3_test.rbl`, and `sys_glob_match_test.rb` to the safe
  path-mode result (`no` for `/`).

Tests:

- `tests/sys_glob_match_slice3_hardening13_test.rbl` — 7 additive tests covering
  explicit path APIs, forced path mode for slashless globs, path-safe record
  propagation/promotion and tamper rejection, positive/POSIX/range slash
  exclusion, absolute/empty/traversal/dot/escaped-dot pattern and subject
  policy, valid UTF-8 boundary characters plus malformed byte rejection, NUL
  rejection, linear long-literal fallback brace expansion, and default versus
  path-safe agreement on safe subjects.
- `tests/sys_glob_match_slice3_hardening14_test.rbl` — 2 additive adversarial
  budget tests covering oversized pattern/subject/list rejection across compile,
  escape, match, and list entry points, repeated-wildcard match-work rejection,
  and early generated regex-size rejection under the expansion budgets.
- `tests/sys_glob_match_slice3_hardening15_test.rbl` — 4 additive tests covering
  aggregate list item/pattern/pair/byte/work caps, pre-validation size rejection
  before NUL scans, repeated-globstar match-work rejection, and escaped-slash
  path-safe validation and matching.
- Rejection helpers across the hardening8/13/14/15 suites now catch typed
  `Runtime failure` errors and assert the expected failure-cause substring
  rather than accepting any exception.
- The previous hardening11/12 suites remain included, bringing the package to
  190 tests across 18 test files.

## Slice 2 changes

Source (`src/sys_glob_match.rb`, exposed through the `modules/` symlink):

- Added POSIX named character class support inside bracket expressions:
  `[[:alnum:]]`, `[[:alpha:]]`, `[[:ascii:]]`, `[[:blank:]]`, `[[:cntrl:]]`,
  `[[:digit:]]`, `[[:graph:]]`, `[[:lower:]]`, `[[:print:]]`, `[[:punct:]]`,
  `[[:space:]]`, `[[:upper:]]`, `[[:word:]]`, and `[[:xdigit:]]`.
- Added `SGM_POSIX_CLASSES` and `_sgm_parse_posix_class()` so POSIX classes are
  recognised before ordinary bracket members are escaped. Unknown names fall
  back to the previous valid literal-ish class behaviour instead of producing
  an invalid regular expression.
- POSIX class tokens are excluded from range endpoint detection, so constructs
  such as `[[:alpha:]-z]` compile to a valid class instead of an unstable range.
- Replaced the inline brace-expansion limit with
  `SGM_MAX_ALTERNATIVES` (10000) and kept the existing catchable error message.

README documents POSIX classes, the unknown-class fallback, and the expanded
hardening coverage.

## Review round 2 changes

Source:

- `glob_is_match` now always uses canonical pattern-first order for text
  arguments. `_sgm_looks_like_pattern()` and the automatic subject-as-pattern
  reversal were removed. A compiled record is still accepted in either argument
  position; the other argument is the subject text.
- Compiled records must contain a `pattern` field. Raw regex-only records are
  rejected. If a record contains `regex`, it must exactly equal the regex
  recomputed from `pattern`; otherwise the record is rejected. This prevents a
  raw regex such as `.*` from bypassing glob anchoring or segment rules.
- `glob_compile(record)` now normalises a valid record by recomputing its regex,
  path mode, and alternatives from `pattern`.
- `glob_is_pattern(record)` inspects the record's `pattern` field instead of
  treating every record as a glob pattern.
- Path mode is derived once from the original whole pattern and applies to every
  brace alternative. A pattern such as `{a/b,c*}` is path aware for both `a/b`
  and `c*`.
- Reworked scanning around byte data and list joining. Hot paths no longer call
  `text.slice` for every character or repeatedly grow strings per character.
- Added `SGM_MAX_EXPANSION_STEPS` (50000) and `SGM_MAX_EXPANSION_BYTES`
  (16 MiB) alongside `SGM_MAX_ALTERNATIVES`. `_sgm_check_simple_budget()` checks
  alternative count, expansion steps, and estimated expanded bytes before
  materialising candidates.
- Added a fast parser/expander for non-nested brace segments and retained the
  deque-based fallback for nested, adjacent, escaped, or malformed groups.
- `_sgm_compile_direct()` now emits compact grouped regexes such as
  `(?:rb|txt)` instead of expanding simple brace cross-products into a large
  alternation, while still falling back when a text segment ends with `[`, `\`,
  or `**` immediately before a slash-bearing group.
- Path-aware matching remains a matcher, not a traversal guard. The README now
  states that `.`, `..`, absolute paths, symlinks, and duplicate separators are
  not normalised, and callers using matched names as filesystem paths must apply
  their own containment policy.

README now documents canonical argument order, record validation, raw-regex
rejection, whole-pattern path mode, expansion budgets, and the traversal
boundary.

## Review round 3 changes

Source required no behavioural changes: the round 3 audit exercised empty and
single-part brace groups, nested brace sequences, bracket edge rules, POSIX
class composition, Unicode code points, record normalisation with stale extra
fields, a 200-chunk escaped metacharacter round trip, and malformed delimiter
combinations. Every case already behaved consistently through the public API,
so only tests and this ledger were extended. No `[BLOCKED_BY_CORE]` issue was
found.

## Review round 4 changes

Source:

- `glob_compile()` now derives brace alternatives from the direct segment AST
  when `_sgm_compile_direct()` succeeds. It no longer runs the fallback brace
  expander unconditionally over simple patterns, removing the quadratic
  concatenation path that the previous record builder hit for long runs of
  single-part groups.
- Added `SGM_MAX_EXPANSION_WORK` (2,200,000) and `SGM_MAX_SEQUENCE_NODES`
  (2048). The work budget counts characters combined during cross-product
  construction, and the node cap rejects oversized sequences before list
  growth becomes quadratic. Adversarial single-part brace chains fail quickly
  while ordinary small groups still compile.
- `_sgm_is_pattern()` now follows matcher semantics. It ignores braces entirely
  when the pattern contains an unclosed brace and otherwise reports `yes` for
  any balanced brace group, including `{}`, `{a}`, `{a\,b}`, and nested
  single-part groups. This removes both the under-report for active single-part
  braces and the over-report for patterns whose whole brace structure is
  literalised by an unclosed brace.

Tests:

- Pattern detection regression cases for `a{b}c`, `{}`, `{a\,b}`,
  `{{a}}`, a trailing-unclosed-brace pattern, an unclosed brace paired with a
  wildcard, a stray closing brace before a real group, and escaped braces.
- Direct brace alternative regression cases showing 256 small single-part
  groups compile, while 4000-group direct, nested-wrapped, metacharacter
  fallback, and empty-group adversarial shapes are rejected by the work budget
  or sequence-node cap.
- Dotfile behaviour is pinned to pure wildcard semantics, and the documented
  ambiguity of list-first calls with a bare text second argument is covered.

## Tests

`tests/sys_glob_match_test.rb` — 67 total, all passing.
`tests/sys_glob_match_slice3_test.rbl` adds 15 canonical-Redblue Slice 3 tests,
`tests/sys_glob_match_slice3_extra_test.rbl` adds 4 follow-up tests,
`tests/sys_glob_match_slice3_hardening_test.rbl` adds 8 error-path tests,
`tests/sys_glob_match_slice3_hardening2_test.rbl` adds 6 edge tests,
`tests/sys_glob_match_slice3_hardening3_test.rbl` adds 8 round-5 tests,
`tests/sys_glob_match_slice3_hardening4_test.rbl` adds 7 round-6 tests,
`tests/sys_glob_match_slice3_hardening5_test.rbl` adds 10 round-7 tests,
`tests/sys_glob_match_slice3_hardening6_test.rbl` adds 9 tests,
`tests/sys_glob_match_slice3_hardening7_test.rbl` adds 7 round-8 tests,
`tests/sys_glob_match_test.rbl` adds 10 round-9 tests,
`tests/sys_glob_match_slice3_hardening9_test.rbl` adds 6 round-10 tests,
`tests/sys_glob_match_slice3_hardening10_test.rbl` adds 8 round-11 tests,
`tests/sys_glob_match_slice3_hardening11_test.rbl` adds 6 round-12 tests,
`tests/sys_glob_match_slice3_hardening12_test.rbl` adds 6 round-13 tests,
`tests/sys_glob_match_slice3_hardening13_test.rbl` adds 7 review tests,
`tests/sys_glob_match_slice3_hardening14_test.rbl` adds 2 adversarial budget
tests, and `tests/sys_glob_match_slice3_hardening15_test.rbl` adds 4 review
tests, so the package now runs 190 canonical tests across all suites. The original suite
includes the original coverage plus 32 hardening/stress tests added across Slice
2 and review rounds 2-4:

- POSIX named sets: alpha, alnum, digit, lower, upper, xdigit, word, ascii.
- POSIX whitespace/punctuation/control precision: space, blank, cntrl, punct,
  graph, print.
- POSIX combinations with negation, ranges, path separators and brace
  alternatives.
- Unknown POSIX class names degrade to a valid literal-ish class without
  raising.
- Brace alternative ordering for nested and adjacent groups, empty
  alternatives, and mixed path/segment alternatives.
- Globstar zero-directory forms, trailing `**/`, root `/**`, exact slash
  matching, and segment boundary preservation.
- Escaped `]`, `}`, backslash, trailing backslash, and escaped text round trips
  across CR/LF, tabs, slashes and Unicode.
- Canonical pattern-first order, including cases where both arguments look like
  globs; subject-as-pattern reversal is asserted not to happen.
- Compiled records in either argument position, including empty records.
- Raw regex records, missing `pattern` fields, non-text patterns, and
  pattern/regex mismatches are rejected.
- Whole-pattern path mode across mixed brace alternatives.
- Traversal documentation cases: `src/*` versus `src/..`, `src/**` versus
  `src/../../etc/passwd`, `*` versus `../../etc/passwd`, and absolute patterns.
- Brace amplification, byte-budget, and step-budget rejection before expensive
  materialisation.
- Non-text and NUL rejection across every public entry point and list item.
- Stress: 50-level nested braces, 1000-member classes, 100 repeated POSIX
  classes, 2000-item lists matched by POSIX/globstar patterns, 500-character
  question runs, and 900-character malformed fragments.
- Round 3: `{}`, `{,}`, `{a}`, and `{a,,b}` empty/single-part brace groups.
- Round 3: nested sequence expansion order for `{a,{b,c}{d,e}}`,
  `{{a,b},{c,d}}`, and escaped braces inside alternatives.
- Round 3: bracket edge rules for `[]]`, `[!]]`, `[-]`, `[a-]`, `[-a]`,
  repeated hyphen classes, `[^]]`, and unclosed classes.
- Round 3: POSIX classes combined with ranges, leading/trailing hyphens, and
  negated multi-class sets; uppercase and over-long class names degrade safely.
- Round 3: Unicode code points for `?`, `*`, Unicode ranges, path segments, and
  escaped literal round trips.
- Round 3: record normalisation ignores stale `path_mode`/`alternatives`/extra
  fields and recomputes from `pattern`.
- Round 3 stress: 200 escaped metacharacter chunks (braces, classes, regex
  characters, slashes) round trip without becoming a pattern.
- Round 3: malformed delimiter combinations such as `[!`, `[^]`, `[[:`, an
  unclosed brace/bracket fragment, `]}`, trailing backslash, `[a-`, `[]`, and
  `[!]` remain literal and consistent between `glob_compile` and
  `glob_to_regex`.
- Round 4: pattern detection agrees with brace matching for single-part, empty,
  nested, escaped-comma, stray-closing, and unclosed-brace patterns.
- Round 4: direct alternatives stay within the expansion work budget; small
  single-part chains compile and large direct, nested-wrapped, or fallback
  metacharacter chains raise a catchable error.
- Round 4: dotfiles remain ordinary characters for `*`, `?`, and positional
  wildcards, and ambiguous list-first calls keep their documented reversal.

## Verification

- `rb test tests/sys_glob_match_test.rb`: 67/67 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_test.rbl`: 15/15 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_extra_test.rbl`: 4/4 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening2_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening3_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening4_test.rbl`: 7/7 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening5_test.rbl`: 10/10 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening6_test.rbl`: 9/9 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening7_test.rbl`: 7/7 passing, exit 0.
- `rb test tests/sys_glob_match_test.rbl`: 10/10 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening9_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening10_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening11_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening12_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening13_test.rbl`: 7/7 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening14_test.rbl`: 2/2 passing, exit 0.
- `rb test tests/sys_glob_match_slice3_hardening15_test.rbl`: 4/4 passing, exit 0.
- `rb lint src/sys_glob_match.rb`: exit 0.
- `rb lint tests/sys_glob_match_test.rb`: exit 0.
- `rb lint tests/sys_glob_match_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening3_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening4_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening7_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening9_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening10_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening11_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening12_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening13_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening14_test.rbl`: exit 0.
- `rb lint tests/sys_glob_match_slice3_hardening15_test.rbl`: exit 0.
- `rb format --check src/sys_glob_match.rb`: exit 0.
- `rb format --check tests/sys_glob_match_test.rb`: exit 0.
- `rb format --check tests/sys_glob_match_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening3_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening4_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening7_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening9_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening10_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening11_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening12_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening13_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening14_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening15_test.rbl`: exit 0.
- `rb format --check tests/sys_glob_match_slice3_hardening9_test.rbl`: exit 0.
- `ops-core/verify.sh sys_glob_match target-repo`: exit 0,
  `[PASS] Package 'sys_glob_match' passed delta verification (18 test file(s)).`
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Glob semantics continue to follow POSIX shell globbing plus the conventions used
by Go `path.Match` (BSD-3-Clause), Rust `globset` (MIT/Apache-2.0), Python
`fnmatch` (PSF-2.0), and the MIT licensed `sys_glob` package in this repository,
as recorded in `rb.toml`. This remains an original pure Redblue implementation
with no copied upstream source and no FFI shims.

## Slice 3 Hardening Round 21 (pkg-sys-174 resume)

- Fixed `_sgm_path_segment_windows_safe` in `src/sys_glob_match.rb` so
  all-dot path segments longer than two dots (e.g. `...`) remain valid POSIX
  names, while `.` / `..` and other segments trimming to empty are still
  rejected; regression pinned by `a/.../b`.
- Added `tests/sys_glob_match_slice3_hardening21_test.rbl` with new edge/failure
  coverage for every public API: raw regex records, non-boolean `path_safe`
  normalization, Windows device-name rejection in path-mode patterns,
  device-name filtering in path-mode subjects and lists, legacy device handling
  in default APIs, record promotion in both argument orders, list argument
  ambiguity/duplicates, and `glob_escape` UTF-8/NUL and 65536-byte caps.
- `rb format --check tests/sys_glob_match_slice3_hardening21_test.rbl`: exit 0.
- `ops-core/verify.sh sys_glob_match target-repo`: exit 0,
  `[PASS] Package 'sys_glob_match' passed delta verification (24 test file(s)).`
- No `[BLOCKED_BY_CORE]` items.

## Slice 3 Hardening Round 22 (pkg-sys-174 resumed)

- Fixed `_sgm_path_segment_windows_safe` so a bracket class following a literal
  `.` or space records a dynamic trailing token instead of treating the
  preceding literal byte as the end of the segment. `file.[ch]`, `.[ab]` and
  `a [b]` now compile in path-safe mode and match only safe subjects.
- Hardened the regex complexity model for path-safe wildcard token expansion:
  every collapsed dot-confining wildcard scaffold now charges an additional
  multiplicative guard factor and the full original regex byte length, so dense
  wildcard chains on long subjects trip the work budget before evaluation.
- Added `tests/sys_glob_match_slice3_hardening30_test.rbl`: bracket-class
  trailing-segment regressions, differential compilation/matching checks across
  direct, expanded and compiled-record paths, adversarial path-scaffold budget
  checks, and long dot-prefixed/trailing-dot stress cases.

## Slice 3 Hardening Round 23 (pkg-sys-174 review follow-up)

- Removed the raw path-regex text compilers (`glob_to_regex_path` and
  `glob_to_regex_path_raw`). Path-safe compiled records omit the `regex` field,
  and `glob_to_regex` rejects path-safe records. All path matching goes through
  `glob_is_match_path` / `glob_match_list_path`, which apply
  `_sgm_path_subject_safe` before regex evaluation, closing the direct
  `regex.is_match` traversal, device-name and control-character bypass.
- Kept bracket-class trailing tokens in the Windows path-segment model so
  `file.[ch]`, `.[ab]` and `a [b]` compile safely while subjects with trailing
  dots/spaces or dot-only segments remain rejected.
- Added conservative nested-group quantifier accounting and adversarial
  dot-prefixed/segment-transition stress coverage in
  `tests/sys_glob_match_path_redos_test.rbl` and
  `tests/sys_glob_match_slice3_hardening30_test.rbl`.
- Added `tests/sys_glob_match_slice3_hardening31_test.rbl` with deterministic
  generated-pattern differential checks across direct, brace-expanded, compiled
  record and path-safe compilers, generated brace-branch path-safety
  equivalence, and negative tests for the non-bypassable path matcher contract.

## Slice 3 Hardening Round 33 (pkg-sys-174 review round 1 follow-up)

- Path-safe pattern and subject validation now rejects Unicode bidi controls,
  format controls (general category Cf ranges including `U+061C`,
  `U+200B`-`U+200F`, `U+202A`-`U+202E`, `U+2060`-`U+206F`, `U+2066`-`U+2069`,
  `U+FEFF`, and supplementary format blocks), line/paragraph separators, and
  Unicode dot-lookalike characters (`U+0701`-`U+0702`, `U+16EB`-`U+16ED`,
  `U+2024`, `U+2027`, `U+3002`, `U+FE52`, `U+FF0E`, `U+FF61`) across
  `glob_compile_path`, `glob_is_match_path`, `glob_match_list_path`,
  `glob_path_subject_safe`, and path-safe compiled records. Ordinary Unicode
  filenames and combining marks remain accepted.
- Made match/list/expansion workload arithmetic integer-safe on Redblue's
  IEEE-754 Number runtime with saturating add/multiply helpers capped at
  `2^53 - 1`, exact-threshold combinatorial allocation recurrence using GCD
  reduction, and a new `_sgm_gcd` helper. All comparisons against the
  1,000,000-unit match/list budgets are now exact before saturation.
- Documented and pinned the `glob_match_list` orientation contract: two plain
  text lists never reverse and always use canonical `(patterns, items)` order;
  only single-pattern list-first calls and the unambiguous compiled-record
  disambiguation reverse.
- Added `tests/sys_glob_match_slice3_hardening33_test.rbl` covering bidi/format
  control rejection in patterns, subjects, lists, brace alternatives and safe
  records; confusable-dot rejection; canonical two-string-list orientation;
  saturation boundaries for add/multiply/combinatorial helpers; and public
  quadratic two-star budget boundaries.
