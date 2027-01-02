# media_ppm_raster

Pure Redblue in-memory 2D RGB framebuffer with pixel, rectangle, and line
drawing plus a Plain PPM (`P3`) text exporter. Everything runs on the Redblue
VM with no FFI, C shim, or host dependency.

Concept id: `media.graphics.ppm_raster`

The wire format follows the Netpbm Plain PPM specification. Drawing and
clipping behavior is modelled on the Python Pillow PPM plugin (MIT-CMU) and
`stb_image_write` (MIT/public domain); the implementation is original pure
Redblue.

## Install and import

```redblue
import media_ppm_raster to M
```

## Buffer representation

`new_buffer` returns a record with `id`, `handle`, `width`, `height`, `pixels`,
and `background`. `pixels` is a flat row-major list of RGB channel values, so
the first pixel is `[pixels[0], pixels[1], pixels[2]]` and there are
`width * height * 3` numbers in total. Each channel is a whole number from `0`
to `255`. `id` is a monotonically increasing number for diagnostics; `handle`
is an opaque, randomly generated bearer capability used to resolve the live
buffer.

A canvas may contain at most 1,000,000 pixels, for example 1000 by 1000, and
each individual width or height may be at most 1,000,000. Dimensions are
validated before they are multiplied, so huge finite values such as `1e300`
are rejected instead of overflowing or triggering an allocation. At most 4,096
live buffers may be registered for one owner (16,384 globally), each owner may
hold at most 4,000,000 live pixels, and the registry-wide aggregate may not
exceed 16,000,000 live pixels, so the registry cannot be used to hold many
maximum-size canvases at once. The aggregate budget is released by
`delete_buffer` and `clear_buffers`. A single `set_pixels` batch may contain at most 1,000,000
entries, and no more than eight times the target canvas's pixel count (with a
floor of 1,024 entries), so a tiny canvas cannot be used to allocate a huge
batch of update records. Internal repetition counts are capped at 1,000,000,
and any single repetition may produce at most 3,000,000 values. Larger values
raise a Redblue runtime error.

Coordinates, rectangle origins, and rectangle extents are capped at
16,777,216 (`2^24`) in absolute value. This keeps `2 * dy * step`, the Bresenham
span arithmetic, below `2^53`, so every permitted line is interpolated exactly
by the VM's finite-number arithmetic. Values outside the inclusive cap raise a
package-prefixed error before any arithmetic. Clipping still accepts values well
outside a small canvas, such as `-1000000` or `1000000`. Horizontal lines and
vertical lines on one-pixel-wide canvases rasterize their clipped contiguous
span directly, and coalesced pixel runs are merged as one repeated-color
segment, so maximum-size 1,000,000-pixel edges do not allocate per-pixel point
or segment lists.

Buffers are live objects resolved by `handle`. The handle is unguessable, so a
buffer record cannot be forged from another buffer's numeric `id`. A handle is
a bearer capability: any code that can read a buffer record can pass its handle
back to the API and reach that buffer, so do not expose buffer records or
handles to untrusted callers. Cross-caller isolation is provided by explicit
`owner` capability scopes (`new_owner()`), not by the omitted-owner default
scope. The omitted-owner default scope is an ephemeral, process-local,
unauthenticated convenience scope shared by every caller that omits `owner`:
callers that omit `owner` can read or delete each other's default-scope
buffers, while scope-wide `clear_buffers` and `reclaim_idle_buffers` reject an
omitted owner and require an explicit authenticated capability. Never place
data belonging to mutually untrusted callers in the default scope; pass an
explicit owner capability token for isolated storage. Mutating functions update the canvas and return a defensive copy of the same
live buffer (same `id` and `handle`, with its own pixel list), so both styles
work and mutating a returned `width`, `height`, or `pixels` list cannot reach
the live registry:

```redblue
set canvas to M.new_buffer(4, 3)
set canvas to M.set_pixel(canvas, 1, 1, "#ff0000")
M.fill_rect(canvas, 0, 0, 2, 2, {r: 0, g: 0, b: 255})
```

Buffers stay registered for the lifetime of the process unless you release
them with `delete_buffer` or `clear_buffers`.

Retired handles are tombstoned per owner using a bounded per-owner tombstone
list, so purging an expired tenant scope costs O(k) in that tenant's own
tombstones rather than scanning the global registry. Lifecycle state
(including the private mutation capability, live registry, allocation ledger,
and tombstone buckets) lives in module-private variables that are not
readable or writable through the imported module namespace; all internal
state-mutating helpers also require the private capability and reject it
before any unbounded text conversion when a probe exceeds the 256-character
token cap. Direct calls to underscore helpers authenticate lifecycle
capabilities with a bounded fixed-length constant-time byte comparison, and
the global state and clock commit helpers validate complete ledger/sample
shape before mutating state. Every reachable underscore lookup returns a
defensive deep copy (or an authenticated helper rejects without the
module-private lifecycle capability), so mutating a returned record, owner
ledger, index entry, or pixel list can never alter live state. The lifecycle
capability and the owner-capability HMAC key are separate domain-separated
SHA-256 derivations from four samples gathered through the explicitly imported
runtime `uuid.generate()` CSPRNG source.

Owner revocation is recorded in an exact sparse paged bitmap, so revoked
tokens reject and surrounding unrevoked gaps remain independently usable.
Owner capabilities do not age out as new tokens are issued, and revocation
pages are never pruned, so a revoked capability can never be resurrected.
The distinct revocation page set is globally capped at `MAX_REVOKED_PAGES`
(80 pages, far above the 64-page regression target, and each page is 4096
sequence bits); adding a page beyond the cap fails closed atomically with an
`owner revocation capacity exhausted` error before any buffer, handle, ledger,
or revocation state changes. In-place revocations and idempotent repeat
revocations on already-present pages still succeed. Revocation introspection
and bitmap helper entry points are sealed or bounded, and failed revocation
preflight leaves every live scope, buffer, handle, and capability intact
without clearing other tenants or rotating a global epoch. Owner capability
HMAC tags and lifecycle capabilities are compared with a bounded fixed-length
constant-time byte comparison that accumulates every byte difference without
content-dependent early exits, so constructed word-swap probes neither collide
nor short-circuit comparison. Owner MAC and epoch internal helpers all require
the module-private lifecycle capability, so direct probes cannot obtain an
unauthenticated tag oracle. If revocation page capacity is exhausted, a caller
holding a currently valid unrevoked owner capability under global quota
pressure can invoke `recover_owner_epoch(owner)` to rotate the
owner-capability epoch and HMAC key, clear all owner scopes and buffers, reset
the revocation bitmap, and receive a fresh capability. The rotated epoch
permanently invalidates every prior capability, including already-revoked
ones.

Owner scopes carry a mandatory clamped monotonic idle timestamp refreshed by
every owner-scoped operation. Owner-ledger reads validate `touched` strictly:
a missing, non-whole, negative, or non-finite timestamp fails closed with
`buffer owner ledger is inconsistent` instead of being treated as infinitely
idle. The host exposes only wall-clock samples, so the package derives a
monotonic millisecond baseline that clamps small backward and oversized
forward jumps only within a cumulative drift budget; exceeding
`MAX_CLOCK_DRIFT_MILLISECONDS` raises an explicit `stale-clock` error and
fails closed instead of silently freezing idle reclamation forever. Under
global quota pressure, scopes idle longer than `MAX_OWNER_IDLE_MILLISECONDS`
are reclaimed automatically while excluding the requesting owner.
`reclaim_idle_buffers(max_idle_milliseconds, owner)` reclaims only one
validated scope on demand and always requires a valid explicit owner capability
for that scope; an omitted owner is rejected. Other tenants' live scopes are
never touched.

## Colors

A color may be any of these forms:

- a single number `0..255` for a gray level, for example `128`
- an RGB list `[r, g, b]` (an optional fourth alpha value, which must be a whole number from `0` to `255`, is ignored)
- a one-element list `[gray]`
- an RGB record `{r: 0, g: 128, b: 255}` or `{red: 0, green: 128, blue: 255}`
- hex text with a `#` prefix for 3 or 6 digits (`"#08f"`, `"#0088ff"`), or a `0x`/`0X` prefix for exactly 6 digits (`"0x0088ff"`, `"0X0088FF"`)

Channels must be whole numbers in range. Fractional, negative, oversized, and
malformed values raise a Redblue runtime error. Text without a `#` or `0x`
prefix, including bare digit strings such as `"123"` or `"0088ff"`, is
malformed and rejected rather than parsed as hexadecimal.

## Owner scopes

Every buffer belongs to an owner scope. Omitting the optional final `owner`
argument places the buffer in the implicit module-private `"default"` scope,
which is an ephemeral, process-local, unauthenticated shared convenience
scope. Any caller that also omits `owner` shares that default scope and can
read or delete its buffers through their handles; use explicit `new_owner()`
capabilities whenever callers need isolation from each other. Scope-wide clear
and reclaim operations require an explicit authenticated capability and reject
an omitted owner. Explicit owner
values must be self-authenticating opaque UUID capability tokens returned by
`new_owner()`; arbitrary display labels such as `"default"` or
`"legacy-owner"` are rejected even if they name an existing scope. Tokens are
signed with a module-private key; callers cannot fabricate, uppercase,
truncate, or alter a token, and minting a token consumes no global table or
finite token budget. A buffer can only be reached through its exact owner
scope or capability, so `clear_buffers(owner)` releases only that owner's
buffers, and an authenticated capability can never delete, clear, or reclaim
the default scope or another capability's scope. Authenticated capability
scopes are bounded only by the live buffer registry itself, and each owner has
its own 4,000,000-pixel aggregate budget. Do not expose `new_owner()`
capability tokens to untrusted callers.

## API

### `new_owner()`

Returns a new opaque UUID owner token, 36 characters long. Tokens are intended
as unguessable bearer namespace names and are safe to pass as the optional
final `owner` argument to the functions below. A token remains valid regardless of
how many later `new_owner()` tokens are minted; issuing tokens never ages out
existing capabilities.

### `new_buffer(width, height, background, owner)`

Creates a `width` by `height` canvas. `width` and `height` must be positive
whole numbers, each may be at most 1,000,000, and their product may not exceed
1,000,000 pixels. Both dimensions are validated before multiplication.
`background` is optional and defaults to black (`[0, 0, 0]`). `owner` is
optional and defaults to the ephemeral shared default scope; pass an explicit
`new_owner()` capability token for caller-isolated storage.

```redblue
set canvas to M.new_buffer(2, 2)
set red to M.new_buffer(1, 1, "#ff0000")
set gray to M.new_buffer(1, 1, 128)
set warm to M.new_buffer(1, 1, {red: 255, green: 128, blue: 0})
```

### `set_pixel(buffer, x, y, color)`

Sets one pixel. `x` and `y` must be whole numbers inside the canvas; an
out-of-bounds coordinate raises an error. Use `fill_rect` or `draw_line` when
clipping is desired.

```redblue
M.set_pixel(canvas, 0, 0, [255, 0, 0])
```

### `set_pixels(buffer, entries)`

Sets several pixels in one call. `entries` is a list whose items are either
`[x, y, color]` lists or records with `x`, `y`, and `color` fields. Every
coordinate and color is validated exactly as in `set_pixel`, including bounds
and whole-number checks. An out-of-bounds coordinate raises an error before the
canvas is changed.

When the same pixel appears more than once, the last entry in the input wins.
An empty list is a no-op.

```redblue
M.set_pixels(canvas, [[0, 0, [255, 0, 0]], {x: 1, y: 1, color: "#00ff00"}])
```

### `fill_rect(buffer, x, y, width, height, color)`

Fills a rectangle. `x` and `y` may be negative, and the rectangle is clipped to
the canvas. `width` and `height` must be non-negative whole numbers; a zero
width or height is a no-op.

```redblue
M.fill_rect(canvas, -1, -1, 3, 3, [0, 255, 0])
```

### `draw_line(buffer, x0, y0, x1, y1, color)`

Draws an integer Bresenham line from `(x0, y0)` to `(x1, y1)`, inclusive.
The segment is clipped to the canvas before rasterization, so endpoints and
intermediate points outside the canvas are skipped without walking the full
mathematical span. Visible steps are found by intersecting independent,
monotonic horizontal and vertical axis spans, so lines that start inside the
canvas and leave it are clipped correctly in every direction. All four
coordinates must be whole numbers. Reversed, steep, horizontal, vertical,
single-point, corner-touching, and very long clipped lines are supported.

```redblue
M.draw_line(canvas, 0, 0, 3, 3, [0, 0, 255])
```

### `to_ppm(buffer)`

Returns the canvas as Plain PPM text. The header is `P3`, then
`<width> <height>`, then the maximum value `255`. Sample values are emitted as
space-separated RGB triples in row-major order, wrapped so that no line is
longer than 70 characters as recommended by Netpbm. Token order is preserved:
a new line starts only between triples, and each scanline begins a new line.
The result ends with a trailing newline. The exporter validates the full
canvas (shape and every channel) before formatting, and folds output into
bounded chunks, so very tall allowed canvases such as `1 x 1,000,000` are
exported without also retaining one list entry per output row.

```redblue
set text to M.to_ppm(M.new_buffer(1, 1, [255, 0, 0]))
expect text to be "P3\n1 1\n255\n255 0 0\n"
```

### `reclaim_idle_buffers(max_idle_milliseconds, owner)`

Reclaims one owner scope that has not been touched for at least
`max_idle_milliseconds`, releasing its buffers, retiring its handles, and
returning `1` when the scope was reclaimed or `0` when it was still active.
The timeout must be a whole number of milliseconds at least 1000, preventing
immediate reclamation of active tenants. Passing `owner` requires a valid
owner capability and targets only that owner's scope; an omitted owner is
rejected. It can never reclaim another tenant's scope, and an explicit
capability can never reclaim the default scope.

### `recover_owner_epoch(owner)`

Authenticated global recovery for capacity pressure. `owner` must be a
currently valid, unrevoked owner capability, and a global quota must actually
be under pressure (for example all revocation pages are occupied). The call
clears every owner scope and buffer, rotates the owner-capability epoch and
HMAC key so every old capability is permanently invalid, clears the revocation
bitmap, and returns a fresh owner capability. It fails closed during normal
operation and for omitted, forged, or revoked capabilities. Because the reset
is global, coordinate callers before invoking it.

### Helpers

- `get_pixel(buffer, x, y)` returns `{r, g, b}` for an in-bounds pixel.
- `buffer_width(buffer)` and `buffer_height(buffer)` return the canvas size.
- `delete_buffer(buffer)` unregisters one canvas; using it afterwards raises an
  unknown-buffer error.
- `clear_buffers(owner)` releases one authenticated owner capability's scope
  and leaves the default scope and all other tenants intact. An omitted owner
  is rejected; scope-wide destruction always requires an explicit
  authenticated capability. Clearing does not reset the monotonic `id`
  counter: ids keep increasing across clears, so an id observed earlier can
  never be reused by a later buffer. Handles are freshly generated UUIDs and
  are never reused.

## Error behavior

Malformed sizes, coordinates, colors, and unknown buffers raise a Redblue
runtime error through `assert(no, ...)`, with an unconditional empty-list index
fallback so the package still fails closed if assertions are disabled. Tests
exercise these cases with `try` / `catch`.

## Tests

```bash
rb test tests/media_ppm_raster_test.rbl
rb test tests/media_ppm_raster_hardening_test.rbl
rb test tests/media_ppm_raster_review_hardening_test.rbl
rb test tests/media_ppm_raster_slice4_test.rbl
rb test tests/media_ppm_raster_slice4_edge_test.rbl
rb test tests/media_ppm_raster_slice4_exactness_test.rbl
rb test tests/media_ppm_raster_slice4_public_edges_test.rbl
rb test tests/media_ppm_raster_slice4_coverage_gaps_test.rbl
rb test tests/media_ppm_raster_slice4_remaining_edges_test.rbl
rb test tests/media_ppm_raster_slice4_final_edges_test.rbl
rb test tests/media_ppm_raster_slice4_novel_edges_test.rbl
rb test tests/media_ppm_raster_slice4_hardening_gaps_test.rbl
rb test tests/media_ppm_raster_stress_test.rbl
rb test tests/media_ppm_raster_slice10_owner_edges_test.rbl
rb test tests/media_ppm_raster_slice4_final_hardening_test.rbl
rb test tests/media_ppm_raster_slice21_public_edges_test.rbl
rb test tests/media_ppm_raster_slice28_review_hardening_test.rbl
```

The original suite covers default and colored buffers, every color form, single
and batch pixel writes, duplicate batch entries, overlapping and clipped
rectangles, Bresenham lines in all directions, inside-to-outside and
outside-to-inside clipping, corner touches, mirrored anti-diagonal crossings,
huge-coordinate line clipping, wrapped PPM output, every channel boundary,
1000 by 1000 canvases, the pixel-count limit, buffer isolation and release, and
failure paths.

The hardening suite adds finite/whole predicate checks, inclusive coordinate
and extent caps, atomic rejection of overflow-prone arguments, extreme
in-cap clipping, exact pixel-count boundaries, malformed hex text at every
length and digit position, all documented color shapes, mixed duplicate batch
entries, single-row and single-column rectangles, one-point-per-step Bresenham
coverage across all octants, fully-outside clipping, canonical PPM whitespace,
width sweeps up to 100 columns, row-major sample order, integer token ranges,
buffer lifecycle and registry clearing, and direct internal-helper checks.

The Slice 4 suite adds exact `2 * dy * step` interpolation at the lowered
`2^24` coordinate cap, extreme in-cap line clipping, rejection of huge finite
dimensions before multiplication, opaque handle uniqueness and forgery
rejection, the bearer-capability trust boundary, the live-buffer registry cap,
and malformed or unbounded repeat-count rejection. The Slice 4 edge suite adds
huge finite whole values (`2^53`, `1e300`, and their negatives) rejected
atomically at every coordinate, extent, dimension, pixel, line, and rectangle
entry point, plus exact Bresenham endpoints in all eight directions at the
coordinate cap and handle stability across mutation and deletion.

The Slice 4 public-edge suite adds one new allocation, argument, clipping, or
lifecycle check per exported function: failed `new_buffer` calls consume no id,
non-numeric `set_pixel` inputs are rejected atomically, unsorted multi-row
`set_pixels` batches keep last-entry-wins semantics, failed `fill_rect` calls
leave the canvas intact, leaving diagonals clip correctly, `to_ppm` is pure and
rejects empty handles, `get_pixel` rejects empty or non-text handles and
fractional rows, stale handles are rejected by both dimension helpers,
`delete_buffer` resolves by handle alone (including borrowed records), and
`clear_buffers` invalidates every old handle while preserving monotonic ids.

The final-edge suite adds one previously uncovered scenario per exported
function: boolean dimensions rejected without consuming ids, exact-cap pixel
rejection with overwrite semantics, gray-list batch colors, a full-width
interior rectangle band with prefix and suffix rows, hex and record line
colors, reverse-order row-major PPM export, borrowed-handle reads after
mutation, live dimension reads despite wrong borrowed fields, double deletion
through separate borrowed handles, and id monotonicity across repeated clears.

The hardening-gap suite adds one more edge or failure scenario per exported
function: over-cap dimensions and products with no id consumption, trimmed
mixed-case short hex, a non-list batch, cap-plus-cap rectangle arithmetic,
a full-span horizontal line, exact multi-row PPM output, float pixel reads,
handle-only and handle-less buffer records, a numeric handle on deletion, and
repeated clears with a forged record to a released handle.

The stress suite exercises 512 by 512 canvases, 2000-pixel-wide and tall
canvases, a 10,000-pixel batch write, long diagonals and anti-diagonals, all
256 gray levels, 200 live buffers, repeated clipped line sweeps, and 99 nested
overlapping rectangles, all within the 1,000,000-pixel cap.

The Slice 10 owner-edge suite adds one new edge or failure scenario for every
exported function: repeated `new_owner()` UUID shape and uniqueness, owner name
length bounds with exact 256-character acceptance, wrong-owner and non-text
owner rejection across every buffer operation, whole-valued float line
endpoints, malformed four-part batch entries, negative alpha rejection, scoped
`to_ppm` and `clear_buffers` isolation, unknown-owner clears, and scoped
deletion.

The final Slice 4 hardening suite adds one fresh edge or failure scenario per
exported function: owner-token issuance without registry or id side effects,
malformed background rejection without consuming ids, negative-zero and
whole-float pixel coordinates, out-of-range batch alpha atomicity, color
validation for zero-sized rectangles, invalid line alpha rejection alongside
alpha-zero drawing, bounded rejection of oversized token probes before any
comparison scan across export, read, dimension, and deletion paths, exact
two-by-two PPM output, and owner-scope release after `clear_buffers`.
