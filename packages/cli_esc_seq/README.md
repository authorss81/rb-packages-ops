# cli_esc_seq

Pure Redblue tools for inspecting and splitting ANSI terminal escape
sequences. The package recognises the ECMA-48 families terminals actually emit:
CSI (SGR colours, cursor movement, erase), OSC (hyperlinks and titles), DCS,
SOS, PM and APC strings, SS3 sequences, character-set designations,
two-character escapes, and their 8-bit C1 forms. It strips every C1 control in
`U+0080`-`U+009F`, not only the C1 introducers. No host FFI, dependencies, or
bytecode shims are used.

Concept id: `cli_cli_esc_seq`

## Installation and imports

The canonical implementation is `src/cli_esc_seq.rbl`; `src/cli_esc_seq.rb` is
kept byte-identical for existing `.rb` consumers. The package exposes the
module `cli_esc_seq`:

```redblue
import cli_esc_seq as E
```

Redblue resolves the module through `modules/cli_esc_seq.rbl` (or
`modules/cli_esc_seq.rb`), which point at the canonical implementation.

## Functions

### `strip_ansi(text)`

Removes every recognised escape sequence and returns the remaining visible
text. Plain text, newlines, tabs, and Unicode characters are preserved, even
when a stray ESC is followed by one of them rather than by a valid final byte.

```redblue
set esc to "\u001b"
expect E.strip_ansi(esc + "[31mred" + esc + "[0m") to be "red"
expect E.strip_ansi("café 世界") to be "café 世界"
```

SS3 sequences accept only the ECMA-48 final-byte range `0x40`-`0x7E`, so a
malformed `ESC O 0` leaves the `0` visible instead of swallowing it. CAN
(`0x18`) and SUB (`0x1A`) abort an OSC/DCS/SOS/PM/APC control string and are
then preserved as ordinary C0 controls, matching the documented C0-preserving
contract.

### `has_ansi(text)`

Returns `yes` when the text contains at least one escape sequence, otherwise
`no`. A lone trailing ESC is treated as an escape start, matching `strip_ansi`,
which removes it.

```redblue
set esc to "\u001b"
expect E.has_ansi(esc + "[1mbold" + esc + "[0m") to be yes
expect E.has_ansi("plain text") to be no
```

### `split_ansi(text)`

Splits text into a list that alternates plain text and ANSI escape runs. Even
indexes are text; odd indexes are escapes. The list always starts and ends with
a text token, which may be empty when the input starts or ends with an escape.
Consecutive escape sequences are grouped into one token. Joining the list with
an empty separator reconstructs the original input.

```redblue
set esc to "\u001b"
expect E.split_ansi(esc + "[31mred" + esc + "[0m") to be ["", esc + "[31m", "red", esc + "[0m", ""]
expect E.split_ansi("plain") to be ["plain"]
expect E.split_ansi("") to be [""]
```

### `ansi_length(text)`

Returns the number of Redblue characters after stripping escape sequences.
Redblue `length` counts Unicode code points, so multibyte Unicode is measured
correctly, but this is not a terminal-column width: combining marks count
separately, grapheme clusters such as ZWJ emoji count per code point, and CJK
or emoji width is ignored. Alignment code should apply its own width rules.

```redblue
set esc to "\u001b"
expect E.ansi_length(esc + "[31mhello" + esc + "[0m") to be 5
expect E.ansi_length(esc + "[1m世界" + esc + "[0m") to be 2
expect E.ansi_length("café") to be 4
```

### `version()`

Returns the package version string (`"0.2.0"`).

## Error behavior

All text-taking functions require text input. Passing a number, `nothing`,
list, boolean, or record raises a Redblue runtime error whose message starts
with `cli_esc_seq:`. Tests exercise these paths with typed `try`/`catch` and
assert the validation message.

## Tests

Run the package tests from this directory:

```bash
rb test tests/cli_esc_seq_test.rb
rb test tests/cli_esc_seq_test.rbl
rb test tests/cli_esc_seq_slice2_hardening_test.rbl
rb test tests/cli_esc_seq_slice2_exhaustive_test.rbl
rb test tests/cli_esc_seq_slice2_spec_test.rbl
rb test tests/cli_esc_seq_slice2_stress_test.rbl
rb test tests/cli_esc_seq_slice2_extra_test.rbl
rb test tests/cli_esc_seq_slice2_extra2_test.rbl
rb test tests/cli_esc_seq_slice2_recovery_test.rbl
rb test tests/cli_esc_seq_slice2_edgecases_test.rbl
rb test tests/cli_esc_seq_slice2_c1_abort_test.rbl
rb test tests/cli_esc_seq_slice2_matrix_test.rbl
rb test tests/cli_esc_seq_slice2_fuzz_test.rbl
rb test tests/cli_esc_seq_slice3_test.rbl
rb test tests/cli_esc_seq_slice3_hardening_test.rbl
```

The original `.rb` suite is preserved unchanged. The canonical `.rbl` suite
covers nominal, edge, and failure behavior. The Slice 2 suites add:

- An exhaustive sweep of a stray ESC followed by every C0 control and DEL,
  verifying the control stays visible and split round-trips, plus a standalone
  C0/DEL preservation sweep and lone-ESC invariants.
- CAN/SUB cancellation of every control-string family and inside CSI, plus C0
  preservation outside escapes.
- CSI parameter/intermediate/final boundaries, private markers, colon
  subparameters, DEL, and truncated sequences.
- OSC, DCS, SOS, PM and APC termination by BEL, `ESC \` and C1 ST, and the
  BEL-is-not-a-terminator rule for non-OSC strings.
- SS3 final-byte boundaries, including the tightened `0x40`-`0x7E` range.
- Every C1 code from `U+0080` to `U+009F` at end of input, non-introducer C1
  stripping, and the `U+007F`/`U+0080` and `U+009F`/`U+00A0` boundaries.
- `split_ansi` structural invariants over a malformed-input corpus: odd token
  count, alternating text/escape tokens, escape tokens stripping to empty, and
  lossless joining.
- Exhaustive byte-class sweeps: every CSI final byte in `0x40`-`0x7E` for both
  ESC and C1 introducers, every CSI parameter byte `0x30`-`0x3F`, every CSI
  intermediate byte `0x20`-`0x2F`, every ESC intermediate/final designation
  pair, every C1 SS3 final, and unterminated intermediate runs.
- A one-character-at-a-time truncation sweep of a mixed sample, plus an
  escape-family placement sweep across Unicode chunks and a 4,000-token
  malformed run, all asserting split, strip and length invariants.
- A full non-text type matrix for every public function.
- Printable-ASCII inertness, C0 aborts inside partial CSI and ESC designation
  sequences, DEL as inert OSC/DCS/SOS payload, every direct two-character ESC
  final, C1 string-introducer truncation, and a dense pairwise fragment corpus
  that checks `has_ansi` is exactly equivalent to `strip_ansi` changing input.
- ECMA-48 specification vectors for SGR, cursor, erase, private, intermediate,
  OSC, DCS, SOS, PM, APC, SS3, ESC Fp/Fe/Fs, and C1 forms.
- Real-world coloured-log, hyperlink, clipboard, title, progress and sixel
  snippets, plus Unicode code-point length semantics.
- Bounded stress: 40k plain bytes, 3k coloured spans, 20k-character OSC payloads
  and unterminated strings, 5k residual C1 controls, and a deterministic
  300-iteration mixed-control corpus.
- C1 CSI aborts by CAN/SUB/DEL/NUL, recovery at a second introducer, adjacency
  grouping across C1 CSI/SS3/OSC, and CAN/SUB cancellation of every C1
  control-string introducer.
- A cross-family terminator matrix pairing ESC and C1 introducers with BEL,
  `ESC \` and C1 ST; every C1 SS3 invalid final byte; nested introducer bytes
  inside string payloads; C0 controls inside OSC/DCS payloads; a full prefix
  sweep of a cross-terminated sample; and 3,000 cross-terminated stress runs.
- A deterministic adversarial fuzz corpus of 400 samples built from complete
  escapes, partial introducers, control-string fragments, C0/C1 controls,
  terminators, DEL, NUL and Unicode, plus package-prefixed error assertions for
  every public function and out-of-range boundary checks for the internal skip
  helpers.

The Slice 3 suites add empty/bare-introducer atoms, standalone C0/DEL/ST
classification, every printable ESC tail and DEL/NUL preservation, every C1
code with preceding text, exact split token layout, byte-prefix truncation
sweeps, `has_ansi`/`strip_ansi` equivalence, every CSI final byte under
representative parameter sets in ESC and C1 forms, 3,000 real-world spans plus
5,000 residual C1 controls, and diff/progress/clipboard/title/sixel/cursor/
hyperlink transcripts.
