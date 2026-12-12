# cli_esc_seq — Slice 3 Hardening Ledger

Package: `packages/cli_esc_seq` (pkg-cli-224)
Concept: `cli_cli_esc_seq`

Scope: Slice 3 hardening for edge cases, malformed inputs, ECMA-48 / xterm
specification compliance, and bounded stress testing. All existing public APIs
(`strip_ansi`, `has_ansi`, `split_ansi`, `ansi_length`) and every existing
Slice 1/2 test are preserved unchanged. The package stays pure Redblue with no
FFI, native shims, external processes, or placeholder markers.

The Slice 2 implementation already handles the documented escape families and
malformed-input invariants; Slice 3 adds a further adversarial test layer and
does not weaken or remove any existing source or test.

## Layout changes

- Added canonical `src/cli_esc_seq.rbl`. The original `src/cli_esc_seq.rb`
  remains and is byte-identical to the canonical module, so both import paths
  behave the same.
- Added `modules/cli_esc_seq.rbl` (package) and repository-root
  `modules/cli_esc_seq.rbl` links beside the existing `.rb` links, so
  `import cli_esc_seq` resolves from both the package root and the workspace
  root.
- Updated `package.json` and `rb.toml` to version `0.2.0`, canonical entry
  `src/cli_esc_seq.rbl`, and richer metadata/attribution.
- Added a canonical `.rbl` test plus dedicated Slice 2 hardening,
  specification, stress, recovery, extra, edge-case, and fuzz suites. The original
  `.rb` test file is untouched.

## Slice 2 source changes

`src/cli_esc_seq.rbl` (mirrored byte-for-byte into `src/cli_esc_seq.rb`):

- Tightened SS3 final-byte recognition to the ECMA-48 `0x40`-`0x7E` range.
  Previously `_ces_skip_ss3` accepted the wider ESC final range `0x30`-`0x7E`,
  so a malformed `ESC O 0` (or any `ESC O` followed by a digit/`;`/`?`) was
  consumed and the following printable byte disappeared from `strip_ansi`.
  Invalid SS3 tails now leave the byte visible while still removing the `ESC O`
  introducer. Valid `ESC O A`-`~` and C1 SS3 forms are unchanged.
- Made CAN (`0x18`) and SUB (`0x1A`) abort OSC/DCS/SOS/PM/APC control strings
  per ECMA-48. The cancelling C0 control is left in the visible text instead of
  being swallowed with the unterminated payload, matching the documented
  C0-preserving contract and the behaviour of `cli_ansi_color`. CSI and
  two-character escapes already preserved CAN/SUB.
- Added explicit bounds guards to `_ces_skip_at` and `_ces_skip_ss3` so the
  internal skip helpers clamp negative indexes before reading and can never
  slice past the byte buffer if reached with an out-of-range index;
  `_ces_skip_at` still returns `start` for any non-ESC, non-C1-lead byte
  instead of skipping two bytes (Redblue `export` is declarative only, so
  helpers remain callable).
- Added a `VERSION` constant and additive `version()` accessor. No public
  signature, return shape, or previously valid input was removed or altered.
- Added defensive monotonic-advance guards to the `strip_ansi` and `split_ansi`
  scan loops. Internal skip helpers already guarantee forward progress for
  every recognised escape, but the public loops now also force at least one
  byte of progress if a future helper change ever returned a non-advancing
  index, so malformed input can never loop forever.

## Slice 2 tests

Original `tests/cli_esc_seq_test.rb` (30 tests) is untouched and passes.

- `tests/cli_esc_seq_test.rbl` (10 tests): canonical nominal, edge, and failure
  coverage for all four functions plus `version()`, covering SGR/truecolor and
  colon parameters, cursor/erase/private CSI, OSC hyperlinks and titles, DCS,
  SOS, PM, APC, SS3, ESC Fs, C1 forms, malformed tails, Unicode preservation,
  split round-tripping and the non-text error contract.
- `tests/cli_esc_seq_slice2_hardening_test.rbl` (13 tests):
  - A stray ESC followed by every C0 control (`0x00`-`0x1F`) and DEL, checking
    that the control stays visible, length is correct and split round-trips.
  - Standalone C0 controls and DEL stay visible, report no escape, and split
    into a single text token, while a lone ESC is stripped and detected.
  - CAN/SUB cancellation across every control-string family and inside CSI.
  - CSI parameter/intermediate/final boundaries, private markers, colon
    subparameters, DEL, and truncated sequences.
  - Allowed terminators (BEL, `ESC \`, C1 ST) and the BEL-is-not-a-terminator
    rule for non-OSC strings.
  - SS3 final-byte boundaries including the tightened `0x40`-`0x7E` range.
  - Every C1 code `U+0080`-`U+009F` at end of input, non-introducer C1
    stripping, and the `U+007F`/`U+0080` and `U+009F`/`U+00A0` boundaries.
  - `split_ansi` invariants over a malformed corpus (odd token count,
    alternating text/escape tokens, empty strip of escape tokens, lossless
    join) and grouping of adjacent escapes from different families.
  - A full non-text type matrix (numbers, float, `nothing`, booleans, lists,
    records) for every public function.
  - Strip idempotence and absence of residual escapes.
- `tests/cli_esc_seq_slice2_exhaustive_test.rbl` (9 tests): byte-class sweeps
  for every CSI final byte (`0x40`-`0x7E`, ESC and C1 forms), every CSI
  parameter byte (`0x30`-`0x3F`), every CSI intermediate byte (`0x20`-`0x2F`),
  every ESC intermediate/final designation pair, every C1 SS3 final, and
  unterminated ESC intermediate runs. Also covers shared ST/CAN/SUB semantics
  across every control-string family, a one-character-at-a-time truncation
  sweep of a mixed real-world sample, escape-family placement between Unicode
  chunks, and a 4,000-token malformed run. All cases assert split round-trip,
  odd token count, strip idempotence, absence of residual escapes, and
  `ansi_length` symmetry.
- `tests/cli_esc_seq_slice2_spec_test.rbl` (8 tests): ECMA-48 / xterm vectors
  for SGR (named, 256-colour, truecolor, colon), cursor/erase, private and
  intermediate CSI, OSC title/hyperlink/clipboard/shell-integration, DCS/SOS/
  PM/APC, SS3, ESC Fp/Fe/Fs character-set designations, C1 introducers,
  real-world coloured-log snippets, and code-point length semantics (combining
  marks, ZWJ emoji, regional indicators, CJK, DEL, C1).
- `tests/cli_esc_seq_slice2_stress_test.rbl` (6 tests): 40,000-byte plain input,
  3,000 coloured spans, 20,000-character OSC payload, 20,000-character
  unterminated OSC/DCS, 5,000 residual C1 controls, and a deterministic
  300-iteration Park-Miller mixed-control corpus asserting only documented
  invariants.
- `tests/cli_esc_seq_slice2_extra_test.rbl` (6 tests) and
  `tests/cli_esc_seq_slice2_extra2_test.rbl` (7 tests): NUL/DEL preservation,
  lone/repeated ESC at boundaries, long CSI parameter runs, malformed mixes,
  invalid-byte recovery inside CSI, and split round-trips.
- `tests/cli_esc_seq_slice2_recovery_test.rbl` (6 tests): CSI recovery at C1
  controls and a second ESC, UTF-8 text after broken introducers, CAN/SUB
  string cancellation, and split/strip stability around malformed escapes.
- `tests/cli_esc_seq_slice2_edgecases_test.rbl` (8 tests): printable-ASCII
  inertness, every C0 control aborting a partial CSI and ESC designation,
  DEL as inert OSC/DCS/SOS payload, every direct two-character ESC final,
  `has_ansi` exactly matching `strip_ansi` changing the input, C1 string
  introducer truncation, and a dense pairwise fragment corpus covering split
  round-trip, odd token count, strip idempotence, absence of residual escapes,
  and `ansi_length` symmetry.
- `tests/cli_esc_seq_slice2_c1_abort_test.rbl` (4 tests): 8-bit C1 CSI aborts
  on CAN, SUB, DEL and NUL while preserving the cancelling control; recovery
  when a second introducer interrupts a C1 CSI; adjacency grouping across C1
  CSI, SS3 and OSC; and CAN/SUB cancellation of every C1 control-string
  introducer with split round-trip and length checks.
- `tests/cli_esc_seq_slice2_matrix_test.rbl` (8 tests): a cross-family
  terminator matrix pairing ESC and C1 introducers with BEL, `ESC \` and C1 ST;
  every C1 SS3 invalid final byte retained visibly while valid finals are
  consumed; nested introducer bytes inside DCS payloads; CAN/SUB cancellation
  before later terminators across all ten introducer forms; every C0 control
  inside OSC/DCS payloads following the documented BEL/CAN/SUB rules; a full
  one-character prefix sweep of a cross-terminated mixed sample; and 3,000
  cross-terminated control strings asserting atomic strip and split behaviour.
- `tests/cli_esc_seq_slice2_fuzz_test.rbl` (3 tests): a deterministic
  400-sample adversarial corpus built from complete escapes, partial
  introducers, control-string fragments, C0/C1 controls, terminators, DEL, NUL
  and Unicode, asserting token classification, split round-trip, strip
  idempotence, residual-escape absence and length symmetry. Also checks the
  package-prefixed error contract for every public function and out-of-range
  safety of the internal skip helpers.

## Slice 3 tests

- `tests/cli_esc_seq_slice3_test.rbl` (14 tests): exhaustive lone-ESC tails,
  every standalone byte, all CSI final/parameter/intermediate bytes, ESC
  designation finals, cross-family terminators, CAN/SUB cancellation, nested
  introducers, deterministic fuzzing, 2,000-span stress, catchable errors and
  real terminal captures.
- `tests/cli_esc_seq_slice3_hardening_test.rbl` (12 tests): empty input and
  bare introducer atoms; standalone C0/DEL/ST classification; terminators left
  after a completed string; every printable ESC tail plus DEL/NUL preservation;
  every C1 code with preceding text; exact `split_ansi` token layout; the full
  non-text error matrix with package-prefixed messages; a byte-prefix
  truncation sweep over a mixed capture; `has_ansi`/`strip_ansi` equivalence;
  every CSI final byte under representative parameter sets in both ESC and C1
  forms; 3,000 real-world spans plus 5,000 residual C1 controls; and diff,
  progress, clipboard, title, sixel, cursor and hyperlink transcripts.

## Verification

- `rb test tests/cli_esc_seq_slice3_hardening_test.rbl`: 12/12 passing, exit 0.
- `rb test tests/cli_esc_seq_test.rb`: 30/30 passing, exit 0 (original suite
  unchanged).
- `rb test tests/cli_esc_seq_test.rbl`: 10/10 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_hardening_test.rbl`: 13/13 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_exhaustive_test.rbl`: 9/9 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_spec_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_stress_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_extra_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_extra2_test.rbl`: 7/7 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_recovery_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_edgecases_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_c1_abort_test.rbl`: 4/4 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_matrix_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/cli_esc_seq_slice2_fuzz_test.rbl`: 3/3 passing, exit 0.
- `rb lint` on the canonical source, mirrored source, and all new `.rbl` tests:
  exit 0.
- `rb format --check` on the canonical source and all new `.rbl` tests: exit 0.
- `ops-core/verify.sh cli_esc_seq target-repo`: exit 0,
  `[PASS] Package 'cli_esc_seq' passed delta verification (15 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Attribution

Behaviour and API design are informed by battle-tested MIT-licensed
implementations: `ansi-split`, `strip-ansi`, `ansi-regex`, `slice-ansi`, and
`splitans`, together with the ECMA-48 / xterm control-sequence reference. The
implementation is original pure Redblue with no copied upstream source code, C
shims, FFI, native extensions, placeholders, or external processes.
