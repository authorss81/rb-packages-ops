# media_mp4_box

Pure Redblue parser for ISO base media file format (ISO BMFF / MP4) boxes.

The package understands the on-disk box envelope used by MP4, QuickTime, and
other ISO BMFF containers:

- a 32-bit big-endian size followed by a four-byte type;
- a 64-bit `largesize` when the 32-bit size is `1`;
- a size of `0` meaning the box extends to the end of its parent (or file);
- the optional 16-byte `uuid` extended type;
- full-box `version` and 24-bit `flags` at the start of the payload.

All reads are bounds checked against the supplied byte buffer and against an
optional parent limit. Oversized parent limits are clamped to the supplied
buffer and reported explicitly through `parent_truncated`/`truncated_parent`
(including on iteration pages and contexts), so a truncated size-zero container
is never reported as complete without a flag. Malformed input is rejected
instead of being read past the end of the buffer. Four-character codes are
treated as opaque bytes so real-world non-UTF-8 types never abort parsing.

## API

```redblue
import media_mp4_box to M

set box to M.parse_box_header(data)
set box to M.parse_box_header(data, offset)
set box to M.parse_box_header(data, offset, parent_end)
```

`parse_box_header` returns a record with `size`, `type`, `header_size`,
`header_end`, `payload_offset`, `payload_size`, `end_offset`, `next`,
`declared_size`, `largesize`, `uses_largesize`, `extends_to_end`, `uuid`,
`uuid_text`, `has_uuid`, `payload`, `payload_view`, `payload_preview`,
`payload_eager`, `payload_lazy`, `source_data`, `source_handle`,
`buffer_handle`, `parent_truncated`, `truncated_parent`, and aliases such as
`box_type`, `data_offset`, and `data`. Small payloads (at most 4096 bytes) keep
the list-valued `payload`/`data` fields for compatibility; larger payloads are
never copied and instead expose a lazy `payload_view` record plus a bounded
64-byte `payload_preview`. Use `payload_view(box)`, `payload_slice(box, start,
stop)` (or `slice_payload`), and `payload_page(box, start, page_size)` for
bounded streaming over large files. Every `payload_slice` is capped at 4096 bytes
(whether `stop` is implicit or explicit) and raises for larger ranges, so a
lazy `mdat` cannot be materialised in one copy; `payload_page` streams at most
65536 bytes per page (4096 by default). Parsed records also retain
`source_data` (the original validated buffer), so reusing a parsed record as
input always reparses the original buffer rather than a payload slice.

Parsed records and payload views are bound to a registered opaque source handle
(`source_handle`, alias `buffer_handle`) and a keyed HMAC-SHA256 provenance
proof covering the source handle, full buffer SHA-256 identity, header
geometry, declared box bounds, parent boundary, view role, record span,
truncation state (`parent_truncated`/`truncated_parent`), and (for full-box
bodies) version/flags. Proof fields are serialized as concatenated UTF-8
byte-length-prefixed strings (including the domain separator), so field
boundaries stay unambiguous even if a field contains `|` or multi-byte Unicode
text. Payload revalidation
checks the record's `end_offset`, parent
boundary, role, geometry, truncation state, and proof: missing, widened,
shifted, relabelled, or truncation-flipped fields fail closed as stale. Full-box
records from `read_full_box` replace the plain box proof with a distinct
full-box record proof binding the full-box classification, version/flags,
truncation state, and body bounds as well as the box geometry, so stripping or
relabelling `full_box`, `_mmb_full_proof`, `body_offset`, `body_size`, `version`,
`flags`, or truncation flags cannot downgrade the record to a plain box.
The source handle and its full SHA-256 buffer signature are compared in
constant time and resolved to the canonical registered buffer, so a
caller-supplied colliding buffer (including one that only changes a middle
byte) is never trusted or rebound. Handles are minted with the OS CSPRNG
(`uuid_generate`, validated at load time for canonical distinct high-diversity
v4 output while the host CSPRNG itself is trusted) and bounded to 128 entries
and 32 MiB of retained buffer; each handle carries a CSPRNG generation nonce
bound into its release/lease proof so stale proofs cannot outlive a handle;
eviction is scoped to the caller's `owner` (an optional trailing argument on
`parse_box_header`, `try_parse_box_header`, and `read_full_box`) so one tenant
cannot evict another tenant's live handles. Owners may be plain text for
compatibility or an unforgeable capability returned by
`create_owner_capability(label)` (alias `owner_capability`), which returns a
registered CSPRNG token and cannot be impersonated by guessing its label or
forging a token. Capability tokens have a strict canonical `moc-<id>-<tag>-<mac>` ASCII
encoding with explicit delimiters and lowercase hex fields; the tag is a full
256-bit SHA-256 digest of the capability label and the MAC covers the owner id
and tag, so tokens are self-contained and minting never evicts another
tenant's capability. They can be revoked explicitly with
`revoke_owner_capability`/`release_owner_capability` (alias
`revoke_capability`); revocation records store only the owner id and a SHA-256
token digest in a bounded FIFO recent-revocation window (128 entries), so new
revocations always succeed and an attacker-saturated revocation table can
never permanently block a victim's revocation. Public parsed/context records
expose only a capability's label, never its secret token. Callers that omit an
owner use a module-private anonymous default principal; the shared literal
text `"default"` is a separate plain-text owner and cannot release or evict
anonymous handles/contexts. An oversized single buffer is rejected rather
than retained, and when the global hard bound is occupied by foreign owners
the new registration fails closed rather than evicting their entries: only
older same-owner handles or the oldest entry of a foreign owner holding at
least two entries may be reclaimed, so a tenant's last live source handle or
iteration context is never evicted, and the newest same-owner handle is always
kept. `release_source_handle(handle, owner)`
releases one explicitly for the caller's owner; an unknown or forged
capability fails closed without releasing anything. Unknown, released, or
evicted handles fail closed as stale.
A context-owned handle is bound to the context secret, so a copied handle
token cannot be released directly through `release_source_handle`.

The four-character `type` is decoded as text only when it is valid UTF-8 and
contains no Unicode Cc/Cf/Zl/Zp control or format characters (C0, DEL, C1,
bidi overrides and isolates, zero-width/soft-hyphen/BOM characters, line and
paragraph separators, Arabic/Kaithi/Egyptian format controls, tags, and
variation selectors); otherwise it falls back
to a stable `0x`-prefixed hex spelling (for example non-UTF-8 QuickTime types
or control-character FourCCs). The raw bytes remain available as `type_bytes`
and `type_hex`. Invalid input raises a `Runtime` error prefixed with
`media_mp4_box:`; malformed numeric text never propagates runtime parse errors
that echo the caller's text, and type text interpolated in errors is always
the sanitized form. `try_parse_box_header` returns `{ok: no, ...}` instead
with sanitized `error`/`reason`/`message` text.

`read_full_box(data, offset, parent_end)` parses the envelope and then reads
the full-box header. Its record adds `version`, `flags`, `full_box`,
`body_offset`, `body_size`, `body`, `body_data`, `full_box_payload`,
`body_view`, `body_preview`, `body_eager`, and `body_lazy`; large bodies use
the same lazy-view policy as large payloads. Both `parse_box_header` and
`read_full_box` also accept a parsed box record in place of the offset and
parent end, using its `offset` and `end_offset` as bounds and its `source_data`
as the backing buffer, so `parse_box_header(parse_box_header(data))` and
`read_full_box(parse_box_header(data))` round-trip safely.

`iter_boxes(data, offset, parent_end, max_boxes)` walks every sibling box in
the requested range. The list-returning form is bounded to 4096 boxes by
default (and accepts an explicit lower `max_boxes`) so a flood of minimal
8-byte boxes cannot amplify into an unbounded record list; exceeding the cap
raises instead of partially returning. `iter_boxes_page(value, offset, finish,
cursor, page_size)` streams fixed-size batches (at most 4096 per page) with
`boxes`, `count`, `next_offset`/`cursor`, `done`, and `has_more`, allowing
arbitrarily large containers to be traversed without materializing every box.
For repeated pages, build a validated handle once with
`create_iter_context(value, offset, finish)` (or `iter_context`) and pass it
to `iter_boxes` or `iter_boxes_page` in place of `value`; this validates the
source buffer once instead of rescanning the whole file on every page. Raw
non-context callers can request the first page, but resuming from a non-start
cursor requires an iteration context and raises otherwise. Contexts are minted
with OS CSPRNG ids/secrets, compared in constant time, bounded to 64 contexts
and 32 MiB, and each context retains only a bounded boundary window (128
offsets); unknown cursor validation walks at most 256 boxes before failing.
Contexts carry an `owner` (the module-private anonymous principal when omitted,
or the optional trailing argument to `create_iter_context`/`iter_context`,
which also accepts an owner capability from `create_owner_capability`); eviction
is scoped to that owner and never evicts a foreign owner's live context, while
an oversized single context buffer is rejected instead of retained and failed
raw iteration calls release any temporary source handle they created.
Use `release_iter_context(context)` (alias `release_context`) to invalidate a
context explicitly and release any source handle it owns; context eviction also
releases owned handles, and a live context remints its source handle under its
tenant owner if that handle was evicted, revalidating global and per-owner
source-handle quotas. Context creation charges its source handle to the context
owner before binding it to the context secret. Size-zero boxes that extend to
their parent boundary expose
`size_zero_swallows_siblings`/`swallows_trailing_siblings` on box records and
iteration pages so callers can detect when trailing siblings are swallowed. A parsed parent record can be passed as the second argument
to constrain iteration to its payload and end offset; a full-box parent starts
at `body_offset`, after the version/flags word. Passing a parsed box/full-box
record as input with an explicit offset still clamps iteration to that record's
authenticated `end_offset`, so trailing siblings cannot leak. Passing a parsed
box/full-box record directly as the first argument iterates that container's children inside
its payload/body range up to its own `end_offset`, excluding the container
itself and never leaking into trailing sibling boxes:

```redblue
set top to M.parse_box_header(data)
set children to M.iter_boxes(data, top)
set same_children to M.iter_boxes(top)
set trak to children[0]
set grandchildren to M.iter_boxes(trak)

set full to M.read_full_box(data)
set full_children to M.iter_boxes(data, full)
```

`box_type(value, offset)` reads a four-character type from text, a byte list, a
raw box, or a parsed box record, applying the same control-character-safe
decoding/hex fallback. Records that assert a `type`/`box_type`/`fourcc` or
`type_hex` field require validated source provenance (typically a parsed box
record): synthetic `{type: ...}` or `{type_hex: ...}` records fail closed with
`missing source provenance`, and `type_hex`/`type_bytes` must agree with the
resolved type. On records that fall back to a `uuid`/`user_type` metadata
field, that field must contain exactly sixteen byte values or the record is
rejected. `validate_box_size(size, header_size, parent_end, offset, strict)`
returns `yes` or `no`; `strict` accepts only `yes`, `no`, or `nothing` (any
other value raises), pass `strict = yes` to raise on invalid input, or use
`try_validate_box_size` for a structured result. Header sizes are bounded to
the unsigned 64-bit range and must be at least 8 bytes. A size-zero box
requires an explicit `parent_end` so its extent can be resolved, and that
boundary must leave room for the full header.

## Errors

The parser rejects:

- box sizes smaller than the envelope header (including undersized largesize
  and uuid headers);
- truncated size, type, largesize, uuid, version/flags, and payload fields;
- boxes whose declared size exceeds the supplied buffer or parent boundary;
- offset plus size values that overflow the unsigned 64-bit range;
- negative, fractional, non-finite (NaN/infinity), unsafe-integer (beyond
  +/-2^53-1), or non-numeric numeric offsets and sizes (decimal and text
  inputs remain exact up to the unsigned 64-bit range);
- size-zero validation without a parent boundary to resolve the box end;
- non-start cursors on raw buffers without an iteration context, mid-box
  cursors, and cursor validation walks beyond the bounded box budget;
- stale, released, evicted, or foreign source handles and iteration contexts;
- tampered payload geometry, missing/mismatched `end_offset` or parent
  boundary, forged provenance proofs, and payload/view role relabelling;
- malformed `strict` values other than `yes`, `no`, or `nothing`.

## Immutability and aliasing

Redblue records and lists are immutable values: assigning a field or passing a
result to another helper produces a new value and never mutates a previously
returned record. Byte-list inputs are validated and copied at the public
boundary, and payload/context access revalidates its backing buffer instead of
trusting caller-supplied `source_validated` fields. Iteration contexts carry a
CSPRNG module-registered provenance id and secret compared in constant time; a
record that only asserts `kind: "iter_context"` is revalidated rather than
reused. Source-handle and context tables are bounded by entry count and
retained-byte budgets with owner-scoped oldest-entry eviction and explicit
release APIs.
The alias fields (`payload`/`data`, uuid aliases, and body aliases) are safe to
read in any order; large payload/body aliases share a lazy view record over
`source_data` rather than copying bytes.

## Attribution

The wire format follows ISO/IEC 14496-12. Behaviour was cross-checked against
[abema/go-mp4](https://github.com/abema/go-mp4) (MIT),
[mp4box.js](https://github.com/gpac/mp4box.js) (BSD-3-Clause), and the
[Rust mp4 crate](https://github.com/alfg/mp4-rust) (MIT). The implementation is
original pure Redblue with no upstream source code, FFI shims, or external
processes.
