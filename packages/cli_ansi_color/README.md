# cli_ansi_color

Pure Redblue helpers for ANSI terminal colour styling, truecolor conversion,
escape-sequence stripping and colour support detection. The package emits
standard ECMA-48 SGR sequences, always resets styles, and removes ANSI/VT
sequences without host FFI or dependencies.

Concept id: `cli_cli_ansi_color`

## Installation and imports

The package exposes the module `cli_ansi_color`:

```redblue
import cli_ansi_color as A
```

Redblue resolves the module through `modules/cli_ansi_color.rb`, which points at
the canonical implementation in `src/cli_ansi_color.rb`.

## Styling

### `colorize(text, color, options?)`

Wraps text in a foreground colour and ends with a reset. Colours may be:

- A named colour: `black`, `red`, `green`, `yellow`, `blue`, `magenta`,
  `cyan`, `white`, `default`, `gray`/`grey`, any `bright_*` variant, or the
  `light_*` and `dark_gray`/`dark_grey` aliases.
- A 256-colour palette index from `0` to `255`.
- A hexadecimal text such as `"#f00"`, `"#00ff80"` or `"0xff8000"`.
- An `[r, g, b]` list, or a record with `r`/`g`/`b`, `red`/`green`/`blue`, or
  `hex` fields.

Names are case-insensitive; ASCII and Unicode whitespace, hyphens and
underscores are treated as separators, repeated separators collapse, and
leading or trailing separators are ignored, so `"BRIGHT-RED"`, `"bright_red"`,
`"bright---red"`, `"-bright red-"` and `"bright \t red"` are the same colour.
The same separator handling applies to the optional prefix around hexadecimal
text such as `"--#0f0--"` or `"\u00a0#fff\u00a0"`. Padded prefixed hexadecimal
values are accepted consistently by `colorize`, `fg_rgb`, `hex_to_ansi` and
`{hex: ...}` records; separators inside the digits and edge separators on
unprefixed values remain invalid.

```redblue
expect A.colorize("ok", "green") to be "\u001b[32mok\u001b[0m"
expect A.colorize("warn", "bright-yellow") to be "\u001b[93mwarn\u001b[0m"
expect A.colorize("palette", 196) to be "\u001b[38;5;196mpalette\u001b[0m"
expect A.colorize("rgb", [255, 128, 0]) to be "\u001b[38;2;255;128;0mrgb\u001b[0m"
expect A.colorize("hex", "0XFF8000") to be "\u001b[38;2;255;128;0mhex\u001b[0m"
```

### `style_bold(text, options?)`

Wraps text in SGR code `1` (bold) and ends with a reset. `bold(text)` is an
alias. All styling helpers (`colorize`, `style_bold`, `bold`, `dim` and
`fg_rgb`) sanitise caller text before wrapping it: unsafe C0 controls other
than TAB/LF, DEL, malformed escapes and disallowed OSC state changes are
removed. OSC sequences are denied by default; pass `{allow_osc: yes}` as the
final options argument to opt in to safe OSC 0/2 titles and OSC 8 hyperlinks
whose URI uses an explicit allowlisted scheme (`http`, `https` or `mailto`).
Scheme-relative, relative, local-file and executable schemes are rejected even
with opt-in, as are non-allowlisted OSC commands such as clipboard (`52`),
palette (`4`/`10`/`104`/`110`) and notification/window-title state changes
(`7`/`9`/`777`/`22`/`1337`).

```redblue
expect A.style_bold("warning") to be "\u001b[1mwarning\u001b[0m"
expect A.bold("warning") to be A.style_bold("warning")
```

### `hex_to_ansi(hex, options?)`

Converts a hexadecimal colour into a truecolor SGR prefix. It accepts three- or
six-digit hexadecimal text with an optional `#` or `0x` prefix. By default the
prefix is a foreground colour (`38;2;r;g;b`); pass `yes`, `"bg"`,
`"background"` or `{background: yes}` to produce a background prefix
(`48;2;r;g;b`). Explicit foreground switches such as `no`, `"fg"`,
`"foreground"`, `"0"` and `0` are also accepted. Any other option value raises a
Redblue runtime error.

```redblue
expect A.hex_to_ansi("#f00") to be "\u001b[38;2;255;0;0m"
expect A.hex_to_ansi("#00ff80") to be "\u001b[38;2;0;255;128m"
expect A.hex_to_ansi("#102030", yes) to be "\u001b[48;2;16;32;48m"
expect A.hex_to_ansi("#102030", {background: yes}) to be "\u001b[48;2;16;32;48m"
```

### `dim(text, options?)`, `fg_rgb(text, ..., options?)`, `reset()`

`dim` uses SGR code `2`. `fg_rgb` accepts three channels, an `[r, g, b]` list, a
record, or a hexadecimal text; when using the list/record/hex form the options
argument is passed after the form arguments (for example
`fg_rgb(text, [1, 2, 3], nothing, nothing, {allow_osc: yes})`). `reset` returns
the standard reset sequence.

```redblue
expect A.dim("hint") to be "\u001b[2mhint\u001b[0m"
expect A.fg_rgb("hot", 255, 64, 0) to be "\u001b[38;2;255;64;0mhot\u001b[0m"
expect A.fg_rgb("hot", [255, 64, 0]) to be "\u001b[38;2;255;64;0mhot\u001b[0m"
expect A.reset() to be "\u001b[0m"
```

## Stripping and measuring

### `strip_ansi(text)`

Removes ANSI escape sequences from text. It handles SGR/CSI sequences, cursor
and erase commands, OSC hyperlinks and titles terminated by ST or BEL, DCS and
other string controls (including CAN/SUB cancellation), character-set
designations, C1 CSI/OSC/SS3 forms, legacy Linux-console `ESC[[`/`CSI [`
introducer prefixes (at most one extra `[` is consumed), every CSI
parameter/intermediate byte, every two-character ESC final byte, standalone C1
controls, adjacent escapes, malformed or trailing escapes, and CSI sequences
aborted by an invalid control byte. TAB and LF are preserved; every other C0
control (including CR, NUL and BEL) and DEL are stripped. High bytes are
validated as complete UTF-8 scalars: malformed, overlong, surrogate, truncated
or out-of-range sequences are dropped, and raw C1 controls (`0x80`-`0x9F`) are
handled as controls rather than emitted. OSC bodies are bounded to 4096 bytes;
an oversized OSC drops its introducer and bounded body prefix, then resumes at
exactly that body boundary instead of swallowing the remainder of the input.
Stripping scans a materialised byte view in linear time and carries scanner
state across chunk boundaries, so large or attacker-sized inputs do not suffer
quadratic per-character slicing or boundary corruption.

```redblue
set coloured to A.style_bold(A.colorize("done", "green"))
expect A.strip_ansi(coloured) to be "done"
expect A.strip_ansi("\u001b]8;;https://example.com\u001b\\link\u001b]8;;\u001b\\") to be "link"
expect A.strip_ansi("a\rb\u0000c\u0007d\te\nf") to be "abcd\te\nf"
expect A.strip_ansi("a" + "\u001b" + "]0;title\u0007b") to be "ab"
```

### `visible_len(text)` and `codepoint_len(text)`

`visible_len` returns the terminal display width (columns) after stripping ANSI
escape sequences. It follows Unicode East Asian Width: wide/fullwidth CJK
scalars and emoji presentation glyphs occupy two columns, while combining
marks, variation selectors, zero-width joiners and format controls occupy
none. Tabs advance to the next multiple-of-8 column tab stop, LF starts a new
line at column zero, and other unsafe C0/C1 controls and DEL are stripped
before measuring. Grapheme clusters such as ZWJ emoji sequences, skin-tone
modifiers, keycaps and regional-indicator flags are measured as a single
glyph.

`codepoint_len` is the raw Unicode code-point count after stripping escapes,
for callers that need character counts rather than columns.

```redblue
expect A.visible_len("\u001b[31mred\u001b[0m") to be 3
expect A.visible_len("café") to be 4
expect A.visible_len(A.style_bold("世界")) to be 4
expect A.visible_len("e\u0301") to be 1
expect A.visible_len("a\tb") to be 9
expect A.visible_len("👨‍👩‍👧‍👦") to be 2
expect A.codepoint_len(A.style_bold("世界")) to be 2
```

## Colour support detection

### `supports_color(options?)`

Reports whether colour output is expected to be supported. It follows the
common `FORCE_COLOR` / `NO_COLOR` / `CLICOLOR` / `CLICOLOR_FORCE` conventions,
recognises `TERM=dumb`, and treats `TERM`, `COLORTERM` and `TERM_PROGRAM` as
positive hints. Precedence is pinned as
`FORCE_COLOR > NO_COLOR > CLICOLOR_FORCE > CLICOLOR > TERM=dumb > is_tty`:
`FORCE_COLOR` takes precedence over `NO_COLOR`; `FORCE_COLOR=0` is an explicit
hard disable (no fall-through), while `CLICOLOR_FORCE=0` is ignored so lower
hints still apply; `NO_COLOR` wins over `CLICOLOR_FORCE`; and `NO_COLOR=""` is
ignored so other positive hints still apply. Following the NO_COLOR standard,
`NO_COLOR` only disables colour when it is present with a non-empty value.
Environment hints are fail-closed for non-scalar values: non-empty collections
in `FORCE_COLOR`/`CLICOLOR_FORCE`/`CLICOLOR` are ignored (never coerced into an
enabling string), non-text `TERM`/`COLORTERM`/`TERM_PROGRAM` values are treated
as absent, and any non-empty `NO_COLOR` collection still disables colour.

The optional record can carry an explicit environment and terminal state:

```redblue
expect A.supports_color({env: {FORCE_COLOR: "1"}}) to be yes
expect A.supports_color({env: {NO_COLOR: "1"}}) to be no
expect A.supports_color({env: {TERM: "xterm-256color"}}) to be no
expect A.supports_color({env: {TERM: "xterm-256color"}, is_tty: yes}) to be yes
expect A.supports_color({env: {}, is_tty: no}) to be no
```

`env` may be a record of names to values or a list of `{name, value}` records
or `"NAME=value"` texts. Environment variable names and hint values are compared
case-insensitively and hints are ignored when they contain only whitespace;
malformed list entries without a name or `=` are skipped. Boolean and numeric
`yes`/`1` and `no`/`0` switches are accepted for `is_tty` and force/disable
variables. Colour is gated on an interactive terminal by default: when `is_tty`
is omitted it defaults to `no`, so `TERM`, `COLORTERM` and `TERM_PROGRAM` hints
only enable colour with an explicit `is_tty: yes` (or `1`/truthy text).
`FORCE_COLOR` and `CLICOLOR_FORCE` remain explicit non-TTY overrides.

When `env` is omitted the package tries the NUL-separated process environment
files `/proc/self/environ` and `/proc/thread-self/environ` in order. Hosts
without `/proc` use an explicit empty-environment fallback, so pass `env` (or
`env_file`, a path to a NUL-separated environment snapshot) for portable
detection outside Linux. `env_file` is validated fail-closed: a missing,
unreadable, non-regular, symlinked, oversized or disallowed snapshot makes
`supports_color` return `no` instead of falling back to colour. Snapshot
basenames must be printable ASCII and environment-shaped (for example `.env`,
`env`, `environ`, `prod.env` or `*_env_*`). Paths must resolve under the
working directory; snapshots under `/tmp` or `/var/tmp` additionally require
`allow_tmp_env_file: yes`.

When styled text passed to `colorize`, `style_bold`, `bold`, `dim` or `fg_rgb`
contains an OSC sequence, it is stripped by default; with `{allow_osc: yes}`
only allowlisted safe OSC 0/2/8 sequences are preserved. Opt-in OSC 8
hyperlinks left open by the caller's text (including leading-zero command
forms, C1 `U+009D` OSCs, ST/BEL-terminated forms and unterminated forms closed
with ST before the reset) are closed with `ESC ]8;;ESC \\` before the trailing
reset so the hyperlink cannot absorb the reset or leak into following output.
Truncated CSI and intermediate ESC sequences at the end of caller text are
dropped whole rather than leaking their parameter bytes, and only TAB and LF
survive among C0 controls. Caller-supplied SGR CSI sequences are bounded to
4096 bytes and 256 parameters; oversized sequences are consumed and dropped
whole (and bypass the `strip_ansi` regex fast path so stripping still removes
them exactly). The ASCII fast path for `visible_len` is anchored so trailing
newlines never add a column, and tabs are measured against the current column
with 8-column tab stops.

Environment-snapshot basenames reject sensitive profile tokens (`secret`,
`secrets`, `secure`) across the whole basename, including middle-marker
prefixes such as `app_secret_env_local.snapshot` and `secret-env-prod.snapshot`
as well as `.env.secret`, `env.secret`, `env_snapshot_secret.snapshot` and
`SECRETS.ENV`. Pinned reader handles are validated against the canonical path
before and after each consumed line, `/proc/self/fdinfo` proves the descriptor
is live, post-open lstat revalidation rejects FIFO/device/symlink swaps before
bytes are consumed, `/proc/self/fd` snapshots omit stale unreadable listing
descriptors, and descriptor-diff binding requires exactly one readable newly
opened descriptor targeting that path with no ambiguous additions or removals.

## Error behaviour

Non-text values passed to styling, stripping or measuring functions raise a
catchable Redblue `Runtime` error prefixed with `cli_ansi_color:` (including a
defensive unconditional trap for hosts that compile assertions out). Unknown
colour names, empty colour names, fractional or out-of-range palette indexes,
malformed hexadecimal colours (which accept only ASCII hex digits, never
Unicode case-fold homoglyphs such as U+212A KELVIN SIGN), palette names with
Unicode case-fold homoglyphs (such as `"blac" + U+212A`), RGB lists without
exactly three channels, incomplete RGB records, RGB channels outside `0` to
`255`, invalid `hex_to_ansi` switches, and malformed `supports_color`
containers also raise a runtime error. Tests exercise these paths with
`try`/`catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/cli_ansi_color_test.rb
```

The suite covers named and truecolor styling, palette colours, hexadecimal
conversion, background prefixes, SGR/CSI/OSC/C1 stripping, adjacent and
malformed escapes, every CSI final byte, every CSI parameter/intermediate byte,
every two-character ESC final, CAN/SUB cancellation, chunk-boundary integrity,
Unicode and emoji visible lengths, colour-support environment precedence and
case-insensitive names, numeric switches, malformed-value failure paths, legacy
double-bracket CSI forms, whitespace-only environment switches, and repeated
megabyte-scale linear-time stripping regressions. The final review suite
`tests/cli_ansi_color_slice29_review_final_test.rbl` pins default-deny OSC
behavior and opt-in allowlisting, OSC 8 scheme rejection, bounded oversized
OSC resumption, C0/DEL stripping, UTF-8 span validation, tab-aware display
width, `visible_len` styling/stripping invariants, truncated escape handling,
path separator and environment basename hardening, and catchable prefixed
`_fail` errors.

`tests/cli_ansi_color_hardening_test.rb` extends this with the complete named
colour table, repeated-separator normalisation, whole-number channels, every
single-character escape final and intermediate byte, private and colon-style
CSI sequences, all string controls, scanner state carried across scan-chunk
boundaries, multi-chunk OSC payloads, idempotent stripping, exhaustive
force/disable precedence, malformed environment list entries, and additional
failure paths. Tests that previously pinned superseded behavior were updated
to the hardened contracts (default-deny OSC, unsafe C0/DEL stripping,
tab-aware display width and bounded OSC resumption).

`tests/cli_ansi_color_slice5_edge_contract_test.rbl` adds a further focused
edge/failure test for every public function: empty and prefix-only colour names
and malformed channel lists for `colorize`; empty, pre-escaped and container
payloads for `style_bold`, `bold` and `dim`; empty payloads, long RGB records,
missing channels and padded hex records for `fg_rgb`; bare and padded hex,
malformed prefixes and invalid switches for `hex_to_ansi`; exact reset bytes
and termination for `reset`; aborting-control preservation, double-ESC restart,
private CSI forms and malformed non-text inputs for `strip_ansi`; empty,
control-only, combining, keycap and VS16 cluster corners for `visible_len`;
empty, CRLF and zero-width scalar counts for `codepoint_len`; and combined
precedence, whitespace-trimmed hints, malformed list entries and invalid
containers for `supports_color`.

The Slice 3 files extend the package further without modifying earlier tests:

- `tests/cli_ansi_color_slice3_edge_test.rbl` covers leading/trailing and
  Unicode separators, separator-padded hexadecimal text, nested background
  switches, overlapping RGB record fields, fractional/textual tty switches,
  malformed environment list names, C0/C1 interleaving, UTF-8 preservation
  around removed C1 controls, reset stability and three-digit hexadecimal
  words such as `"bad"` for the prefix and `fg_rgb` APIs.
- `tests/cli_ansi_color_slice3_boundary_esc_test.rbl` and
  `tests/cli_ansi_color_slice3_boundary_c1_test.rbl` slide compound CSI, OSC,
  DCS, SS3, C1 and legacy double-bracket sequences across a 250000-byte scan
  boundary at many offsets.
- `tests/cli_ansi_color_slice3_stress_test.rbl` builds deterministic mixtures
  of valid, malformed, truncated and C0/C1 input, then asserts idempotence,
  `visible_len` consistency, no ESC/C1 leaks in the plain result, and exact
  stripping of large styled log streams.
- `tests/cli_ansi_color_slice3_hardening_extra_test.rbl` adds truncated and
  malformed ESC handling, CSI private/intermediate/final forms, OSC/DCS/SOS/
  PM/APC termination, CAN/SUB cancellation, SS3 and charset escapes, malformed
  palette/RGB/hex/option records, mixed Unicode and C0/C1 measurement, and
  repeated idempotent stripping.
- `tests/cli_ansi_color_slice3_spec_test.rbl` checks documented spec vectors
  from the upstream projects: canonical SGR/truecolor, cursor/erase/mode
  controls, OSC hyperlinks and titles, DCS/SOS/PM/APC, C1 equivalents, legacy
  double-bracket CSI, TAB/LF and Unicode preservation after unsafe C0 stripping,
CAN/SUB cancellation,
  250000-byte boundary sweeps, the complete named-colour table, palette/hex/
  RGB/record equivalence across entry points, `hex_to_ansi` switch handling,
  and non-text/malformed failure paths for every textual entry point.
- `tests/cli_ansi_color_slice3_final_edge_test.rbl` covers default and nested
  background-record fallbacks, textual/numeric `is_tty` switches, numeric
  `CLICOLOR`/`CLICOLOR_FORCE` coercion, DEL and non-C1 high bytes around
  aborted escapes, every Unicode separator, and a deterministic 2000-case
  fuzz sweep for strip idempotence, `visible_len` consistency and no ESC/C1
  leakage.
- `tests/cli_ansi_color_slice3_linear_normalization_test.rbl` stresses
  adversarial separator runs and separator-only colour specifications to
  confirm normalisation stays linear-time and malformed names still fail
  quickly with catchable runtime errors.
- `tests/cli_ansi_color_slice3_catalog_stress_test.rbl` exhaustively catalogs
  every standalone C0 control, every standalone C1 control and every C1
  introducer family, verifies C0/C1 payload controls are removed inside OSC
  strings, round-trips all 256 palette indexes with a multibyte payload, checks
  the complete grayscale range across palette/list/record entry points, sweeps
  the channel boundaries `0..2`, `126..129` and `253..255`, and confirms
  malformed catalog inputs still raise catchable runtime errors.

`tests/cli_ansi_color_slice3_remediation2_test.rbl` adds the second remediation
pass: separator-padded prefixed hexadecimal values agree across `colorize`,
`fg_rgb`, `hex_to_ansi` and `{hex: ...}` records, interior digit separators and
edge separators on unprefixed values stay invalid, numeric and boolean
colour-support switches are exercised, and 1500 generated padded hexadecimal
values are checked across every entry point.

`tests/cli_ansi_color_slice3_csi_final_contract_test.rbl` pins the CSI final-byte
contract: a sequence ends at the first final byte in `0x40..0x7E`, so sequences
such as `ESC[]` remove only themselves and preserve following printable text.
It sweeps every final byte (except the legacy `[[` introducer) for both
ESC-prefixed and C1 CSI forms, keeps legacy double-bracket sequences fully
stripped, exercises intermediate and private forms, verifies aborted CSI
sequences preserve their aborting control byte, runs a deterministic
final-byte/tail matrix, and slides bracket-final sequences across a 250000-byte
chunk boundary.

`tests/cli_ansi_color_slice3_coverage_completion_test.rbl` adds a final
coverage-completion edge/failure case for every exported function: linear-time
handling of an adversarial separator pad in `colorize`, multi-bracket legacy
CSI removal and missing-argument failures, bounded background-record nesting in
`hex_to_ansi`, nested style composition for `style_bold`/`bold`/`dim`,
negative-zero and equals-containing colour-support switches, mixed
integral/float scalar RGB channels, reset bytes embedded in OSC payloads, and
multi-bracket legacy CSI measurement in `visible_len`.

`tests/cli_ansi_color_slice6_resumed_test.rbl` completes the resumed hardening
pass with one new edge/failure case per exported function: fullwidth
hexadecimal lookalikes and non-text overlapping RGB fields, C1 string controls
embedded in styling wrappers, lone combining enclosing keycap marks measured as
zero width (valid digit/`#`/`*` keycaps remain two columns), cross-terminator
OSC/DCS cancellation and STRING resumption, scalar counts for NUL and keycap
marks, and directory `env_file` fallback for colour support.

`tests/cli_ansi_color_slice7_hardening_test.rbl` adds one more edge/failure case
per exported function: strict unprefixed hexadecimal text under `colorize`,
truncated C1 CSI payloads inside styling wrappers, reset-only and negative-zero
payload handling, boolean/oversized RGB channels, negative-zero and empty
background records for `hex_to_ansi`, resets embedded in DCS strings and before
cancellation, astral-safe stripping around C1 sequences and emoji OSC payloads,
astral CJK/Egyptian display widths, astral code-point counts, and empty
`NO_COLOR` collection values.

`tests/cli_ansi_color_slice37_resumed_final_edges_test.rbl` completes the
resumed pass with one new edge/failure case per exported function: separator-only
`colorize` labels and non-mutation of RGB lists, malformed options and control
sanitisation for `style_bold`/`bold`/`dim`, empty RGB lists for `fg_rgb`,
over-deep nested background switches for `hex_to_ansi`, exact `reset`
composition, C0 payload controls and C1 controls in `strip_ansi`, combining
mark widths in `visible_len`, C1-stripped scalar counts in `codepoint_len`, and
fail-closed traversal/collection handling in `supports_color`.

`tests/cli_ansi_color_slice48_resumed_public_edges_test.rbl` adds another
edge/failure assertion for each of the 11 exported functions, including
non-finite and malformed RGB channel shapes, non-record options, unsafe control
sanitisation before styling, exact reset stability, and tab/ANSI/CJK display
width accounting. `tests/cli_ansi_color_env_snapshot_test.rbl` now discovers a
writable temp root defensively (`/tmp/opencode`, `/tmp`, `/var/tmp`) with
unique per-run filenames and strict fail-closed assertions for malformed,
mixed-format, missing and non-env-shaped snapshot files regardless of the
working directory.
