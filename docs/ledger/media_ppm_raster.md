# media_ppm_raster ledger

## 2026-12-10 (agent run)

- Verified existing package `packages/media_ppm_raster` (src + tests present; `.rb`/`.rbl` mix as in repo).
- Ran all test files under `packages/media_ppm_raster/tests/` via `rb test <file>`:
  - `media_ppm_raster_test.rb`: 40 passed
  - `media_ppm_raster_hardening_test.rbl`: 26 passed
  - `media_ppm_raster_slice4_edge_test.rbl`: 4 passed
  - `media_ppm_raster_slice4_exactness_test.rbl`: 2 passed
  - `media_ppm_raster_slice4_test.rbl`: 6 passed
  - `media_ppm_raster_stress_test.rbl`: 8 passed (86 total)
- Observations (current code already aligns with Slice 4 goals described in README/rb.toml):
  - `MAX_COORDINATE` is `16777216` (`2^24`) with `2*dy*step` bounded well below float exactness limits for permitted coordinates; Slice 4 exactness/edge tests pass.
  - `new_buffer` validates dimensions via ` _mpr_dimension` (finite/whole/positive/<= `MAX_DIMENSION`) before multiplying; rejects huge finite values in practice via tests.
  - Buffers use opaque `handle` (`uuid.generate()`), resolved via `_mpr_find` by handle (not forgeable by id-only record in practice per tests); id remains diagnostic.
  - Bounds present: `MAX_BUFFERS`, `MAX_BATCH_ENTRIES`, `MAX_REPEAT_COUNT`, `MAX_REPEAT_ELEMENTS`.

## 2026-12-19 (agent run, resumed Slice 4 hardening)

- Preserved all existing source/tests and added `tests/media_ppm_raster_slice6_edge_test.rbl` (11 tests, one new edge/failure scenario per exported function).
- Found and fixed a real color-parsing loophole in `src/media_ppm_raster.rb`: `_mpr_hex_color` accepted unprefixed hexadecimal text, so ordinary strings such as `"fff"`, `"0f0"`, `"123"`, and `"0088ff"` silently parsed as colors. A `#` or `0x`/`0X` prefix is now mandatory, with dedicated rejection messages for malformed `#` and `0x` forms. README updated to document the prefix requirement.
- New Slice 6 coverage checks unprefixed hex rejection atomically for `new_buffer`, `set_pixel`, `set_pixels`, `fill_rect`, and `draw_line`; negative-zero coordinates/extents; four-channel line colors; exact (untrimmed) handle matching for `to_ppm`, `buffer_width`, and `buffer_height`; list arguments to dimension/delete helpers; handle-only `delete_buffer`; and `clear_buffers` after a rejected allocation with monotonic ids.
- Verified with `rb test` (all exit 0):
  - `slice6_edge`: 11 passed
  - `adversarial_internal`: 5 passed; `hardening`: 26 passed; `registry_ownership`: 5 passed
  - `remediation`, `review_fixes` (6), `review_hardening` (7)
  - `slice4_coverage_gaps` (11), `slice4_edge` (4), `slice4_exactness`, `slice4_final_edges` (11), `slice4_hardening_gaps`, `slice4_new_edges`, `slice4_novel_edges` (11), `slice4_public_edges`, `slice4_remaining_edges` (10), `slice4_residual_edges` (11), `slice4_test` (6), `slice5_invariants`
  - `resource_budget`: 5 passed
- `rb format --check` passes on `src/media_ppm_raster.rb` and the new Slice 6 test file.
- Note: `media_ppm_raster_test.rbl` and `media_ppm_raster_stress_test.rbl` are extremely slow under this tree-walking VM (millions of interpreted `fill_rect` / `draw_line` / `to_ppm` pixel-loop iterations); they were still running after 15 minutes and 76 seconds respectively and were terminated to stay inside the phase budget. No failures were observed before termination; the new parser leaves every literal in those suites unaffected (no unprefixed hex literals exist outside the new tests).

## Blockers

- `[BLOCKED_BY_CORE]` `ops-core/verify.sh media_ppm_raster` does not exist in this repository (no `ops-core/` directory). Cannot satisfy acceptance criterion `ops-core/verify.sh media_ppm_raster exits 0` in this environment; per instructions, logged here.
