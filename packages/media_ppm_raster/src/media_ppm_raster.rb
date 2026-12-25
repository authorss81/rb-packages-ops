import bytes
import hash
import hex
import math
import text
import time
import uuid
module media_ppm_raster
    constant HEX_DIGITS to "0123456789abcdef"
    constant MAX_PIXELS to 1000000
    constant MAX_COORDINATE to 16777216
    constant MAX_DIMENSION to 1000000
    constant MAX_BUFFERS to 4096
    constant MAX_TOTAL_PIXELS to 4000000
    constant MAX_BATCH_ENTRIES to 1000000
    constant MAX_BATCH_OVERDRAW to 8
    constant MAX_BATCH_MIN_ENTRIES to 1024
    constant MAX_REPEAT_COUNT to 1000000
    constant MAX_REPEAT_ELEMENTS to 3000000
    constant MAX_HANDLE_ATTEMPTS to 16
    constant MAX_PPM_LINE_CHUNK to 4096
    constant MAX_OWNERS to 16
    constant MAX_OWNER_SCOPES to 4096
    constant MAX_REVOKED_PAGE_BITS to 4096
    constant MAX_REVOKED_PAGE_WORDS to 128
    // Revocation pages are capped tightly; when a genuinely new sequence
    // page would exceed this cap, revoke_owner fails closed atomically with
    // a package-prefixed error, preserving every live scope and capability.
    // Per-owner isolation is never traded for a global epoch wipe.
    constant MAX_REVOKED_PAGES to 6
    constant MAX_COLOR_TEXT_LENGTH to 64
    constant MAX_SAFE_INTEGER to 9007199254740991
    constant MAX_GLOBAL_BUFFERS to 16384
    constant MAX_GLOBAL_PIXELS to 16000000
    constant MAX_RETIRED_HANDLES to 65536
    constant MAX_RETIRED_PER_OWNER to 4096
    constant MAX_RETIRED_OWNER_SCOPES to 16
    constant MAX_OWNER_LENGTH to 256
    constant MAX_MINTED_OWNER_TOKENS to 16384
    // Idle owner scopes are reclaimed after a bounded grace period, both
    // automatically under global quota pressure and through the public
    // reclaim_idle_buffers() maintenance entry point. A minimum grace keeps
    // an unprivileged caller from reclaiming actively used scopes.
    constant MIN_RECLAIM_IDLE_MILLISECONDS to 1000
    constant MAX_OWNER_IDLE_MILLISECONDS to 300000
    // The host exposes only wall-clock time. Reject oversized forward wall
    // jumps and hold steady across backward jumps so NTP or manual clock
    // changes cannot mass-expire idle tenants or keep stale ones alive.
    constant MAX_CLOCK_STEP_MILLISECONDS to 10000
    // Every legitimate token (handles and owner names) is at most 256
    // characters; longer probes are rejected before any scan so a caller
    // cannot force unbounded comparison work.
    constant MAX_HANDLE_LENGTH to 256
    // Legacy state names retained for compatibility with internal probes;
    // live buffer records are authoritative inside the handle bucket tree and
    // owner records carry their own per-owner handle lists, so clearing or
    // revoking one owner never scans or rebuilds global state.
    set _mpr_buffers to []
    set _mpr_allocations to []
    set _mpr_owners to []
    set _mpr_live_buffers to 0
    set _mpr_live_owner_scopes to 0
    set _mpr_legacy_owner_scopes to 0
    // Bucketed owner-scope index: O(1) expected owner lookup instead of a
    // linear scan of every live tenant record.
    set _mpr_owner_buckets to []
    set _mpr_total_pixels to 0
    set _mpr_next_id to 1
    // Nested 16x16x16 bucket index over the first three hex digits of each
    // handle. Lookup is O(1) expected and never scans the live registry.
    set _mpr_buckets to []
    // Retired handles are tombstoned so a stale capability can never be
    // resurrected if uuid generation repeats or is weak.
    set _mpr_retired to []
    set _mpr_retired_count to 0
    // Per-owner tombstone records give every tenant an independent retirement
    // quota; bounded owner scopes keep global tombstones within the cap.
    set _mpr_retired_owners to []
    // Monotonic sequence mixed into every new handle makes collision with an
    // evicted tombstone impossible even if uuid generation repeats or weakens.
    set _mpr_next_handle_seq to 0
    set _mpr_next_handle_hex to "000000000000"
    // Internally minted authenticated owner capabilities issued by new_owner().
    // UUID-shaped owner values are accepted only when present in this table,
    // so a caller cannot fabricate a capability-shaped owner token.
    set _mpr_minted_owner_buckets to []
    set _mpr_minted_owner_count to 0
    // Owner capabilities are self-authenticating HMAC-SHA256 tokens signed
    // with a module-private CSPRNG secret, so minting never grows a global
    // table. Revocation is tracked in a bucketed bounded tombstone index.
    set _mpr_next_owner_seq to 0
    set _mpr_next_owner_hex to "00000000"
    // Exact sparse paged bitmap of revoked owner capability sequence
    // numbers. Each page is a 4096-bit exact bitmap; pages are capped and new
    // revocations fail closed once the cap is reached so revocation can never
    // over-revoke unrelated live owner tokens.
    set _mpr_revoked_owners to []
    set _mpr_revoked_owner_count to 0
    set _mpr_owner_epoch to 0
    set _mpr_owner_epoch_text to "0"
    // Clamped monotonic idle-time baseline derived from wall-clock samples.
    set _mpr_clock_initialized to no
    set _mpr_clock_last_raw_ms to 0
    set _mpr_clock_monotonic_ms to 0
    set _mpr_owner_hmac_ipad to []
    set _mpr_owner_hmac_opad to []
    // Documented CSPRNG source: the explicitly imported runtime uuid module.
    // Redblue's uuid.generate() is the host cryptographic UUIDv4 generator
    // backed by the operating system CSPRNG; no ambient/global binding is
    // used. Gather four samples, condense them through SHA-256, and derive
    // two domain-separated keys so the owner-capability HMAC key is never
    // the lifecycle mutation capability (and disclosure of one cannot forge
    // the other).
    set mpr_init_entropy to ""
    set mpr_init_sample_index to 0
    while mpr_init_sample_index < 4
        set mpr_init_sample to uuid.generate()
        if not is_text(mpr_init_sample) or length(mpr_init_sample) < 16 or length(mpr_init_sample) > 256 then
            assert(no, "media_ppm_raster: CSPRNG uuid.generate() is unavailable")
        end
        set mpr_init_entropy to mpr_init_entropy + "|" + to_text(mpr_init_sample_index) + ":" + mpr_init_sample
        set mpr_init_sample_index to mpr_init_sample_index + 1
    end
    set mpr_init_seed to hash.sha256("media_ppm_raster|v1|csprng-seed|" + mpr_init_entropy)
    if not is_text(mpr_init_seed) or length(mpr_init_seed) is not 64 then
        assert(no, "media_ppm_raster: SHA-256 key derivation failed")
    end
    // Private lifecycle capability required by internal state mutators so
    // direct calls to underscore helpers cannot forge tombstones or records.
    set _mpr_lifecycle_secret to hash.sha256("media_ppm_raster|v1|domain|lifecycle-capability|" + mpr_init_seed)
    // Dedicated HMAC key for self-authenticating owner capabilities. It is
    // domain-separated from _mpr_lifecycle_secret.
    set _mpr_owner_hmac_key to hash.sha256("media_ppm_raster|v1|domain|owner-capability-hmac|" + mpr_init_seed)
    set mpr_init_entropy to ""
    set mpr_init_seed to ""
    to _mpr_fail(reason)
        assert(no, "media_ppm_raster: " + reason)
        // Defense in depth: if a host compiles out or disables assertion
        // checks, still abort deterministically through Redblue's
        // unconditional runtime failure path (indexing an empty list). There
        // is no retry loop, so a malformed host cannot spin forever.
        set mpr_fail_impossible to [][0]
        give back mpr_fail_impossible
    end
    to _mpr_canonical_channel(value)
        // Negative zero compares equal to zero, so normalise it before any
        // value can be formatted into PPM text.
        if value is 0 then
            give back 0
        end
        give back value
    end
    to _mpr_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _mpr_is_whole(value)
        if not _mpr_is_finite(value) then
            give back no
        end
        give back value is math.floor(value)
    end
    to _mpr_int(value, label)
        if not is_number(value) then
            _mpr_fail(label + " must be a number")
        end
        if not _mpr_is_whole(value) then
            _mpr_fail(label + " must be a whole number")
        end
        // Adding positive zero normalises negative zero so every numeric
        // output of this package is a canonical non-negative zero.
        give back value + 0
    end
    to _mpr_positive_int(value, label)
        set mpr_value to _mpr_int(value, label)
        if mpr_value <= 0 then
            _mpr_fail(label + " must be positive")
        end
        give back mpr_value
    end
    to _mpr_nonnegative_int(value, label)
        set mpr_value to _mpr_int(value, label)
        if mpr_value < 0 then
            _mpr_fail(label + " must not be negative")
        end
        give back mpr_value
    end
    to _mpr_coord(value, label)
        set mpr_value to _mpr_int(value, label)
        if mpr_value < 0 - MAX_COORDINATE or mpr_value > MAX_COORDINATE then
            _mpr_fail(label + " must be between -" + to_text(MAX_COORDINATE) + " and " + to_text(MAX_COORDINATE))
        end
        give back mpr_value + 0
    end
    to _mpr_extent(value, label)
        set mpr_value to _mpr_nonnegative_int(value, label)
        if mpr_value > MAX_COORDINATE then
            _mpr_fail(label + " must be at most " + to_text(MAX_COORDINATE))
        end
        give back mpr_value + 0
    end
    to _mpr_dimension(value, label)
        set mpr_value to _mpr_positive_int(value, label)
        if mpr_value > MAX_DIMENSION then
            _mpr_fail(label + " must be at most " + to_text(MAX_DIMENSION))
        end
        give back mpr_value
    end
    to _mpr_channel(value, label)
        if not is_number(value) then
            _mpr_fail(label + " channel must be a number")
        end
        if not _mpr_is_whole(value) then
            _mpr_fail(label + " channel must be a whole number")
        end
        if value < 0 or value > 255 then
            _mpr_fail(label + " channel must be between 0 and 255")
        end
        give back _mpr_canonical_channel(value)
    end
    to _mpr_hex_digit(character)
        if not is_text(character) then
            give back nothing
        end
        if length(character) is not 1 then
            give back nothing
        end
        set mpr_lower to text.lowercase(character)
        if length(mpr_lower) is not 1 then
            give back nothing
        end
        set mpr_index to 0
        while mpr_index < 16
            if text.slice(HEX_DIGITS, mpr_index, 1) is mpr_lower then
                give back mpr_index
            end
            set mpr_index to mpr_index + 1
        end
        give back nothing
    end
    to _mpr_hex_color(value, label)
        if not is_text(value) then
            _mpr_fail(label + " hex color must be text")
        end
        // Reject oversized color text BEFORE trim or any prefix/slice work so
        // hostile megabyte strings cannot force proportional scanning.
        if length(value) > MAX_COLOR_TEXT_LENGTH then
            _mpr_fail(label + " hex color text must be at most " + to_text(MAX_COLOR_TEXT_LENGTH) + " characters")
        end
        set mpr_hex_text to text.trim(value)
        // A prefix is mandatory: bare numeric text such as "123" or "0088ff"
        // must not silently parse as a hexadecimal color.
        set mpr_hex_style to ""
        if starts_with(mpr_hex_text, "#") then
            set mpr_hex_style to "hash"
            set mpr_hex_text to text.slice(mpr_hex_text, 1, length(mpr_hex_text) - 1)
        else if length(mpr_hex_text) >= 2 and text.lowercase(text.slice(mpr_hex_text, 0, 2)) is "0x" then
            set mpr_hex_style to "0x"
            set mpr_hex_text to text.slice(mpr_hex_text, 2, length(mpr_hex_text) - 2)
        else
            _mpr_fail(label + " hex color must start with # or 0x")
        end
        if mpr_hex_style is "0x" and length(mpr_hex_text) is not 6 then
            _mpr_fail(label + " hex color with 0x prefix must have 6 hexadecimal digits")
        end
        if mpr_hex_style is "hash" and length(mpr_hex_text) is not 3 and length(mpr_hex_text) is not 6 then
            _mpr_fail(label + " hex color with # prefix must have 3 or 6 hexadecimal digits")
        end
        if length(mpr_hex_text) is 3 then
            set mpr_red to _mpr_hex_digit(text.slice(mpr_hex_text, 0, 1))
            set mpr_green to _mpr_hex_digit(text.slice(mpr_hex_text, 1, 1))
            set mpr_blue to _mpr_hex_digit(text.slice(mpr_hex_text, 2, 1))
            if mpr_red is nothing or mpr_green is nothing or mpr_blue is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            give back [mpr_red * 17, mpr_green * 17, mpr_blue * 17]
        end
        if length(mpr_hex_text) is 6 then
            set mpr_red_high to _mpr_hex_digit(text.slice(mpr_hex_text, 0, 1))
            set mpr_red_low to _mpr_hex_digit(text.slice(mpr_hex_text, 1, 1))
            set mpr_green_high to _mpr_hex_digit(text.slice(mpr_hex_text, 2, 1))
            set mpr_green_low to _mpr_hex_digit(text.slice(mpr_hex_text, 3, 1))
            set mpr_blue_high to _mpr_hex_digit(text.slice(mpr_hex_text, 4, 1))
            set mpr_blue_low to _mpr_hex_digit(text.slice(mpr_hex_text, 5, 1))
            if mpr_red_high is nothing or mpr_red_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            if mpr_green_high is nothing or mpr_green_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            if mpr_blue_high is nothing or mpr_blue_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            give back [mpr_red_high * 16 + mpr_red_low, mpr_green_high * 16 + mpr_green_low, mpr_blue_high * 16 + mpr_blue_low]
        end
        _mpr_fail(label + " hex color must have 3 or 6 hexadecimal digits")
        give back [0, 0, 0]
    end
    to _mpr_color(value, label)
        if is_number(value) then
            set mpr_gray to _mpr_channel(value, label)
            give back [mpr_gray, mpr_gray, mpr_gray]
        end
        if is_text(value) then
            give back _mpr_hex_color(value, label)
        end
        if is_list(value) then
            if length(value) is 1 then
                set mpr_gray to _mpr_channel(value[0], label)
                give back [mpr_gray, mpr_gray, mpr_gray]
            end
            if length(value) is 3 or length(value) is 4 then
                if length(value) is 4 then
                    // Alpha is ignored when drawing, but it is still validated
                    // with the same 0..255 whole-number bound as every channel.
                    _mpr_channel(value[3], label + " alpha")
                end
                give back [_mpr_channel(value[0], label), _mpr_channel(value[1], label), _mpr_channel(value[2], label)]
            end
            _mpr_fail(label + " must be an RGB color with 3 channels")
        end
        if is_record(value) then
            if "r" is in keys(value) and "g" is in keys(value) and "b" is in keys(value) then
                give back [_mpr_channel(value.r, label), _mpr_channel(value.g, label), _mpr_channel(value.b, label)]
            end
            if "red" is in keys(value) and "green" is in keys(value) and "blue" is in keys(value) then
                give back [_mpr_channel(value.red, label), _mpr_channel(value.green, label), _mpr_channel(value.blue, label)]
            end
            _mpr_fail(label + " record needs r/g/b or red/green/blue fields")
        end
        _mpr_fail(label + " must be a number, an RGB list, an RGB record, or hex text")
        give back [0, 0, 0]
    end
    to _mpr_handle_equal(left, right)
        // Bounded token equality, NOT a constant-time primitive for
        // variable-length secrets: non-text/oversized inputs are rejected
        // before conversion, length mismatch is branched on, and scan work is
        // proportional to the permitted token length. The early checks exist
        // to bound hostile probes before allocation or comparison work; padded
        // word comparison below only avoids content-dependent early exit once
        // both operands are bounded, in-range text tokens.
        if not is_text(left) or not is_text(right) then
            give back no
        end
        set mpr_he_left_length to length(left)
        set mpr_he_right_length to length(right)
        if mpr_he_left_length > MAX_HANDLE_LENGTH or mpr_he_right_length > MAX_HANDLE_LENGTH then
            give back no
        end
        set mpr_he_left_bytes to bytes.from_text(left)
        set mpr_he_right_bytes to bytes.from_text(right)
        set mpr_he_left_byte_length to length(mpr_he_left_bytes)
        set mpr_he_right_byte_length to length(mpr_he_right_bytes)
        set mpr_he_mismatch to 0
        if mpr_he_left_length is not mpr_he_right_length then
            set mpr_he_mismatch to mpr_he_mismatch + 1
        end
        set mpr_he_scan_length to mpr_he_left_byte_length
        if mpr_he_right_byte_length > mpr_he_scan_length then
            set mpr_he_scan_length to mpr_he_right_byte_length
        end
        // Defensive bound: at most 4 UTF-8 bytes per permitted character.
        if mpr_he_left_byte_length > MAX_HANDLE_LENGTH * 4 or mpr_he_right_byte_length > MAX_HANDLE_LENGTH * 4 then
            give back no
        end
        // Round the scan up to a 4-byte word boundary and zero-pad both
        // operands to that fixed length. The inner loop then scans every word
        // and accumulates squared 32-bit word deltas with no content branch.
        set mpr_he_remainder to mpr_he_scan_length % 4
        if mpr_he_remainder is not 0 then
            set mpr_he_scan_length to mpr_he_scan_length + (4 - mpr_he_remainder)
        end
        if mpr_he_left_byte_length < mpr_he_scan_length then
            set mpr_he_left_bytes to chain(mpr_he_left_bytes, bytes.create(mpr_he_scan_length - mpr_he_left_byte_length))
        end
        if mpr_he_right_byte_length < mpr_he_scan_length then
            set mpr_he_right_bytes to chain(mpr_he_right_bytes, bytes.create(mpr_he_scan_length - mpr_he_right_byte_length))
        end
        set mpr_he_index to 0
        while mpr_he_index < mpr_he_scan_length
            set mpr_he_left_word to bytes.read_u32_le(mpr_he_left_bytes, mpr_he_index)
            set mpr_he_right_word to bytes.read_u32_le(mpr_he_right_bytes, mpr_he_index)
            set mpr_he_delta to mpr_he_left_word - mpr_he_right_word
            set mpr_he_mismatch to mpr_he_mismatch + mpr_he_delta * mpr_he_delta
            set mpr_he_index to mpr_he_index + 4
        end
        give back mpr_he_mismatch is 0
    end
    to _mpr_empty_bucket_tree()
        // Only 48 list appends: untouched subtrees can share immutable empty
        // templates because bucket updates always replace whole paths.
        set mpr_leaves_template to []
        set mpr_k to 0
        while mpr_k < 16
            append("mpr_leaves_template", [])
            set mpr_k to mpr_k + 1
        end
        set mpr_top_template to []
        set mpr_j to 0
        while mpr_j < 16
            append("mpr_top_template", mpr_leaves_template)
            set mpr_j to mpr_j + 1
        end
        set mpr_tops to []
        set mpr_i to 0
        while mpr_i < 16
            append("mpr_tops", mpr_top_template)
            set mpr_i to mpr_i + 1
        end
        give back mpr_tops
    end
    to _mpr_bucket_coords(handle)
        set mpr_b0 to 0
        set mpr_b1 to 0
        set mpr_b2 to 0
        if is_text(handle) and length(handle) >= 3 then
            set mpr_c0 to text.lowercase(text.slice(handle, 0, 1))
            set mpr_c1 to text.lowercase(text.slice(handle, 1, 1))
            set mpr_c2 to text.lowercase(text.slice(handle, 2, 1))
            set mpr_d0 to text.index_of(HEX_DIGITS, mpr_c0)
            set mpr_d1 to text.index_of(HEX_DIGITS, mpr_c1)
            set mpr_d2 to text.index_of(HEX_DIGITS, mpr_c2)
            if mpr_d0 is not nothing then
                set mpr_b0 to mpr_d0
            end
            if mpr_d1 is not nothing then
                set mpr_b1 to mpr_d1
            end
            if mpr_d2 is not nothing then
                set mpr_b2 to mpr_d2
            end
        end
        give back [mpr_b0, mpr_b1, mpr_b2]
    end
    to _mpr_tree_entries_c(tree, coords)
        give back tree[coords[0]][coords[1]][coords[2]]
    end
    to _mpr_tree_set_c(tree, coords, entries)
        set mpr_top to tree[coords[0]]
        set mpr_mid to mpr_top[coords[1]]
        set mpr_new_leaves to chain(take(mpr_mid, coords[2]), [entries], skip(mpr_mid, coords[2] + 1))
        set mpr_new_mid to chain(take(mpr_top, coords[1]), [mpr_new_leaves], skip(mpr_top, coords[1] + 1))
        give back chain(take(tree, coords[0]), [mpr_new_mid], skip(tree, coords[0] + 1))
    end
    to _mpr_tree_entries(tree, handle)
        give back _mpr_tree_entries_c(tree, _mpr_bucket_coords(handle))
    end
    to _mpr_tree_put(tree, handle, entry)
        set mpr_coords to _mpr_bucket_coords(handle)
        set mpr_bucket to _mpr_tree_entries_c(tree, mpr_coords)
        set mpr_kept to []
        for each item in mpr_bucket
            if not _mpr_handle_equal(item.handle, handle) then
                append("mpr_kept", item)
            end
        end
        append("mpr_kept", entry)
        give back _mpr_tree_set_c(tree, mpr_coords, mpr_kept)
    end
    to _mpr_tree_remove(tree, handle)
        set mpr_coords to _mpr_bucket_coords(handle)
        set mpr_bucket to _mpr_tree_entries_c(tree, mpr_coords)
        set mpr_kept to []
        set mpr_removed to no
        for each item in mpr_bucket
            if not _mpr_handle_equal(item.handle, handle) then
                append("mpr_kept", item)
            else
                set mpr_removed to yes
            end
        end
        if mpr_removed is no then
            _mpr_fail("buffer index is inconsistent")
        end
        give back _mpr_tree_set_c(tree, mpr_coords, mpr_kept)
    end
    to _mpr_index_ensure(key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if length(_mpr_buckets) is 0 then
            set _mpr_buckets to _mpr_empty_bucket_tree()
        end
        give back nothing
    end
    to _mpr_retired_ensure(key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        if length(_mpr_retired) is 0 then
            set _mpr_retired to _mpr_empty_bucket_tree()
        end
        give back nothing
    end
    to _mpr_copy_values(values)
        give back take(values, length(values))
    end
    to _mpr_compact_values(values)
        // Materialise chained/appended persistent lists into one flat list so
        // later indexed reads and PPM export do not walk deep segment trees.
        give back take(values, length(values))
    end
    to _mpr_copy_buffer(buffer)
        // Public buffer records are handed out as defensive copies and never
        // include the owner capability token; internal registry records keep
        // their own authenticated owner field separately.
        set mpr_copy_id to 0
        if "id" is in keys(buffer) then
            set mpr_copy_id to buffer.id
        end
        set mpr_copy_background to [0, 0, 0]
        if "background" is in keys(buffer) then
            set mpr_copy_background to _mpr_copy_values(buffer.background)
        end
        give back {id: mpr_copy_id, handle: buffer.handle, width: buffer.width, height: buffer.height, pixels: _mpr_copy_values(buffer.pixels), background: mpr_copy_background}
    end
    to _mpr_copy_index_entry(entry)
        if not is_record(entry) then
            _mpr_fail("buffer index is inconsistent")
        end
        set mpr_cie_buffer to nothing
        if is_record(entry.buffer) then
            set mpr_cie_buffer to _mpr_copy_buffer(entry.buffer)
        end
        give back {handle: entry.handle, index: entry.index, pixels: entry.pixels, buffer: mpr_cie_buffer}
    end
    to _mpr_raw_index_entry(handle, key)
        // Trusted raw-state reader: authenticated with the module-private
        // lifecycle capability so no external caller can obtain a live entry.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not is_text(handle) or length(handle) is 0 then
            give back nothing
        end
        if length(handle) > MAX_HANDLE_LENGTH then
            give back nothing
        end
        _mpr_index_ensure(_mpr_lifecycle_secret)
        set mpr_bucket to _mpr_tree_entries(_mpr_buckets, handle)
        for each item in mpr_bucket
            if _mpr_handle_equal(item.handle, handle) then
                give back item
            end
        end
        give back nothing
    end
    to _mpr_index_entry(handle)
        // Sealed handle-only reader: a capability handle alone must never
        // disclose the owning capability token or pixel state. Internal code
        // uses _mpr_raw_index_entry(handle, _mpr_lifecycle_secret).
        _mpr_fail("buffer index capability is invalid")
        give back nothing
    end
    to _mpr_retired_lookup(handle)
        // Fast boolean-only tombstone lookup for internal existence checks.
        if not is_text(handle) or length(handle) is 0 then
            give back nothing
        end
        if length(handle) > MAX_HANDLE_LENGTH then
            give back nothing
        end
        if length(_mpr_retired) is 0 then
            give back nothing
        end
        set mpr_bucket to _mpr_tree_entries(_mpr_retired, handle)
        for each item in mpr_bucket
            if _mpr_handle_equal(item.handle, handle) then
                give back {handle: item.handle, owner: item.owner}
            end
        end
        give back nothing
    end
    to _mpr_raw_retired_entry(handle, key)
        // Authenticated raw tombstone reader for lifecycle internals; the
        // returned record exposes the tombstoned owner capability and is only
        // reachable with the module lifecycle secret.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        give back _mpr_retired_lookup(handle)
    end
    to _mpr_retired_entry(handle)
        // Sealed handle-only tombstone reader: never disclose the retired
        // scope's owner capability from a bare handle probe.
        _mpr_fail("buffer retirement capability is invalid")
        give back nothing
    end
    to _mpr_handle_in_use(candidate)
        // Existence check uses the raw lookup without copying pixel state.
        give back _mpr_raw_index_entry(candidate, _mpr_lifecycle_secret) is not nothing
    end
    to _mpr_handle_is_retired(handle)
        // Boolean-only probe preserved for compatibility: never returns the
        // retired owner capability or any buffer/pixel state.
        give back _mpr_retired_lookup(handle) is not nothing
    end
    to _mpr_handle_is_available(handle)
        if not is_text(handle) or length(handle) is 0 then
            give back no
        end
        if length(handle) > MAX_HANDLE_LENGTH then
            give back no
        end
        if _mpr_handle_in_use(handle) then
            give back no
        end
        if _mpr_handle_is_retired(handle) then
            give back no
        end
        give back yes
    end
    to _mpr_retired_owner_index(owner)
        set mpr_ri to 0
        while mpr_ri < length(_mpr_retired_owners)
            if _mpr_handle_equal(_mpr_retired_owners[mpr_ri].owner, owner) then
                give back mpr_ri
            end
            set mpr_ri to mpr_ri + 1
        end
        give back 0 - 1
    end
    to _mpr_retired_owner_count(owner)
        set mpr_ri to _mpr_retired_owner_index(owner)
        if mpr_ri < 0 then
            give back 0
        end
        give back _mpr_retired_owners[mpr_ri].count
    end
    to _mpr_retired_owner_add(owner, key, handle)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        if not is_text(handle) or length(handle) is 0 or length(handle) > MAX_HANDLE_LENGTH then
            _mpr_fail("buffer retirement target is invalid")
        end
        set mpr_ri to _mpr_retired_owner_index(owner)
        if mpr_ri < 0 then
            set _mpr_retired_owners to chain(_mpr_retired_owners, [{owner: owner, count: 1, handles: [handle]}])
            give back nothing
        end
        set mpr_old to _mpr_retired_owners[mpr_ri]
        if mpr_old.count is not length(mpr_old.handles) then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set mpr_new to {owner: mpr_old.owner, count: mpr_old.count + 1, handles: chain(mpr_old.handles, [handle])}
        set _mpr_retired_owners to chain(take(_mpr_retired_owners, mpr_ri), [mpr_new], skip(_mpr_retired_owners, mpr_ri + 1))
        give back nothing
    end
    to _mpr_retired_owner_sub(owner, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        set mpr_ri to _mpr_retired_owner_index(owner)
        if mpr_ri < 0 then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set mpr_old to _mpr_retired_owners[mpr_ri]
        if mpr_old.count is not length(mpr_old.handles) then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set mpr_next to mpr_old.count - 1
        if mpr_next < 0 then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        if mpr_next is 0 then
            set _mpr_retired_owners to chain(take(_mpr_retired_owners, mpr_ri), skip(_mpr_retired_owners, mpr_ri + 1))
        else
            set mpr_new to {owner: mpr_old.owner, count: mpr_next, handles: take(mpr_old.handles, mpr_next)}
            set _mpr_retired_owners to chain(take(_mpr_retired_owners, mpr_ri), [mpr_new], skip(_mpr_retired_owners, mpr_ri + 1))
        end
        give back nothing
    end
    to _mpr_retired_purge_owner(owner, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        // Purge only this owner's recorded tombstone handles. Cost is O(k) in
        // the number of tombstones owned by this tenant, never a scan of all
        // 4096 buckets or of other tenants' tombstones.
        set mpr_owner_idx to _mpr_retired_owner_index(owner)
        if mpr_owner_idx < 0 then
            give back nothing
        end
        set mpr_owner_rec to _mpr_retired_owners[mpr_owner_idx]
        if mpr_owner_rec.count is not length(mpr_owner_rec.handles) then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set mpr_purged_count to 0
        for each mpr_purged_handle in mpr_owner_rec.handles
            set _mpr_retired to _mpr_tree_remove(_mpr_retired, mpr_purged_handle)
            set mpr_purged_count to mpr_purged_count + 1
        end
        if mpr_purged_count is not mpr_owner_rec.count then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set _mpr_retired_count to _mpr_retired_count - mpr_purged_count
        if _mpr_retired_count < 0 then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set _mpr_retired_owners to chain(take(_mpr_retired_owners, mpr_owner_idx), skip(_mpr_retired_owners, mpr_owner_idx + 1))
        give back nothing
    end
    to _mpr_retire(handle, key, owner)
        // Tombstone mutation is a lifecycle-only capability. A direct call to
        // this underscore helper without the private capability, or targeting
        // a non-live handle/other owner, must fail closed.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        if not is_text(handle) or length(handle) is 0 then
            _mpr_fail("buffer retirement target is invalid")
        end
        if owner is nothing or owner is "default" then
            set mpr_owner_value to "default"
        else
            if not is_text(owner) then
                _mpr_fail("owner capability is invalid")
            end
            if length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH or not _mpr_is_uuid_shaped(owner) then
                _mpr_fail("owner capability is invalid")
            end
            set mpr_owner_value to owner
        end
        // Validate the live capability record before touching the tombstone
        // ledger. Lifecycle callers retire before committing live removal, so
        // the target must still be live and owned by the caller.
        set mpr_live_entry to _mpr_raw_index_entry(handle, _mpr_lifecycle_secret)
        if mpr_live_entry is nothing then
            _mpr_fail("buffer retirement target is not live")
        end
        if not _mpr_handle_equal(mpr_live_entry.owner, mpr_owner_value) then
            _mpr_fail("buffer retirement target is not live")
        end
        if _mpr_handle_is_retired(handle) then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        _mpr_retired_ensure(_mpr_lifecycle_secret)
        set mpr_owner_idx to _mpr_retired_owner_index(mpr_owner_value)
        if mpr_owner_idx < 0 and length(_mpr_retired_owners) >= MAX_RETIRED_OWNER_SCOPES then
            set mpr_scope_owner to _mpr_retired_owners[0].owner
            _mpr_retired_purge_owner(mpr_scope_owner, _mpr_lifecycle_secret)
            set mpr_owner_idx to _mpr_retired_owner_index(mpr_owner_value)
        end
        if mpr_owner_idx >= 0 then
            if _mpr_retired_owners[mpr_owner_idx].count >= MAX_RETIRED_PER_OWNER then
                _mpr_retired_purge_owner(mpr_owner_value, _mpr_lifecycle_secret)
                set mpr_owner_idx to 0 - 1
            end
        end
        if _mpr_retired_count >= MAX_RETIRED_HANDLES then
            if length(_mpr_retired_owners) is 0 then
                _mpr_fail("buffer retirement ledger is inconsistent")
            end
            _mpr_retired_purge_owner(_mpr_retired_owners[0].owner, _mpr_lifecycle_secret)
        end
        set _mpr_retired to _mpr_tree_put(_mpr_retired, handle, {handle: handle, owner: mpr_owner_value})
        set _mpr_retired_count to _mpr_retired_count + 1
        _mpr_retired_owner_add(mpr_owner_value, _mpr_lifecycle_secret, handle)
        give back nothing
    end
    to _mpr_next_seq_hex()
        set mpr_pos to 11
        while mpr_pos >= 0
            set mpr_char to text.slice(_mpr_next_handle_hex, mpr_pos, 1)
            set mpr_digit to text.index_of(HEX_DIGITS, mpr_char)
            if mpr_digit is nothing then
                _mpr_fail("buffer handle namespace exhausted")
            end
            if mpr_digit < 15 then
                set mpr_prefix to text.slice(_mpr_next_handle_hex, 0, mpr_pos)
                set mpr_suffix_len to 11 - mpr_pos
                set mpr_suffix to text.slice("000000000000", 0, mpr_suffix_len)
                give back mpr_prefix + text.slice(HEX_DIGITS, mpr_digit + 1, 1) + mpr_suffix
            end
            set mpr_pos to mpr_pos - 1
        end
        _mpr_fail("buffer handle namespace exhausted")
        give back ""
    end
    to _mpr_new_handle(key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer handle capability is invalid")
        end
        set mpr_attempt to 0
        while mpr_attempt < MAX_HANDLE_ATTEMPTS
            // Opaque UUID-shaped bearer handle. Generated internally; never
            // derived from buffer contents or caller input. The final 12 hex
            // digits carry a monotonic generation so handles stay unique even
            // after bounded tombstone eviction, and live/retired indexes are
            // checked in O(1) expected time.
            set mpr_seq to _mpr_next_handle_seq + 1
            if not _mpr_is_whole(mpr_seq) or mpr_seq < 1 or mpr_seq > 281474976710655 then
                _mpr_fail("buffer handle namespace exhausted")
            end
            set mpr_seq_hex to _mpr_next_seq_hex()
            set mpr_raw_uuid to uuid.generate()
            if not is_text(mpr_raw_uuid) or length(mpr_raw_uuid) < 24 then
                _mpr_fail("could not allocate a unique buffer handle")
            end
            set mpr_candidate to text.slice(mpr_raw_uuid, 0, 24) + mpr_seq_hex
            if _mpr_handle_is_available(mpr_candidate) then
                set _mpr_next_handle_seq to mpr_seq
                set _mpr_next_handle_hex to mpr_seq_hex
                give back mpr_candidate
            end
            set mpr_attempt to mpr_attempt + 1
        end
        _mpr_fail("could not allocate a unique buffer handle")
        give back ""
    end
    to _mpr_is_uuid_shaped(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is not 36 then
            give back no
        end
        set mpr_u to 0
        while mpr_u < 36
            set mpr_uc to text.lowercase(text.slice(value, mpr_u, 1))
            if mpr_u is 8 or mpr_u is 13 or mpr_u is 18 or mpr_u is 23 then
                if mpr_uc is not "-" then
                    give back no
                end
            else
                if text.index_of(HEX_DIGITS, mpr_uc) is nothing then
                    give back no
                end
            end
            set mpr_u to mpr_u + 1
        end
        give back yes
    end
    to _mpr_xor_byte(left, right)
        set mpr_xl to left
        set mpr_xr to right
        set mpr_xresult to 0
        set mpr_xplace to 1
        set mpr_xstep to 0
        while mpr_xstep < 8
            if (mpr_xl % 2) is not (mpr_xr % 2) then
                set mpr_xresult to mpr_xresult + mpr_xplace
            end
            set mpr_xl to math.floor(mpr_xl / 2)
            set mpr_xr to math.floor(mpr_xr / 2)
            set mpr_xplace to mpr_xplace * 2
            set mpr_xstep to mpr_xstep + 1
        end
        give back mpr_xresult
    end
    to _mpr_owner_hmac_prepare(key)
        // Reachable helper: require the lifecycle capability so external
        // callers cannot drive key-pad preparation directly.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        _mpr_owner_hmac_prepare_internal(key)
        give back nothing
    end
    to _mpr_owner_hmac_prepare_internal(key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        if length(_mpr_owner_hmac_ipad) is 64 then
            give back nothing
        end
        set mpr_key_bytes to hex.decode(_mpr_owner_hmac_key)
        if length(mpr_key_bytes) is not 32 then
            _mpr_fail("owner capability digest is invalid")
        end
        if length(mpr_key_bytes) < 64 then
            set mpr_key_bytes to chain(mpr_key_bytes, bytes.create(64 - length(mpr_key_bytes)))
        end
        set mpr_ipad to []
        set mpr_opad to []
        set mpr_pad_i to 0
        while mpr_pad_i < 64
            set mpr_pad_byte to mpr_key_bytes[mpr_pad_i]
            append("mpr_ipad", _mpr_xor_byte(mpr_pad_byte, 54))
            append("mpr_opad", _mpr_xor_byte(mpr_pad_byte, 92))
            set mpr_pad_i to mpr_pad_i + 1
        end
        set _mpr_owner_hmac_ipad to mpr_ipad
        set _mpr_owner_hmac_opad to mpr_opad
        give back nothing
    end
    to _mpr_owner_hmac_hex(message, key)
        // Real HMAC-SHA256 (RFC 2104) over the module-private CSPRNG secret.
        // Reachable helper: require the lifecycle capability before hashing so
        // direct callers cannot use it as an unauthenticated MAC oracle.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        give back _mpr_owner_hmac_hex_internal(message, key)
    end
    to _mpr_owner_hmac_hex_internal(message, key)
        // Internal MAC path: sealed with the lifecycle capability so direct
        // external calls cannot use it as an unauthenticated MAC oracle.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        // Reject malformed or oversized messages before any digest work so
        // callers cannot force unbounded hashing.
        if not is_text(message) or length(message) > MAX_OWNER_LENGTH + 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        if length(_mpr_owner_hmac_ipad) is not 64 then
            _mpr_owner_hmac_prepare_internal(key)
        end
        set mpr_hmac_msg to bytes.from_text(message)
        set mpr_hmac_inner to chain(_mpr_owner_hmac_ipad, mpr_hmac_msg)
        set mpr_hmac_inner_hex to hash.sha256(mpr_hmac_inner)
        if not is_text(mpr_hmac_inner_hex) or length(mpr_hmac_inner_hex) is not 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        set mpr_hmac_inner_digest to hex.decode(mpr_hmac_inner_hex)
        set mpr_hmac_outer to chain(_mpr_owner_hmac_opad, mpr_hmac_inner_digest)
        set mpr_hmac_outer_hex to hash.sha256(mpr_hmac_outer)
        if not is_text(mpr_hmac_outer_hex) or length(mpr_hmac_outer_hex) is not 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        give back mpr_hmac_outer_hex
    end
    to _mpr_owner_mac_hex(prefix, key)
        // 96-bit truncated HMAC-SHA256 tag over the 32-bit owner sequence.
        // The 24 hex characters fit the UUID-shaped 36-character token while
        // replacing the old homegrown 48-bit MAC. Requires the lifecycle
        // capability so the tag can never be obtained through a public oracle.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        give back _mpr_owner_mac_hex_internal(prefix, key)
    end
    to _mpr_owner_mac_hex_internal(prefix, key)
        // Sealed internal tag derivation; includes the authenticated epoch so
        // rotating the epoch invalidates every previously issued capability.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        if not is_text(prefix) or length(prefix) is 0 or length(prefix) > MAX_OWNER_LENGTH then
            _mpr_fail("owner capability digest is invalid")
        end
        give back text.slice(_mpr_owner_hmac_hex_internal("mpr-owner-v2|" + _mpr_owner_epoch_text + "|" + prefix, key), 0, 24)
    end
    to _mpr_allocation_for(handle)
        set mpr_entry to _mpr_raw_index_entry(handle, _mpr_lifecycle_secret)
        if mpr_entry is nothing then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        if not _mpr_is_whole(mpr_entry.pixels) then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        if mpr_entry.pixels < 0 or mpr_entry.pixels > MAX_PIXELS then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        give back mpr_entry.pixels + 0
    end
    to _mpr_copy_owner_entry(entry)
        if not is_record(entry) then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_copy_touched to 0
        if "touched" is in keys(entry) and is_number(entry.touched) then
            set mpr_copy_touched to entry.touched
        end
        give back {handle: entry.handle, owner: entry.owner, pixels: entry.pixels, buffers: entry.buffers, handles: _mpr_copy_values(entry.handles), touched: mpr_copy_touched}
    end
    to _mpr_raw_owner_entry(owner, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        // Validate the shape and length before any owner hashing so direct
        // helper probes cannot force digest work on oversized text.
        if not is_text(owner) or length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH then
            give back nothing
        end
        if length(_mpr_owner_buckets) is 0 then
            give back nothing
        end
        set mpr_oe_bucket to _mpr_owner_tree_entries(_mpr_owner_buckets, owner)
        for each mpr_oe_entry in mpr_oe_bucket
            if _mpr_handle_equal(mpr_oe_entry.handle, owner) then
                if not _mpr_handle_equal(mpr_oe_entry.owner, owner) then
                    _mpr_fail("owner index is inconsistent")
                end
                if not _mpr_is_whole(mpr_oe_entry.pixels) or mpr_oe_entry.pixels < 0 then
                    _mpr_fail("buffer owner ledger is inconsistent")
                end
                if not _mpr_is_whole(mpr_oe_entry.buffers) or mpr_oe_entry.buffers < 0 then
                    _mpr_fail("buffer owner ledger is inconsistent")
                end
                if not is_list(mpr_oe_entry.handles) or length(mpr_oe_entry.handles) is not mpr_oe_entry.buffers then
                    _mpr_fail("buffer owner ledger is inconsistent")
                end
                give back mpr_oe_entry
            end
        end
        give back nothing
    end
    to _mpr_clear_owner_scope(mpr_owner_value, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        set mpr_owner_rec to _mpr_raw_owner_entry(mpr_owner_value, _mpr_lifecycle_secret)
        if mpr_owner_rec is nothing then
            give back nothing
        end
        if length(mpr_owner_rec.handles) is not mpr_owner_rec.buffers then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_retire_handles to []
        set mpr_released to 0
        // Validate the complete owner-local ledger before mutating anything.
        for each mpr_handle_value in mpr_owner_rec.handles
            set mpr_item_entry to _mpr_raw_index_entry(mpr_handle_value, _mpr_lifecycle_secret)
            if mpr_item_entry is nothing then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            if not _mpr_handle_equal(mpr_item_entry.owner, mpr_owner_value) then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            if not is_record(mpr_item_entry.buffer) then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            if not _mpr_handle_equal(mpr_item_entry.buffer.handle, mpr_handle_value) then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            set mpr_pix to _mpr_allocation_for(mpr_handle_value)
            if mpr_item_entry.pixels is not mpr_pix then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            set mpr_released to mpr_released + mpr_pix
            append("mpr_retire_handles", mpr_handle_value)
        end
        if length(mpr_retire_handles) is not mpr_owner_rec.buffers then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        if mpr_released is not mpr_owner_rec.pixels then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        if _mpr_live_buffers < mpr_owner_rec.buffers then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        set mpr_total_next to _mpr_total_pixels - mpr_released
        if mpr_total_next < 0 then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        // Retire all capability handles while they are still live, then
        // remove only this owner's entries from the handle buckets. Cost is
        // proportional to this owner's buffers, never all live state.
        set mpr_clear_buffers_count to length(mpr_retire_handles)
        set mpr_clear_owner_name to mpr_owner_value
        for each mpr_handle_value in mpr_retire_handles
            _mpr_retire(mpr_handle_value, _mpr_lifecycle_secret, mpr_clear_owner_name)
        end
        for each mpr_handle_value in mpr_retire_handles
            set _mpr_buckets to _mpr_tree_remove(_mpr_buckets, mpr_handle_value)
        end
        set _mpr_owner_buckets to _mpr_owner_tree_remove(_mpr_owner_buckets, mpr_clear_owner_name)
        set _mpr_total_pixels to mpr_total_next
        set _mpr_live_buffers to _mpr_live_buffers - mpr_clear_buffers_count
        set _mpr_live_owner_scopes to _mpr_live_owner_scopes - 1
        if not _mpr_is_uuid_shaped(mpr_clear_owner_name) then
            set _mpr_legacy_owner_scopes to _mpr_legacy_owner_scopes - 1
        end
        give back nothing
    end
    to _mpr_require_owner_epoch_capacity()
        // Pure preflight used by both mutating epoch helpers so callers can
        // never clear live scopes and then discover the epoch is exhausted.
        if not _mpr_is_whole(_mpr_owner_epoch) or _mpr_owner_epoch < 0 or _mpr_owner_epoch >= 4294967295 then
            _mpr_fail("owner capability epoch exhausted")
        end
        give back nothing
    end
    to _mpr_rotate_owner_epoch(key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner revocation capability is invalid")
        end
        _mpr_require_owner_epoch_capacity()
        set mpr_next_epoch to _mpr_owner_epoch + 1
        // Rotate the HMAC key and epoch together. Old capabilities can no
        // longer authenticate, so revocation state need not grow without
        // bound and an unprivileged caller cannot globally pin revocation.
        set mpr_next_key to hash.sha256("media_ppm_raster|v1|domain|owner-capability-hmac-epoch|" + to_text(mpr_next_epoch) + "|" + _mpr_owner_hmac_key)
        if not is_text(mpr_next_key) or length(mpr_next_key) is not 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        set _mpr_owner_hmac_key to mpr_next_key
        set _mpr_owner_hmac_ipad to []
        set _mpr_owner_hmac_opad to []
        set _mpr_owner_epoch to mpr_next_epoch
        set _mpr_owner_epoch_text to to_text(mpr_next_epoch)
        set _mpr_next_owner_seq to 0
        set _mpr_next_owner_hex to "00000000"
        set _mpr_revoked_owners to []
        set _mpr_revoked_owner_count to 0
        give back nothing
    end
    to _mpr_reset_owner_epoch(key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner revocation capability is invalid")
        end
        // Preflight the epoch ceiling before collecting or clearing any live
        // scope. A failing reset must leave every buffer, handle, bucket, and
        // quota exactly as it was before the call.
        _mpr_require_owner_epoch_capacity()
        // Collect live owner scopes before mutating buckets, then clear them
        // so no buffers are orphaned when their capabilities are invalidated.
        set mpr_reset_owners to []
        if length(_mpr_owner_buckets) > 0 then
            set mpr_reset_i to 0
            while mpr_reset_i < 16
                set mpr_reset_j to 0
                while mpr_reset_j < 16
                    set mpr_reset_k to 0
                    while mpr_reset_k < 16
                        set mpr_reset_bucket to _mpr_owner_buckets[mpr_reset_i][mpr_reset_j][mpr_reset_k]
                        for each mpr_reset_entry in mpr_reset_bucket
                            append("mpr_reset_owners", mpr_reset_entry.handle)
                        end
                        set mpr_reset_k to mpr_reset_k + 1
                    end
                    set mpr_reset_j to mpr_reset_j + 1
                end
                set mpr_reset_i to mpr_reset_i + 1
            end
        end
        for each mpr_reset_owner in mpr_reset_owners
            _mpr_clear_owner_scope(mpr_reset_owner, _mpr_lifecycle_secret)
        end
        _mpr_rotate_owner_epoch(key)
        give back nothing
    end
    to _mpr_owner_signature_valid(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is not 36 then
            give back no
        end
        // Require exact lowercase UUID shape: uppercase, mixed-case, or
        // whitespace variants must never authenticate.
        set mpr_cv_i to 0
        while mpr_cv_i < 36
            set mpr_cv_ch to text.slice(value, mpr_cv_i, 1)
            if mpr_cv_i is 8 or mpr_cv_i is 13 or mpr_cv_i is 18 or mpr_cv_i is 23 then
                if mpr_cv_ch is not "-" then
                    give back no
                end
            else
                if text.index_of(HEX_DIGITS, mpr_cv_ch) is nothing then
                    give back no
                end
            end
            set mpr_cv_i to mpr_cv_i + 1
        end
        set mpr_cv_prefix to text.slice(value, 0, 8)
        set mpr_cv_tag to text.slice(value, 9, 4) + text.slice(value, 14, 4) + text.slice(value, 19, 4) + text.slice(value, 24, 12)
        give back _mpr_handle_equal(mpr_cv_tag, _mpr_owner_mac_hex_internal(mpr_cv_prefix, _mpr_lifecycle_secret))
    end
    to _mpr_minted_owner_issued(token)
        if length(_mpr_minted_owner_buckets) is 0 then
            give back no
        end
        set mpr_minted_bucket to _mpr_tree_entries(_mpr_minted_owner_buckets, token)
        for each mpr_minted_entry in mpr_minted_bucket
            if _mpr_handle_equal(mpr_minted_entry.handle, token) then
                give back yes
            end
        end
        give back no
    end
    to _mpr_minted_owner_register(token, key)
        // Legacy compatibility registry kept strictly internal and bounded.
        // Direct callers cannot mutate it without the lifecycle capability,
        // and malformed or duplicate tokens are rejected before any mutation.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability registration capability is invalid")
        end
        if not is_text(token) or length(token) is not 36 or not _mpr_is_uuid_shaped(token) then
            _mpr_fail("owner capability token is invalid")
        end
        if length(_mpr_minted_owner_buckets) is 0 then
            set _mpr_minted_owner_buckets to _mpr_empty_bucket_tree()
        end
        if _mpr_minted_owner_issued(token) then
            _mpr_fail("owner capability token is already registered")
        end
        if _mpr_minted_owner_count >= MAX_MINTED_OWNER_TOKENS then
            _mpr_fail("owner capability namespace exhausted")
        end
        set _mpr_minted_owner_buckets to _mpr_tree_put(_mpr_minted_owner_buckets, token, {handle: token})
        set _mpr_minted_owner_count to _mpr_minted_owner_count + 1
        give back nothing
    end
    to _mpr_owner_coords(owner)
        // Hash the full owner value so sequential capability tokens do not
        // cluster in the same bucket. Owner values are already capped at 256
        // characters, so this digest work is strictly bounded; reject
        // malformed or oversized direct helper probes before hashing.
        if not is_text(owner) or length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH then
            _mpr_fail("owner must be between 1 and " + to_text(MAX_OWNER_LENGTH) + " characters")
        end
        set mpr_oc_digest to hash.sha256(owner)
        set mpr_oc_b0 to 0
        set mpr_oc_b1 to 0
        set mpr_oc_b2 to 0
        set mpr_oc_d0 to text.index_of(HEX_DIGITS, text.slice(mpr_oc_digest, 0, 1))
        set mpr_oc_d1 to text.index_of(HEX_DIGITS, text.slice(mpr_oc_digest, 1, 1))
        set mpr_oc_d2 to text.index_of(HEX_DIGITS, text.slice(mpr_oc_digest, 2, 1))
        if mpr_oc_d0 is not nothing then
            set mpr_oc_b0 to mpr_oc_d0
        end
        if mpr_oc_d1 is not nothing then
            set mpr_oc_b1 to mpr_oc_d1
        end
        if mpr_oc_d2 is not nothing then
            set mpr_oc_b2 to mpr_oc_d2
        end
        give back [mpr_oc_b0, mpr_oc_b1, mpr_oc_b2]
    end
    to _mpr_owner_tree_entries(tree, owner)
        give back _mpr_tree_entries_c(tree, _mpr_owner_coords(owner))
    end
    to _mpr_owner_tree_put(tree, owner, entry)
        set mpr_otp_coords to _mpr_owner_coords(owner)
        set mpr_otp_bucket to _mpr_tree_entries_c(tree, mpr_otp_coords)
        set mpr_otp_kept to []
        for each mpr_otp_item in mpr_otp_bucket
            if not _mpr_handle_equal(mpr_otp_item.handle, owner) then
                append("mpr_otp_kept", mpr_otp_item)
            end
        end
        append("mpr_otp_kept", entry)
        give back _mpr_tree_set_c(tree, mpr_otp_coords, mpr_otp_kept)
    end
    to _mpr_owner_tree_remove(tree, owner)
        set mpr_otr_coords to _mpr_owner_coords(owner)
        set mpr_otr_bucket to _mpr_tree_entries_c(tree, mpr_otr_coords)
        set mpr_otr_kept to []
        set mpr_otr_removed to no
        for each mpr_otr_item in mpr_otr_bucket
            if not _mpr_handle_equal(mpr_otr_item.handle, owner) then
                append("mpr_otr_kept", mpr_otr_item)
            else
                set mpr_otr_removed to yes
            end
        end
        if mpr_otr_removed is no then
            _mpr_fail("owner index is inconsistent")
        end
        give back _mpr_tree_set_c(tree, mpr_otr_coords, mpr_otr_kept)
    end
    to _mpr_rebuild_owner_index(owners)
        if not is_list(owners) then
            _mpr_fail("owner index is inconsistent")
        end
        if length(owners) > MAX_OWNER_SCOPES then
            _mpr_fail("owner index is inconsistent")
        end
        set mpr_roi_tree to _mpr_empty_bucket_tree()
        set mpr_roi_i to 0
        while mpr_roi_i < length(owners)
            set mpr_roi_rec to owners[mpr_roi_i]
            if not is_record(mpr_roi_rec) or not ("owner" is in keys(mpr_roi_rec)) then
                _mpr_fail("owner index is inconsistent")
            end
            if not is_text(mpr_roi_rec.owner) then
                _mpr_fail("owner index is inconsistent")
            end
            set mpr_roi_owner to mpr_roi_rec.owner
            set mpr_roi_tree to _mpr_owner_tree_put(mpr_roi_tree, mpr_roi_owner, mpr_roi_rec)
            set mpr_roi_i to mpr_roi_i + 1
        end
        give back mpr_roi_tree
    end
    to _mpr_owner_seq_of(token)
        // Parse the authenticated 8-hex-digit issuance sequence prefix.
        if not is_text(token) or length(token) < 8 then
            _mpr_fail("owner capability is invalid")
        end
        set mpr_os_seq to 0
        set mpr_os_i to 0
        while mpr_os_i < 8
            set mpr_os_d to text.index_of(HEX_DIGITS, text.slice(token, mpr_os_i, 1))
            if mpr_os_d is nothing then
                _mpr_fail("owner capability is invalid")
            end
            set mpr_os_seq to mpr_os_seq * 16 + mpr_os_d
            set mpr_os_i to mpr_os_i + 1
        end
        give back mpr_os_seq
    end
    to _mpr_revoked_page_find(page_number)
        // Sorted sparse page index. Each page is an exact 4096-bit bitmap
        // covering a contiguous 4096-sequence window, stored as a bounded
        // sorted list of non-zero 32-bit words. Interleaved revocations by one
        // tenant share a page instead of consuming one global interval slot
        // each, and updates touch only the page's sparse word list.
        set mpr_rpf_lo to 0
        set mpr_rpf_hi to length(_mpr_revoked_owners) - 1
        while mpr_rpf_lo <= mpr_rpf_hi
            set mpr_rpf_mid to math.floor((mpr_rpf_lo + mpr_rpf_hi) / 2)
            set mpr_rpf_rec to _mpr_revoked_owners[mpr_rpf_mid]
            if not is_record(mpr_rpf_rec) or not ("page" is in keys(mpr_rpf_rec)) or not ("words" is in keys(mpr_rpf_rec)) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if page_number < mpr_rpf_rec.page then
                set mpr_rpf_hi to mpr_rpf_mid - 1
            else if page_number > mpr_rpf_rec.page then
                set mpr_rpf_lo to mpr_rpf_mid + 1
            else
                give back {found: yes, position: mpr_rpf_mid}
            end
        end
        give back {found: no, position: mpr_rpf_lo}
    end
    to _mpr_revoked_sparse_word_find(words, word_index)
        if not is_list(words) or length(words) > MAX_REVOKED_PAGE_WORDS then
            _mpr_fail("owner revocation index is inconsistent")
        end
        set mpr_rsw_lo to 0
        set mpr_rsw_hi to length(words) - 1
        while mpr_rsw_lo <= mpr_rsw_hi
            set mpr_rsw_mid to math.floor((mpr_rsw_lo + mpr_rsw_hi) / 2)
            set mpr_rsw_rec to words[mpr_rsw_mid]
            if not is_record(mpr_rsw_rec) or not ("word" is in keys(mpr_rsw_rec)) or not ("value" is in keys(mpr_rsw_rec)) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if not _mpr_is_whole(mpr_rsw_rec.word) or mpr_rsw_rec.word < 0 or mpr_rsw_rec.word >= MAX_REVOKED_PAGE_WORDS then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if word_index < mpr_rsw_rec.word then
                set mpr_rsw_hi to mpr_rsw_mid - 1
            else if word_index > mpr_rsw_rec.word then
                set mpr_rsw_lo to mpr_rsw_mid + 1
            else
                give back {found: yes, position: mpr_rsw_mid}
            end
        end
        give back {found: no, position: mpr_rsw_lo}
    end
    to _mpr_revoked_sparse_word_put(words, word_index, value)
        set mpr_rswp_find to _mpr_revoked_sparse_word_find(words, word_index)
        set mpr_rswp_new to {word: word_index, value: value}
        set mpr_rswp_pos to mpr_rswp_find.position
        if mpr_rswp_find.found then
            give back chain(take(words, mpr_rswp_pos), [mpr_rswp_new], skip(words, mpr_rswp_pos + 1))
        end
        if length(words) >= MAX_REVOKED_PAGE_WORDS then
            _mpr_fail("owner revocation index is inconsistent")
        end
        give back chain(take(words, mpr_rswp_pos), [mpr_rswp_new], skip(words, mpr_rswp_pos))
    end
    to _mpr_revoked_bit_value(bit_index)
        set mpr_rbv_value to 1
        set mpr_rbv_i to 0
        while mpr_rbv_i < bit_index
            set mpr_rbv_value to mpr_rbv_value * 2
            set mpr_rbv_i to mpr_rbv_i + 1
        end
        give back mpr_rbv_value
    end
    to _mpr_revoked_word_has_bit(word, bit_index)
        set mpr_rwh_value to _mpr_revoked_bit_value(bit_index)
        give back math.floor(word / mpr_rwh_value) % 2 is 1
    end
    to _mpr_revoked_word_set_bit(word, bit_index)
        if _mpr_revoked_word_has_bit(word, bit_index) then
            give back word
        end
        give back word + _mpr_revoked_bit_value(bit_index)
    end
    to _mpr_revoked_owner_find(seq)
        if not _mpr_is_whole(seq) or seq < 0 then
            give back {found: no, position: 0}
        end
        if length(_mpr_revoked_owners) is 0 then
            give back {found: no, position: 0}
        end
        set mpr_rof_page to math.floor(seq / MAX_REVOKED_PAGE_BITS)
        set mpr_rof_offset to seq % MAX_REVOKED_PAGE_BITS
        set mpr_rof_page_find to _mpr_revoked_page_find(mpr_rof_page)
        if not mpr_rof_page_find.found then
            give back {found: no, position: mpr_rof_page_find.position}
        end
        set mpr_rof_rec to _mpr_revoked_owners[mpr_rof_page_find.position]
        set mpr_rof_word_index to math.floor(mpr_rof_offset / 32)
        set mpr_rof_bit_index to mpr_rof_offset % 32
        set mpr_rof_word_find to _mpr_revoked_sparse_word_find(mpr_rof_rec.words, mpr_rof_word_index)
        if not mpr_rof_word_find.found then
            give back {found: no, position: mpr_rof_page_find.position}
        end
        set mpr_rof_word_rec to mpr_rof_rec.words[mpr_rof_word_find.position]
        if not _mpr_is_whole(mpr_rof_word_rec.value) or mpr_rof_word_rec.value < 0 then
            _mpr_fail("owner revocation index is inconsistent")
        end
        give back {found: _mpr_revoked_word_has_bit(mpr_rof_word_rec.value, mpr_rof_bit_index), position: mpr_rof_page_find.position}
    end
    to _mpr_revoked_owner_issued(token)
        if not is_text(token) or length(token) is not 36 or not _mpr_is_uuid_shaped(token) then
            give back no
        end
        if length(_mpr_revoked_owners) is 0 then
            give back no
        end
        set mpr_rv_seq to _mpr_owner_seq_of(token)
        give back _mpr_revoked_owner_find(mpr_rv_seq).found
    end
    to _mpr_owner_capability_valid(value)
        if not _mpr_owner_signature_valid(value) then
            give back no
        end
        give back not _mpr_revoked_owner_issued(value)
    end
    to _mpr_revoked_owner_plan(token)
        // Pure preflight for revocation: validate capacity and compute the
        // complete replacement page list before any state changes. The exact
        // sparse bitmap never splits adjacent or interleaved revocations into
        // unrelated quota slots, and only genuinely new 4096-sequence pages
        // consume bounded global page capacity.
        set mpr_plan_seq to _mpr_owner_seq_of(token)
        if not _mpr_is_whole(mpr_plan_seq) or mpr_plan_seq < 0 or mpr_plan_seq > 4294967295 then
            _mpr_fail("owner capability is invalid")
        end
        set mpr_plan_page to math.floor(mpr_plan_seq / MAX_REVOKED_PAGE_BITS)
        set mpr_plan_offset to mpr_plan_seq % MAX_REVOKED_PAGE_BITS
        set mpr_plan_word_index to math.floor(mpr_plan_offset / 32)
        set mpr_plan_bit_index to mpr_plan_offset % 32
        set mpr_plan_page_find to _mpr_revoked_page_find(mpr_plan_page)
        if mpr_plan_page_find.found then
            set mpr_plan_rec to _mpr_revoked_owners[mpr_plan_page_find.position]
            set mpr_plan_word_find to _mpr_revoked_sparse_word_find(mpr_plan_rec.words, mpr_plan_word_index)
            set mpr_plan_word_value to 0
            if mpr_plan_word_find.found then
                set mpr_plan_word_value to mpr_plan_rec.words[mpr_plan_word_find.position].value
                if not _mpr_is_whole(mpr_plan_word_value) or mpr_plan_word_value < 0 then
                    _mpr_fail("owner revocation index is inconsistent")
                end
                if _mpr_revoked_word_has_bit(mpr_plan_word_value, mpr_plan_bit_index) then
                    give back {found: yes, overflow: no, next: _mpr_revoked_owners}
                end
            end
            set mpr_plan_new_value to _mpr_revoked_word_set_bit(mpr_plan_word_value, mpr_plan_bit_index)
            set mpr_plan_new_words to _mpr_revoked_sparse_word_put(mpr_plan_rec.words, mpr_plan_word_index, mpr_plan_new_value)
            set mpr_plan_new to {page: mpr_plan_page, words: mpr_plan_new_words}
            set mpr_plan_next to chain(take(_mpr_revoked_owners, mpr_plan_page_find.position), [mpr_plan_new], skip(_mpr_revoked_owners, mpr_plan_page_find.position + 1))
            give back {found: no, overflow: no, next: mpr_plan_next}
        end
        if length(_mpr_revoked_owners) >= MAX_REVOKED_PAGES then
            give back {found: no, overflow: yes, next: _mpr_revoked_owners}
        end
        set mpr_plan_new_value to _mpr_revoked_word_set_bit(0, mpr_plan_bit_index)
        set mpr_plan_new_words to [{word: mpr_plan_word_index, value: mpr_plan_new_value}]
        set mpr_plan_new to {page: mpr_plan_page, words: mpr_plan_new_words}
        set mpr_plan_next to chain(take(_mpr_revoked_owners, mpr_plan_page_find.position), [mpr_plan_new], skip(_mpr_revoked_owners, mpr_plan_page_find.position))
        give back {found: no, overflow: no, next: mpr_plan_next}
    end
    to _mpr_revoked_owner_add(token, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("owner revocation capability is invalid")
        end
        if not is_text(token) or length(token) is not 36 or not _mpr_is_uuid_shaped(token) then
            _mpr_fail("owner capability is invalid")
        end
        set mpr_ra_plan to _mpr_revoked_owner_plan(token)
        if mpr_ra_plan.found then
            give back nothing
        end
        if mpr_ra_plan.overflow then
            _mpr_fail("owner revocation capacity exhausted")
        end
        set _mpr_revoked_owners to mpr_ra_plan.next
        set _mpr_revoked_owner_count to _mpr_revoked_owner_count + 1
        give back nothing
    end
    to _mpr_now_ms()
        // time.now() is the only host clock exposed, so derive a clamped
        // monotonic millisecond baseline from wall samples: backward jumps
        // hold the previous timestamp, and oversized forward jumps are
        // ignored (while rebasing the raw sample) instead of making every
        // tenant appear stale at once.
        set mpr_now_record to time.now()
        set mpr_raw_ms to mpr_now_record.seconds * 1000 + math.floor(mpr_now_record.nanoseconds / 1000000)
        if not _mpr_is_whole(mpr_raw_ms) or mpr_raw_ms < 0 then
            _mpr_fail("clock reading is invalid")
        end
        if _mpr_clock_initialized is no then
            set _mpr_clock_initialized to yes
            set _mpr_clock_last_raw_ms to mpr_raw_ms
            set _mpr_clock_monotonic_ms to mpr_raw_ms
            give back _mpr_clock_monotonic_ms
        end
        set mpr_clock_elapsed to mpr_raw_ms - _mpr_clock_last_raw_ms
        if mpr_clock_elapsed < 0 then
            give back _mpr_clock_monotonic_ms
        end
        if mpr_clock_elapsed > MAX_CLOCK_STEP_MILLISECONDS then
            set _mpr_clock_last_raw_ms to mpr_raw_ms
            give back _mpr_clock_monotonic_ms
        end
        set _mpr_clock_last_raw_ms to mpr_raw_ms
        set _mpr_clock_monotonic_ms to _mpr_clock_monotonic_ms + mpr_clock_elapsed
        give back _mpr_clock_monotonic_ms
    end
    to _mpr_touch_owner(owner)
        // Refresh the idle timestamp of an existing owner scope without
        // creating a scope or changing any quota. Missing timestamps are
        // treated as stale so legacy records remain reclaimable.
        if length(_mpr_owner_buckets) is 0 then
            give back nothing
        end
        set mpr_touch_bucket to _mpr_owner_tree_entries(_mpr_owner_buckets, owner)
        for each mpr_touch_entry in mpr_touch_bucket
            if _mpr_handle_equal(mpr_touch_entry.handle, owner) then
                set mpr_touch_now to _mpr_now_ms()
                set mpr_touch_updated to {handle: mpr_touch_entry.handle, owner: mpr_touch_entry.owner, pixels: mpr_touch_entry.pixels, buffers: mpr_touch_entry.buffers, handles: mpr_touch_entry.handles, touched: mpr_touch_now}
                set _mpr_owner_buckets to _mpr_owner_tree_put(_mpr_owner_buckets, owner, mpr_touch_updated)
                give back nothing
            end
        end
        give back nothing
    end
    to _mpr_owner_name(owner)
        if owner is nothing then
            // Omitted owner selects the implicit module-private "default"
            // scope. Passing the text "default" explicitly is NOT accepted as
            // an unauthenticated label alias.
            give back "default"
        end
        if not is_text(owner) then
            _mpr_fail("owner must be non-empty text")
        end
        if length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH then
            _mpr_fail("owner must be between 1 and " + to_text(MAX_OWNER_LENGTH) + " characters")
        end
        // Every explicit owner scope requires a self-authenticating HMAC-SHA256
        // capability token minted by new_owner(). Arbitrary labels (including
        // "default") are rejected so no unauthenticated caller can address a
        // shared namespace, clear another scope, or squat a global label cap.
        if not _mpr_is_uuid_shaped(owner) then
            _mpr_fail("owner capability is invalid")
        end
        if not _mpr_owner_signature_valid(owner) then
            _mpr_fail("owner capability is invalid")
        end
        if _mpr_revoked_owner_issued(owner) then
            _mpr_fail("owner capability is revoked")
        end
        give back owner
    end
    to _mpr_internal_owner_name(owner)
        // Reachable helper must never accept literal "default", omitted
        // owner, or arbitrary labels as an unauthenticated scope bypass.
        if not is_text(owner) then
            _mpr_fail("owner capability is invalid")
        end
        if length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH or owner is "default" then
            _mpr_fail("owner capability is invalid")
        end
        give back _mpr_owner_name(owner)
    end
    to _mpr_helper_owner_name(owner)
        // Omitted owner still selects the implicit default scope, matching
        // the public API; explicit "default" continues to be rejected.
        if owner is nothing then
            give back "default"
        end
        give back _mpr_internal_owner_name(owner)
    end
    to _mpr_owner_entry(owner)
        // Reachable owner-ledger helper: require an authenticated explicit
        // owner capability before returning a defensive copy. Literal
        // "default", omitted owners, forged tokens, and revoked tokens fail
        // closed instead of disclosing the default or another tenant ledger.
        if not is_text(owner) then
            _mpr_fail("owner capability is invalid")
        end
        if length(owner) is 0 then
            _mpr_fail("owner capability is invalid")
        end
        if length(owner) > MAX_OWNER_LENGTH then
            give back nothing
        end
        set mpr_public_owner_name to _mpr_owner_name(owner)
        set mpr_public_owner to _mpr_raw_owner_entry(mpr_public_owner_name, _mpr_lifecycle_secret)
        if mpr_public_owner is nothing then
            give back nothing
        end
        give back _mpr_copy_owner_entry(mpr_public_owner)
    end
    to _mpr_owner_index_of(owner)
        set mpr_oi_entry to _mpr_owner_entry(owner)
        if mpr_oi_entry is nothing then
            give back 0 - 1
        end
        give back 0
    end
    to _mpr_owner_record(owner)
        set mpr_or_entry to _mpr_owner_entry(owner)
        if mpr_or_entry is nothing then
            _mpr_fail("unknown owner")
        end
        give back mpr_or_entry
    end
    to _mpr_collect_idle_owners(cutoff_ms, excluded_owner)
        set mpr_collect_owners to []
        if length(_mpr_owner_buckets) is 0 then
            give back mpr_collect_owners
        end
        set mpr_collect_i to 0
        while mpr_collect_i < 16
            set mpr_collect_j to 0
            while mpr_collect_j < 16
                set mpr_collect_k to 0
                while mpr_collect_k < 16
                    set mpr_collect_bucket to _mpr_owner_buckets[mpr_collect_i][mpr_collect_j][mpr_collect_k]
                    for each mpr_collect_entry in mpr_collect_bucket
                        set mpr_collect_touched to 0
                        if "touched" is in keys(mpr_collect_entry) and is_number(mpr_collect_entry.touched) then
                            set mpr_collect_touched to mpr_collect_entry.touched
                        end
                        if mpr_collect_touched <= cutoff_ms then
                            set mpr_collect_allowed to yes
                            if excluded_owner is not nothing then
                                if _mpr_handle_equal(mpr_collect_entry.handle, excluded_owner) then
                                    set mpr_collect_allowed to no
                                end
                            end
                            if mpr_collect_allowed is yes then
                                append("mpr_collect_owners", mpr_collect_entry.handle)
                            end
                        end
                    end
                    set mpr_collect_k to mpr_collect_k + 1
                end
                set mpr_collect_j to mpr_collect_j + 1
            end
            set mpr_collect_i to mpr_collect_i + 1
        end
        give back mpr_collect_owners
    end
    to _mpr_reclaim_idle_owners(cutoff_ms, excluded_owner, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not _mpr_is_whole(cutoff_ms) then
            _mpr_fail("idle cutoff is invalid")
        end
        set mpr_reclaim_owners to _mpr_collect_idle_owners(cutoff_ms, excluded_owner)
        for each mpr_reclaim_owner in mpr_reclaim_owners
            _mpr_clear_owner_scope(mpr_reclaim_owner, _mpr_lifecycle_secret)
        end
        give back length(mpr_reclaim_owners)
    end
    to _mpr_reclaim_idle_owner(cutoff_ms, target_owner, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not _mpr_is_whole(cutoff_ms) then
            _mpr_fail("idle cutoff is invalid")
        end
        if not is_text(target_owner) or length(target_owner) is 0 then
            _mpr_fail("owner is invalid")
        end
        set mpr_target_rec to _mpr_raw_owner_entry(target_owner, _mpr_lifecycle_secret)
        if mpr_target_rec is nothing then
            give back 0
        end
        set mpr_target_touched to 0
        if "touched" is in keys(mpr_target_rec) and is_number(mpr_target_rec.touched) then
            set mpr_target_touched to mpr_target_rec.touched
        end
        if mpr_target_touched > cutoff_ms then
            give back 0
        end
        _mpr_clear_owner_scope(target_owner, _mpr_lifecycle_secret)
        give back 1
    end
    to reclaim_idle_buffers(max_idle_milliseconds, owner)
        set mpr_reclaim_idle to _mpr_nonnegative_int(max_idle_milliseconds, "idle timeout milliseconds")
        if mpr_reclaim_idle < MIN_RECLAIM_IDLE_MILLISECONDS then
            _mpr_fail("idle timeout milliseconds must be at least " + to_text(MIN_RECLAIM_IDLE_MILLISECONDS))
        end
        // Reclaim only one tenant scope: omitted owner targets the implicit
        // default scope, while an explicit scope requires a valid capability
        // token. This entry point can never sweep unrelated live tenants.
        set mpr_reclaim_target to "default"
        if owner is not nothing then
            set mpr_reclaim_target to _mpr_owner_name(owner)
        end
        set mpr_reclaim_cutoff to _mpr_now_ms() - mpr_reclaim_idle
        give back _mpr_reclaim_idle_owner(mpr_reclaim_cutoff, mpr_reclaim_target, _mpr_lifecycle_secret)
    end
    to _mpr_next_owner_seq_hex()
        set mpr_pos to 7
        while mpr_pos >= 0
            set mpr_char to text.slice(_mpr_next_owner_hex, mpr_pos, 1)
            set mpr_digit to text.index_of(HEX_DIGITS, mpr_char)
            if mpr_digit is nothing then
                _mpr_fail("owner capability namespace exhausted")
            end
            if mpr_digit < 15 then
                set mpr_prefix to text.slice(_mpr_next_owner_hex, 0, mpr_pos)
                set mpr_suffix_len to 7 - mpr_pos
                set mpr_suffix to text.slice("00000000", 0, mpr_suffix_len)
                give back mpr_prefix + text.slice(HEX_DIGITS, mpr_digit + 1, 1) + mpr_suffix
            end
            set mpr_pos to mpr_pos - 1
        end
        _mpr_fail("owner capability namespace exhausted")
        give back ""
    end
    to new_owner()
        // Self-authenticating HMAC-SHA256 capability: no global minted table
        // is touched, so repeated calls never consume an irreversible global
        // budget. The 32 hex digits encode an 8-digit monotonic sequence plus
        // a 24-digit (96-bit) keyed HMAC tag in UUID-shaped 8-4-4-4-12 form.
        set mpr_attempt to 0
        while mpr_attempt < MAX_HANDLE_ATTEMPTS
            set mpr_seq to _mpr_next_owner_seq + 1
            if not _mpr_is_whole(mpr_seq) or mpr_seq < 1 or mpr_seq > 4294967295 then
                _mpr_fail("owner capability namespace exhausted")
            end
            set mpr_seq_hex to _mpr_next_owner_seq_hex()
            set mpr_owner_tag to _mpr_owner_mac_hex_internal(mpr_seq_hex, _mpr_lifecycle_secret)
            set mpr_owner_token to mpr_seq_hex + "-" + text.slice(mpr_owner_tag, 0, 4) + "-" + text.slice(mpr_owner_tag, 4, 4) + "-" + text.slice(mpr_owner_tag, 8, 4) + "-" + text.slice(mpr_owner_tag, 12, 12)
            // The token is constructed directly from the authenticated tag, so
            // no second full MAC verification is needed on this hot path.
            if not _mpr_handle_equal(mpr_owner_token, "default") then
                set _mpr_next_owner_seq to mpr_seq
                set _mpr_next_owner_hex to mpr_seq_hex
                give back mpr_owner_token
            end
            set mpr_attempt to mpr_attempt + 1
        end
        _mpr_fail("could not allocate a unique owner token")
        give back ""
    end
    to _mpr_merge_segments(segments)
        // Balance the merge tree. Repeatedly chaining a growing accumulator
        // is quadratic once a draw touches thousands of pixels; pairwise
        // merging bounded segments keeps the final flat-list copy linearithmic
        // in the number of touched pixels and bounded by the canvas size.
        if length(segments) is 0 then
            give back []
        end
        if length(segments) is 1 then
            if length(segments[0]) is 0 then
                give back []
            end
            give back segments[0]
        end
        set mpr_pending to segments
        while length(mpr_pending) > 1
            set mpr_merged to []
            set mpr_index to 0
            while mpr_index < length(mpr_pending)
                if mpr_index + 1 < length(mpr_pending) then
                    append("mpr_merged", chain(mpr_pending[mpr_index], mpr_pending[mpr_index + 1]))
                else
                    append("mpr_merged", mpr_pending[mpr_index])
                end
                set mpr_index to mpr_index + 2
            end
            set mpr_pending to mpr_merged
        end
        if length(mpr_pending[0]) is 0 then
            give back []
        end
        give back take(mpr_pending[0], length(mpr_pending[0]))
    end
    to _mpr_copy_canonical_values(values)
        set mpr_canonical_copy to []
        for each mpr_raw_value in values
            append("mpr_canonical_copy", mpr_raw_value + 0)
        end
        give back mpr_canonical_copy
    end
    to _mpr_validate_buffer_handle(buffer)
        if not is_record(buffer) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not ("handle" is in keys(buffer)) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not is_text(buffer.handle) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if length(buffer.handle) is 0 then
            _mpr_fail("buffer must be created with new_buffer")
        end
        give back yes
    end
    to _mpr_find(buffer, owner)
        _mpr_validate_buffer_handle(buffer)
        set mpr_owner to _mpr_owner_name(owner)
        set mpr_entry to _mpr_raw_index_entry(buffer.handle, _mpr_lifecycle_secret)
        if mpr_entry is nothing then
            _mpr_fail("unknown buffer")
        end
        if not _mpr_handle_equal(mpr_entry.owner, mpr_owner) then
            _mpr_fail("unknown buffer")
        end
        if not is_record(mpr_entry.buffer) then
            _mpr_fail("buffer index is inconsistent")
        end
        set mpr_item to mpr_entry.buffer
        if not _mpr_handle_equal(mpr_item.handle, buffer.handle) or not _mpr_handle_equal(mpr_item.owner, mpr_owner) then
            _mpr_fail("buffer index is inconsistent")
        end
        // Never hand out a live registry record: callers (including
        // direct calls to underscore helpers) must only ever receive a
        // defensive deep copy, so in-place mutation cannot corrupt
        // shape, pixels, background, or budget invariants.
        give back _mpr_copy_buffer(mpr_item)
    end
    to _mpr_raw_live_entry(buffer, owner, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        _mpr_validate_buffer_handle(buffer)
        set mpr_le_owner to _mpr_helper_owner_name(owner)
        set mpr_le_entry to _mpr_raw_index_entry(buffer.handle, _mpr_lifecycle_secret)
        if mpr_le_entry is nothing then
            _mpr_fail("unknown buffer")
        end
        if not _mpr_handle_equal(mpr_le_entry.owner, mpr_le_owner) then
            _mpr_fail("unknown buffer")
        end
        if not is_record(mpr_le_entry.buffer) then
            _mpr_fail("buffer index is inconsistent")
        end
        if not _mpr_handle_equal(mpr_le_entry.buffer.handle, buffer.handle) or not _mpr_handle_equal(mpr_le_entry.buffer.owner, mpr_le_owner) then
            _mpr_fail("buffer index is inconsistent")
        end
        give back mpr_le_entry
    end
    to _mpr_raw_live_buffer(buffer, owner, key)
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        give back _mpr_raw_live_entry(buffer, owner, _mpr_lifecycle_secret).buffer
    end
    to _mpr_live_entry(buffer, owner)
        // Reachable helper returns a defensive deep copy of the index entry,
        // never the live registry record.
        set mpr_public_live to _mpr_raw_live_entry(buffer, owner, _mpr_lifecycle_secret)
        give back _mpr_copy_index_entry(mpr_public_live)
    end
    to _mpr_live_buffer(buffer, owner)
        // Reachable helper returns a defensive deep copy of the live buffer.
        set mpr_public_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        give back _mpr_copy_buffer(mpr_public_buffer)
    end
    to _mpr_find_index(buffer, owner)
        // Internal-only lookup used by public/product functions. It returns a
        // numeric slot identifier, never a registry record reference, so no
        // caller can obtain or mutate live state through this helper.
        give back _mpr_raw_live_entry(buffer, owner, _mpr_lifecycle_secret).index
    end
    to _mpr_set_buffer_at(index, record, key)
        // Internal state mutation requires the private lifecycle capability;
        // direct calls to this underscore helper fail closed.
        if not _mpr_handle_equal(key, _mpr_lifecycle_secret) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not _mpr_is_whole(index) or index < 0 then
            _mpr_fail("buffer index is inconsistent")
        end
        if not is_record(record) or not ("handle" is in keys(record)) then
            _mpr_fail("buffer index is inconsistent")
        end
        set mpr_set_entry to _mpr_raw_index_entry(record.handle, _mpr_lifecycle_secret)
        if mpr_set_entry is nothing then
            _mpr_fail("buffer index is inconsistent")
        end
        if mpr_set_entry.index is not index then
            _mpr_fail("buffer index is inconsistent")
        end
        if not _mpr_handle_equal(mpr_set_entry.buffer.handle, record.handle) then
            _mpr_fail("buffer index is inconsistent")
        end
        if not _mpr_handle_equal(mpr_set_entry.owner, record.owner) then
            _mpr_fail("buffer index is inconsistent")
        end
        set mpr_set_updated to {handle: record.handle, index: mpr_set_entry.index, pixels: mpr_set_entry.pixels, owner: mpr_set_entry.owner, buffer: record}
        set _mpr_buckets to _mpr_tree_put(_mpr_buckets, record.handle, mpr_set_updated)
        give back nothing
    end
    to _mpr_buffer_shape_valid(buffer)
        if not is_record(buffer) then
            give back no
        end
        for each required in ["handle", "width", "height", "pixels"]
            if not (required is in keys(buffer)) then
                give back no
            end
        end
        if not is_text(buffer.handle) then
            give back no
        end
        if not _mpr_is_whole(buffer.width) or not _mpr_is_whole(buffer.height) then
            give back no
        end
        if buffer.width <= 0 or buffer.height <= 0 then
            give back no
        end
        if buffer.width > MAX_DIMENSION or buffer.height > MAX_DIMENSION then
            give back no
        end
        if buffer.width * buffer.height > MAX_PIXELS then
            give back no
        end
        if not is_list(buffer.pixels) then
            give back no
        end
        if length(buffer.pixels) is not buffer.width * buffer.height * 3 then
            give back no
        end
        give back yes
    end
    to _mpr_assert_canvas_shape(buffer)
        if not _mpr_buffer_shape_valid(buffer) then
            _mpr_fail("buffer is not a valid canvas")
        end
        give back buffer
    end
    to _mpr_channel_valid(value)
        // Single authoritative channel predicate: finite whole numbers 0..255.
        // Type is checked before any comparison; NaN and infinities fail the
        // ordered range test, and fractional numbers fail the modulo test.
        if not is_number(value) then
            give back no
        end
        if value >= 0 and value <= 255 then
            give back value % 1 is 0
        end
        give back no
    end
    to _mpr_assert_channel(value)
        if not _mpr_channel_valid(value) then
            _mpr_fail("buffer is not a valid canvas")
        end
        give back _mpr_canonical_channel(value)
    end
    to _mpr_assert_canvas(buffer)
        _mpr_assert_canvas_shape(buffer)
        set mpr_remaining to buffer.pixels
        while length(mpr_remaining) > 0
            set mpr_chunk to take(mpr_remaining, 900000)
            for each mpr_value in mpr_chunk
                if not is_number(mpr_value) then
                    _mpr_fail("buffer is not a valid canvas")
                end
                if mpr_value < 0 or mpr_value > 255 or mpr_value % 1 is not 0 then
                    _mpr_fail("buffer is not a valid canvas")
                end
            end
            set mpr_remaining to skip(mpr_remaining, 900000)
        end
        give back buffer
    end
    to _mpr_store_with(buffer, copy_pixels, trusted, owner)
        // Single hardened store primitive for every entry point, including
        // direct calls to this underscore helper. Shape AND every channel are
        // always validated, and pixels are always copied and canonicalised in
        // one pass, so the historical copy/trust flags can never bypass
        // validation or alias caller-owned lists.
        _mpr_assert_canvas_shape(buffer)
        set mpr_stored_pixels to []
        for each mpr_raw_value in buffer.pixels
            if not is_number(mpr_raw_value) then
                _mpr_fail("buffer is not a valid canvas")
            end
            if not (mpr_raw_value >= 0 and mpr_raw_value <= 255) then
                _mpr_fail("buffer is not a valid canvas")
            end
            if mpr_raw_value % 1 is not 0 then
                _mpr_fail("buffer is not a valid canvas")
            end
            append("mpr_stored_pixels", mpr_raw_value + 0)
        end
        set mpr_owner to _mpr_helper_owner_name(owner)
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_item to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        if mpr_item.width is not buffer.width or mpr_item.height is not buffer.height then
            _mpr_fail("buffer dimensions changed unexpectedly")
        end
        if length(mpr_item.pixels) is not length(mpr_stored_pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_stored to {id: mpr_item.id, handle: mpr_item.handle, width: buffer.width, height: buffer.height, pixels: _mpr_compact_values(mpr_stored_pixels), background: _mpr_copy_values(mpr_item.background), owner: mpr_item.owner}
        _mpr_set_buffer_at(mpr_index_buf, mpr_stored, _mpr_lifecycle_secret)
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_store_validated(buffer, owner)
        // Validated mutator entry point: always re-validates and copies.
        give back _mpr_store_with(buffer, yes, yes, owner)
    end
    to _mpr_store_trusted(buffer, owner)
        // Every trust-boundary store path re-validates the complete canvas,
        // including every channel, so a caller that reaches this primitive
        // directly cannot inject out-of-range samples into the registry.
        give back _mpr_store_with(buffer, yes, yes, owner)
    end
    to _mpr_store(buffer, owner)
        give back _mpr_store_trusted(buffer, owner)
    end
    to _mpr_save(buffer, owner)
        if not is_record(buffer) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not ("handle" is in keys(buffer)) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not is_text(buffer.handle) or length(buffer.handle) is 0 then
            _mpr_fail("buffer must be created with new_buffer")
        end
        give back _mpr_store_with(buffer, yes, yes, owner)
    end
    to _mpr_inside(buffer, x, y)
        if x < 0 or y < 0 then
            give back no
        end
        if x >= buffer.width or y >= buffer.height then
            give back no
        end
        give back yes
    end
    to _mpr_repeat_values(values, count)
        if not _mpr_is_whole(count) then
            _mpr_fail("repeat count must be a non-negative whole number")
        end
        if count < 0 then
            _mpr_fail("repeat count must be a non-negative whole number")
        end
        if count > MAX_REPEAT_COUNT then
            _mpr_fail("repeat count must be at most " + to_text(MAX_REPEAT_COUNT))
        end
        // Canonicalise the validated count so a negative-zero input can never
        // leak into loop arithmetic or derived values.
        set mpr_count to count + 0
        set mpr_values_length to length(values)
        if mpr_values_length > 0 then
            if mpr_count > math.floor(MAX_REPEAT_ELEMENTS / mpr_values_length) then
                _mpr_fail("repeated result must contain at most " + to_text(MAX_REPEAT_ELEMENTS) + " values")
            end
        end
        if mpr_count is 0 then
            give back []
        end
        if mpr_count is 1 then
            // Never alias caller-owned input lists, even when the result is a
            // single copy of the input: callers may mutate the returned list.
            give back _mpr_copy_values(values)
        end
        if length(values) is 0 then
            give back []
        end
        // Grow one power-of-two block up to the largest power of two that is
        // still <= count, then append the binary remainder. Every intermediate
        // list is therefore at most the final result length, instead of the
        // previous scheme which could transiently hold about twice the cap.
        set mpr_power to 1
        while mpr_power * 2 <= mpr_count
            set mpr_power to mpr_power * 2
        end
        set mpr_repeated to values
        set mpr_size to 1
        while mpr_size < mpr_power
            set mpr_repeated to chain(mpr_repeated, mpr_repeated)
            set mpr_size to mpr_size * 2
        end
        set mpr_block to values
        set mpr_remaining to mpr_count - mpr_power
        while mpr_remaining > 0
            if mpr_remaining % 2 is 1 then
                set mpr_repeated to chain(mpr_repeated, mpr_block)
            end
            set mpr_remaining to math.floor(mpr_remaining / 2)
            if mpr_remaining > 0 then
                set mpr_block to chain(mpr_block, mpr_block)
            end
        end
        give back _mpr_compact_values(mpr_repeated)
    end
    to _mpr_valid_color_triplet(color)
        if not is_list(color) then
            give back no
        end
        if length(color) is not 3 then
            give back no
        end
        for each mpr_channel_value in color
            if not _mpr_is_whole(mpr_channel_value) then
                give back no
            end
            if mpr_channel_value < 0 or mpr_channel_value > 255 then
                give back no
            end
        end
        give back yes
    end
    to _mpr_canonical_triplet(color)
        give back [_mpr_canonical_channel(color[0]), _mpr_canonical_channel(color[1]), _mpr_canonical_channel(color[2])]
    end
    to _mpr_plot(buffer, x, y, color, resolved_index, owner)
        // resolved_index is accepted only for internal call compatibility and
        // is deliberately ignored: every plot resolves handle+owner through
        // _mpr_find_index so a caller-supplied index can never bypass owner
        // scope isolation or address another owner's registry slot.
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        if not _mpr_valid_color_triplet(color) then
            _mpr_fail("pixel color must be an RGB triplet of channels between 0 and 255")
        end
        set mpr_color_value to _mpr_canonical_triplet(color)
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_x to _mpr_coord(x, "pixel x")
        set mpr_y to _mpr_coord(y, "pixel y")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_base to (mpr_y * mpr_buffer.width + mpr_x) * 3
        set mpr_new_pixels to _mpr_compact_values(chain(take(mpr_buffer.pixels, mpr_base), mpr_color_value, skip(mpr_buffer.pixels, mpr_base + 3)))
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_stored to {id: mpr_buffer.id, handle: mpr_buffer.handle, width: mpr_buffer.width, height: mpr_buffer.height, pixels: mpr_new_pixels, background: _mpr_copy_values(mpr_buffer.background), owner: mpr_buffer.owner}
        _mpr_set_buffer_at(mpr_index_buf, mpr_stored, _mpr_lifecycle_secret)
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_valid_pixel_index(index, pixel_count)
        if not _mpr_is_whole(index) then
            give back no
        end
        if index < 0 or index >= pixel_count then
            give back no
        end
        give back yes
    end
    to _mpr_plot_run(buffer, start_index, count, color, resolved_index, owner)
        // Contiguous span fast path for horizontal lines and one-pixel-wide
        // vertical lines: one repeated segment replaces a per-pixel index
        // list, sort, and million-entry segment merge.
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        if not _mpr_valid_color_triplet(color) then
            _mpr_fail("pixel color must be an RGB triplet of channels between 0 and 255")
        end
        set mpr_color_value to _mpr_canonical_triplet(color)
        _mpr_assert_canvas_shape(mpr_buffer)
        if not _mpr_is_whole(count) or count < 0 then
            _mpr_fail("pixel run length must be a non-negative whole number")
        end
        set mpr_pixel_count to mpr_buffer.width * mpr_buffer.height
        if not _mpr_valid_pixel_index(start_index, mpr_pixel_count) then
            _mpr_fail("pixel index is outside the buffer")
        end
        if count is 0 then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        if start_index + count > mpr_pixel_count then
            _mpr_fail("pixel run extends outside the buffer")
        end
        set mpr_pixels to mpr_buffer.pixels
        set mpr_segment to _mpr_repeat_values(mpr_color_value, count)
        set mpr_new_pixels to []
        if start_index is 0 and count is mpr_pixel_count then
            set mpr_new_pixels to mpr_segment
        else
            set mpr_base to start_index * 3
            set mpr_after to (start_index + count) * 3
            set mpr_new_pixels to _mpr_compact_values(chain(take(mpr_pixels, mpr_base), mpr_segment, skip(mpr_pixels, mpr_after)))
        end
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_stored to {id: mpr_buffer.id, handle: mpr_buffer.handle, width: mpr_buffer.width, height: mpr_buffer.height, pixels: mpr_new_pixels, background: _mpr_copy_values(mpr_buffer.background), owner: mpr_buffer.owner}
        _mpr_set_buffer_at(mpr_index_buf, mpr_stored, _mpr_lifecycle_secret)
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_plot_many(buffer, indexes, color, resolved_index, owner)
        // Ignore resolved_index; always re-resolve handle and owner scope.
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        if not is_list(indexes) then
            _mpr_fail("indexes must be a list of pixel indexes")
        end
        if length(indexes) > MAX_BATCH_ENTRIES then
            _mpr_fail("indexes may contain at most " + to_text(MAX_BATCH_ENTRIES) + " entries")
        end
        if not _mpr_valid_color_triplet(color) then
            _mpr_fail("pixel color must be an RGB triplet of channels between 0 and 255")
        end
        set mpr_color_value to _mpr_canonical_triplet(color)
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_pixel_count to mpr_buffer.width * mpr_buffer.height
        for each mpr_index in indexes
            if not _mpr_valid_pixel_index(mpr_index, mpr_pixel_count) then
                _mpr_fail("pixel index is outside the buffer")
            end
        end
        if length(indexes) is 0 then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        // Most line points arrive already ascending; avoid an O(n log n)
        // sort for them and only sort genuinely unordered input.
        set mpr_sorted to yes
        set mpr_probe to 1
        while mpr_probe < length(indexes)
            if indexes[mpr_probe] < indexes[mpr_probe - 1] then
                set mpr_sorted to no
                break
            end
            set mpr_probe to mpr_probe + 1
        end
        set mpr_targets to indexes
        if mpr_sorted is no then
            set mpr_targets to sort(take(indexes, length(indexes)))
        end
        set mpr_target_count to length(mpr_targets)
        set mpr_pixels to mpr_buffer.pixels
        set mpr_segments to []
        set mpr_cursor to 0
        set mpr_target to 0
        while mpr_target < mpr_target_count
            set mpr_pixel to mpr_targets[mpr_target]
            if mpr_pixel >= mpr_cursor then
                if mpr_pixel > mpr_cursor then
                    append("mpr_segments", take(skip(mpr_pixels, mpr_cursor * 3), (mpr_pixel - mpr_cursor) * 3))
                end
                // Coalesce adjacent (and duplicate) target pixels into one
                // repeated-color segment so a full-canvas line yields one
                // segment instead of a million single-color chain entries.
                set mpr_run_start to mpr_pixel
                set mpr_run_end to mpr_pixel + 1
                set mpr_target to mpr_target + 1
                while mpr_target < mpr_target_count
                    set mpr_next_pixel to mpr_targets[mpr_target]
                    if mpr_next_pixel is mpr_run_end then
                        set mpr_run_end to mpr_run_end + 1
                        set mpr_target to mpr_target + 1
                    else if mpr_next_pixel < mpr_run_end then
                        set mpr_target to mpr_target + 1
                    else
                        break
                    end
                end
                append("mpr_segments", _mpr_repeat_values(mpr_color_value, mpr_run_end - mpr_run_start))
                set mpr_cursor to mpr_run_end
            else
                set mpr_target to mpr_target + 1
            end
        end
        set mpr_after to mpr_cursor * 3
        if mpr_after < length(mpr_pixels) then
            append("mpr_segments", skip(mpr_pixels, mpr_after))
        end
        // Materialise the touched-pixel segments into one flat list with a
        // balanced merge tree, so a maximum-size draw cannot turn into a
        // quadratic number of list copies.
        set mpr_new_pixels to _mpr_merge_segments(mpr_segments)
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_stored to {id: mpr_buffer.id, handle: mpr_buffer.handle, width: mpr_buffer.width, height: mpr_buffer.height, pixels: mpr_new_pixels, background: _mpr_copy_values(mpr_buffer.background), owner: mpr_buffer.owner}
        _mpr_set_buffer_at(mpr_index_buf, mpr_stored, _mpr_lifecycle_secret)
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_plot_colors(buffer, updates, resolved_index, owner)
        // Ignore resolved_index; always re-resolve handle and owner scope.
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        if not is_list(updates) then
            _mpr_fail("updates must be a list of pixel updates")
        end
        if length(updates) > MAX_BATCH_ENTRIES then
            _mpr_fail("updates may contain at most " + to_text(MAX_BATCH_ENTRIES) + " entries")
        end
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_pixel_count to mpr_buffer.width * mpr_buffer.height
        for each mpr_update_entry in updates
            if not is_record(mpr_update_entry) then
                _mpr_fail("pixel update must be a record")
            end
            for each required in ["index", "order", "color"]
                if not (required is in keys(mpr_update_entry)) then
                    _mpr_fail("pixel update needs index, order, and color fields")
                end
            end
            if not _mpr_valid_pixel_index(mpr_update_entry.index, mpr_pixel_count) then
                _mpr_fail("pixel index is outside the buffer")
            end
            if not _mpr_is_whole(mpr_update_entry.order) or mpr_update_entry.order < 0 or mpr_update_entry.order > MAX_SAFE_INTEGER then
                _mpr_fail("pixel update order must be a non-negative whole number")
            end
            if not _mpr_valid_color_triplet(mpr_update_entry.color) then
                _mpr_fail("pixel update color must be an RGB triplet of channels between 0 and 255")
            end
        end
        if length(updates) is 0 then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_ordered to sort(take(updates, length(updates)), "index")
        set mpr_update_count to length(mpr_ordered)
        set mpr_pixels to mpr_buffer.pixels
        set mpr_first to mpr_ordered[0].index
        set mpr_last to mpr_ordered[mpr_update_count - 1].index
        set mpr_out to take(mpr_pixels, mpr_first * 3)
        set mpr_update to 0
        set mpr_pixel to mpr_first
        while mpr_pixel <= mpr_last
            while mpr_update < mpr_update_count
                if mpr_ordered[mpr_update].index < mpr_pixel then
                    set mpr_update to mpr_update + 1
                else
                    break
                end
            end
            set mpr_chosen to nothing
            if mpr_update < mpr_update_count then
                if mpr_ordered[mpr_update].index is mpr_pixel then
                    set mpr_chosen to mpr_ordered[mpr_update]
                    while mpr_update < mpr_update_count
                        if mpr_ordered[mpr_update].index is mpr_pixel then
                            if mpr_ordered[mpr_update].order > mpr_chosen.order then
                                set mpr_chosen to mpr_ordered[mpr_update]
                            end
                            set mpr_update to mpr_update + 1
                        else
                            break
                        end
                    end
                end
            end
            if mpr_chosen is nothing then
                set mpr_base to mpr_pixel * 3
                append("mpr_out", mpr_pixels[mpr_base])
                append("mpr_out", mpr_pixels[mpr_base + 1])
                append("mpr_out", mpr_pixels[mpr_base + 2])
            else
                append("mpr_out", _mpr_canonical_channel(mpr_chosen.color[0]))
                append("mpr_out", _mpr_canonical_channel(mpr_chosen.color[1]))
                append("mpr_out", _mpr_canonical_channel(mpr_chosen.color[2]))
            end
            set mpr_pixel to mpr_pixel + 1
        end
        set mpr_after to (mpr_last + 1) * 3
        if mpr_after < length(mpr_pixels) then
            set mpr_out to chain(mpr_out, skip(mpr_pixels, mpr_after))
        end
        set mpr_new_pixels to _mpr_compact_values(mpr_out)
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_stored to {id: mpr_buffer.id, handle: mpr_buffer.handle, width: mpr_buffer.width, height: mpr_buffer.height, pixels: mpr_new_pixels, background: _mpr_copy_values(mpr_buffer.background), owner: mpr_buffer.owner}
        _mpr_set_buffer_at(mpr_index_buf, mpr_stored, _mpr_lifecycle_secret)
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_pixel_entry(entry)
        if is_list(entry) then
            if length(entry) is 3 then
                give back {x: entry[0], y: entry[1], color: entry[2]}
            end
            _mpr_fail("pixel entry list must be exactly [x, y, color]")
        end
        if is_record(entry) then
            if "x" is in keys(entry) and "y" is in keys(entry) and "color" is in keys(entry) then
                give back {x: entry.x, y: entry.y, color: entry.color}
            end
            _mpr_fail("pixel entry record needs x, y, and color fields")
        end
        _mpr_fail("pixel entry must be [x, y, color] or a record with x, y, and color")
        give back {x: 0, y: 0, color: [0, 0, 0]}
    end
    to new_buffer(width, height, background, owner)
        // Validate every caller input and both owner capability and background
        // before any quota recovery or registry mutation can occur.
        set mpr_width to _mpr_dimension(width, "buffer width")
        set mpr_height to _mpr_dimension(height, "buffer height")
        if mpr_width > math.floor(MAX_PIXELS / mpr_height) then
            _mpr_fail("buffer may contain at most " + to_text(MAX_PIXELS) + " pixels")
        end
        set mpr_owner_name_value to _mpr_owner_name(owner)
        set mpr_pixel_count to mpr_width * mpr_height
        set mpr_fill to [0, 0, 0]
        if background is not nothing then
            set mpr_fill to _mpr_color(background, "background color")
        end
        set mpr_owner_existing to _mpr_raw_owner_entry(mpr_owner_name_value, _mpr_lifecycle_secret)
        set mpr_owner_is_new to no
        if mpr_owner_existing is nothing then
            set mpr_owner_is_new to yes
        end
        // Per-owner limits cannot be relieved by reclaiming other tenants, so
        // reject them before any reclamation preflight or handle reservation.
        if mpr_owner_is_new is no then
            if mpr_owner_existing.buffers >= MAX_BUFFERS then
                _mpr_fail("at most " + to_text(MAX_BUFFERS) + " live buffers are allowed for this owner")
            end
            if mpr_pixel_count > MAX_TOTAL_PIXELS - mpr_owner_existing.pixels then
                _mpr_fail("total live pixels for this owner may not exceed " + to_text(MAX_TOTAL_PIXELS))
            end
        end
        // Under global quota pressure, collect idle candidate scopes excluding
        // the requesting owner and verify they release enough capacity before
        // any state changes or handle reservation.
        set mpr_need_scope to no
        if mpr_owner_is_new is yes and _mpr_live_owner_scopes >= MAX_OWNER_SCOPES then
            set mpr_need_scope to yes
        end
        set mpr_need_buffer to no
        if _mpr_live_buffers >= MAX_GLOBAL_BUFFERS then
            set mpr_need_buffer to yes
        end
        set mpr_need_pixels to 0
        if _mpr_total_pixels > MAX_GLOBAL_PIXELS then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        set mpr_global_remaining to MAX_GLOBAL_PIXELS - _mpr_total_pixels
        if mpr_pixel_count > mpr_global_remaining then
            set mpr_need_pixels to mpr_pixel_count - mpr_global_remaining
        end
        set mpr_reclaim_handles to []
        if mpr_need_scope is yes or mpr_need_buffer is yes or mpr_need_pixels > 0 then
            set mpr_reclaim_cutoff to _mpr_now_ms() - MAX_OWNER_IDLE_MILLISECONDS
            set mpr_reclaim_candidates to _mpr_collect_idle_owners(mpr_reclaim_cutoff, mpr_owner_name_value)
            set mpr_freed_pixels to 0
            set mpr_freed_buffers to 0
            set mpr_freed_scopes to 0
            for each mpr_reclaim_candidate in mpr_reclaim_candidates
                set mpr_candidate_rec to _mpr_raw_owner_entry(mpr_reclaim_candidate, _mpr_lifecycle_secret)
                if mpr_candidate_rec is not nothing then
                    set mpr_freed_pixels to mpr_freed_pixels + mpr_candidate_rec.pixels
                    set mpr_freed_buffers to mpr_freed_buffers + mpr_candidate_rec.buffers
                    set mpr_freed_scopes to mpr_freed_scopes + 1
                    append("mpr_reclaim_handles", mpr_reclaim_candidate)
                end
            end
            set mpr_reclaim_ok to yes
            if mpr_need_scope is yes and mpr_freed_scopes < 1 then
                set mpr_reclaim_ok to no
            end
            if mpr_need_buffer is yes and mpr_freed_buffers < 1 then
                set mpr_reclaim_ok to no
            end
            if mpr_freed_pixels < mpr_need_pixels then
                set mpr_reclaim_ok to no
            end
            if mpr_reclaim_ok is no then
                if mpr_need_scope is yes and mpr_freed_scopes < 1 then
                    _mpr_fail("at most " + to_text(MAX_OWNER_SCOPES) + " owner scopes are allowed")
                else if mpr_need_buffer is yes and mpr_freed_buffers < 1 then
                    _mpr_fail("at most " + to_text(MAX_GLOBAL_BUFFERS) + " live buffers are allowed in total")
                else
                    _mpr_fail("total live pixels across owners may not exceed " + to_text(MAX_GLOBAL_PIXELS))
                end
            end
        end
        // Reserve the opaque handle after every input and capacity preflight
        // passed, then reclaim only the verified idle candidates.
        set mpr_handle to _mpr_new_handle(_mpr_lifecycle_secret)
        for each mpr_reclaim_owner in mpr_reclaim_handles
            _mpr_clear_owner_scope(mpr_reclaim_owner, _mpr_lifecycle_secret)
        end
        if mpr_owner_is_new is yes then
            set mpr_owner_record to {handle: mpr_owner_name_value, owner: mpr_owner_name_value, pixels: 0, buffers: 0, handles: [], touched: _mpr_now_ms()}
        else
            set mpr_owner_record to mpr_owner_existing
        end
        if mpr_owner_record.buffers >= MAX_BUFFERS then
            _mpr_fail("at most " + to_text(MAX_BUFFERS) + " live buffers are allowed for this owner")
        end
        if _mpr_live_buffers >= MAX_GLOBAL_BUFFERS then
            _mpr_fail("at most " + to_text(MAX_GLOBAL_BUFFERS) + " live buffers are allowed in total")
        end
        if mpr_pixel_count > MAX_TOTAL_PIXELS - mpr_owner_record.pixels then
            _mpr_fail("total live pixels for this owner may not exceed " + to_text(MAX_TOTAL_PIXELS))
        end
        if mpr_pixel_count > MAX_GLOBAL_PIXELS - _mpr_total_pixels then
            _mpr_fail("total live pixels across owners may not exceed " + to_text(MAX_GLOBAL_PIXELS))
        end
        set mpr_pixels to _mpr_repeat_values(mpr_fill, mpr_pixel_count)
        set mpr_next_id_value to _mpr_next_id + 1
        if not _mpr_is_whole(mpr_next_id_value) or mpr_next_id_value < 1 then
            _mpr_fail("buffer id counter is invalid")
        end
        // Monotonic ids are only metadata; keep them within safe integer range.
        if mpr_next_id_value > 9007199254740991 then
            _mpr_fail("buffer id counter exhausted")
        end
        set mpr_buffer to {id: _mpr_next_id, handle: mpr_handle, width: mpr_width, height: mpr_height, pixels: mpr_pixels, background: mpr_fill, owner: mpr_owner_name_value}
        set mpr_total_next to _mpr_total_pixels + mpr_pixel_count
        if mpr_total_next < 0 or mpr_total_next > MAX_GLOBAL_PIXELS then
            _mpr_fail("total live pixels across owners may not exceed " + to_text(MAX_GLOBAL_PIXELS))
        end
        set mpr_owner_next_handles to chain(mpr_owner_record.handles, [mpr_handle])
        set mpr_owner_next to {handle: mpr_owner_name_value, owner: mpr_owner_name_value, pixels: mpr_owner_record.pixels + mpr_pixel_count, buffers: mpr_owner_record.buffers + 1, handles: mpr_owner_next_handles, touched: _mpr_now_ms()}
        if mpr_owner_next.pixels < 0 or mpr_owner_next.pixels > MAX_TOTAL_PIXELS then
            _mpr_fail("total live pixels for this owner may not exceed " + to_text(MAX_TOTAL_PIXELS))
        end
        if mpr_owner_next.buffers < 1 or mpr_owner_next.buffers > MAX_BUFFERS then
            _mpr_fail("live buffer count for this owner is inconsistent")
        end
        if length(mpr_owner_next.handles) is not mpr_owner_next.buffers then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        // Prepare all index and ledger updates before committing atomically.
        _mpr_index_ensure(_mpr_lifecycle_secret)
        set mpr_new_index to mpr_buffer.id
        set mpr_new_entry to {handle: mpr_handle, index: mpr_new_index, pixels: mpr_pixel_count, owner: mpr_owner_name_value, buffer: mpr_buffer}
        set mpr_new_buckets to _mpr_tree_put(_mpr_buckets, mpr_handle, mpr_new_entry)
        set mpr_new_owner_buckets to _mpr_owner_buckets
        if length(mpr_new_owner_buckets) is 0 then
            set mpr_new_owner_buckets to _mpr_empty_bucket_tree()
        end
        set mpr_new_owner_buckets to _mpr_owner_tree_put(mpr_new_owner_buckets, mpr_owner_name_value, mpr_owner_next)
        set _mpr_buckets to mpr_new_buckets
        set _mpr_owner_buckets to mpr_new_owner_buckets
        set _mpr_next_id to mpr_next_id_value
        set _mpr_total_pixels to mpr_total_next
        set _mpr_live_buffers to _mpr_live_buffers + 1
        if mpr_owner_is_new is yes then
            set _mpr_live_owner_scopes to _mpr_live_owner_scopes + 1
            if not _mpr_is_uuid_shaped(mpr_owner_name_value) then
                set _mpr_legacy_owner_scopes to _mpr_legacy_owner_scopes + 1
            end
        end
        give back _mpr_copy_buffer(mpr_buffer)
    end
    to set_pixel(buffer, x, y, color, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_touch_owner(mpr_owner_value)
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        set mpr_x to _mpr_coord(x, "pixel x")
        set mpr_y to _mpr_coord(y, "pixel y")
        set mpr_color_value to _mpr_color(color, "pixel color")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            _mpr_fail("pixel coordinate is outside the buffer")
        end
        give back _mpr_plot(mpr_buffer, mpr_x, mpr_y, mpr_color_value, mpr_index_buf, owner)
    end
    to set_pixels(buffer, entries, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_touch_owner(mpr_owner_value)
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        if not is_list(entries) then
            _mpr_fail("pixels must be a list of [x, y, color] entries")
        end
        if length(entries) > MAX_BATCH_ENTRIES then
            _mpr_fail("pixels may contain at most " + to_text(MAX_BATCH_ENTRIES) + " entries")
        end
        set mpr_pixel_count to mpr_buffer.width * mpr_buffer.height
        set mpr_batch_limit to mpr_pixel_count * MAX_BATCH_OVERDRAW
        if mpr_batch_limit < MAX_BATCH_MIN_ENTRIES then
            set mpr_batch_limit to MAX_BATCH_MIN_ENTRIES
        end
        if mpr_batch_limit > MAX_BATCH_ENTRIES then
            set mpr_batch_limit to MAX_BATCH_ENTRIES
        end
        if length(entries) > mpr_batch_limit then
            _mpr_fail("pixels may contain at most " + to_text(mpr_batch_limit) + " entries for this buffer")
        end
        set mpr_updates to []
        for each mpr_entry in entries
            set mpr_parsed to _mpr_pixel_entry(mpr_entry)
            set mpr_x to _mpr_coord(mpr_parsed.x, "pixel x")
            set mpr_y to _mpr_coord(mpr_parsed.y, "pixel y")
            set mpr_color_value to _mpr_color(mpr_parsed.color, "pixel color")
            if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
                _mpr_fail("pixel coordinate is outside the buffer")
            end
            append("mpr_updates", {index: mpr_y * mpr_buffer.width + mpr_x, order: length(mpr_updates), color: mpr_color_value})
        end
        give back _mpr_plot_colors(mpr_buffer, mpr_updates, mpr_index_buf, owner)
    end
    to fill_rect(buffer, x, y, width, height, color, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_touch_owner(mpr_owner_value)
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_x to _mpr_coord(x, "rect x")
        set mpr_y to _mpr_coord(y, "rect y")
        set mpr_width to _mpr_extent(width, "rect width")
        set mpr_height to _mpr_extent(height, "rect height")
        set mpr_color_value to _mpr_color(color, "fill color")
        if mpr_width is 0 or mpr_height is 0 then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_left to mpr_x
        if mpr_left < 0 then
            set mpr_left to 0
        end
        set mpr_top to mpr_y
        if mpr_top < 0 then
            set mpr_top to 0
        end
        set mpr_right to mpr_x + mpr_width
        if mpr_right > mpr_buffer.width then
            set mpr_right to mpr_buffer.width
        end
        set mpr_bottom to mpr_y + mpr_height
        if mpr_bottom > mpr_buffer.height then
            set mpr_bottom to mpr_buffer.height
        end
        if mpr_left >= mpr_right or mpr_top >= mpr_bottom then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_row_length to mpr_buffer.width * 3
        set mpr_prefix to take(mpr_buffer.pixels, mpr_top * mpr_row_length)
        set mpr_suffix to skip(mpr_buffer.pixels, mpr_bottom * mpr_row_length)
        if mpr_left is 0 and mpr_right is mpr_buffer.width then
            set mpr_fill_row to _mpr_repeat_values(mpr_color_value, mpr_buffer.width)
            set mpr_band to _mpr_repeat_values(mpr_fill_row, mpr_bottom - mpr_top)
            set mpr_new_pixels to _mpr_compact_values(chain(mpr_prefix, mpr_band, mpr_suffix))
            if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
                _mpr_fail("buffer pixel count changed unexpectedly")
            end
            set mpr_stored to {id: mpr_buffer.id, handle: mpr_buffer.handle, width: mpr_buffer.width, height: mpr_buffer.height, pixels: mpr_new_pixels, background: _mpr_copy_values(mpr_buffer.background), owner: mpr_buffer.owner}
            _mpr_set_buffer_at(mpr_index_buf, mpr_stored, _mpr_lifecycle_secret)
            give back _mpr_copy_buffer(mpr_stored)
        end
        set mpr_out to mpr_prefix
        set mpr_row to mpr_top
        while mpr_row < mpr_bottom
            set mpr_row_start to mpr_row * mpr_row_length
            set mpr_col to 0
            while mpr_col < mpr_buffer.width
                if mpr_col >= mpr_left and mpr_col < mpr_right then
                    append("mpr_out", mpr_color_value[0])
                    append("mpr_out", mpr_color_value[1])
                    append("mpr_out", mpr_color_value[2])
                else
                    set mpr_base to mpr_row_start + mpr_col * 3
                    append("mpr_out", mpr_buffer.pixels[mpr_base])
                    append("mpr_out", mpr_buffer.pixels[mpr_base + 1])
                    append("mpr_out", mpr_buffer.pixels[mpr_base + 2])
                end
                set mpr_col to mpr_col + 1
            end
            set mpr_row to mpr_row + 1
        end
        set mpr_new_pixels to _mpr_compact_values(chain(mpr_out, mpr_suffix))
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_stored to {id: mpr_buffer.id, handle: mpr_buffer.handle, width: mpr_buffer.width, height: mpr_buffer.height, pixels: mpr_new_pixels, background: _mpr_copy_values(mpr_buffer.background), owner: mpr_buffer.owner}
        _mpr_set_buffer_at(mpr_index_buf, mpr_stored, _mpr_lifecycle_secret)
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_line_point(x0, y0, dx, dy, sx, sy, x_major, step)
        if x_major is yes then
            set mpr_px to x0 + sx * step
            set mpr_py to y0
            if dx > 0 then
                set mpr_py to y0 + sy * math.floor((2 * dy * step + dx - 1) / (2 * dx))
            end
            give back {x: mpr_px, y: mpr_py}
        end
        set mpr_py to y0 + sy * step
        set mpr_px to x0
        if dy > 0 then
            set mpr_px to x0 + sx * math.floor((2 * dx * step + dy - 1) / (2 * dy))
        end
        give back {x: mpr_px, y: mpr_py}
    end
    to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, step, axis)
        set mpr_point to _mpr_line_point(x0, y0, dx, dy, sx, sy, x_major, step)
        if axis is "x" then
            give back mpr_point.x
        end
        give back mpr_point.y
    end
    to _mpr_axis_span(x0, y0, dx, dy, sx, sy, x_major, steps, axis, low, high)
        set mpr_first_coord to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, 0, axis)
        set mpr_last_coord to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, steps, axis)
        set mpr_rising to yes
        if mpr_first_coord > mpr_last_coord then
            set mpr_rising to no
        end
        set mpr_low_target to low
        set mpr_high_target to high
        if mpr_rising is no then
            set mpr_low_target to 0 - high
            set mpr_high_target to 0 - low
        end
        set mpr_lo to 0
        set mpr_hi to steps
        set mpr_first to steps + 1
        while mpr_lo <= mpr_hi
            set mpr_mid to math.floor((mpr_lo + mpr_hi) / 2)
            set mpr_value to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, mpr_mid, axis)
            if mpr_rising is no then
                set mpr_value to 0 - mpr_value
            end
            if mpr_value >= mpr_low_target then
                set mpr_first to mpr_mid
                set mpr_hi to mpr_mid - 1
            else
                set mpr_lo to mpr_mid + 1
            end
        end
        set mpr_lo to 0
        set mpr_hi to steps
        set mpr_last to -1
        while mpr_lo <= mpr_hi
            set mpr_mid to math.floor((mpr_lo + mpr_hi) / 2)
            set mpr_value to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, mpr_mid, axis)
            if mpr_rising is no then
                set mpr_value to 0 - mpr_value
            end
            if mpr_value <= mpr_high_target then
                set mpr_last to mpr_mid
                set mpr_lo to mpr_mid + 1
            else
                set mpr_hi to mpr_mid - 1
            end
        end
        give back {first: mpr_first, last: mpr_last}
    end
    to draw_line(buffer, x0, y0, x1, y1, color, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_touch_owner(mpr_owner_value)
        set mpr_index_buf to _mpr_find_index(buffer, owner)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_start_x to _mpr_coord(x0, "line x0")
        set mpr_start_y to _mpr_coord(y0, "line y0")
        set mpr_end_x to _mpr_coord(x1, "line x1")
        set mpr_end_y to _mpr_coord(y1, "line y1")
        set mpr_color_value to _mpr_color(color, "line color")
        set mpr_dx to math.abs(mpr_end_x - mpr_start_x)
        set mpr_dy to math.abs(mpr_end_y - mpr_start_y)
        set mpr_step_x to 1
        if mpr_start_x > mpr_end_x then
            set mpr_step_x to -1
        end
        set mpr_step_y to 1
        if mpr_start_y > mpr_end_y then
            set mpr_step_y to -1
        end
        set mpr_steps to mpr_dx
        if mpr_dy > mpr_steps then
            set mpr_steps to mpr_dy
        end
        set mpr_x_major to no
        if mpr_dx >= mpr_dy then
            set mpr_x_major to yes
        end
        set mpr_x_span to _mpr_axis_span(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_steps, "x", 0, mpr_buffer.width - 1)
        set mpr_y_span to _mpr_axis_span(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_steps, "y", 0, mpr_buffer.height - 1)
        set mpr_first to mpr_x_span.first
        if mpr_y_span.first > mpr_first then
            set mpr_first to mpr_y_span.first
        end
        set mpr_last to mpr_x_span.last
        if mpr_y_span.last < mpr_last then
            set mpr_last to mpr_y_span.last
        end
        if mpr_first > mpr_last then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        // Axis-aligned lines cover a contiguous row-major span (horizontal on
        // any canvas, vertical on a one-pixel-wide canvas). Rasterize that
        // span directly so maximum 1,000,000-pixel edges stay O(pixels) and
        // never allocate per-pixel point or segment lists.
        if mpr_start_y is mpr_end_y then
            set mpr_h_first to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_first)
            set mpr_h_last to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_last)
            set mpr_h_lo to mpr_h_first.x
            set mpr_h_hi to mpr_h_last.x
            if mpr_h_lo > mpr_h_hi then
                set mpr_h_swap to mpr_h_lo
                set mpr_h_lo to mpr_h_hi
                set mpr_h_hi to mpr_h_swap
            end
            give back _mpr_plot_run(mpr_buffer, mpr_start_y * mpr_buffer.width + mpr_h_lo, mpr_h_hi - mpr_h_lo + 1, mpr_color_value, mpr_index_buf, owner)
        end
        if mpr_buffer.width is 1 and mpr_start_x is mpr_end_x and mpr_start_x is 0 then
            set mpr_v_first to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_first)
            set mpr_v_last to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_last)
            set mpr_v_lo to mpr_v_first.y
            set mpr_v_hi to mpr_v_last.y
            if mpr_v_lo > mpr_v_hi then
                set mpr_v_swap to mpr_v_lo
                set mpr_v_lo to mpr_v_hi
                set mpr_v_hi to mpr_v_swap
            end
            give back _mpr_plot_run(mpr_buffer, mpr_v_lo, mpr_v_hi - mpr_v_lo + 1, mpr_color_value, mpr_index_buf, owner)
        end
        set mpr_points to []
        set mpr_step to mpr_first
        while mpr_step <= mpr_last
            set mpr_point to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_step)
            append("mpr_points", mpr_point.y * mpr_buffer.width + mpr_point.x)
            set mpr_step to mpr_step + 1
        end
        give back _mpr_plot_many(mpr_buffer, mpr_points, mpr_color_value, mpr_index_buf, owner)
    end
    to get_pixel(buffer, x, y, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_touch_owner(mpr_owner_value)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_x to _mpr_coord(x, "pixel x")
        set mpr_y to _mpr_coord(y, "pixel y")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            _mpr_fail("pixel coordinate is outside the buffer")
        end
        set mpr_base to (mpr_y * mpr_buffer.width + mpr_x) * 3
        set mpr_red to _mpr_assert_channel(mpr_buffer.pixels[mpr_base])
        set mpr_green to _mpr_assert_channel(mpr_buffer.pixels[mpr_base + 1])
        set mpr_blue to _mpr_assert_channel(mpr_buffer.pixels[mpr_base + 2])
        give back {r: mpr_red, g: mpr_green, b: mpr_blue}
    end
    to buffer_width(buffer, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_touch_owner(mpr_owner_value)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        _mpr_assert_canvas_shape(mpr_buffer)
        give back mpr_buffer.width
    end
    to buffer_height(buffer, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_touch_owner(mpr_owner_value)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        _mpr_assert_canvas_shape(mpr_buffer)
        give back mpr_buffer.height
    end
    to _mpr_ppm_export(mpr_buffer)
        // Revalidate the full canvas shape and every channel on every export,
        // so even a tampered registry record can never reach the channel text
        // table with a non-whole, negative, or out-of-range sample. Validation
        // runs once per export; the formatting pass below then canonicalises
        // the already-validated samples with +0 and never rechecks channels.
        _mpr_assert_canvas(mpr_buffer)
        // Precompute channel text and its length once per export instead of
        // calling to_text()/length() three times per pixel. This keeps the
        // per-pixel work bounded and makes 1,000,000-pixel exports finish
        // comfortably within the step budget.
        set mpr_texts to []
        set mpr_text_lengths to []
        set mpr_text_value to 0
        while mpr_text_value <= 255
            set mpr_text_value_text to to_text(mpr_text_value)
            append("mpr_texts", mpr_text_value_text)
            append("mpr_text_lengths", length(mpr_text_value_text))
            set mpr_text_value to mpr_text_value + 1
        end
        set mpr_chunks to []
        set mpr_lines to []
        append("mpr_lines", "P3")
        append("mpr_lines", to_text(mpr_buffer.width) + " " + to_text(mpr_buffer.height))
        append("mpr_lines", "255")
        set mpr_y to 0
        while mpr_y < mpr_buffer.height
            set mpr_line to ""
            set mpr_line_length to 0
            set mpr_x to 0
            set mpr_base to mpr_y * mpr_buffer.width * 3
            while mpr_x < mpr_buffer.width
                set mpr_red to mpr_buffer.pixels[mpr_base] + 0
                set mpr_green to mpr_buffer.pixels[mpr_base + 1] + 0
                set mpr_blue to mpr_buffer.pixels[mpr_base + 2] + 0
                set mpr_pixel_text to mpr_texts[mpr_red] + " " + mpr_texts[mpr_green] + " " + mpr_texts[mpr_blue]
                set mpr_pixel_length to mpr_text_lengths[mpr_red] + mpr_text_lengths[mpr_green] + mpr_text_lengths[mpr_blue] + 2
                if mpr_line_length is 0 then
                    set mpr_line to mpr_pixel_text
                    set mpr_line_length to mpr_pixel_length
                else if mpr_line_length + 1 + mpr_pixel_length <= 70 then
                    set mpr_line to mpr_line + " " + mpr_pixel_text
                    set mpr_line_length to mpr_line_length + 1 + mpr_pixel_length
                else
                    append("mpr_lines", mpr_line)
                    // Flush inside the wrap branch, not only at end of row.
                    // A single maximum-width row (1 x 1,000,000) would
                    // otherwise accumulate ~65,000 line entries before the
                    // first flush, defeating the bounded-chunk guarantee.
                    if length(mpr_lines) >= MAX_PPM_LINE_CHUNK then
                        append("mpr_chunks", join(mpr_lines, "\n"))
                        set mpr_lines to []
                    end
                    set mpr_line to mpr_pixel_text
                    set mpr_line_length to mpr_pixel_length
                end
                set mpr_base to mpr_base + 3
                set mpr_x to mpr_x + 1
            end
            if mpr_line_length > 0 then
                append("mpr_lines", mpr_line)
            end
            // Also fold lines into bounded chunks at row boundaries so a very
            // tall canvas (for example 1,000,000 x 1) never holds one list
            // entry per row plus the joined output at the same time.
            if length(mpr_lines) >= MAX_PPM_LINE_CHUNK then
                append("mpr_chunks", join(mpr_lines, "\n"))
                set mpr_lines to []
            end
            set mpr_y to mpr_y + 1
        end
        if length(mpr_lines) > 0 then
            append("mpr_chunks", join(mpr_lines, "\n"))
        end
        give back join(mpr_chunks, "\n") + "\n"
    end
    to to_ppm(buffer, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_touch_owner(mpr_owner_value)
        set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
        give back _mpr_ppm_export(mpr_buffer)
    end
    to _mpr_release_pixels(buffer)
        // Pure validation helper kept for direct callers/tests. delete_buffer()
        // does not use caller-visible dimensions for accounting; it uses the
        // internal allocation ledger instead.
        if not _mpr_buffer_shape_valid(buffer) then
            _mpr_fail("buffer is not a valid canvas")
        end
        give back buffer.width * buffer.height
    end
    to _mpr_rebuild_index(buffers, allocations)
        if not is_list(buffers) or not is_list(allocations) then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        if length(buffers) is not length(allocations) then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        if length(buffers) > MAX_GLOBAL_BUFFERS then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        set mpr_tree to _mpr_empty_bucket_tree()
        set mpr_i to 0
        while mpr_i < length(buffers)
            set mpr_item to buffers[mpr_i]
            set mpr_alloc to allocations[mpr_i]
            if not is_record(mpr_item) or not is_record(mpr_alloc) then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            if not ("handle" is in keys(mpr_item)) or not ("owner" is in keys(mpr_item)) then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            if not ("handle" is in keys(mpr_alloc)) or not ("owner" is in keys(mpr_alloc)) then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            if not _mpr_handle_equal(mpr_item.handle, mpr_alloc.handle) then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            if not _mpr_handle_equal(mpr_item.owner, mpr_alloc.owner) then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            set mpr_tree to _mpr_tree_put(mpr_tree, mpr_item.handle, {handle: mpr_item.handle, index: mpr_i, pixels: mpr_alloc.pixels, owner: mpr_alloc.owner})
            set mpr_i to mpr_i + 1
        end
        give back mpr_tree
    end
    to delete_buffer(buffer, owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        set mpr_entry to _mpr_raw_live_entry(buffer, owner, _mpr_lifecycle_secret)
        set mpr_buffer to mpr_entry.buffer
        // Defensive: registry entries must be valid canvases; fail closed if not.
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_released to _mpr_allocation_for(mpr_buffer.handle)
        if mpr_entry.pixels is not mpr_released then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        set mpr_owner_rec to _mpr_raw_owner_entry(mpr_owner_value, _mpr_lifecycle_secret)
        if mpr_owner_rec is nothing then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        if mpr_owner_rec.buffers < 1 or length(mpr_owner_rec.handles) is not mpr_owner_rec.buffers then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_owner_pixels_next to mpr_owner_rec.pixels - mpr_released
        set mpr_owner_buffers_next to mpr_owner_rec.buffers - 1
        if mpr_owner_pixels_next < 0 or mpr_owner_buffers_next < 0 then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_total_next to _mpr_total_pixels - mpr_released
        if mpr_total_next < 0 then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        if _mpr_live_buffers < 1 then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        set mpr_owner_new_handles to []
        set mpr_owner_handle_found to no
        for each mpr_owned_handle in mpr_owner_rec.handles
            if _mpr_handle_equal(mpr_owned_handle, mpr_buffer.handle) then
                set mpr_owner_handle_found to yes
            else
                append("mpr_owner_new_handles", mpr_owned_handle)
            end
        end
        if mpr_owner_handle_found is no then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        if length(mpr_owner_new_handles) is not mpr_owner_buffers_next then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_new_owner_buckets to _mpr_owner_buckets
        if mpr_owner_buffers_next is 0 then
            if mpr_owner_pixels_next is not 0 then
                _mpr_fail("buffer owner ledger is inconsistent")
            end
            set mpr_new_owner_buckets to _mpr_owner_tree_remove(mpr_new_owner_buckets, mpr_owner_value)
        else
            set mpr_owner_next to {handle: mpr_owner_value, owner: mpr_owner_value, pixels: mpr_owner_pixels_next, buffers: mpr_owner_buffers_next, handles: mpr_owner_new_handles, touched: mpr_owner_rec.touched}
            set mpr_new_owner_buckets to _mpr_owner_tree_put(mpr_new_owner_buckets, mpr_owner_value, mpr_owner_next)
        end
        set mpr_new_buckets to _mpr_tree_remove(_mpr_buckets, mpr_buffer.handle)
        // All checks passed: retire the still-live capability handle first
        // (the retirement target must be live), then commit every ledger
        // update atomically.
        _mpr_retire(mpr_buffer.handle, _mpr_lifecycle_secret, mpr_owner_value)
        set _mpr_buckets to mpr_new_buckets
        set _mpr_owner_buckets to mpr_new_owner_buckets
        set _mpr_total_pixels to mpr_total_next
        set _mpr_live_buffers to _mpr_live_buffers - 1
        if mpr_owner_buffers_next is 0 then
            set _mpr_live_owner_scopes to _mpr_live_owner_scopes - 1
            if not _mpr_is_uuid_shaped(mpr_owner_value) then
                set _mpr_legacy_owner_scopes to _mpr_legacy_owner_scopes - 1
            end
        end
        give back nothing
    end
    to clear_buffers(owner)
        set mpr_owner_value to _mpr_owner_name(owner)
        _mpr_clear_owner_scope(mpr_owner_value, _mpr_lifecycle_secret)
        give back nothing
    end
    to revoke_owner(owner)
        if not is_text(owner) then
            _mpr_fail("owner must be non-empty text")
        end
        if length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH then
            _mpr_fail("owner must be between 1 and " + to_text(MAX_OWNER_LENGTH) + " characters")
        end
        // Revocation preflight verifies the signature only so a repeated
        // revocation of an already-revoked capability remains an idempotent
        // no-op instead of being misclassified as a forged token.
        if not _mpr_is_uuid_shaped(owner) or not _mpr_owner_signature_valid(owner) then
            _mpr_fail("owner capability is invalid")
        end
        // Plan before touching buffers so idempotent revocations are a no-op
        // and a capacity failure is atomic: buffers/capability stay intact.
        set mpr_revoke_plan to _mpr_revoked_owner_plan(owner)
        if mpr_revoke_plan.found then
            give back nothing
        end
        if mpr_revoke_plan.overflow then
            // Revocation capacity is bounded and fail-closed per capability
            // epoch: exhausting new pages must never wipe other tenants or
            // globally invalidate unrelated live owner capabilities. The plan
            // is pure, so this rejection leaves every live scope intact.
            _mpr_fail("owner revocation capacity exhausted")
        end
        _mpr_clear_owner_scope(owner, _mpr_lifecycle_secret)
        set _mpr_revoked_owners to mpr_revoke_plan.next
        set _mpr_revoked_owner_count to _mpr_revoked_owner_count + 1
        give back nothing
    end
    export new_owner, new_buffer, set_pixel, set_pixels, fill_rect, draw_line, to_ppm, get_pixel, buffer_width, buffer_height, delete_buffer, clear_buffers, revoke_owner, reclaim_idle_buffers
end
