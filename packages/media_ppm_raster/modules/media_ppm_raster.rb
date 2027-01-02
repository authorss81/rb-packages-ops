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
    // Revocation pages are exact and never pruned, so a revoked capability
    // can never be resurrected. The distinct page set is globally capped and
    // every insertion is planned before mutation: exhausting the cap fails
    // closed atomically instead of allowing unbounded O(P^2) page growth.
    // Issuing owner tokens never ages out older capabilities.
    constant MAX_OWNER_SEQUENCE_AGE to 65536
    constant MAX_OWNER_SEQUENCE to 281474976710655
    constant MAX_REVOKED_PAGES to 80
    constant MAX_REVOKED_PAGE_NUMBER to 68719476735
    constant MAX_REVOKED_WORD_VALUE to 4294967295
    constant MAX_LINE_SPAN to 33554432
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
    // The host exposes only wall-clock time. Small forward/backward jumps are
    // clamped, but cumulative drift is bounded; exceeding the budget raises
    // an explicit stale-clock error instead of silently freezing idle time.
    constant MAX_CLOCK_STEP_MILLISECONDS to 10000
    constant MAX_CLOCK_DRIFT_MILLISECONDS to 60000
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
    set _mpr_next_owner_hex to "000000000000"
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
    set _mpr_clock_drift_ms to 0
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
    // Non-zero only while a public API call is executing its trusted
    // internal call graph. Direct calls to underscore helpers always run at
    // depth zero and must pass the constant-time lifecycle capability guard.
    set _mpr_trusted_depth to 0
    // Dedicated HMAC key for self-authenticating owner capabilities. It is
    // domain-separated from _mpr_lifecycle_secret.
    set _mpr_owner_hmac_key to hash.sha256("media_ppm_raster|v1|domain|owner-capability-hmac|" + mpr_init_seed)
    set mpr_init_entropy to ""
    set mpr_init_seed to ""
    _mpr_owner_hmac_prepare_internal(_mpr_lifecycle_secret)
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
    to _mpr_line_extent(value, label)
        set mpr_le_value to _mpr_int(value, label)
        if mpr_le_value < 0 or mpr_le_value > MAX_LINE_SPAN then
            _mpr_fail(label + " must be between 0 and " + to_text(MAX_LINE_SPAN))
        end
        give back mpr_le_value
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
        // Bounded token equality: non-text or oversized probes are rejected
        // before any allocation or comparison work. Both operands are limited
        // to MAX_HANDLE_LENGTH characters, and exact string equality is used
        // so comparison cost stays linear in the bounded token length.
        if not is_text(left) or not is_text(right) then
            give back no
        end
        if length(left) > MAX_HANDLE_LENGTH or length(right) > MAX_HANDLE_LENGTH then
            give back no
        end
        give back left is right
    end
    to _mpr_lifecycle_key_valid(key)
        // Lifecycle capability guard. While a public API call is executing
        // its own synchronous internal call graph, every internal caller is
        // module code passing the module-private lifecycle capability, so the
        // redundant guard is skipped. Direct calls to underscore helpers run
        // at trusted depth zero and always perform the full fixed-length
        // constant-time byte comparison; no externally supplied probe is ever
        // admitted without it.
        if _mpr_trusted_depth > 0 then
            give back yes
        end
        if not is_text(key) then
            give back no
        end
        if length(key) > MAX_HANDLE_LENGTH then
            give back no
        end
        give back _mpr_secret_equal(key, _mpr_lifecycle_secret)
    end
    to _mpr_secret_equal(left, right)
        // Fixed-length constant-time comparison for lifecycle capabilities
        // and HMAC tags. Inputs are bounded before byte conversion, then
        // every byte position up to the longer operand is folded into an
        // accumulated difference without early exits on content.
        if not is_text(left) or not is_text(right) then
            give back no
        end
        if length(left) > MAX_HANDLE_LENGTH or length(right) > MAX_HANDLE_LENGTH then
            give back no
        end
        set mpr_se_left to bytes.from_text(left)
        set mpr_se_right to bytes.from_text(right)
        set mpr_se_left_len to length(mpr_se_left)
        set mpr_se_right_len to length(mpr_se_right)
        set mpr_se_i to 0
        set mpr_se_difference to 0
        if mpr_se_left_len is mpr_se_right_len then
            while mpr_se_i < mpr_se_left_len
                set mpr_se_delta to mpr_se_left[mpr_se_i] - mpr_se_right[mpr_se_i]
                set mpr_se_difference to mpr_se_difference + mpr_se_delta * mpr_se_delta
                set mpr_se_i to mpr_se_i + 1
            end
            give back mpr_se_difference is 0
        end
        set mpr_se_length_delta to mpr_se_left_len - mpr_se_right_len
        set mpr_se_difference to mpr_se_length_delta * mpr_se_length_delta
        set mpr_se_longest to mpr_se_left_len
        if mpr_se_right_len > mpr_se_longest then
            set mpr_se_longest to mpr_se_right_len
        end
        while mpr_se_i < mpr_se_longest
            set mpr_se_a to 0
            set mpr_se_b to 0
            if mpr_se_i < mpr_se_left_len then
                set mpr_se_a to mpr_se_left[mpr_se_i]
            end
            if mpr_se_i < mpr_se_right_len then
                set mpr_se_b to mpr_se_right[mpr_se_i]
            end
            set mpr_se_delta to mpr_se_a - mpr_se_b
            set mpr_se_difference to mpr_se_difference + mpr_se_delta * mpr_se_delta
            set mpr_se_i to mpr_se_i + 1
        end
        if mpr_se_difference is 0 then
            give back yes
        end
        give back no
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
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if length(_mpr_buckets) is 0 then
            set _mpr_buckets to _mpr_empty_bucket_tree()
        end
        give back nothing
    end
    to _mpr_retired_ensure(key)
        if not _mpr_lifecycle_key_valid(key) then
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
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not is_text(handle) or length(handle) is 0 then
            give back nothing
        end
        if length(handle) > MAX_HANDLE_LENGTH then
            give back nothing
        end
        if length(_mpr_buckets) is 0 then
            give back nothing
        end
        set mpr_bucket to _mpr_tree_entries(_mpr_buckets, handle)
        for each item in mpr_bucket
            if _mpr_handle_equal(item.handle, handle) then
                give back item
            end
        end
        give back nothing
    end
    to _mpr_index_entry_in(handle, tree, key)
        // Pure state-aware raw index lookup for transactional plans.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not is_text(handle) or length(handle) is 0 or length(handle) > MAX_HANDLE_LENGTH then
            give back nothing
        end
        if not is_list(tree) or length(tree) is 0 then
            give back nothing
        end
        set mpr_iei_bucket to _mpr_tree_entries(tree, handle)
        for each mpr_iei_item in mpr_iei_bucket
            if _mpr_handle_equal(mpr_iei_item.handle, handle) then
                give back mpr_iei_item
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
    to _mpr_retired_record_sealed(handle, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        if not is_text(handle) then
            give back nothing
        end
        if length(handle) is 0 then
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
    to _mpr_retired_lookup(handle)
        // Boolean-only tombstone lookup. Never returns the retired record or
        // its owner bearer capability to a bare handle probe.
        give back _mpr_retired_record_sealed(handle, _mpr_lifecycle_secret) is not nothing
    end
    to _mpr_raw_retired_entry(handle, key)
        // Authenticated raw tombstone reader for lifecycle internals; the
        // returned record exposes the tombstoned owner capability and is only
        // reachable with the module lifecycle secret.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        give back _mpr_retired_record_sealed(handle, key)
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
        give back _mpr_retired_lookup(handle)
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
        if not _mpr_lifecycle_key_valid(key) then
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
        if not _mpr_lifecycle_key_valid(key) then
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
        if not _mpr_lifecycle_key_valid(key) then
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
    to _mpr_retired_owner_index_in(owners, owner)
        set mpr_roii to 0
        while mpr_roii < length(owners)
            if _mpr_handle_equal(owners[mpr_roii].owner, owner) then
                give back mpr_roii
            end
            set mpr_roii to mpr_roii + 1
        end
        give back 0 - 1
    end
    to _mpr_retired_state_purge(state, owner, key)
        // Pure tombstone purge used by transactional retirement planning.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        set mpr_rsp_idx to _mpr_retired_owner_index_in(state.owners, owner)
        if mpr_rsp_idx < 0 then
            give back state
        end
        set mpr_rsp_rec to state.owners[mpr_rsp_idx]
        if mpr_rsp_rec.count is not length(mpr_rsp_rec.handles) then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set mpr_rsp_retired to state.retired
        for each mpr_rsp_handle in mpr_rsp_rec.handles
            if length(mpr_rsp_retired) > 0 then
                set mpr_rsp_retired to _mpr_tree_remove(mpr_rsp_retired, mpr_rsp_handle)
            end
        end
        set mpr_rsp_count to state.count - mpr_rsp_rec.count
        if mpr_rsp_count < 0 then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set mpr_rsp_owners to chain(take(state.owners, mpr_rsp_idx), skip(state.owners, mpr_rsp_idx + 1))
        give back {retired: mpr_rsp_retired, count: mpr_rsp_count, owners: mpr_rsp_owners}
    end
    to _mpr_retire_plan_many(state, entries, key)
        // Validate and compute the complete retirement ledger transition
        // before any module state is mutated. A failure at any entry leaves
        // the live registry and tombstone ledger untouched. Quota purges are
        // applied only to pre-existing tombstone records before this batch is
        // inserted, so a handle retired by the current batch can never lose
        // its tombstone mid-plan and be resurrected later.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        if not is_list(entries) then
            _mpr_fail("buffer retirement target is invalid")
        end
        if not is_record(state) then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        if not ("buckets" is in keys(state)) or not ("retired" is in keys(state)) or not ("count" is in keys(state)) or not ("owners" is in keys(state)) then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        set mpr_rpm_retired to state.retired
        set mpr_rpm_count to state.count
        set mpr_rpm_owners to state.owners
        if not _mpr_is_whole(mpr_rpm_count) or mpr_rpm_count < 0 or mpr_rpm_count > MAX_RETIRED_HANDLES then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        if not is_list(mpr_rpm_owners) or length(mpr_rpm_owners) > MAX_RETIRED_OWNER_SCOPES then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        if length(mpr_rpm_retired) is 0 then
            if mpr_rpm_count is not 0 then
                _mpr_fail("buffer retirement ledger is inconsistent")
            end
            set mpr_rpm_retired to _mpr_empty_bucket_tree()
        end
        // Single-entry fast path (delete_buffer hot loop): there is no
        // mid-batch state to protect, so retain the compact transactional
        // plan while still validating every field before mutation.
        if length(entries) is 1 then
            set mpr_rpm_entry to entries[0]
            if not is_record(mpr_rpm_entry) or not ("handle" is in keys(mpr_rpm_entry)) or not ("owner" is in keys(mpr_rpm_entry)) then
                _mpr_fail("buffer retirement target is invalid")
            end
            set mpr_rpm_handle to mpr_rpm_entry.handle
            set mpr_rpm_owner to mpr_rpm_entry.owner
            if not is_text(mpr_rpm_handle) or length(mpr_rpm_handle) is 0 or length(mpr_rpm_handle) > MAX_HANDLE_LENGTH then
                _mpr_fail("buffer retirement target is invalid")
            end
            if not is_text(mpr_rpm_owner) or length(mpr_rpm_owner) is 0 or length(mpr_rpm_owner) > MAX_OWNER_LENGTH then
                _mpr_fail("owner capability is invalid")
            end
            set mpr_rpm_live to _mpr_index_entry_in(mpr_rpm_handle, state.buckets, _mpr_lifecycle_secret)
            if mpr_rpm_live is nothing then
                _mpr_fail("buffer retirement target is not live")
            end
            if not _mpr_handle_equal(mpr_rpm_live.owner, mpr_rpm_owner) then
                _mpr_fail("buffer retirement target is not live")
            end
            set mpr_rpm_bucket to _mpr_tree_entries(mpr_rpm_retired, mpr_rpm_handle)
            for each mpr_rpm_existing in mpr_rpm_bucket
                if _mpr_handle_equal(mpr_rpm_existing.handle, mpr_rpm_handle) then
                    _mpr_fail("buffer retirement ledger is inconsistent")
                end
            end
            set mpr_rpm_idx to _mpr_retired_owner_index_in(mpr_rpm_owners, mpr_rpm_owner)
            if mpr_rpm_idx < 0 and length(mpr_rpm_owners) >= MAX_RETIRED_OWNER_SCOPES then
                set mpr_rpm_state to _mpr_retired_state_purge({retired: mpr_rpm_retired, count: mpr_rpm_count, owners: mpr_rpm_owners}, mpr_rpm_owners[0].owner, key)
                set mpr_rpm_retired to mpr_rpm_state.retired
                set mpr_rpm_count to mpr_rpm_state.count
                set mpr_rpm_owners to mpr_rpm_state.owners
                set mpr_rpm_idx to _mpr_retired_owner_index_in(mpr_rpm_owners, mpr_rpm_owner)
            end
            if mpr_rpm_idx >= 0 then
                if mpr_rpm_owners[mpr_rpm_idx].count >= MAX_RETIRED_PER_OWNER then
                    set mpr_rpm_state to _mpr_retired_state_purge({retired: mpr_rpm_retired, count: mpr_rpm_count, owners: mpr_rpm_owners}, mpr_rpm_owner, key)
                    set mpr_rpm_retired to mpr_rpm_state.retired
                    set mpr_rpm_count to mpr_rpm_state.count
                    set mpr_rpm_owners to mpr_rpm_state.owners
                    set mpr_rpm_idx to 0 - 1
                end
            end
            if mpr_rpm_count >= MAX_RETIRED_HANDLES then
                if length(mpr_rpm_owners) is 0 then
                    _mpr_fail("buffer retirement ledger is inconsistent")
                end
                set mpr_rpm_state to _mpr_retired_state_purge({retired: mpr_rpm_retired, count: mpr_rpm_count, owners: mpr_rpm_owners}, mpr_rpm_owners[0].owner, key)
                set mpr_rpm_retired to mpr_rpm_state.retired
                set mpr_rpm_count to mpr_rpm_state.count
                set mpr_rpm_owners to mpr_rpm_state.owners
            end
            set mpr_rpm_retired to _mpr_tree_put(mpr_rpm_retired, mpr_rpm_handle, {handle: mpr_rpm_handle, owner: mpr_rpm_owner})
            set mpr_rpm_count to mpr_rpm_count + 1
            set mpr_rpm_idx to _mpr_retired_owner_index_in(mpr_rpm_owners, mpr_rpm_owner)
            if mpr_rpm_idx < 0 then
                append("mpr_rpm_owners", {owner: mpr_rpm_owner, count: 1, handles: [mpr_rpm_handle]})
            else
                set mpr_rpm_old to mpr_rpm_owners[mpr_rpm_idx]
                if not _mpr_is_whole(mpr_rpm_old.count) or mpr_rpm_old.count < 0 or mpr_rpm_old.count is not length(mpr_rpm_old.handles) then
                    _mpr_fail("buffer retirement ledger is inconsistent")
                end
                set mpr_rpm_new to {owner: mpr_rpm_old.owner, count: mpr_rpm_old.count + 1, handles: chain(mpr_rpm_old.handles, [mpr_rpm_handle])}
                set mpr_rpm_owners to chain(take(mpr_rpm_owners, mpr_rpm_idx), [mpr_rpm_new], skip(mpr_rpm_owners, mpr_rpm_idx + 1))
            end
            give back {retired: mpr_rpm_retired, count: mpr_rpm_count, owners: mpr_rpm_owners}
        end
        // Validate every entry and group new retirements by owner before any
        // capacity purge runs. Duplicate targets (including within this
        // batch) fail closed while the plan is still pure.
        set mpr_rpm_prepared to []
        set mpr_rpm_touched to []
        set mpr_rpm_seen to mpr_rpm_retired
        for each mpr_rpm_entry in entries
            if not is_record(mpr_rpm_entry) or not ("handle" is in keys(mpr_rpm_entry)) or not ("owner" is in keys(mpr_rpm_entry)) then
                _mpr_fail("buffer retirement target is invalid")
            end
            set mpr_rpm_handle to mpr_rpm_entry.handle
            set mpr_rpm_owner to mpr_rpm_entry.owner
            if not is_text(mpr_rpm_handle) or length(mpr_rpm_handle) is 0 or length(mpr_rpm_handle) > MAX_HANDLE_LENGTH then
                _mpr_fail("buffer retirement target is invalid")
            end
            if not is_text(mpr_rpm_owner) or length(mpr_rpm_owner) is 0 or length(mpr_rpm_owner) > MAX_OWNER_LENGTH then
                _mpr_fail("owner capability is invalid")
            end
            set mpr_rpm_live to _mpr_index_entry_in(mpr_rpm_handle, state.buckets, _mpr_lifecycle_secret)
            if mpr_rpm_live is nothing then
                _mpr_fail("buffer retirement target is not live")
            end
            if not _mpr_handle_equal(mpr_rpm_live.owner, mpr_rpm_owner) then
                _mpr_fail("buffer retirement target is not live")
            end
            set mpr_rpm_bucket to _mpr_tree_entries(mpr_rpm_seen, mpr_rpm_handle)
            for each mpr_rpm_existing in mpr_rpm_bucket
                if _mpr_handle_equal(mpr_rpm_existing.handle, mpr_rpm_handle) then
                    _mpr_fail("buffer retirement ledger is inconsistent")
                end
            end
            set mpr_rpm_seen to _mpr_tree_put(mpr_rpm_seen, mpr_rpm_handle, {handle: mpr_rpm_handle, owner: mpr_rpm_owner})
            append("mpr_rpm_prepared", {handle: mpr_rpm_handle, owner: mpr_rpm_owner})
            set mpr_rpm_tidx to _mpr_retired_owner_index_in(mpr_rpm_touched, mpr_rpm_owner)
            if mpr_rpm_tidx < 0 then
                append("mpr_rpm_touched", {owner: mpr_rpm_owner, count: 1, handles: []})
            else
                set mpr_rpm_told to mpr_rpm_touched[mpr_rpm_tidx]
                set mpr_rpm_tnew to {owner: mpr_rpm_told.owner, count: mpr_rpm_told.count + 1, handles: []}
                set mpr_rpm_touched to chain(take(mpr_rpm_touched, mpr_rpm_tidx), [mpr_rpm_tnew], skip(mpr_rpm_touched, mpr_rpm_tidx + 1))
            end
        end
        if length(mpr_rpm_touched) > MAX_RETIRED_OWNER_SCOPES then
            _mpr_fail("buffer retirement ledger is inconsistent")
        end
        for each mpr_rpm_trec in mpr_rpm_touched
            if not _mpr_is_whole(mpr_rpm_trec.count) or mpr_rpm_trec.count < 1 or mpr_rpm_trec.count > MAX_RETIRED_PER_OWNER then
                _mpr_fail("buffer retirement ledger is inconsistent")
            end
        end
        // Reserve one owner-scope ledger slot per touched owner, evicting
        // only pre-existing owner records when the global scope cap is full.
        for each mpr_rpm_trec in mpr_rpm_touched
            if _mpr_retired_owner_index_in(mpr_rpm_owners, mpr_rpm_trec.owner) < 0 then
                if length(mpr_rpm_owners) >= MAX_RETIRED_OWNER_SCOPES then
                    if length(mpr_rpm_owners) is 0 then
                        _mpr_fail("buffer retirement ledger is inconsistent")
                    end
                    set mpr_rpm_state to _mpr_retired_state_purge({retired: mpr_rpm_retired, count: mpr_rpm_count, owners: mpr_rpm_owners}, mpr_rpm_owners[0].owner, key)
                    set mpr_rpm_retired to mpr_rpm_state.retired
                    set mpr_rpm_count to mpr_rpm_state.count
                    set mpr_rpm_owners to mpr_rpm_state.owners
                end
                append("mpr_rpm_owners", {owner: mpr_rpm_trec.owner, count: 0, handles: []})
            end
        end
        // Per-owner quota: purge only the owner's pre-existing tombstones when
        // the incoming batch would overflow its cap, then the whole batch fits.
        for each mpr_rpm_trec in mpr_rpm_touched
            set mpr_rpm_idx to _mpr_retired_owner_index_in(mpr_rpm_owners, mpr_rpm_trec.owner)
            if mpr_rpm_idx < 0 then
                _mpr_fail("buffer retirement ledger is inconsistent")
            end
            if not _mpr_is_whole(mpr_rpm_owners[mpr_rpm_idx].count) or mpr_rpm_owners[mpr_rpm_idx].count < 0 then
                _mpr_fail("buffer retirement ledger is inconsistent")
            end
            if mpr_rpm_owners[mpr_rpm_idx].count + mpr_rpm_trec.count > MAX_RETIRED_PER_OWNER then
                set mpr_rpm_state to _mpr_retired_state_purge({retired: mpr_rpm_retired, count: mpr_rpm_count, owners: mpr_rpm_owners}, mpr_rpm_trec.owner, key)
                set mpr_rpm_retired to mpr_rpm_state.retired
                set mpr_rpm_count to mpr_rpm_state.count
                set mpr_rpm_owners to mpr_rpm_state.owners
            end
        end
        // Global quota: purge pre-existing owner records until the new batch
        // fits within MAX_RETIRED_HANDLES. The batch itself is never purged.
        while mpr_rpm_count + length(mpr_rpm_prepared) > MAX_RETIRED_HANDLES
            if length(mpr_rpm_owners) is 0 then
                _mpr_fail("buffer retirement ledger is inconsistent")
            end
            set mpr_rpm_state to _mpr_retired_state_purge({retired: mpr_rpm_retired, count: mpr_rpm_count, owners: mpr_rpm_owners}, mpr_rpm_owners[0].owner, key)
            set mpr_rpm_retired to mpr_rpm_state.retired
            set mpr_rpm_count to mpr_rpm_state.count
            set mpr_rpm_owners to mpr_rpm_state.owners
        end
        // All capacity preconditions hold: insert the complete batch and
        // update its per-owner ledgers without further purges.
        for each mpr_rpm_item in mpr_rpm_prepared
            set mpr_rpm_handle to mpr_rpm_item.handle
            set mpr_rpm_owner to mpr_rpm_item.owner
            set mpr_rpm_retired to _mpr_tree_put(mpr_rpm_retired, mpr_rpm_handle, {handle: mpr_rpm_handle, owner: mpr_rpm_owner})
            set mpr_rpm_count to mpr_rpm_count + 1
            set mpr_rpm_idx to _mpr_retired_owner_index_in(mpr_rpm_owners, mpr_rpm_owner)
            if mpr_rpm_idx < 0 then
                append("mpr_rpm_owners", {owner: mpr_rpm_owner, count: 1, handles: [mpr_rpm_handle]})
            else
                set mpr_rpm_old to mpr_rpm_owners[mpr_rpm_idx]
                if not _mpr_is_whole(mpr_rpm_old.count) or mpr_rpm_old.count < 0 or mpr_rpm_old.count is not length(mpr_rpm_old.handles) then
                    _mpr_fail("buffer retirement ledger is inconsistent")
                end
                set mpr_rpm_new to {owner: mpr_rpm_old.owner, count: mpr_rpm_old.count + 1, handles: chain(mpr_rpm_old.handles, [mpr_rpm_handle])}
                set mpr_rpm_owners to chain(take(mpr_rpm_owners, mpr_rpm_idx), [mpr_rpm_new], skip(mpr_rpm_owners, mpr_rpm_idx + 1))
            end
        end
        give back {retired: mpr_rpm_retired, count: mpr_rpm_count, owners: mpr_rpm_owners}
    end
    to _mpr_retire(handle, key, owner)
        // Tombstone mutation is a lifecycle-only capability. A direct call to
        // this underscore helper without the private capability, or targeting
        // a non-live handle/other owner, must fail closed. The complete
        // retirement plan is validated before the ledger is committed.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer retirement capability is invalid")
        end
        if not is_text(handle) or length(handle) is 0 then
            _mpr_fail("buffer retirement target is invalid")
        end
        if length(handle) > MAX_HANDLE_LENGTH then
            _mpr_fail("buffer retirement target is invalid")
        end
        if owner is nothing or owner is "default" then
            set mpr_owner_value to "default"
        else
            if not is_text(owner) then
                _mpr_fail("owner capability is invalid")
            end
            if length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH then
                _mpr_fail("owner capability is invalid")
            end
            if not _mpr_is_uuid_shaped(owner) then
                _mpr_fail("owner capability is invalid")
            end
            set mpr_owner_value to owner
        end
        set mpr_retire_state to _mpr_retire_plan_many({buckets: _mpr_buckets, retired: _mpr_retired, count: _mpr_retired_count, owners: _mpr_retired_owners}, [{handle: handle, owner: mpr_owner_value}], _mpr_lifecycle_secret)
        set _mpr_retired to mpr_retire_state.retired
        set _mpr_retired_count to mpr_retire_state.count
        set _mpr_retired_owners to mpr_retire_state.owners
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
    to _mpr_plan_new_handle(key)
        if not _mpr_lifecycle_key_valid(key) then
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
                give back {handle: mpr_candidate, next_handle_seq: mpr_seq, next_handle_hex: mpr_seq_hex}
            end
            set mpr_attempt to mpr_attempt + 1
        end
        _mpr_fail("could not allocate a unique buffer handle")
        give back {handle: "", next_handle_seq: 0, next_handle_hex: "000000000000"}
    end
    to _mpr_new_handle(key)
        set mpr_new_handle_plan to _mpr_plan_new_handle(key)
        set _mpr_next_handle_seq to mpr_new_handle_plan.next_handle_seq
        set _mpr_next_handle_hex to mpr_new_handle_plan.next_handle_hex
        give back mpr_new_handle_plan.handle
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
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        _mpr_owner_hmac_prepare_internal(key)
        give back nothing
    end
    to _mpr_owner_hmac_prepare_internal(key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        if length(_mpr_owner_hmac_ipad) is 64 then
            give back nothing
        end
        set mpr_hp_pads to _mpr_hmac_pads_for_hex(_mpr_owner_hmac_key)
        set _mpr_owner_hmac_ipad to mpr_hp_pads.ipad
        set _mpr_owner_hmac_opad to mpr_hp_pads.opad
        give back nothing
    end
    to _mpr_hmac_pads_for_hex(key_hex)
        // Pure HMAC-SHA256 key-pad derivation for a 32-byte (64-hex) key.
        // RFC 2104 pads the key to the 64-byte SHA-256 block unconditionally;
        // the earlier always-true <64 conditional is intentionally gone.
        if not is_text(key_hex) or length(key_hex) is not 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        set mpr_hp_key_bytes to hex.decode(key_hex)
        if length(mpr_hp_key_bytes) is not 32 then
            _mpr_fail("owner capability digest is invalid")
        end
        set mpr_hp_key_bytes to chain(mpr_hp_key_bytes, bytes.create(32))
        set mpr_hp_ipad to []
        set mpr_hp_opad to []
        set mpr_hp_i to 0
        while mpr_hp_i < 64
            set mpr_hp_byte to mpr_hp_key_bytes[mpr_hp_i]
            append("mpr_hp_ipad", _mpr_xor_byte(mpr_hp_byte, 54))
            append("mpr_hp_opad", _mpr_xor_byte(mpr_hp_byte, 92))
            set mpr_hp_i to mpr_hp_i + 1
        end
        give back {ipad: mpr_hp_ipad, opad: mpr_hp_opad}
    end
    to _mpr_mint_owner_token(epoch_text, seq_hex, ipad, opad)
        // Pure token derivation used both by new_owner and by atomic epoch
        // recovery pre-planning. Validates every input before any work so a
        // recovery commit can never fail after wiping live state.
        if not is_text(epoch_text) or length(epoch_text) is 0 or length(epoch_text) > 32 then
            _mpr_fail("owner capability digest is invalid")
        end
        if not is_text(seq_hex) or length(seq_hex) is not 12 then
            _mpr_fail("owner capability digest is invalid")
        end
        if not is_list(ipad) or not is_list(opad) or length(ipad) is not 64 or length(opad) is not 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        set mpr_mt_message to "mpr-owner-v3|" + epoch_text + "|" + seq_hex
        set mpr_mt_inner to chain(ipad, bytes.from_text(mpr_mt_message))
        set mpr_mt_inner_hex to hash.sha256(mpr_mt_inner)
        if not is_text(mpr_mt_inner_hex) or length(mpr_mt_inner_hex) is not 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        set mpr_mt_outer to chain(opad, hex.decode(mpr_mt_inner_hex))
        set mpr_mt_outer_hex to hash.sha256(mpr_mt_outer)
        if not is_text(mpr_mt_outer_hex) or length(mpr_mt_outer_hex) is not 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        set mpr_mt_tag to text.slice(mpr_mt_outer_hex, 0, 20)
        set mpr_mt_seq_low to text.slice(seq_hex, 4, 8)
        set mpr_mt_seq_high to text.slice(seq_hex, 0, 4)
        set mpr_mt_token to mpr_mt_seq_low + "-" + text.slice(mpr_mt_tag, 0, 4) + "-" + text.slice(mpr_mt_tag, 4, 4) + "-" + text.slice(mpr_mt_tag, 8, 4) + "-" + text.slice(mpr_mt_tag, 12, 8) + mpr_mt_seq_high
        if mpr_mt_token is "default" then
            _mpr_fail("owner capability digest is invalid")
        end
        give back mpr_mt_token
    end
    to _mpr_owner_hmac_hex(message, key)
        // Real HMAC-SHA256 (RFC 2104) over the module-private CSPRNG secret.
        // Reachable helper: require the lifecycle capability before hashing so
        // direct callers cannot use it as an unauthenticated MAC oracle.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        give back _mpr_owner_hmac_hex_internal(message, key)
    end
    to _mpr_owner_hmac_hex_internal(message, key)
        // Internal MAC path: sealed with the lifecycle capability so direct
        // external calls cannot use it as an unauthenticated MAC oracle.
        if not _mpr_lifecycle_key_valid(key) then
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
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        give back _mpr_owner_mac_hex_internal(prefix, key)
    end
    to _mpr_owner_mac_hex_internal(prefix, key)
        // Sealed internal tag derivation; includes the authenticated epoch so
        // rotating the epoch invalidates every previously issued capability.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        if not is_text(prefix) or length(prefix) is 0 or length(prefix) > MAX_OWNER_LENGTH then
            _mpr_fail("owner capability digest is invalid")
        end
        give back text.slice(_mpr_owner_hmac_hex_internal("mpr-owner-v2|" + _mpr_owner_epoch_text + "|" + prefix, key), 0, 24)
    end
    to _mpr_owner_mac_hex_extended_internal(full_prefix, key)
        // 80-bit tag over the 48-bit owner sequence split across the UUID
        // prefix and trailing tag group. Requires the lifecycle capability.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner capability digest capability is invalid")
        end
        if not is_text(full_prefix) or length(full_prefix) is not 12 then
            _mpr_fail("owner capability digest is invalid")
        end
        give back text.slice(_mpr_owner_hmac_hex_internal("mpr-owner-v3|" + _mpr_owner_epoch_text + "|" + full_prefix, key), 0, 20)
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
    to _mpr_owner_touched(entry)
        if not is_record(entry) then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        if not ("touched" is in keys(entry)) then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_ot_value to entry.touched
        if not _mpr_is_whole(mpr_ot_value) then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        if mpr_ot_value < 0 or mpr_ot_value > MAX_SAFE_INTEGER then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        give back mpr_ot_value + 0
    end
    to _mpr_copy_owner_entry(entry)
        if not is_record(entry) then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_copy_touched to _mpr_owner_touched(entry)
        give back {handle: entry.handle, owner: entry.owner, pixels: entry.pixels, buffers: entry.buffers, handles: _mpr_copy_values(entry.handles), touched: mpr_copy_touched}
    end
    to _mpr_raw_owner_entry(owner, key)
        if not _mpr_lifecycle_key_valid(key) then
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
                _mpr_owner_touched(mpr_oe_entry)
                give back mpr_oe_entry
            end
        end
        give back nothing
    end
    to _mpr_raw_owner_entry_in(owner, tree, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not is_text(owner) or length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH then
            give back nothing
        end
        if not is_list(tree) or length(tree) is 0 then
            give back nothing
        end
        set mpr_oei_bucket to _mpr_owner_tree_entries(tree, owner)
        for each mpr_oei_entry in mpr_oei_bucket
            if _mpr_handle_equal(mpr_oei_entry.handle, owner) then
                if not _mpr_handle_equal(mpr_oei_entry.owner, owner) then
                    _mpr_fail("owner index is inconsistent")
                end
                if not _mpr_is_whole(mpr_oei_entry.pixels) or mpr_oei_entry.pixels < 0 then
                    _mpr_fail("buffer owner ledger is inconsistent")
                end
                if not _mpr_is_whole(mpr_oei_entry.buffers) or mpr_oei_entry.buffers < 0 then
                    _mpr_fail("buffer owner ledger is inconsistent")
                end
                if not is_list(mpr_oei_entry.handles) or length(mpr_oei_entry.handles) is not mpr_oei_entry.buffers then
                    _mpr_fail("buffer owner ledger is inconsistent")
                end
                _mpr_owner_touched(mpr_oei_entry)
                give back mpr_oei_entry
            end
        end
        give back nothing
    end
    to _mpr_clear_owner_scope_state(mpr_owner_value, key, state)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        set mpr_owner_rec to _mpr_raw_owner_entry_in(mpr_owner_value, state.owner_buckets, _mpr_lifecycle_secret)
        if mpr_owner_rec is nothing then
            give back state
        end
        // Validate the owner-local ledger timestamp strictly: a missing or
        // malformed touched field fails closed instead of looking infinitely
        // idle at every reclamation cutoff.
        _mpr_owner_touched(mpr_owner_rec)
        if length(mpr_owner_rec.handles) is not mpr_owner_rec.buffers then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_retire_handles to []
        set mpr_released to 0
        // Validate the complete owner-local ledger before mutating anything.
        for each mpr_handle_value in mpr_owner_rec.handles
            set mpr_item_entry to _mpr_index_entry_in(mpr_handle_value, state.buckets, _mpr_lifecycle_secret)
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
            if not _mpr_is_whole(mpr_item_entry.pixels) or mpr_item_entry.pixels < 0 or mpr_item_entry.pixels > MAX_PIXELS then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            set mpr_pix to mpr_item_entry.pixels + 0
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
        if state.live_buffers < mpr_owner_rec.buffers then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        set mpr_total_next to state.total_pixels - mpr_released
        if mpr_total_next < 0 then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        set mpr_retire_entries to []
        for each mpr_handle_value in mpr_retire_handles
            append("mpr_retire_entries", {handle: mpr_handle_value, owner: mpr_owner_value})
        end
        // Plan every retirement and index removal before committing state.
        set mpr_retire_next to _mpr_retire_plan_many({buckets: state.buckets, retired: state.retired, count: state.retired_count, owners: state.retired_owners}, mpr_retire_entries, _mpr_lifecycle_secret)
        set mpr_new_buckets to state.buckets
        for each mpr_handle_value in mpr_retire_handles
            if length(mpr_new_buckets) > 0 then
                set mpr_new_buckets to _mpr_tree_remove(mpr_new_buckets, mpr_handle_value)
            else
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
        end
        set mpr_new_owner_buckets to state.owner_buckets
        if length(mpr_new_owner_buckets) > 0 then
            set mpr_new_owner_buckets to _mpr_owner_tree_remove(mpr_new_owner_buckets, mpr_owner_value)
        else
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_next_scopes to state.live_owner_scopes - 1
        if mpr_next_scopes < 0 then
            _mpr_fail("buffer owner ledger is inconsistent")
        end
        set mpr_next_legacy to state.legacy_owner_scopes
        if not _mpr_is_uuid_shaped(mpr_owner_value) then
            set mpr_next_legacy to state.legacy_owner_scopes - 1
            if mpr_next_legacy < 0 then
                _mpr_fail("buffer owner ledger is inconsistent")
            end
        end
        give back {buckets: mpr_new_buckets, owner_buckets: mpr_new_owner_buckets, total_pixels: mpr_total_next, live_buffers: state.live_buffers - length(mpr_retire_handles), live_owner_scopes: mpr_next_scopes, legacy_owner_scopes: mpr_next_legacy, retired: mpr_retire_next.retired, retired_count: mpr_retire_next.count, retired_owners: mpr_retire_next.owners, cleared_owner: mpr_owner_value, cleared_buffers: length(mpr_retire_handles)}
    end
    to _mpr_commit_state(state, key)
        // Sealed atomic global-state commit. Validate both the lifecycle
        // capability and the complete ledger shape before touching any global.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not is_record(state) then
            _mpr_fail("buffer ledger state is invalid")
        end
        for each mpr_cs_key in ["buckets", "owner_buckets", "total_pixels", "live_buffers", "live_owner_scopes", "legacy_owner_scopes", "retired", "retired_count", "retired_owners"]
            if not (mpr_cs_key is in keys(state)) then
                _mpr_fail("buffer ledger state is invalid")
            end
        end
        if not is_list(state.buckets) or not is_list(state.owner_buckets) then
            _mpr_fail("buffer ledger state is invalid")
        end
        if not _mpr_is_whole(state.total_pixels) or state.total_pixels < 0 or state.total_pixels > MAX_GLOBAL_PIXELS then
            _mpr_fail("buffer ledger state is invalid")
        end
        if not _mpr_is_whole(state.live_buffers) or state.live_buffers < 0 or state.live_buffers > MAX_GLOBAL_BUFFERS then
            _mpr_fail("buffer ledger state is invalid")
        end
        if not _mpr_is_whole(state.live_owner_scopes) or state.live_owner_scopes < 0 or state.live_owner_scopes > MAX_OWNER_SCOPES then
            _mpr_fail("buffer ledger state is invalid")
        end
        if not _mpr_is_whole(state.legacy_owner_scopes) or state.legacy_owner_scopes < 0 or state.legacy_owner_scopes > state.live_owner_scopes then
            _mpr_fail("buffer ledger state is invalid")
        end
        if not is_list(state.retired) or not is_list(state.retired_owners) then
            _mpr_fail("buffer ledger state is invalid")
        end
        if not _mpr_is_whole(state.retired_count) or state.retired_count < 0 or state.retired_count > MAX_RETIRED_HANDLES then
            _mpr_fail("buffer ledger state is invalid")
        end
        if length(state.retired_owners) > MAX_RETIRED_OWNER_SCOPES then
            _mpr_fail("buffer ledger state is invalid")
        end
        set _mpr_buckets to state.buckets
        set _mpr_owner_buckets to state.owner_buckets
        set _mpr_total_pixels to state.total_pixels
        set _mpr_live_buffers to state.live_buffers
        set _mpr_live_owner_scopes to state.live_owner_scopes
        set _mpr_legacy_owner_scopes to state.legacy_owner_scopes
        set _mpr_retired to state.retired
        set _mpr_retired_count to state.retired_count
        set _mpr_retired_owners to state.retired_owners
        give back nothing
    end
    to _mpr_clear_owner_scope(mpr_owner_value, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        set mpr_clear_state to {buckets: _mpr_buckets, owner_buckets: _mpr_owner_buckets, total_pixels: _mpr_total_pixels, live_buffers: _mpr_live_buffers, live_owner_scopes: _mpr_live_owner_scopes, legacy_owner_scopes: _mpr_legacy_owner_scopes, retired: _mpr_retired, retired_count: _mpr_retired_count, retired_owners: _mpr_retired_owners}
        set mpr_clear_next to _mpr_clear_owner_scope_state(mpr_owner_value, key, mpr_clear_state)
        _mpr_commit_state(mpr_clear_next, key)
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
    to _mpr_epoch_rotation_plan(key, mint)
        // Pure preflight for key/epoch rotation and optional fresh capability
        // minting. No module global is touched, so callers can validate the
        // entire epoch transition before clearing live scopes.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation capability is invalid")
        end
        if mint is not yes and mint is not no then
            _mpr_fail("owner revocation capability is invalid")
        end
        _mpr_require_owner_epoch_capacity()
        set mpr_ep_next_epoch to _mpr_owner_epoch + 1
        set mpr_ep_next_key to hash.sha256("media_ppm_raster|v1|domain|owner-capability-hmac-epoch|" + to_text(mpr_ep_next_epoch) + "|" + _mpr_owner_hmac_key)
        if not is_text(mpr_ep_next_key) or length(mpr_ep_next_key) is not 64 then
            _mpr_fail("owner capability digest is invalid")
        end
        set mpr_ep_pads to _mpr_hmac_pads_for_hex(mpr_ep_next_key)
        set mpr_ep_token to ""
        set mpr_ep_next_seq to 0
        set mpr_ep_next_hex to "000000000000"
        if mint is yes then
            set mpr_ep_mint_hex to "000000000001"
            set mpr_ep_token to _mpr_mint_owner_token(to_text(mpr_ep_next_epoch), mpr_ep_mint_hex, mpr_ep_pads.ipad, mpr_ep_pads.opad)
            set mpr_ep_next_seq to 1
            set mpr_ep_next_hex to mpr_ep_mint_hex
        end
        give back {key: mpr_ep_next_key, epoch: mpr_ep_next_epoch, epoch_text: to_text(mpr_ep_next_epoch), ipad: mpr_ep_pads.ipad, opad: mpr_ep_pads.opad, token: mpr_ep_token, next_seq: mpr_ep_next_seq, next_hex: mpr_ep_next_hex}
    end
    to _mpr_plan_owner_epoch_reset(key)
        // Pure preflight for clearing every owner scope: computes the complete
        // post-reset ledger state (including handle retirement) without
        // mutating any global, so any failure leaves tenants untouched.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation capability is invalid")
        end
        _mpr_require_owner_epoch_capacity()
        set mpr_pr_state to {buckets: _mpr_buckets, owner_buckets: _mpr_owner_buckets, total_pixels: _mpr_total_pixels, live_buffers: _mpr_live_buffers, live_owner_scopes: _mpr_live_owner_scopes, legacy_owner_scopes: _mpr_legacy_owner_scopes, retired: _mpr_retired, retired_count: _mpr_retired_count, retired_owners: _mpr_retired_owners}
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
            set mpr_pr_state to _mpr_clear_owner_scope_state(mpr_reset_owner, key, mpr_pr_state)
        end
        give back mpr_pr_state
    end
    to _mpr_apply_epoch_plan(plan, key)
        // Commit epoch globals only after every fallible plan step succeeded.
        // Plain assignments cannot fail, so the transition is all-or-nothing
        // relative to the validated pre-plan. The lifecycle key guard keeps
        // this low-level commit sealed from direct external callers.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation capability is invalid")
        end
        if not is_record(plan) or not ("key" is in keys(plan)) then
            _mpr_fail("owner revocation capability is invalid")
        end
        set _mpr_owner_hmac_key to plan.key
        set _mpr_owner_hmac_ipad to plan.ipad
        set _mpr_owner_hmac_opad to plan.opad
        set _mpr_owner_epoch to plan.epoch
        set _mpr_owner_epoch_text to plan.epoch_text
        set _mpr_next_owner_seq to plan.next_seq
        set _mpr_next_owner_hex to plan.next_hex
        set _mpr_revoked_owners to []
        set _mpr_revoked_owner_count to 0
        give back nothing
    end
    to _mpr_rotate_owner_epoch(key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation capability is invalid")
        end
        set mpr_rot_plan to _mpr_epoch_rotation_plan(key, no)
        _mpr_apply_epoch_plan(mpr_rot_plan, key)
        give back nothing
    end
    to _mpr_reset_owner_epoch(key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation capability is invalid")
        end
        // Plan both the full scope clear and the epoch rotation before any
        // mutation; either failing leaves all live state exactly as it was.
        set mpr_reset_final_state to _mpr_plan_owner_epoch_reset(key)
        set mpr_reset_epoch_plan to _mpr_epoch_rotation_plan(key, no)
        _mpr_commit_state(mpr_reset_final_state, key)
        _mpr_apply_epoch_plan(mpr_reset_epoch_plan, key)
        give back nothing
    end
    to _mpr_owner_full_seq_of(token)
        if not is_text(token) or length(token) < 36 then
            _mpr_fail("owner capability is invalid")
        end
        set mpr_ofs_seq to 0
        set mpr_ofs_hex to text.slice(token, 32, 4) + text.slice(token, 0, 8)
        set mpr_ofs_i to 0
        while mpr_ofs_i < 12
            set mpr_ofs_d to text.index_of(HEX_DIGITS, text.slice(mpr_ofs_hex, mpr_ofs_i, 1))
            if mpr_ofs_d is nothing then
                _mpr_fail("owner capability is invalid")
            end
            set mpr_ofs_seq to mpr_ofs_seq * 16 + mpr_ofs_d
            set mpr_ofs_i to mpr_ofs_i + 1
        end
        give back mpr_ofs_seq
    end
    to _mpr_owner_signature_valid(value)
        // Sealed legacy entry point retained at its original arity: direct
        // external callers cannot use verification as a MAC oracle.
        _mpr_fail("owner capability verification capability is invalid")
    end
    to _mpr_owner_signature_valid_sealed(value, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner capability verification capability is invalid")
        end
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
        set mpr_cv_high to text.slice(value, 32, 4)
        set mpr_cv_tag to text.slice(value, 9, 4) + text.slice(value, 14, 4) + text.slice(value, 19, 4) + text.slice(value, 24, 8)
        set mpr_cv_seq to _mpr_owner_full_seq_of(value)
        if mpr_cv_seq < 1 or mpr_cv_seq > _mpr_next_owner_seq then
            give back no
        end
        give back _mpr_secret_equal(mpr_cv_tag, _mpr_owner_mac_hex_extended_internal(mpr_cv_high + mpr_cv_prefix, key))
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
        if not _mpr_lifecycle_key_valid(key) then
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
        // Parse the low 32 bits of the 48-bit issuance sequence prefix.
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
    to _mpr_revoked_validate_words(words)
        if not is_list(words) or length(words) > MAX_REVOKED_PAGE_WORDS then
            _mpr_fail("owner revocation index is inconsistent")
        end
        for each mpr_rvw_rec in words
            if not is_record(mpr_rvw_rec) or not ("word" is in keys(mpr_rvw_rec)) or not ("value" is in keys(mpr_rvw_rec)) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if not _mpr_is_whole(mpr_rvw_rec.word) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if mpr_rvw_rec.word < 0 or mpr_rvw_rec.word >= MAX_REVOKED_PAGE_WORDS then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if not _mpr_is_whole(mpr_rvw_rec.value) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if mpr_rvw_rec.value < 0 or mpr_rvw_rec.value > MAX_REVOKED_WORD_VALUE then
                _mpr_fail("owner revocation index is inconsistent")
            end
        end
        give back yes
    end
    to _mpr_revoked_page_find(page_number)
        // Sealed legacy entry point retained at its original arity: direct
        // callers cannot probe pagination metadata.
        _mpr_fail("owner revocation state capability is invalid")
    end
    to _mpr_revoked_page_find_sealed(page_number, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation state capability is invalid")
        end
        if not _mpr_is_whole(page_number) then
            _mpr_fail("owner revocation page is invalid")
        end
        if page_number < 0 or page_number > MAX_REVOKED_PAGE_NUMBER then
            _mpr_fail("owner revocation page is invalid")
        end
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
            if not _mpr_is_whole(mpr_rpf_rec.page) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if mpr_rpf_rec.page < 0 or mpr_rpf_rec.page > MAX_REVOKED_PAGE_NUMBER then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if not is_list(mpr_rpf_rec.words) or length(mpr_rpf_rec.words) > MAX_REVOKED_PAGE_WORDS then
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
        // Sealed legacy entry point retained at its original arity.
        _mpr_fail("owner revocation state capability is invalid")
    end
    to _mpr_revoked_sparse_word_find_sealed(words, word_index, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation state capability is invalid")
        end
        if not _mpr_is_whole(word_index) then
            _mpr_fail("owner revocation word index is invalid")
        end
        if word_index < 0 or word_index >= MAX_REVOKED_PAGE_WORDS then
            _mpr_fail("owner revocation word index is invalid")
        end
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
            if not _mpr_is_whole(mpr_rsw_rec.word) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if mpr_rsw_rec.word < 0 or mpr_rsw_rec.word >= MAX_REVOKED_PAGE_WORDS then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if not _mpr_is_whole(mpr_rsw_rec.value) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if mpr_rsw_rec.value < 0 or mpr_rsw_rec.value > MAX_REVOKED_WORD_VALUE then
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
        // Sealed legacy entry point retained at its original arity.
        _mpr_fail("owner revocation state capability is invalid")
    end
    to _mpr_revoked_sparse_word_put_sealed(words, word_index, value, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation state capability is invalid")
        end
        if not _mpr_is_whole(word_index) then
            _mpr_fail("owner revocation word index is invalid")
        end
        if word_index < 0 or word_index >= MAX_REVOKED_PAGE_WORDS then
            _mpr_fail("owner revocation word index is invalid")
        end
        if not _mpr_is_whole(value) then
            _mpr_fail("owner revocation word value is invalid")
        end
        if value < 0 or value > MAX_REVOKED_WORD_VALUE then
            _mpr_fail("owner revocation word value is invalid")
        end
        set mpr_rswp_find to _mpr_revoked_sparse_word_find_sealed(words, word_index, key)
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
        if not _mpr_is_whole(bit_index) then
            _mpr_fail("revocation bit index is invalid")
        end
        if bit_index < 0 or bit_index > 31 then
            _mpr_fail("revocation bit index is invalid")
        end
        set mpr_rbv_value to 1
        set mpr_rbv_i to 0
        while mpr_rbv_i < bit_index
            set mpr_rbv_value to mpr_rbv_value * 2
            set mpr_rbv_i to mpr_rbv_i + 1
        end
        give back mpr_rbv_value
    end
    to _mpr_revoked_word_has_bit(word, bit_index)
        if not _mpr_is_whole(word) then
            _mpr_fail("revocation word is invalid")
        end
        if word < 0 or word > MAX_REVOKED_WORD_VALUE then
            _mpr_fail("revocation word is invalid")
        end
        set mpr_rwh_value to _mpr_revoked_bit_value(bit_index)
        give back math.floor(word / mpr_rwh_value) % 2 is 1
    end
    to _mpr_revoked_word_set_bit(word, bit_index)
        if not _mpr_is_whole(word) then
            _mpr_fail("revocation word is invalid")
        end
        if word < 0 or word > MAX_REVOKED_WORD_VALUE then
            _mpr_fail("revocation word is invalid")
        end
        if _mpr_revoked_word_has_bit(word, bit_index) then
            give back word
        end
        set mpr_rwsb_result to word + _mpr_revoked_bit_value(bit_index)
        if not _mpr_is_whole(mpr_rwsb_result) or mpr_rwsb_result < 0 or mpr_rwsb_result > MAX_REVOKED_WORD_VALUE then
            _mpr_fail("revocation word overflow")
        end
        give back mpr_rwsb_result
    end
    to _mpr_revoked_owner_find(seq)
        // Sealed legacy entry point retained at its original arity.
        _mpr_fail("owner revocation state capability is invalid")
    end
    to _mpr_revoked_owner_find_sealed(seq, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation state capability is invalid")
        end
        if not _mpr_is_whole(seq) then
            _mpr_fail("owner revocation sequence is invalid")
        end
        if seq < 0 or seq > MAX_OWNER_SEQUENCE then
            _mpr_fail("owner revocation sequence is invalid")
        end
        if length(_mpr_revoked_owners) is 0 then
            give back {found: no, position: 0}
        end
        set mpr_rof_page to math.floor(seq / MAX_REVOKED_PAGE_BITS)
        set mpr_rof_offset to seq % MAX_REVOKED_PAGE_BITS
        set mpr_rof_page_find to _mpr_revoked_page_find_sealed(mpr_rof_page, key)
        if not mpr_rof_page_find.found then
            give back {found: no, position: mpr_rof_page_find.position}
        end
        set mpr_rof_rec to _mpr_revoked_owners[mpr_rof_page_find.position]
        set mpr_rof_word_index to math.floor(mpr_rof_offset / 32)
        set mpr_rof_bit_index to mpr_rof_offset % 32
        set mpr_rof_word_find to _mpr_revoked_sparse_word_find_sealed(mpr_rof_rec.words, mpr_rof_word_index, key)
        if not mpr_rof_word_find.found then
            give back {found: no, position: mpr_rof_page_find.position}
        end
        set mpr_rof_word_rec to mpr_rof_rec.words[mpr_rof_word_find.position]
        give back {found: _mpr_revoked_word_has_bit(mpr_rof_word_rec.value, mpr_rof_bit_index), position: mpr_rof_page_find.position}
    end
    to _mpr_revoked_owner_issued(token)
        // Sealed legacy entry point retained at its original arity.
        _mpr_fail("owner revocation state capability is invalid")
    end
    to _mpr_revoked_owner_issued_sealed(token, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation state capability is invalid")
        end
        // Bounded boolean probe over validated, currently issued capability
        // tokens only; arbitrary sequence-shaped probes cannot query state.
        if not is_text(token) then
            give back no
        end
        if length(token) is not 36 then
            give back no
        end
        if not _mpr_is_uuid_shaped(token) then
            give back no
        end
        if length(_mpr_revoked_owners) is 0 then
            give back no
        end
        if not _mpr_owner_signature_valid_sealed(token, key) then
            give back no
        end
        set mpr_rv_seq to _mpr_owner_full_seq_of(token)
        give back _mpr_revoked_owner_find_sealed(mpr_rv_seq, key).found
    end
    to _mpr_revoked_prune(cutoff_seq)
        // Sealed legacy entry point retained at its original arity.
        _mpr_fail("owner revocation state capability is invalid")
    end
    to _mpr_revoked_prune_sealed(cutoff_seq, key)
        // Pure prune of revocation bits below a sequence cutoff. Never used
        // by live revocation paths because capability issuance is non-aging;
        // retained sealed for defensive internal diagnostics only.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation state capability is invalid")
        end
        if not _mpr_is_whole(cutoff_seq) then
            _mpr_fail("owner revocation cutoff is invalid")
        end
        if cutoff_seq < 0 or cutoff_seq > MAX_OWNER_SEQUENCE + 1 then
            _mpr_fail("owner revocation cutoff is invalid")
        end
        set mpr_prune_pages to []
        set mpr_prune_page_i to 0
        while mpr_prune_page_i < length(_mpr_revoked_owners)
            set mpr_prune_rec to _mpr_revoked_owners[mpr_prune_page_i]
            if not is_record(mpr_prune_rec) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if not ("page" is in keys(mpr_prune_rec)) or not ("words" is in keys(mpr_prune_rec)) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if not _mpr_is_whole(mpr_prune_rec.page) then
                _mpr_fail("owner revocation index is inconsistent")
            end
            if mpr_prune_rec.page < 0 or mpr_prune_rec.page > MAX_REVOKED_PAGE_NUMBER then
                _mpr_fail("owner revocation index is inconsistent")
            end
            _mpr_revoked_validate_words(mpr_prune_rec.words)
            set mpr_prune_words to []
            for each mpr_prune_word in mpr_prune_rec.words
                set mpr_prune_word_start to mpr_prune_rec.page * MAX_REVOKED_PAGE_BITS + mpr_prune_word.word * 32
                if mpr_prune_word_start + 31 >= cutoff_seq then
                    set mpr_prune_value to mpr_prune_word.value
                    set mpr_prune_bit to 0
                    while mpr_prune_bit < 32
                        if mpr_prune_word_start + mpr_prune_bit < cutoff_seq then
                            if _mpr_revoked_word_has_bit(mpr_prune_value, mpr_prune_bit) then
                                set mpr_prune_value to mpr_prune_value - _mpr_revoked_bit_value(mpr_prune_bit)
                            end
                        end
                        set mpr_prune_bit to mpr_prune_bit + 1
                    end
                    if mpr_prune_value > 0 then
                        append("mpr_prune_words", {word: mpr_prune_word.word, value: mpr_prune_value})
                    end
                end
            end
            if length(mpr_prune_words) > 0 then
                append("mpr_prune_pages", {page: mpr_prune_rec.page, words: mpr_prune_words})
            end
            set mpr_prune_page_i to mpr_prune_page_i + 1
        end
        give back mpr_prune_pages
    end
    to _mpr_owner_capability_valid(value)
        // Sealed legacy entry point retained at its original arity.
        _mpr_fail("owner capability verification capability is invalid")
    end
    to _mpr_owner_capability_valid_sealed(value, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner capability verification capability is invalid")
        end
        if not _mpr_owner_signature_valid_sealed(value, key) then
            give back no
        end
        give back not _mpr_revoked_owner_issued_sealed(value, key)
    end
    to _mpr_revoked_owner_plan(token)
        // Sealed legacy entry point retained at its original arity.
        _mpr_fail("owner revocation state capability is invalid")
    end
    to _mpr_revoked_owner_plan_sealed(token, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation state capability is invalid")
        end
        if not is_text(token) then
            _mpr_fail("owner capability is invalid")
        end
        if length(token) is not 36 then
            _mpr_fail("owner capability is invalid")
        end
        if not _mpr_is_uuid_shaped(token) then
            _mpr_fail("owner capability is invalid")
        end
        // Pure preflight for revocation: validate capacity and compute the
        // complete replacement page list before any state changes. The exact
        // sparse bitmap never splits adjacent or interleaved revocations into
        // unrelated quota slots; the distinct page set is capped so unbounded
        // discontiguous issuance cannot turn revocation insertion into a
        // quadratic denial of service.
        set mpr_plan_seq to _mpr_owner_full_seq_of(token)
        if not _mpr_is_whole(mpr_plan_seq) then
            _mpr_fail("owner capability is invalid")
        end
        if mpr_plan_seq < 0 or mpr_plan_seq > MAX_OWNER_SEQUENCE then
            _mpr_fail("owner capability is invalid")
        end
        set mpr_plan_page to math.floor(mpr_plan_seq / MAX_REVOKED_PAGE_BITS)
        set mpr_plan_offset to mpr_plan_seq % MAX_REVOKED_PAGE_BITS
        set mpr_plan_word_index to math.floor(mpr_plan_offset / 32)
        set mpr_plan_bit_index to mpr_plan_offset % 32
        set mpr_plan_page_find to _mpr_revoked_page_find_sealed(mpr_plan_page, key)
        if mpr_plan_page_find.found then
            set mpr_plan_rec to _mpr_revoked_owners[mpr_plan_page_find.position]
            set mpr_plan_word_find to _mpr_revoked_sparse_word_find_sealed(mpr_plan_rec.words, mpr_plan_word_index, key)
            set mpr_plan_word_value to 0
            if mpr_plan_word_find.found then
                set mpr_plan_word_value to mpr_plan_rec.words[mpr_plan_word_find.position].value
                if _mpr_revoked_word_has_bit(mpr_plan_word_value, mpr_plan_bit_index) then
                    give back {found: yes, overflow: no, next: _mpr_revoked_owners}
                end
            end
            set mpr_plan_new_value to _mpr_revoked_word_set_bit(mpr_plan_word_value, mpr_plan_bit_index)
            set mpr_plan_new_words to _mpr_revoked_sparse_word_put_sealed(mpr_plan_rec.words, mpr_plan_word_index, mpr_plan_new_value, key)
            set mpr_plan_new to {page: mpr_plan_page, words: mpr_plan_new_words}
            set mpr_plan_next to chain(take(_mpr_revoked_owners, mpr_plan_page_find.position), [mpr_plan_new], skip(_mpr_revoked_owners, mpr_plan_page_find.position + 1))
            give back {found: no, overflow: no, next: mpr_plan_next}
        end
        // Revocation pages are capped globally; when a genuinely new
        // sequence page would exceed MAX_REVOKED_PAGES, fail closed before
        // any mutation so live scopes and capabilities stay intact.
        if length(_mpr_revoked_owners) >= MAX_REVOKED_PAGES then
            give back {found: no, overflow: yes, next: _mpr_revoked_owners}
        end
        set mpr_plan_new_value to _mpr_revoked_word_set_bit(0, mpr_plan_bit_index)
        set mpr_plan_new_words to [{word: mpr_plan_word_index, value: mpr_plan_new_value}]
        set mpr_plan_new to {page: mpr_plan_page, words: mpr_plan_new_words}
        set mpr_plan_pages to _mpr_revoked_owners
        set mpr_plan_insert to 0
        set mpr_plan_scanning to yes
        while mpr_plan_scanning is yes and mpr_plan_insert < length(mpr_plan_pages)
            if mpr_plan_pages[mpr_plan_insert].page < mpr_plan_page then
                set mpr_plan_insert to mpr_plan_insert + 1
            else
                set mpr_plan_scanning to no
            end
        end
        set mpr_plan_next to chain(take(mpr_plan_pages, mpr_plan_insert), [mpr_plan_new], skip(mpr_plan_pages, mpr_plan_insert))
        give back {found: no, overflow: no, next: mpr_plan_next}
    end
    to _mpr_revoked_owner_add(token, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("owner revocation capability is invalid")
        end
        if not is_text(token) or length(token) is not 36 or not _mpr_is_uuid_shaped(token) then
            _mpr_fail("owner capability is invalid")
        end
        set mpr_ra_plan to _mpr_revoked_owner_plan_sealed(token, key)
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
    to _mpr_clock_advance(state, raw_ms)
        // Pure clock-transition primitive used by _mpr_now_ms and direct
        // diagnostics. Backward and oversized forward jumps are clamped only
        // within a bounded cumulative drift budget; beyond that the clock is
        // stale and every caller fails closed with an explicit error.
        if not is_record(state) then
            _mpr_fail("clock state is invalid")
        end
        for each mpr_ca_key in ["initialized", "last_raw_ms", "monotonic_ms", "drift_ms"]
            if not (mpr_ca_key is in keys(state)) then
                _mpr_fail("clock state is invalid")
            end
        end
        if not _mpr_is_whole(raw_ms) then
            _mpr_fail("clock reading is invalid")
        end
        if raw_ms < 0 or raw_ms > MAX_SAFE_INTEGER then
            _mpr_fail("clock reading is invalid")
        end
        if state.initialized is no then
            give back {initialized: yes, last_raw_ms: raw_ms + 0, monotonic_ms: raw_ms + 0, drift_ms: 0}
        end
        if state.initialized is not yes then
            _mpr_fail("clock state is invalid")
        end
        if not _mpr_is_whole(state.last_raw_ms) then
            _mpr_fail("clock state is invalid")
        end
        if state.last_raw_ms < 0 or state.last_raw_ms > MAX_SAFE_INTEGER then
            _mpr_fail("clock state is invalid")
        end
        if not _mpr_is_whole(state.monotonic_ms) then
            _mpr_fail("clock state is invalid")
        end
        if state.monotonic_ms < 0 or state.monotonic_ms > MAX_SAFE_INTEGER then
            _mpr_fail("clock state is invalid")
        end
        if not _mpr_is_whole(state.drift_ms) then
            _mpr_fail("clock state is invalid")
        end
        if state.drift_ms < 0 or state.drift_ms > MAX_SAFE_INTEGER then
            _mpr_fail("clock state is invalid")
        end
        if state.drift_ms > MAX_CLOCK_DRIFT_MILLISECONDS then
            _mpr_fail("clock drift exceeds stale-clock tolerance")
        end
        set mpr_ca_elapsed to raw_ms - state.last_raw_ms
        if mpr_ca_elapsed < 0 then
            set mpr_ca_backward to 0 - mpr_ca_elapsed
            if mpr_ca_backward > MAX_CLOCK_DRIFT_MILLISECONDS - state.drift_ms then
                _mpr_fail("clock drift exceeds stale-clock tolerance")
            end
            give back {initialized: yes, last_raw_ms: raw_ms + 0, monotonic_ms: state.monotonic_ms + 0, drift_ms: state.drift_ms + mpr_ca_backward}
        end
        if mpr_ca_elapsed > MAX_CLOCK_STEP_MILLISECONDS then
            set mpr_ca_excess to mpr_ca_elapsed - MAX_CLOCK_STEP_MILLISECONDS
            if mpr_ca_excess > MAX_CLOCK_DRIFT_MILLISECONDS - state.drift_ms then
                _mpr_fail("clock drift exceeds stale-clock tolerance")
            end
            set mpr_ca_next_mono to state.monotonic_ms + MAX_CLOCK_STEP_MILLISECONDS
            if mpr_ca_next_mono < 0 or mpr_ca_next_mono > MAX_SAFE_INTEGER then
                _mpr_fail("clock reading is invalid")
            end
            give back {initialized: yes, last_raw_ms: raw_ms + 0, monotonic_ms: mpr_ca_next_mono, drift_ms: state.drift_ms + mpr_ca_excess}
        end
        set mpr_ca_next_mono to state.monotonic_ms + mpr_ca_elapsed
        if mpr_ca_next_mono < 0 or mpr_ca_next_mono > MAX_SAFE_INTEGER then
            _mpr_fail("clock reading is invalid")
        end
        give back {initialized: yes, last_raw_ms: raw_ms + 0, monotonic_ms: mpr_ca_next_mono, drift_ms: state.drift_ms + 0}
    end
    to _mpr_clock_sample()
        // Pure host-clock sample: validates the wall-clock reading and
        // computes the clamped monotonic next state without committing any
        // module state. Stale clocks fail closed before callers mutate state.
        set mpr_now_record to time.now()
        if not is_record(mpr_now_record) or not ("seconds" is in keys(mpr_now_record)) or not ("nanoseconds" is in keys(mpr_now_record)) then
            _mpr_fail("clock reading is invalid")
        end
        if not _mpr_is_whole(mpr_now_record.seconds) or not _mpr_is_whole(mpr_now_record.nanoseconds) then
            _mpr_fail("clock reading is invalid")
        end
        if mpr_now_record.nanoseconds < 0 or mpr_now_record.nanoseconds >= 1000000000 then
            _mpr_fail("clock reading is invalid")
        end
        set mpr_raw_ms to mpr_now_record.seconds * 1000 + math.floor(mpr_now_record.nanoseconds / 1000000)
        if not _mpr_is_whole(mpr_raw_ms) or mpr_raw_ms < 0 or mpr_raw_ms > MAX_SAFE_INTEGER then
            _mpr_fail("clock reading is invalid")
        end
        set mpr_clock_state to {initialized: _mpr_clock_initialized, last_raw_ms: _mpr_clock_last_raw_ms, monotonic_ms: _mpr_clock_monotonic_ms, drift_ms: _mpr_clock_drift_ms}
        set mpr_clock_next to _mpr_clock_advance(mpr_clock_state, mpr_raw_ms)
        give back {next: mpr_clock_next, now_ms: mpr_clock_next.monotonic_ms}
    end
    to _mpr_commit_clock(sample, key)
        // Sealed clock commit: require the lifecycle capability and validate
        // every monotonic/drift field before rewriting global clock state.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("clock capability is invalid")
        end
        if not is_record(sample) or not ("next" is in keys(sample)) then
            _mpr_fail("clock state is invalid")
        end
        set mpr_cc_next to sample.next
        if not is_record(mpr_cc_next) then
            _mpr_fail("clock state is invalid")
        end
        for each mpr_cc_key in ["initialized", "last_raw_ms", "monotonic_ms", "drift_ms"]
            if not (mpr_cc_key is in keys(mpr_cc_next)) then
                _mpr_fail("clock state is invalid")
            end
        end
        if mpr_cc_next.initialized is not yes then
            _mpr_fail("clock state is invalid")
        end
        if not _mpr_is_whole(mpr_cc_next.last_raw_ms) or mpr_cc_next.last_raw_ms < 0 or mpr_cc_next.last_raw_ms > MAX_SAFE_INTEGER then
            _mpr_fail("clock state is invalid")
        end
        if not _mpr_is_whole(mpr_cc_next.monotonic_ms) or mpr_cc_next.monotonic_ms < 0 or mpr_cc_next.monotonic_ms > MAX_SAFE_INTEGER then
            _mpr_fail("clock state is invalid")
        end
        if not _mpr_is_whole(mpr_cc_next.drift_ms) or mpr_cc_next.drift_ms < 0 or mpr_cc_next.drift_ms > MAX_CLOCK_DRIFT_MILLISECONDS then
            _mpr_fail("clock state is invalid")
        end
        set _mpr_clock_initialized to mpr_cc_next.initialized
        set _mpr_clock_last_raw_ms to mpr_cc_next.last_raw_ms
        set _mpr_clock_monotonic_ms to mpr_cc_next.monotonic_ms
        set _mpr_clock_drift_ms to mpr_cc_next.drift_ms
        give back nothing
    end
    to _mpr_now_ms()
        set mpr_now_sample to _mpr_clock_sample()
        _mpr_commit_clock(mpr_now_sample, _mpr_lifecycle_secret)
        give back _mpr_clock_monotonic_ms
    end
    to _mpr_touch_owner(owner, key)
        // Refresh the idle timestamp of an existing owner scope without
        // creating a scope or changing any quota. Sealed with the lifecycle
        // capability so direct callers cannot keep stale scopes alive.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not is_text(owner) or length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH then
            _mpr_fail("owner is invalid")
        end
        if length(_mpr_owner_buckets) is 0 then
            give back nothing
        end
        set mpr_touch_bucket to _mpr_owner_tree_entries(_mpr_owner_buckets, owner)
        for each mpr_touch_entry in mpr_touch_bucket
            if _mpr_handle_equal(mpr_touch_entry.handle, owner) then
                _mpr_owner_touched(mpr_touch_entry)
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
            // scope. It is an ephemeral, process-local, unauthenticated
            // convenience scope: callers that need isolation from other
            // callers must pass explicit new_owner() capabilities, and no
            // explicit label (including "default") can alias into it.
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
        if not _mpr_owner_signature_valid_sealed(owner, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability is invalid")
        end
        if _mpr_revoked_owner_issued_sealed(owner, _mpr_lifecycle_secret) then
            _mpr_fail("owner capability is revoked")
        end
        give back owner
    end
    to _mpr_owner_for_buffer(buffer, owner)
        // Handles remain bearer capabilities for non-destructive operations on
        // implicitly owned ("default") buffers. Destructive/reclamation entry
        // points separately require an authenticated explicit capability and
        // never accept an omitted owner as authority to clear the default scope.
        give back _mpr_owner_name(owner)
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
    to _mpr_collect_idle_owners(cutoff_ms, excluded_owner, key)
        // Sealed tenant-idle collector: only lifecycle-authorized internal
        // callers can enumerate owner capability handles.
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not _mpr_is_whole(cutoff_ms) then
            _mpr_fail("idle cutoff is invalid")
        end
        if cutoff_ms < 0 then
            _mpr_fail("idle cutoff is invalid")
        end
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
                        if not is_record(mpr_collect_entry) or not ("handle" is in keys(mpr_collect_entry)) then
                            _mpr_fail("buffer owner ledger is inconsistent")
                        end
                        if not is_text(mpr_collect_entry.handle) then
                            _mpr_fail("buffer owner ledger is inconsistent")
                        end
                        set mpr_collect_touched to _mpr_owner_touched(mpr_collect_entry)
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
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not _mpr_is_whole(cutoff_ms) then
            _mpr_fail("idle cutoff is invalid")
        end
        if cutoff_ms < 0 then
            _mpr_fail("idle cutoff is invalid")
        end
        set mpr_reclaim_owners to _mpr_collect_idle_owners(cutoff_ms, excluded_owner, key)
        for each mpr_reclaim_owner in mpr_reclaim_owners
            _mpr_clear_owner_scope(mpr_reclaim_owner, _mpr_lifecycle_secret)
        end
        give back length(mpr_reclaim_owners)
    end
    to _mpr_reclaim_idle_owner(cutoff_ms, target_owner, key)
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        if not _mpr_is_whole(cutoff_ms) then
            _mpr_fail("idle cutoff is invalid")
        end
        if cutoff_ms < 0 then
            _mpr_fail("idle cutoff is invalid")
        end
        if not is_text(target_owner) or length(target_owner) is 0 then
            _mpr_fail("owner is invalid")
        end
        set mpr_target_rec to _mpr_raw_owner_entry(target_owner, _mpr_lifecycle_secret)
        if mpr_target_rec is nothing then
            give back 0
        end
        set mpr_target_touched to _mpr_owner_touched(mpr_target_rec)
        if mpr_target_touched > cutoff_ms then
            give back 0
        end
        _mpr_clear_owner_scope(target_owner, _mpr_lifecycle_secret)
        give back 1
    end
    to _mpr_reclaim_cutoff(now_ms, timeout_ms)
        // Pure cutoff arithmetic: a clock younger than the timeout has no
        // idle candidates, rather than clamping the cutoff to zero and
        // reclaiming freshly touched scopes on early-epoch clocks.
        set mpr_rc_now to _mpr_nonnegative_int(now_ms, "clock milliseconds")
        set mpr_rc_timeout to _mpr_nonnegative_int(timeout_ms, "idle timeout milliseconds")
        if mpr_rc_timeout > MAX_OWNER_IDLE_MILLISECONDS then
            _mpr_fail("idle timeout milliseconds must be at most " + to_text(MAX_OWNER_IDLE_MILLISECONDS))
        end
        if mpr_rc_now < mpr_rc_timeout then
            give back nothing
        end
        give back mpr_rc_now - mpr_rc_timeout
    end
    to reclaim_idle_buffers(max_idle_milliseconds, owner)
        set mpr_td_reclaim_idle_buffers to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_reclaim_idle_buffers + 1
        try
            set mpr_reclaim_idle to _mpr_nonnegative_int(max_idle_milliseconds, "idle timeout milliseconds")
            if mpr_reclaim_idle < MIN_RECLAIM_IDLE_MILLISECONDS then
                _mpr_fail("idle timeout milliseconds must be at least " + to_text(MIN_RECLAIM_IDLE_MILLISECONDS))
            end
            if mpr_reclaim_idle > MAX_OWNER_IDLE_MILLISECONDS then
                _mpr_fail("idle timeout milliseconds must be at most " + to_text(MAX_OWNER_IDLE_MILLISECONDS))
            end
            // Reclaim only one authenticated tenant scope. Reclamation is a
            // destructive operation, so an omitted owner is rejected rather than
            // treated as unauthenticated authority over the shared default scope.
            if owner is nothing then
                _mpr_fail("owner capability is invalid")
            end
            set mpr_reclaim_target to _mpr_owner_name(owner)
            set mpr_reclaim_clock to _mpr_clock_sample()
            set mpr_reclaim_cutoff to _mpr_reclaim_cutoff(mpr_reclaim_clock.now_ms, mpr_reclaim_idle)
            if mpr_reclaim_cutoff is nothing then
                _mpr_commit_clock(mpr_reclaim_clock, _mpr_lifecycle_secret)
                give back 0
            end
            set mpr_target_rec to _mpr_raw_owner_entry(mpr_reclaim_target, _mpr_lifecycle_secret)
            if mpr_target_rec is nothing then
                _mpr_commit_clock(mpr_reclaim_clock, _mpr_lifecycle_secret)
                give back 0
            end
            set mpr_target_touched to _mpr_owner_touched(mpr_target_rec)
            if mpr_target_touched > mpr_reclaim_cutoff then
                _mpr_commit_clock(mpr_reclaim_clock, _mpr_lifecycle_secret)
                give back 0
            end
            set mpr_reclaim_state to {buckets: _mpr_buckets, owner_buckets: _mpr_owner_buckets, total_pixels: _mpr_total_pixels, live_buffers: _mpr_live_buffers, live_owner_scopes: _mpr_live_owner_scopes, legacy_owner_scopes: _mpr_legacy_owner_scopes, retired: _mpr_retired, retired_count: _mpr_retired_count, retired_owners: _mpr_retired_owners}
            set mpr_reclaim_next to _mpr_clear_owner_scope_state(mpr_reclaim_target, _mpr_lifecycle_secret, mpr_reclaim_state)
            _mpr_commit_state(mpr_reclaim_next, _mpr_lifecycle_secret)
            _mpr_commit_clock(mpr_reclaim_clock, _mpr_lifecycle_secret)
            give back 1
        finally
            set _mpr_trusted_depth to mpr_td_reclaim_idle_buffers
        end
    end
    to _mpr_next_owner_seq_hex()
        set mpr_pos to 11
        while mpr_pos >= 0
            set mpr_char to text.slice(_mpr_next_owner_hex, mpr_pos, 1)
            set mpr_digit to text.index_of(HEX_DIGITS, mpr_char)
            if mpr_digit is nothing then
                _mpr_fail("owner capability namespace exhausted")
            end
            if mpr_digit < 15 then
                set mpr_prefix to text.slice(_mpr_next_owner_hex, 0, mpr_pos)
                set mpr_suffix_len to 11 - mpr_pos
                set mpr_suffix to text.slice("000000000000", 0, mpr_suffix_len)
                give back mpr_prefix + text.slice(HEX_DIGITS, mpr_digit + 1, 1) + mpr_suffix
            end
            set mpr_pos to mpr_pos - 1
        end
        _mpr_fail("owner capability namespace exhausted")
        give back ""
    end
    to new_owner()
        set mpr_td_new_owner to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_new_owner + 1
        try
            // Self-authenticating HMAC-SHA256 capability: no global minted table
            // is touched. A 48-bit monotonic sequence is split between the 8-hex
            // UUID prefix (low 32 bits) and the trailing 4 hex (high 16 bits),
            // leaving an 80-bit keyed HMAC tag across the middle groups. This
            // keeps sequential prefix behavior while giving an effectively
            // inexhaustible issuance namespace.
            set mpr_attempt to 0
            while mpr_attempt < MAX_HANDLE_ATTEMPTS
                set mpr_seq to _mpr_next_owner_seq + 1
                if not _mpr_is_whole(mpr_seq) or mpr_seq < 1 or mpr_seq > 281474976710655 then
                    _mpr_fail("owner capability namespace exhausted")
                end
                set mpr_seq_hex to _mpr_next_owner_seq_hex()
                set mpr_seq_low to text.slice(mpr_seq_hex, 4, 8)
                set mpr_seq_high to text.slice(mpr_seq_hex, 0, 4)
                // Derive the tag directly from module-private HMAC state so the
                // hot minting path does not invoke any externally reachable
                // derivation helper (and therefore never needs a per-call secret
                // comparison). The pads were prepared at module initialization.
                if length(_mpr_owner_hmac_ipad) is not 64 or length(_mpr_owner_hmac_opad) is not 64 then
                    _mpr_owner_hmac_prepare_internal(_mpr_lifecycle_secret)
                end
                if length(_mpr_owner_hmac_ipad) is not 64 or length(_mpr_owner_hmac_opad) is not 64 then
                    _mpr_fail("owner capability digest is invalid")
                end
                set mpr_owner_token to _mpr_mint_owner_token(_mpr_owner_epoch_text, mpr_seq_hex, _mpr_owner_hmac_ipad, _mpr_owner_hmac_opad)
                // The token is constructed directly from the authenticated tag, so
                // no second full MAC verification is needed on this hot path.
                if mpr_owner_token is not "default" then
                    set _mpr_next_owner_seq to mpr_seq
                    set _mpr_next_owner_hex to mpr_seq_hex
                    give back mpr_owner_token
                end
                set mpr_attempt to mpr_attempt + 1
            end
            _mpr_fail("could not allocate a unique owner token")
            give back ""
        finally
            set _mpr_trusted_depth to mpr_td_new_owner
        end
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
    to _mpr_fill_band_rows(band, rows, row_length, left_length, fill_row, right_offset, tail_length)
        // Replace only the horizontal spans of the touched row band. The band
        // is split iteratively into row chunks with balanced native slices,
        // then rebuilt with balanced chain merges, avoiding per-column canvas
        // scans and recursion-depth/state hazards.
        if rows <= 0 then
            give back []
        end
        set mpr_fb_stack to [{band: band, rows: rows}]
        set mpr_fb_new_rows to []
        while length(mpr_fb_stack) > 0
            set mpr_fb_stack_len to length(mpr_fb_stack)
            set mpr_fb_node to mpr_fb_stack[mpr_fb_stack_len - 1]
            set mpr_fb_stack to take(mpr_fb_stack, mpr_fb_stack_len - 1)
            if mpr_fb_node.rows <= 1 then
                set mpr_fb_row to mpr_fb_node.band
                if left_length is 0 and tail_length is 0 then
                    append("mpr_fb_new_rows", fill_row)
                else if left_length is 0 then
                    append("mpr_fb_new_rows", chain(fill_row, skip(mpr_fb_row, right_offset)))
                else if tail_length is 0 then
                    append("mpr_fb_new_rows", chain(take(mpr_fb_row, left_length), fill_row))
                else
                    append("mpr_fb_new_rows", chain(take(mpr_fb_row, left_length), fill_row, skip(mpr_fb_row, right_offset)))
                end
            else
                set mpr_fb_half to math.floor(mpr_fb_node.rows / 2)
                set mpr_fb_split to mpr_fb_half * row_length
                set mpr_fb_top to take(mpr_fb_node.band, mpr_fb_split)
                set mpr_fb_bottom to skip(mpr_fb_node.band, mpr_fb_split)
                append("mpr_fb_stack", {band: mpr_fb_bottom, rows: mpr_fb_node.rows - mpr_fb_half})
                append("mpr_fb_stack", {band: mpr_fb_top, rows: mpr_fb_half})
            end
        end
        while length(mpr_fb_new_rows) > 1
            set mpr_fb_next to []
            set mpr_fb_index to 0
            set mpr_fb_count to length(mpr_fb_new_rows)
            while mpr_fb_index < mpr_fb_count
                if mpr_fb_index + 1 < mpr_fb_count then
                    append("mpr_fb_next", chain(mpr_fb_new_rows[mpr_fb_index], mpr_fb_new_rows[mpr_fb_index + 1]))
                else
                    append("mpr_fb_next", mpr_fb_new_rows[mpr_fb_index])
                end
                set mpr_fb_index to mpr_fb_index + 2
            end
            set mpr_fb_new_rows to mpr_fb_next
        end
        give back mpr_fb_new_rows[0]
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
        set mpr_owner to _mpr_owner_for_buffer(buffer, owner)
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
        if not _mpr_lifecycle_key_valid(key) then
            _mpr_fail("buffer mutation capability is invalid")
        end
        _mpr_validate_buffer_handle(buffer)
        set mpr_le_owner to _mpr_owner_for_buffer(buffer, owner)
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
        if not _mpr_lifecycle_key_valid(key) then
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
        if not _mpr_lifecycle_key_valid(key) then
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
        set mpr_owner to _mpr_owner_for_buffer(buffer, owner)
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
        set mpr_batch_limit to mpr_pixel_count * MAX_BATCH_OVERDRAW
        if mpr_batch_limit < MAX_BATCH_MIN_ENTRIES then
            set mpr_batch_limit to MAX_BATCH_MIN_ENTRIES
        end
        if mpr_batch_limit > MAX_BATCH_ENTRIES then
            set mpr_batch_limit to MAX_BATCH_ENTRIES
        end
        if length(indexes) > mpr_batch_limit then
            _mpr_fail("indexes may contain at most " + to_text(mpr_batch_limit) + " entries for this buffer")
        end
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
        set mpr_batch_limit to mpr_pixel_count * MAX_BATCH_OVERDRAW
        if mpr_batch_limit < MAX_BATCH_MIN_ENTRIES then
            set mpr_batch_limit to MAX_BATCH_MIN_ENTRIES
        end
        if mpr_batch_limit > MAX_BATCH_ENTRIES then
            set mpr_batch_limit to MAX_BATCH_ENTRIES
        end
        if length(updates) > mpr_batch_limit then
            _mpr_fail("updates may contain at most " + to_text(mpr_batch_limit) + " entries for this buffer")
        end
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
        set mpr_td_new_buffer to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_new_buffer + 1
        try
            // Validate every caller input and both owner capability and background
            // before any quota recovery or registry mutation can occur.
            set mpr_width to _mpr_dimension(width, "buffer width")
            set mpr_height to _mpr_dimension(height, "buffer height")
            if mpr_width > math.floor(MAX_PIXELS / mpr_height) then
                _mpr_fail("buffer may contain at most " + to_text(MAX_PIXELS) + " pixels")
            end
            set mpr_owner_name_value to _mpr_owner_name(owner)
            set mpr_owner_existing to _mpr_raw_owner_entry(mpr_owner_name_value, _mpr_lifecycle_secret)
            set mpr_owner_is_new to yes
            if mpr_owner_existing is not nothing then
                set mpr_owner_is_new to no
            end
            set mpr_pixel_count to mpr_width * mpr_height
            set mpr_fill to [0, 0, 0]
            if background is not nothing then
                set mpr_fill to _mpr_color(background, "background color")
            end
            // Per-owner limits cannot be relieved by reclaiming other tenants, so
            // reject them before any reclamation preflight, clock sample, or
            // handle reservation.
            if mpr_owner_is_new is no then
                if mpr_owner_existing.buffers >= MAX_BUFFERS then
                    _mpr_fail("at most " + to_text(MAX_BUFFERS) + " live buffers are allowed for this owner")
                end
                if mpr_pixel_count > MAX_TOTAL_PIXELS - mpr_owner_existing.pixels then
                    _mpr_fail("total live pixels for this owner may not exceed " + to_text(MAX_TOTAL_PIXELS))
                end
            end
            // Sample and validate the clock before any state mutation; a stale
            // clock must fail closed without reclaiming scopes or consuming a
            // handle sequence number. The sampled clock commits only with the
            // final atomic buffer commit.
            set mpr_clock_sample to _mpr_clock_sample()
            set mpr_now_value to mpr_clock_sample.now_ms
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
                set mpr_reclaim_cutoff to _mpr_reclaim_cutoff(mpr_now_value, MAX_OWNER_IDLE_MILLISECONDS)
                set mpr_reclaim_candidates to []
                if mpr_reclaim_cutoff is not nothing then
                    set mpr_reclaim_candidates to _mpr_collect_idle_owners(mpr_reclaim_cutoff, mpr_owner_name_value, _mpr_lifecycle_secret)
                end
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
            // Build a complete transactional state plan: reclaim clears, handle
            // reservation, ledger counters, clock baseline, and index updates are
            // all computed and validated before any global is touched.
            set mpr_plan_state to {buckets: _mpr_buckets, owner_buckets: _mpr_owner_buckets, total_pixels: _mpr_total_pixels, live_buffers: _mpr_live_buffers, live_owner_scopes: _mpr_live_owner_scopes, legacy_owner_scopes: _mpr_legacy_owner_scopes, retired: _mpr_retired, retired_count: _mpr_retired_count, retired_owners: _mpr_retired_owners}
            for each mpr_reclaim_owner in mpr_reclaim_handles
                set mpr_plan_state to _mpr_clear_owner_scope_state(mpr_reclaim_owner, _mpr_lifecycle_secret, mpr_plan_state)
            end
            if mpr_owner_is_new is yes and mpr_plan_state.live_owner_scopes >= MAX_OWNER_SCOPES then
                _mpr_fail("at most " + to_text(MAX_OWNER_SCOPES) + " owner scopes are allowed")
            end
            if mpr_plan_state.live_buffers >= MAX_GLOBAL_BUFFERS then
                _mpr_fail("at most " + to_text(MAX_GLOBAL_BUFFERS) + " live buffers are allowed in total")
            end
            if mpr_pixel_count > MAX_GLOBAL_PIXELS - mpr_plan_state.total_pixels then
                _mpr_fail("total live pixels across owners may not exceed " + to_text(MAX_GLOBAL_PIXELS))
            end
            set mpr_handle_plan to _mpr_plan_new_handle(_mpr_lifecycle_secret)
            set mpr_handle to mpr_handle_plan.handle
            if mpr_owner_is_new is yes then
                set mpr_owner_record to {handle: mpr_owner_name_value, owner: mpr_owner_name_value, pixels: 0, buffers: 0, handles: [], touched: mpr_now_value}
            else
                set mpr_owner_record to {handle: mpr_owner_existing.handle, owner: mpr_owner_existing.owner, pixels: mpr_owner_existing.pixels, buffers: mpr_owner_existing.buffers, handles: mpr_owner_existing.handles, touched: mpr_owner_existing.touched}
            end
            set mpr_pixels to _mpr_repeat_values(mpr_fill, mpr_pixel_count)
            set mpr_next_id_value to _mpr_next_id + 1
            if not _mpr_is_whole(mpr_next_id_value) or mpr_next_id_value < 1 then
                _mpr_fail("buffer id counter is invalid")
            end
            if mpr_next_id_value > 9007199254740991 then
                _mpr_fail("buffer id counter exhausted")
            end
            set mpr_buffer to {id: _mpr_next_id, handle: mpr_handle, width: mpr_width, height: mpr_height, pixels: mpr_pixels, background: mpr_fill, owner: mpr_owner_name_value}
            set mpr_total_next to mpr_plan_state.total_pixels + mpr_pixel_count
            if mpr_total_next < 0 or mpr_total_next > MAX_GLOBAL_PIXELS then
                _mpr_fail("total live pixels across owners may not exceed " + to_text(MAX_GLOBAL_PIXELS))
            end
            set mpr_owner_next_handles to chain(mpr_owner_record.handles, [mpr_handle])
            set mpr_owner_next to {handle: mpr_owner_name_value, owner: mpr_owner_name_value, pixels: mpr_owner_record.pixels + mpr_pixel_count, buffers: mpr_owner_record.buffers + 1, handles: mpr_owner_next_handles, touched: mpr_now_value}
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
            set mpr_new_index to mpr_buffer.id
            set mpr_new_entry to {handle: mpr_handle, index: mpr_new_index, pixels: mpr_pixel_count, owner: mpr_owner_name_value, buffer: mpr_buffer}
            set mpr_base_buckets to mpr_plan_state.buckets
            if length(mpr_base_buckets) is 0 then
                set mpr_base_buckets to _mpr_empty_bucket_tree()
            end
            set mpr_new_buckets to _mpr_tree_put(mpr_base_buckets, mpr_handle, mpr_new_entry)
            set mpr_base_owner_buckets to mpr_plan_state.owner_buckets
            if length(mpr_base_owner_buckets) is 0 then
                set mpr_base_owner_buckets to _mpr_empty_bucket_tree()
            end
            set mpr_new_owner_buckets to _mpr_owner_tree_put(mpr_base_owner_buckets, mpr_owner_name_value, mpr_owner_next)
            // Commit every state transition together; no failure path remains.
            set mpr_next_live_scopes to mpr_plan_state.live_owner_scopes
            set mpr_next_legacy_scopes to mpr_plan_state.legacy_owner_scopes
            if mpr_owner_is_new is yes then
                set mpr_next_live_scopes to mpr_next_live_scopes + 1
                if not _mpr_is_uuid_shaped(mpr_owner_name_value) then
                    set mpr_next_legacy_scopes to mpr_next_legacy_scopes + 1
                end
            end
            set mpr_final_state to {buckets: mpr_new_buckets, owner_buckets: mpr_new_owner_buckets, total_pixels: mpr_total_next, live_buffers: mpr_plan_state.live_buffers + 1, live_owner_scopes: mpr_next_live_scopes, legacy_owner_scopes: mpr_next_legacy_scopes, retired: mpr_plan_state.retired, retired_count: mpr_plan_state.retired_count, retired_owners: mpr_plan_state.retired_owners}
            _mpr_commit_state(mpr_final_state, _mpr_lifecycle_secret)
            set _mpr_next_id to mpr_next_id_value
            set _mpr_next_handle_seq to mpr_handle_plan.next_handle_seq
            set _mpr_next_handle_hex to mpr_handle_plan.next_handle_hex
            _mpr_commit_clock(mpr_clock_sample, _mpr_lifecycle_secret)
            give back _mpr_copy_buffer(mpr_buffer)
        finally
            set _mpr_trusted_depth to mpr_td_new_buffer
        end
    end
    to set_pixel(buffer, x, y, color, owner)
        set mpr_td_set_pixel to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_set_pixel + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
            set mpr_index_buf to _mpr_find_index(buffer, owner)
            set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
            set mpr_x to _mpr_coord(x, "pixel x")
            set mpr_y to _mpr_coord(y, "pixel y")
            set mpr_color_value to _mpr_color(color, "pixel color")
            if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
                _mpr_fail("pixel coordinate is outside the buffer")
            end
            _mpr_touch_owner(mpr_owner_value, _mpr_lifecycle_secret)
            give back _mpr_plot(mpr_buffer, mpr_x, mpr_y, mpr_color_value, mpr_index_buf, owner)
        finally
            set _mpr_trusted_depth to mpr_td_set_pixel
        end
    end
    to set_pixels(buffer, entries, owner)
        set mpr_td_set_pixels to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_set_pixels + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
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
            _mpr_touch_owner(mpr_owner_value, _mpr_lifecycle_secret)
            give back _mpr_plot_colors(mpr_buffer, mpr_updates, mpr_index_buf, owner)
        finally
            set _mpr_trusted_depth to mpr_td_set_pixels
        end
    end
    to fill_rect(buffer, x, y, width, height, color, owner)
        set mpr_td_fill_rect to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_fill_rect + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
            set mpr_index_buf to _mpr_find_index(buffer, owner)
            set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
            _mpr_assert_canvas_shape(mpr_buffer)
            set mpr_x to _mpr_coord(x, "rect x")
            set mpr_y to _mpr_coord(y, "rect y")
            set mpr_width to _mpr_extent(width, "rect width")
            set mpr_height to _mpr_extent(height, "rect height")
            set mpr_color_value to _mpr_color(color, "fill color")
            _mpr_touch_owner(mpr_owner_value, _mpr_lifecycle_secret)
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
            set mpr_prefix_end to mpr_top * mpr_row_length
            set mpr_suffix_start to mpr_bottom * mpr_row_length
            set mpr_band_height to mpr_bottom - mpr_top
            set mpr_band_length to mpr_band_height * mpr_row_length
            set mpr_suffix_length to length(mpr_buffer.pixels) - mpr_suffix_start
            set mpr_fill_span to _mpr_repeat_values(mpr_color_value, mpr_right - mpr_left)
            if mpr_left is 0 and mpr_right is mpr_buffer.width then
                set mpr_prefix to []
                if mpr_prefix_end > 0 then
                    set mpr_prefix to take(mpr_buffer.pixels, mpr_prefix_end)
                end
                set mpr_suffix to []
                if mpr_suffix_length > 0 then
                    set mpr_suffix to skip(mpr_buffer.pixels, mpr_suffix_start)
                end
                set mpr_band to _mpr_repeat_values(mpr_fill_span, mpr_band_height)
                if mpr_prefix_end is 0 then
                    if mpr_suffix_length is 0 then
                        set mpr_new_pixels to mpr_band
                    else
                        set mpr_new_pixels to chain(mpr_band, mpr_suffix)
                    end
                else if mpr_suffix_length is 0 then
                    set mpr_new_pixels to chain(mpr_prefix, mpr_band)
                else
                    set mpr_new_pixels to chain(mpr_prefix, mpr_band, mpr_suffix)
                end
            else
                // Preserve untouched outer rows as prefix/suffix slices and
                // rebuild only the touched row band. Each touched row replaces
                // just its horizontal fill span; canvas columns are never
                // scanned in Redblue-level loops.
                set mpr_prefix to []
                if mpr_prefix_end > 0 then
                    set mpr_prefix to take(mpr_buffer.pixels, mpr_prefix_end)
                end
                set mpr_suffix to []
                if mpr_suffix_length > 0 then
                    set mpr_suffix to skip(mpr_buffer.pixels, mpr_suffix_start)
                end
                if mpr_prefix_end is 0 and mpr_suffix_length is 0 then
                    set mpr_band to mpr_buffer.pixels
                else if mpr_prefix_end is 0 then
                    set mpr_band to take(mpr_buffer.pixels, mpr_band_length)
                else if mpr_suffix_length is 0 then
                    set mpr_band to skip(mpr_buffer.pixels, mpr_prefix_end)
                else if mpr_suffix_length <= mpr_prefix_end then
                    set mpr_band_source to skip(mpr_buffer.pixels, mpr_prefix_end)
                    set mpr_band to take(mpr_band_source, mpr_band_length)
                else
                    set mpr_band_source to take(mpr_buffer.pixels, mpr_suffix_start)
                    set mpr_band to skip(mpr_band_source, mpr_prefix_end)
                end
                set mpr_left_len to mpr_left * 3
                set mpr_right_offset to mpr_right * 3
                set mpr_tail_len to (mpr_buffer.width - mpr_right) * 3
                set mpr_fill_row to _mpr_repeat_values(mpr_fill_span, 1)
                set mpr_new_band to _mpr_fill_band_rows(mpr_band, mpr_band_height, mpr_row_length, mpr_left_len, mpr_fill_row, mpr_right_offset, mpr_tail_len)
                if mpr_prefix_end is 0 then
                    if mpr_suffix_length is 0 then
                        set mpr_new_pixels to mpr_new_band
                    else
                        set mpr_new_pixels to chain(mpr_new_band, mpr_suffix)
                    end
                else if mpr_suffix_length is 0 then
                    set mpr_new_pixels to chain(mpr_prefix, mpr_new_band)
                else
                    set mpr_new_pixels to chain(mpr_prefix, mpr_new_band, mpr_suffix)
                end
            end
            if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
                _mpr_fail("buffer pixel count changed unexpectedly")
            end
            set mpr_stored to {id: mpr_buffer.id, handle: mpr_buffer.handle, width: mpr_buffer.width, height: mpr_buffer.height, pixels: mpr_new_pixels, background: _mpr_copy_values(mpr_buffer.background), owner: mpr_buffer.owner}
            _mpr_set_buffer_at(mpr_index_buf, mpr_stored, _mpr_lifecycle_secret)
            give back _mpr_copy_buffer(mpr_stored)
        finally
            set _mpr_trusted_depth to mpr_td_fill_rect
        end
    end
    to _mpr_line_point(x0, y0, dx, dy, sx, sy, x_major, step)
        set mpr_lp_x0 to _mpr_coord(x0, "line x0")
        set mpr_lp_y0 to _mpr_coord(y0, "line y0")
        set mpr_lp_dx to _mpr_line_extent(dx, "line dx")
        set mpr_lp_dy to _mpr_line_extent(dy, "line dy")
        set mpr_lp_sx to _mpr_int(sx, "line step x")
        if mpr_lp_sx < -1 or mpr_lp_sx > 1 then
            _mpr_fail("line step x is invalid")
        end
        set mpr_lp_sy to _mpr_int(sy, "line step y")
        if mpr_lp_sy < -1 or mpr_lp_sy > 1 then
            _mpr_fail("line step y is invalid")
        end
        if x_major is not yes and x_major is not no then
            _mpr_fail("line major axis flag is invalid")
        end
        set mpr_lp_step to _mpr_line_extent(step, "line step")
        if x_major is yes then
            set mpr_px to mpr_lp_x0 + mpr_lp_sx * mpr_lp_step
            set mpr_py to mpr_lp_y0
            if mpr_lp_dx > 0 then
                set mpr_py to mpr_lp_y0 + mpr_lp_sy * math.floor((2 * mpr_lp_dy * mpr_lp_step + mpr_lp_dx - 1) / (2 * mpr_lp_dx))
            end
            give back {x: mpr_px, y: mpr_py}
        end
        set mpr_py to mpr_lp_y0 + mpr_lp_sy * mpr_lp_step
        set mpr_px to mpr_lp_x0
        if mpr_lp_dy > 0 then
            set mpr_px to mpr_lp_x0 + mpr_lp_sx * math.floor((2 * mpr_lp_dx * mpr_lp_step + mpr_lp_dy - 1) / (2 * mpr_lp_dy))
        end
        give back {x: mpr_px, y: mpr_py}
    end
    to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, step, axis)
        if axis is not "x" and axis is not "y" then
            _mpr_fail("line axis is invalid")
        end
        set mpr_point to _mpr_line_point(x0, y0, dx, dy, sx, sy, x_major, step)
        if axis is "x" then
            give back mpr_point.x
        end
        give back mpr_point.y
    end
    to _mpr_axis_span(x0, y0, dx, dy, sx, sy, x_major, steps, axis, low, high)
        set mpr_as_x0 to _mpr_coord(x0, "line x0")
        set mpr_as_y0 to _mpr_coord(y0, "line y0")
        set mpr_as_dx to _mpr_line_extent(dx, "line dx")
        set mpr_as_dy to _mpr_line_extent(dy, "line dy")
        set mpr_as_sx to _mpr_int(sx, "line step x")
        if mpr_as_sx < -1 or mpr_as_sx > 1 then
            _mpr_fail("line step x is invalid")
        end
        set mpr_as_sy to _mpr_int(sy, "line step y")
        if mpr_as_sy < -1 or mpr_as_sy > 1 then
            _mpr_fail("line step y is invalid")
        end
        if x_major is not yes and x_major is not no then
            _mpr_fail("line major axis flag is invalid")
        end
        set mpr_as_steps to _mpr_line_extent(steps, "line steps")
        if axis is not "x" and axis is not "y" then
            _mpr_fail("line axis is invalid")
        end
        set mpr_as_low to _mpr_coord(low, "line span low")
        set mpr_as_high to _mpr_coord(high, "line span high")
        set mpr_first_coord to _mpr_line_coord(mpr_as_x0, mpr_as_y0, mpr_as_dx, mpr_as_dy, mpr_as_sx, mpr_as_sy, x_major, 0, axis)
        set mpr_last_coord to _mpr_line_coord(mpr_as_x0, mpr_as_y0, mpr_as_dx, mpr_as_dy, mpr_as_sx, mpr_as_sy, x_major, mpr_as_steps, axis)
        set mpr_rising to yes
        if mpr_first_coord > mpr_last_coord then
            set mpr_rising to no
        end
        set mpr_low_target to mpr_as_low
        set mpr_high_target to mpr_as_high
        if mpr_rising is no then
            set mpr_low_target to 0 - mpr_as_high
            set mpr_high_target to 0 - mpr_as_low
        end
        set mpr_lo to 0
        set mpr_hi to mpr_as_steps
        set mpr_first to mpr_as_steps + 1
        while mpr_lo <= mpr_hi
            set mpr_mid to math.floor((mpr_lo + mpr_hi) / 2)
            set mpr_value to _mpr_line_coord(mpr_as_x0, mpr_as_y0, mpr_as_dx, mpr_as_dy, mpr_as_sx, mpr_as_sy, x_major, mpr_mid, axis)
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
        set mpr_hi to mpr_as_steps
        set mpr_last to -1
        while mpr_lo <= mpr_hi
            set mpr_mid to math.floor((mpr_lo + mpr_hi) / 2)
            set mpr_value to _mpr_line_coord(mpr_as_x0, mpr_as_y0, mpr_as_dx, mpr_as_dy, mpr_as_sx, mpr_as_sy, x_major, mpr_mid, axis)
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
        set mpr_td_draw_line to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_draw_line + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
            set mpr_index_buf to _mpr_find_index(buffer, owner)
            set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
            _mpr_assert_canvas_shape(mpr_buffer)
            set mpr_start_x to _mpr_coord(x0, "line x0")
            set mpr_start_y to _mpr_coord(y0, "line y0")
            set mpr_end_x to _mpr_coord(x1, "line x1")
            set mpr_end_y to _mpr_coord(y1, "line y1")
            set mpr_color_value to _mpr_color(color, "line color")
            _mpr_touch_owner(mpr_owner_value, _mpr_lifecycle_secret)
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
        finally
            set _mpr_trusted_depth to mpr_td_draw_line
        end
    end
    to get_pixel(buffer, x, y, owner)
        set mpr_td_get_pixel to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_get_pixel + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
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
            _mpr_touch_owner(mpr_owner_value, _mpr_lifecycle_secret)
            give back {r: mpr_red, g: mpr_green, b: mpr_blue}
        finally
            set _mpr_trusted_depth to mpr_td_get_pixel
        end
    end
    to buffer_width(buffer, owner)
        set mpr_td_buffer_width to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_buffer_width + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
            set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
            _mpr_assert_canvas_shape(mpr_buffer)
            _mpr_touch_owner(mpr_owner_value, _mpr_lifecycle_secret)
            give back mpr_buffer.width
        finally
            set _mpr_trusted_depth to mpr_td_buffer_width
        end
    end
    to buffer_height(buffer, owner)
        set mpr_td_buffer_height to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_buffer_height + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
            set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
            _mpr_assert_canvas_shape(mpr_buffer)
            _mpr_touch_owner(mpr_owner_value, _mpr_lifecycle_secret)
            give back mpr_buffer.height
        finally
            set _mpr_trusted_depth to mpr_td_buffer_height
        end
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
        set mpr_td_to_ppm to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_to_ppm + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
            set mpr_buffer to _mpr_raw_live_buffer(buffer, owner, _mpr_lifecycle_secret)
            set mpr_exported to _mpr_ppm_export(mpr_buffer)
            _mpr_touch_owner(mpr_owner_value, _mpr_lifecycle_secret)
            give back mpr_exported
        finally
            set _mpr_trusted_depth to mpr_td_to_ppm
        end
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
        set mpr_td_delete_buffer to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_delete_buffer + 1
        try
            set mpr_owner_value to _mpr_owner_for_buffer(buffer, owner)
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
            // Build the complete retirement + ledger transition as one pure
            // plan before mutating any global, matching new_buffer's atomic
            // commit discipline and guarding every scope counter.
            set mpr_retire_plan to _mpr_retire_plan_many({buckets: _mpr_buckets, retired: _mpr_retired, count: _mpr_retired_count, owners: _mpr_retired_owners}, [{handle: mpr_buffer.handle, owner: mpr_owner_value}], _mpr_lifecycle_secret)
            set mpr_live_buffers_next to _mpr_live_buffers - 1
            if mpr_live_buffers_next < 0 then
                _mpr_fail("buffer allocation ledger is inconsistent")
            end
            set mpr_live_scopes_next to _mpr_live_owner_scopes
            set mpr_legacy_scopes_next to _mpr_legacy_owner_scopes
            if mpr_owner_buffers_next is 0 then
                set mpr_live_scopes_next to _mpr_live_owner_scopes - 1
                if mpr_live_scopes_next < 0 then
                    _mpr_fail("buffer owner ledger is inconsistent")
                end
                if not _mpr_is_uuid_shaped(mpr_owner_value) then
                    set mpr_legacy_scopes_next to _mpr_legacy_owner_scopes - 1
                    if mpr_legacy_scopes_next < 0 then
                        _mpr_fail("buffer owner ledger is inconsistent")
                    end
                end
            end
            set mpr_final_state to {buckets: mpr_new_buckets, owner_buckets: mpr_new_owner_buckets, total_pixels: mpr_total_next, live_buffers: mpr_live_buffers_next, live_owner_scopes: mpr_live_scopes_next, legacy_owner_scopes: mpr_legacy_scopes_next, retired: mpr_retire_plan.retired, retired_count: mpr_retire_plan.count, retired_owners: mpr_retire_plan.owners}
            _mpr_commit_state(mpr_final_state, _mpr_lifecycle_secret)
            give back nothing
        finally
            set _mpr_trusted_depth to mpr_td_delete_buffer
        end
    end
    to clear_buffers(owner)
        set mpr_td_clear_buffers to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_clear_buffers + 1
        try
            // Destruction always requires an authenticated explicit owner
            // capability. Omitted owners cannot wipe the shared implicit default
            // scope, and literal labels such as "default" never authenticate.
            if owner is nothing then
                _mpr_fail("owner capability is invalid")
            end
            set mpr_owner_value to _mpr_owner_name(owner)
            _mpr_clear_owner_scope(mpr_owner_value, _mpr_lifecycle_secret)
            give back nothing
        finally
            set _mpr_trusted_depth to mpr_td_clear_buffers
        end
    end
    to revoke_owner(owner)
        set mpr_td_revoke_owner to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_revoke_owner + 1
        try
            if not is_text(owner) then
                _mpr_fail("owner must be non-empty text")
            end
            if length(owner) is 0 or length(owner) > MAX_OWNER_LENGTH then
                _mpr_fail("owner must be between 1 and " + to_text(MAX_OWNER_LENGTH) + " characters")
            end
            // Revocation preflight verifies the signature (which already enforces
            // exact UUID shape) so a repeated revocation of an already-revoked
            // capability remains an idempotent no-op instead of being
            // misclassified as a forged token.
            if not _mpr_owner_signature_valid_sealed(owner, _mpr_lifecycle_secret) then
                _mpr_fail("owner capability is invalid")
            end
            // Plan before touching buffers so repeated revocation is an exact
            // idempotent no-op and all mutations remain atomic.
            set mpr_revoke_plan to _mpr_revoked_owner_plan_sealed(owner, _mpr_lifecycle_secret)
            if mpr_revoke_plan.found then
                give back nothing
            end
            if mpr_revoke_plan.overflow then
                _mpr_fail("owner revocation capacity exhausted")
            end
            _mpr_clear_owner_scope(owner, _mpr_lifecycle_secret)
            set _mpr_revoked_owners to mpr_revoke_plan.next
            set _mpr_revoked_owner_count to _mpr_revoked_owner_count + 1
            give back nothing
        finally
            set _mpr_trusted_depth to mpr_td_revoke_owner
        end
    end
    to recover_owner_epoch(owner)
        set mpr_td_recover_owner_epoch to _mpr_trusted_depth
        set _mpr_trusted_depth to mpr_td_recover_owner_epoch + 1
        try
            // Authenticated capacity-pressure recovery. The caller must present a
            // currently valid, unrevoked owner capability (forged, empty, omitted,
            // or revoked tokens fail closed). Recovery is only available while a
            // bounded global quota is exhausted, so it cannot be used for
            // arbitrary token invalidation during normal operation. It clears all
            // owner scopes and rotates the HMAC epoch/key together so old revoked
            // and unrevoked capabilities are permanently invalid, revocation page
            // capacity is fresh, and a new capability is returned.
            if owner is nothing then
                _mpr_fail("owner capability is invalid")
            end
            _mpr_owner_name(owner)
            set mpr_recover_pressure to no
            if length(_mpr_revoked_owners) >= MAX_REVOKED_PAGES then
                set mpr_recover_pressure to yes
            end
            if _mpr_live_owner_scopes >= MAX_OWNER_SCOPES then
                set mpr_recover_pressure to yes
            end
            if _mpr_live_buffers >= MAX_GLOBAL_BUFFERS then
                set mpr_recover_pressure to yes
            end
            if _mpr_total_pixels >= MAX_GLOBAL_PIXELS then
                set mpr_recover_pressure to yes
            end
            if mpr_recover_pressure is no then
                _mpr_fail("owner epoch recovery requires capacity pressure")
            end
            // Precompute the complete scope clear, epoch rotation, new key
            // pads, and fresh capability before committing anything. Any
            // failure in planning leaves every live tenant and old epoch
            // capability intact, and the commit cannot fail midway.
            set mpr_recover_state to _mpr_plan_owner_epoch_reset(_mpr_lifecycle_secret)
            set mpr_recover_plan to _mpr_epoch_rotation_plan(_mpr_lifecycle_secret, yes)
            _mpr_commit_state(mpr_recover_state, _mpr_lifecycle_secret)
            _mpr_apply_epoch_plan(mpr_recover_plan, _mpr_lifecycle_secret)
            give back mpr_recover_plan.token
        finally
            set _mpr_trusted_depth to mpr_td_recover_owner_epoch
        end
    end
    export new_owner, new_buffer, set_pixel, set_pixels, fill_rect, draw_line, to_ppm, get_pixel, buffer_width, buffer_height, delete_buffer, clear_buffers, revoke_owner, reclaim_idle_buffers, recover_owner_epoch
end
