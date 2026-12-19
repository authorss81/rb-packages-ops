# media_color_convert — Slice 3 Hardening Ledger

Package: `packages/media_color_convert` (pkg-media-161)
Concept id: `media_media_color_convert`
Scope: Slice 3 hardening on top of the preserved baseline public API. No public
function signatures, return shapes, accepted color forms, strict hex rules, or
original tests were removed or changed.

## Existing code inventory (preserved)

- `src/media_color_convert.rb` — original pure Redblue implementation of
  `hex_to_rgb`, `rgb_to_hsl`, `hsl_to_rgb`, `rgb_to_hex`,
  `relative_luminance`, `contrast_ratio`, `is_hex_color`, `is_color`, and
  `is_hsl_color`. The package-local `modules/media_color_convert.rb` and the
  repo-root `modules/media_color_convert.rb` symlinks continue to resolve to
  this source file.
- `tests/media_color_convert_test.rb` — original 44-test nominal and baseline
  hardening suite. All 44 tests were preserved unchanged.
- `README.md`, `package.json`, and `rb.toml` metadata were preserved; only
  documentation of the new test suites and hardening notes were added.

## Slice 3 changes

Source changes: none required. The existing implementation already:

- rejects non-finite and non-whole RGB channels before arithmetic through
  `_mcc_is_finite()` and `_mcc_is_whole()`;
- rejects non-finite hue/saturation/lightness values before conversion;
- wraps negative, fractional, and multi-turn hues into `[0, 360)`;
- trims surrounding whitespace and accepts `#rgb`, `#rrggbb`, bare, `0x`, and
  `0X` forms while rejecting four/eight-digit alpha forms and every malformed
  length, digit, prefix, sign, radix, whitespace, and non-text value;
- documents and enforces RGB-over-HSL record field precedence;
- keeps `is_hex_color`, `is_color`, and `is_hsl_color` total predicates that
  catch internal errors and return `yes`/`no` instead of raising.

The new tests lock these behaviors down rather than altering them.

## Added tests

- `tests/media_color_convert_hardening_test.rbl` — 14 tests:
  - uppercase, bare, `0x`/`0X`, zero-padded, and tab/CRLF-wrapped hex forms;
  - extended malformed hex corpus (CSS functional forms, color keywords,
    repeated/mixed prefixes, internal whitespace/newlines, fullwidth digits,
    signs, binary/octal radixes, wrong lengths) and non-text values;
  - negative trillion-turn and fractional multi-turn hue wrapping;
  - whole-float HSL/RGB components and fractional percentages;
  - zero-lightness/zero-saturation/full-lightness extremes;
  - whole-float RGB channel acceptance plus fractional, negative, over-255,
    and huge-finite rejection in every channel position;
  - huge and slightly out-of-range saturation/lightness rejection;
  - RGB-over-HSL record field precedence for conversion and predicates;
  - validator no-throw guarantees on deeply malformed nested values;
  - extended validator acceptance/rejection classification;
  - extended WCAG contrast reference pairs (`#767676`, `#595959`, primaries,
    orange) to six-decimal tolerance;
  - alias, long-field, alpha-extra, and hex/HSL mixed contrast forms;
  - missing-argument rejection for all public entry points;
  - strictly increasing relative luminance and bounded values over all 256
    gray levels.
- `tests/media_color_convert_stress_test.rbl` — 5 tests:
  - exact expansion and formatting of all 4096 three-digit hex shorthand
    combinations;
  - 5832-color offset-grid hex parse/format round trips including 0 and 255;
  - 13824-color offset-grid RGB/HSL/RGB round trips;
  - contrast ratio against white across all 256 grays, checking bounds,
    symmetry, identity, and monotonic decrease;
  - 1452-point HSL hue × saturation × lightness grid checking channel range
    and RGB round-trip stability.
- `tests/media_color_convert_edge_test.rbl` — 6 additional tests:
  - HSL sector boundaries for canonical primaries/secondaries, including
    wrapped full turns and negative/second-turn hues in record and list form;
  - exact WCAG primary luminance coefficients and black/white endpoints;
  - the WCAG AA contrast boundary between adjacent grays `#767676`/`#777777`;
  - whitespace-wrapped mixed-case `#`/`0x`/`0X` shorthand acceptance and
    four/eight-digit/odd-length rejection;
  - neutral-gray HSL invariants (zero hue/saturation, exact lightness,
    HSL/hex/RGB round trips);
  - exhaustive 256-gray hex and HSL round trips.

## Verification

- `rb test tests/media_color_convert_test.rb`: 44/44 passing (preserved).
- `rb test tests/media_color_convert_hardening_test.rbl`: 14/14 passing.
- `rb test tests/media_color_convert_stress_test.rbl`: 5/5 passing.
- `rb test tests/media_color_convert_edge_test.rbl`: 6/6 passing.
- `rb lint` passes for the source and all test files.
- `bash ops-core/verify.sh media_color_convert <target-repo>`: exit 0,
  `[PASS] Package 'media_color_convert' passed delta verification`.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

The conversion formulas remain modelled on the MIT-licensed
[`color-convert`](https://github.com/Qix-/color-convert) package, and relative
luminance follows the W3C WCAG 2.x definition, as recorded in `rb.toml`. This
package remains an original pure Redblue implementation with no copied
upstream source and no FFI shims.
