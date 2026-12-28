// media_mp4_box - pure Redblue ISO base media file format (ISO BMFF) boxes.
//
// The wire format follows ISO/IEC 14496-12 (ISO base media file format). A box
// starts with a 32-bit big-endian size and a four-byte type. When the 32-bit
// size is 1 an unsigned 64-bit "largesize" follows the type. A size of 0 means
// the box extends to the end of its parent (the end of the file at top level).
// A type of "uuid" adds a 16-byte extended type after the size field(s), and a
// full box stores a 1-byte version plus a 24-bit flags field at the start of
// its payload.
//
// Every read is bounds checked against the supplied byte buffer and against an
// optional parent limit, so malformed input can never read past the buffer.
// All input is treated as bytes: text is UTF-8 encoded and byte lists are
// validated element by element. There are no host FFI shims or dependencies.
//
// Concurrency contract: the module-global tables in this module (source
// handles, iteration contexts, tombstones, revocation ledger, and capability
// issuance accounting) are mutable host state with no internal locking. The
// host MUST call this module from a single serialized execution context at a
// time (one invocation at a time, or an external mutex around every exported
// call). Concurrent calls are unsupported because accounting, eviction-free
// admission, and revocation updates would otherwise race.
module media_mp4_box
    to _mmb_xor8(left, right)
        set mmb_x8_a to left % 256
        set mmb_x8_b to right % 256
        give back (mmb_x8_a + mmb_x8_b) % 2 + ((math.floor(mmb_x8_a / 2) + math.floor(mmb_x8_b / 2)) % 2) * 2 + ((math.floor(mmb_x8_a / 4) + math.floor(mmb_x8_b / 4)) % 2) * 4 + ((math.floor(mmb_x8_a / 8) + math.floor(mmb_x8_b / 8)) % 2) * 8 + ((math.floor(mmb_x8_a / 16) + math.floor(mmb_x8_b / 16)) % 2) * 16 + ((math.floor(mmb_x8_a / 32) + math.floor(mmb_x8_b / 32)) % 2) * 32 + ((math.floor(mmb_x8_a / 64) + math.floor(mmb_x8_b / 64)) % 2) * 64 + ((math.floor(mmb_x8_a / 128) + math.floor(mmb_x8_b / 128)) % 2) * 128
    end

    to _mmb_new_bucket_table()
        set mmb_nbt_buckets to []
        set mmb_nbt_index to 0
        while mmb_nbt_index < 64
            set mmb_nbt_buckets to push(mmb_nbt_buckets, [])
            set mmb_nbt_index to mmb_nbt_index + 1
        end
        give back mmb_nbt_buckets
    end

    set _mmb_zero to decimal.from_text("0")
    set _mmb_one to decimal.from_text("1")
    set _mmb_255 to decimal.from_text("255")
    set _mmb_256 to decimal.from_text("256")
    set _mmb_safe_max to decimal.from_text("9007199254740991")
    set _mmb_u64_max to decimal.from_text("18446744073709551615")
    // Decimal hardening bounds. Every caller-supplied Decimal is rejected by
    // magnitude or by non-zero fractional magnitude before any modulo,
    // ordering arithmetic, or to_text conversion can force host work
    // proportional to an attacker-controlled exponent/coefficient. The upper
    // bound is the largest coefficient this runtime can hold, which still
    // lets range validation report precise u64 overflow; the lower bound is
    // the smallest non-zero Decimal scale.
    set _mmb_decimal_bound to decimal.from_text("100000000000000000000000000000000000000")
    set _mmb_decimal_tiny to decimal.from_text("0.000000000000000001")
    // Host Decimals are bounded to 18 fractional places and the magnitude
    // bound above, so a valid canonical text form is at most 39 integer digits
    // plus sign, point, and 18 fractional digits. Reject longer or scientific
    // spellings before modulo/whole-number arithmetic so a pathological
    // coefficient or exponent can never drive host work.
    set _mmb_max_decimal_text_chars to 64
    // Compatibility cap: small payloads keep the eager list-valued payload
    // field used by existing callers, while large payloads are exposed as
    // lazy views so parsing a huge mdat cannot copy the whole file.
    set _mmb_max_eager to 4096
    set _mmb_preview_bytes to 64
    // Bounded default for list-returning iteration. Use iter_boxes_page for
    // streaming traversal beyond this cap.
    set _mmb_max_iter_boxes to 4096
    set _mmb_max_page_boxes to 4096
    // Implicit payload_slice ranges are capped so a lazy mdat cannot be
    // materialised by accident; callers must pass an explicit bounded range
    // or use payload_page for streaming.
    set _mmb_max_default_slice to 4096
    // Hard cap for every list-returning payload slice, including explicit
    // ranges. Larger ranges must be streamed with payload_page.
    set _mmb_max_slice_bytes to 4096
    set _mmb_max_page_bytes to 65536
    // Trusted iteration contexts are registered here at creation time. A
    // caller-supplied record that merely claims kind=iter_context is never
    // trusted; it is revalidated like any other source record.
    set _mmb_contexts to []
    set _mmb_context_bytes to 0
    set _mmb_next_context_id to 1
    // Released context ids/secrets are tombstoned so a replay of a released
    // handle is reported as released instead of being treated as an unknown
    // fresh record, and so a released id can never be revived. The ring is
    // bounded; the oldest tombstones age out.
    set _mmb_context_tombstones to []
    set _mmb_max_context_tombstones to 256
    // Both active-resource tables hold at most 128 entries. Saturation is
    // non-lossy: registration fails closed instead of silently destroying a
    // live entry owned by this caller or another tenant.
    set _mmb_max_contexts to 128
    // Text numbers must be canonical decimal digits. This keeps exponent,
    // sign, whitespace, and locale spellings out of the exact-integer path.
    set _mmb_max_numeric_text to 32
    // Opaque source handles retain the already validated backing buffer for
    // repeated payload/page reads. Both entry count and retained bytes are
    // bounded, and release_source_handle can free a handle explicitly.
    set _mmb_source_handles to []
    set _mmb_source_handle_bytes to 0
    set _mmb_max_source_handles to 128
    // Every public buffer entry point rejects oversized input before it is
    // converted to bytes or validated element by element, so a caller cannot
    // force a full conversion/validation pass (or multibyte UTF-8
    // amplification) on data that could never be retained anyway.
    set _mmb_max_input_bytes to 33554432
    // Owner capability tokens/labels are retained alongside a payload but are
    // accounted against a separate fixed overhead reserve. This keeps the
    // advertised 32 MiB payload cap reachable even when the default owner or a
    // capability owner adds metadata to the entry, without letting metadata
    // grow without bound (128 entries * bounded token/label fields fit well
    // within 64 KiB).
    set _mmb_owner_overhead_reserve to 65536
    set _mmb_max_source_handle_bytes to _mmb_max_input_bytes + _mmb_owner_overhead_reserve
    set _mmb_max_context_bytes to _mmb_max_input_bytes + _mmb_owner_overhead_reserve
    // Per-owner quotas reserve capacity so one tenant cannot squat the global
    // handle/context tables or permanently block another tenant. The byte
    // quota also includes the overhead reserve so one tenant can retain a
    // single maximum-size payload.
    set _mmb_max_owner_source_handles to 32
    set _mmb_max_owner_source_handle_bytes to _mmb_max_input_bytes + _mmb_owner_overhead_reserve
    set _mmb_max_owner_contexts to 16
    set _mmb_max_owner_context_bytes to _mmb_max_input_bytes + _mmb_owner_overhead_reserve
    // Unforgeable owner capabilities. Ownership is capability-only: every
    // retained resource owner is either the module-private default owner or a
    // record carrying an authenticated self-contained token minted by
    // create_owner_capability. Plain text is never accepted as an owner.
    // Owner ids are random 128-bit hex values instead of a monotonic counter,
    // so capability issuance can never permanently exhaust an id space.
    // Per-label issuance quotas bound one tenant's minting rate while a
    // bounded ring of label counters keeps fresh tenants admissible.
    set _mmb_max_capabilities_per_tenant to 64
    set _mmb_max_capability_labels to 256
    // Redblue module initialization cannot call a module function, so the
    // fixed 64-bucket table is materialised as a literal. Each table is
    // immutable and updated functionally, so sharing this initial value is safe.
    set _mmb_empty_bucket_table to [[], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], []]
    set _mmb_cap_issue_buckets to _mmb_empty_bucket_table
    set _mmb_cap_issue_queue to []
    set _mmb_cap_issue_head to 0
    // Explicit revocations are durable and bounded globally and per tenant.
    // Entries are stored in 64 hash buckets keyed by owner-id prefix and
    // labeled with the authenticated label digest; insertion is O(1) bucket
    // append instead of rebuilding a sorted ledger. Per-label counts are also
    // bucketed so one label cannot consume the whole revocation ledger.
    set _mmb_revoked_buckets to _mmb_empty_bucket_table
    set _mmb_revoked_count to 0
    // FIFO admission queue for the bounded durable revocation ledger. When
    // full, the oldest revocation entry is evicted so unauthenticated floods
    // can never make legitimate revocation fail closed.
    set _mmb_revoked_queue to []
    set _mmb_revoked_queue_head to 0
    set _mmb_revocation_counts to _mmb_empty_bucket_table
    set _mmb_max_revoked_capabilities to 16384
    set _mmb_max_revoked_per_tenant to 64
    // Bound stored capability labels.
    set _mmb_max_owner_text_bytes to 128
    set _mmb_max_owner_label_bytes to 128
    // Bound constant-time text comparisons. All generated tokens/ids/proofs
    // are far below this; rejecting oversized inputs before conversion stops
    // callers from amplifying CPU/memory across per-entry lookup loops.
    set _mmb_max_compare_text_chars to 256
    // Capability tokens are moc-<id>-<64 hex label digest>-<64 hex mac>, i.e.
    // at most 154 characters, so the shared token bound must cover that.
    set _mmb_max_token_chars to 192
    // Per-iteration-handle boundary state is capped so arbitrarily long
    // streaming cannot grow offset memory without bound.
    set _mmb_max_cursor_offsets to 128
    set _mmb_max_cursor_walk_boxes to 256
    // Verify the host randomness contract before any key material is minted.
    // uuid_generate() is this module's only randomness source and the host's
    // CSPRNG is explicitly trusted: this probe cannot prove cryptographic
    // unpredictability, but it fails closed for fixed, non-advancing,
    // malformed, or trivially counter-sequenced generators. We sample several
    // canonical version-4 UUIDs, require all to be distinct, require every
    // byte position to vary (excluding only the fixed canonical bit patterns),
    // and require aggregate byte diversity, so deterministic sequences that
    // merely increment a suffix or reuse a template are rejected before any
    // owner token, MAC key, or provenance proof is minted.
    to _mmb_uuid_text_canonical_v4(value)
        if not is_text(value) or length(value) is not 36 then
            give back no
        end
        set mmb_ucv_bytes to bytes.from_text(value)
        if length(mmb_ucv_bytes) is not 36 then
            give back no
        end
        set mmb_ucv_index to 0
        while mmb_ucv_index < 36
            set mmb_ucv_byte to mmb_ucv_bytes[mmb_ucv_index]
            if mmb_ucv_index is 8 or mmb_ucv_index is 13 or mmb_ucv_index is 18 or mmb_ucv_index is 23 then
                if mmb_ucv_byte is not 45 then
                    give back no
                end
            else if mmb_ucv_index is 14 then
                if mmb_ucv_byte is not 52 then
                    give back no
                end
            else if mmb_ucv_index is 19 then
                if mmb_ucv_byte is not 56 and mmb_ucv_byte is not 57 and mmb_ucv_byte is not 97 and mmb_ucv_byte is not 98 then
                    give back no
                end
            else if mmb_ucv_byte < 48 or (mmb_ucv_byte > 57 and mmb_ucv_byte < 97) or mmb_ucv_byte > 102 then
                give back no
            end
            set mmb_ucv_index to mmb_ucv_index + 1
        end
        give back yes
    end

    to _mmb_validate_uuid_probe(samples)
        if not is_list(samples) or length(samples) is not 8 then
            give back no
        end
        set mmb_vup_seen to []
        for each mmb_vup_value in samples
            if _mmb_uuid_text_canonical_v4(mmb_vup_value) is not yes then
                give back no
            end
            for each mmb_vup_known in mmb_vup_seen
                if mmb_vup_known is mmb_vup_value then
                    give back no
                end
            end
            set mmb_vup_seen to push(mmb_vup_seen, mmb_vup_value)
        end
        // Decode the canonical hex text into the 16 raw UUID bytes.
        set mmb_vup_raw_samples to []
        for each mmb_vup_sample in samples
            set mmb_vup_text_bytes to bytes.from_text(mmb_vup_sample)
            set mmb_vup_raw to []
            set mmb_vup_i to 0
            while mmb_vup_i < 36
                if mmb_vup_i is not 8 and mmb_vup_i is not 13 and mmb_vup_i is not 18 and mmb_vup_i is not 23 then
                    set mmb_vup_h1 to mmb_vup_text_bytes[mmb_vup_i]
                    set mmb_vup_h2 to mmb_vup_text_bytes[mmb_vup_i + 1]
                    if mmb_vup_h1 >= 48 and mmb_vup_h1 <= 57 then
                        set mmb_vup_h1 to mmb_vup_h1 - 48
                    else
                        set mmb_vup_h1 to mmb_vup_h1 - 87
                    end
                    if mmb_vup_h2 >= 48 and mmb_vup_h2 <= 57 then
                        set mmb_vup_h2 to mmb_vup_h2 - 48
                    else
                        set mmb_vup_h2 to mmb_vup_h2 - 87
                    end
                    set mmb_vup_raw to push(mmb_vup_raw, mmb_vup_h1 * 16 + mmb_vup_h2)
                    set mmb_vup_i to mmb_vup_i + 2
                else
                    set mmb_vup_i to mmb_vup_i + 1
                end
            end
            set mmb_vup_raw_samples to push(mmb_vup_raw_samples, mmb_vup_raw)
        end
        // Every UUID byte position must show variation across the sample.
        // Version high nibble (byte 6) still varies in its low nibble and
        // variant byte 8 varies in its low six bits, so no position may be
        // constant.
        set mmb_vup_pos to 0
        while mmb_vup_pos < 16
            set mmb_vup_values to []
            for each mmb_vup_raw in mmb_vup_raw_samples
                set mmb_vup_byte to mmb_vup_raw[mmb_vup_pos]
                set mmb_vup_duplicate to no
                for each mmb_vup_existing in mmb_vup_values
                    if mmb_vup_existing is mmb_vup_byte then
                        set mmb_vup_duplicate to yes
                    end
                end
                if mmb_vup_duplicate is no then
                    set mmb_vup_values to push(mmb_vup_values, mmb_vup_byte)
                end
            end
            if length(mmb_vup_values) < 2 then
                give back no
            end
            set mmb_vup_pos to mmb_vup_pos + 1
        end
        // Aggregate raw byte diversity rejects counters embedded in a fixed
        // template even when a few suffix positions change.
        set mmb_vup_all to []
        for each mmb_vup_raw in mmb_vup_raw_samples
            for each mmb_vup_byte in mmb_vup_raw
                set mmb_vup_found to no
                for each mmb_vup_existing in mmb_vup_all
                    if mmb_vup_existing is mmb_vup_byte then
                        set mmb_vup_found to yes
                    end
                end
                if mmb_vup_found is no then
                    set mmb_vup_all to push(mmb_vup_all, mmb_vup_byte)
                end
            end
        end
        if length(mmb_vup_all) < 32 then
            give back no
        end
        give back yes
    end

    set _mmb_uuid_probe_samples to []
    set mmb_uuid_probe_index to 0
    while mmb_uuid_probe_index < 8
        set _mmb_uuid_probe_samples to push(_mmb_uuid_probe_samples, uuid_generate())
        set mmb_uuid_probe_index to mmb_uuid_probe_index + 1
    end
    if _mmb_validate_uuid_probe(_mmb_uuid_probe_samples) is not yes then
        assert(no, "media_mp4_box: uuid_generate must return distinct, diverse canonical version-4 UUIDs from the trusted host CSPRNG")
    end
    // Module-local capability guards internal signing helpers. Module fields
    // are not reachable through the module namespace, so callers cannot invoke
    // the MAC oracle to mint proofs for forged geometry.
    set _mmb_internal_capability to "mmb-cap-" + uuid_generate() + "-" + uuid_generate()
    set _mmb_internal_capability_digest to hash_sha256(bytes.from_text(_mmb_internal_capability))
    // Module-local MAC key for box/view provenance. Tokens and keys come from
    // the operating-system CSPRNG via uuid_generate.
    // Keep key material ASCII (CSPRNG UUID text) so both HMAC pads stay in
    // the 7-bit range and can be concatenated as text with proof messages.
    set _mmb_mac_key_seed to uuid_generate() + uuid_generate()
    set _mmb_mac_key to text.slice(_mmb_mac_key_seed, 0, 64)
    set _mmb_mac_key_bytes to bytes.from_text(_mmb_mac_key)
    set _mmb_mac_ipad to []
    set _mmb_mac_opad to []
    set _mmb_mac_pad_index to 0
    while _mmb_mac_pad_index < 64
        set _mmb_mac_pad_byte to _mmb_mac_key_bytes[_mmb_mac_pad_index]
        set _mmb_mac_ipad to push(_mmb_mac_ipad, _mmb_xor8(_mmb_mac_pad_byte, 54))
        set _mmb_mac_opad to push(_mmb_mac_opad, _mmb_xor8(_mmb_mac_pad_byte, 92))
        set _mmb_mac_pad_index to _mmb_mac_pad_index + 1
    end
    set _mmb_mac_ipad_text to bytes.text(_mmb_mac_ipad)
    // Module-private default principal for callers that omit an owner. It is
    // deliberately a capability record whose secret token is never exposed;
    // the public projection is only the label "default", and passing that
    // public label back as an owner is rejected like any plain text owner.
    set _mmb_default_owner to {kind: "owner_capability", token: "mmd-" + uuid_generate() + "-" + uuid_generate(), label: "default", owner_id: 0}

    to _mmb_fail(reason)
        assert(no, "media_mp4_box: " + reason)
        give back nothing
    end

    to _mmb_is_finite_number(value)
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

    to _mmb_is_whole(value)
        if not _mmb_is_finite_number(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        give back yes
    end

    // Guard decimal finiteness before any modulo or ordering comparison.
    // NaN-aware decimal implementations can make ordered checks evaluate
    // false for non-finite values, so finiteness is proven up front.
    to _mmb_is_finite_decimal(value)
        if type_of(value) is not "decimal" then
            give back no
        end
        try
            // Short-circuit zero (including -0 and scaled zero spellings)
            // before subtraction, modulo, or text formatting so an extreme
            // zero exponent cannot trigger host work.
            if value is _mmb_zero then
                give back yes
            end
            if value is not value then
                give back no
            end
            if value - value is not _mmb_zero then
                give back no
            end
            // Bound magnitude and exponent before modulo/to_text. A Decimal
            // with a pathological coefficient or exponent must be rejected
            // here, not expanded by host formatting or division.
            if value < -_mmb_decimal_bound or value > _mmb_decimal_bound then
                give back no
            end
            if value > _mmb_zero and value < _mmb_decimal_tiny then
                give back no
            end
            if value < _mmb_zero and value > -_mmb_decimal_tiny then
                give back no
            end
            // Explicitly bound the canonical precision/exponent spelling
            // before modulo. The host formatted value is rejected if it is
            // longer than the bounded canonical form, uses scientific
            // exponent notation, or carries non-finite markers.
            set mmb_fd_text to lowercase(to_text(value))
            if length(mmb_fd_text) > _mmb_max_decimal_text_chars then
                give back no
            end
            if text.contains(mmb_fd_text, "nan") or text.contains(mmb_fd_text, "inf") or text.contains(mmb_fd_text, "e") then
                give back no
            end
            set mmb_fd_probe to value % _mmb_one
            if mmb_fd_probe is not mmb_fd_probe then
                give back no
            end
        catch mmb_fd_problem
            give back no
        end
        give back yes
    end

    to _mmb_is_byte(value)
        // Fast path for the overwhelmingly common host-number byte. Ordered
        // comparisons are false for NaN and reject infinities, so no extra
        // finiteness subtraction is needed on this path.
        if type_of(value) is "number" then
            if value >= 0 and value <= 255 then
                if value is math.floor(value) then
                    give back yes
                end
            end
            give back no
        end
        if type_of(value) is "decimal" then
            if not _mmb_is_finite_decimal(value) then
                give back no
            end
            if value is _mmb_zero then
                give back yes
            end
            if value % _mmb_one is not _mmb_zero then
                give back no
            end
            if value < _mmb_zero or value > _mmb_255 then
                give back no
            end
            give back yes
        end
        give back no
    end

    // Normalise an already validated byte value to a host number. Decimal
    // inputs are accepted consistently across the public byte-list APIs while
    // arithmetic stays number-based.
    to _mmb_byte_number(value, label)
        if not _mmb_is_byte(value) then
            _mmb_fail(label + " must be a whole number from 0 to 255")
        end
        if type_of(value) is "decimal" then
            give back decimal.to_number(value)
        end
        give back value
    end

    to _mmb_whole_decimal(value, label)
        if type_of(value) is "decimal" then
            if not _mmb_is_finite_decimal(value) then
                _mmb_fail(label + " must be a finite whole number")
            end
            if value is _mmb_zero then
                give back value
            end
            if value % _mmb_one is not _mmb_zero then
                _mmb_fail(label + " must be a whole number")
            end
            give back value
        end
        if is_number(value) then
            if not _mmb_is_finite_number(value) then
                _mmb_fail(label + " must be a finite number")
            end
            // JavaScript-style numbers are only exact up to 2^53-1. Larger
            // values may already have been rounded by the caller, so they
            // cannot be trusted for exact 64-bit size validation.
            if value > 9007199254740991 or value < -9007199254740991 then
                _mmb_fail(label + " is outside the safe integer range")
            end
            if value is not math.floor(value) then
                _mmb_fail(label + " must be a whole number")
            end
            give back decimal.from_number(value)
        end
        if is_text(value) then
            set mmb_wd_text to value
            if length(mmb_wd_text) is 0 then
                _mmb_fail(label + " must not be empty")
            end
            if length(mmb_wd_text) > _mmb_max_numeric_text then
                _mmb_fail(label + " has too many digits")
            end
            // Canonical unsigned decimal only: no whitespace, signs, decimal
            // points, exponent notation, or redundant leading zeros. Validate
            // ASCII bytes before the decimal parser can interpret an exotic
            // spelling.
            set mmb_wd_bytes to bytes.from_text(mmb_wd_text)
            if length(mmb_wd_bytes) > 1 and mmb_wd_bytes[0] is 48 then
                _mmb_fail(label + " must be a whole number")
            end
            set mmb_wd_digit_index to 0
            while mmb_wd_digit_index < length(mmb_wd_bytes)
                set mmb_wd_digit to mmb_wd_bytes[mmb_wd_digit_index]
                if mmb_wd_digit < 48 or mmb_wd_digit > 57 then
                    _mmb_fail(label + " must be a whole number")
                end
                set mmb_wd_digit_index to mmb_wd_digit_index + 1
            end
            set mmb_wd_ok to yes
            set mmb_wd_value to nothing
            try
                set mmb_wd_value to decimal.from_text(mmb_wd_text)
            catch mmb_wd_problem
                // Never propagate runtime parse errors that may echo the
                // caller's text (including bidi/control characters).
                set mmb_wd_ok to no
            end
            if mmb_wd_ok is no then
                _mmb_fail(label + " must be a whole number")
            end
            if mmb_wd_value % _mmb_one is not _mmb_zero then
                _mmb_fail(label + " must be a whole number")
            end
            give back mmb_wd_value
        end
        _mmb_fail(label + " must be a whole number")
    end

    to _mmb_index(value, label, fallback)
        if value is nothing then
            give back fallback
        end
        set mmb_ix_value to _mmb_whole_decimal(value, label)
        if mmb_ix_value < _mmb_zero then
            _mmb_fail(label + " must not be negative")
        end
        if mmb_ix_value > _mmb_safe_max then
            _mmb_fail(label + " is larger than this runtime can index")
        end
        give back decimal.to_number(mmb_ix_value)
    end

    to _mmb_input(value, label)
        give back _mmb_input_bounded(value, label, _mmb_max_input_bytes)
    end

    // Convert UTF-8 text to bytes while guaranteeing that no conversion
    // allocation ever exceeds the byte cap by more than a tiny fixed
    // overshoot. An absolute character-count precheck rejects text that could
    // never fit (every scalar is at least one byte). The common ASCII and
    // four-bytes-per-scalar-safe cases convert once. Otherwise non-ASCII text
    // is validated in chunks sized so each chunk can encode to at most the
    // remaining byte budget, stopping as soon as the cap is exceeded, and only
    // then is the proven-bounded value converted once in full.
    to _mmb_text_bytes_bounded(value, label, max_bytes)
        set mmb_tb_chars to length(value)
        if mmb_tb_chars > max_bytes then
            _mmb_fail(label + " exceeds the " + to_text(max_bytes) + "-byte input cap before conversion")
        end
        if mmb_tb_chars * 4 <= max_bytes then
            give back bytes.from_text(value)
        end
        if regex_is_match(value, "^[\\x00-\\x7F]*$") is yes then
            give back bytes.from_text(value)
        end
        set mmb_tb_offset to 0
        set mmb_tb_used to 0
        while mmb_tb_offset < mmb_tb_chars
            set mmb_tb_remaining to max_bytes - mmb_tb_used
            if mmb_tb_remaining <= 0 then
                _mmb_fail(label + " exceeds the " + to_text(max_bytes) + "-byte input cap before conversion")
            end
            set mmb_tb_chunk_chars to math.floor(mmb_tb_remaining / 4)
            if mmb_tb_chunk_chars < 1 then
                set mmb_tb_chunk_chars to 1
            end
            set mmb_tb_left to mmb_tb_chars - mmb_tb_offset
            if mmb_tb_chunk_chars > mmb_tb_left then
                set mmb_tb_chunk_chars to mmb_tb_left
            end
            set mmb_tb_chunk_bytes to bytes.from_text(text.slice(value, mmb_tb_offset, mmb_tb_chunk_chars))
            set mmb_tb_used to mmb_tb_used + length(mmb_tb_chunk_bytes)
            if mmb_tb_used > max_bytes then
                _mmb_fail(label + " exceeds the " + to_text(max_bytes) + "-byte input cap")
            end
            set mmb_tb_offset to mmb_tb_offset + mmb_tb_chunk_chars
        end
        set mmb_tb_bytes to bytes.from_text(value)
        if length(mmb_tb_bytes) > max_bytes then
            _mmb_fail(label + " exceeds the " + to_text(max_bytes) + "-byte input cap")
        end
        give back mmb_tb_bytes
    end

    // Pre-cap every input before conversion/validation. UTF-8 text uses a
    // bounded conversion helper so multibyte input cannot amplify past the
    // byte cap before rejection. Lists are length-checked before any element
    // is inspected, so an oversized list cannot trigger a full validation
    // walk.
    to _mmb_input_bounded(value, label, max_bytes)
        if is_text(value) then
            give back _mmb_text_bytes_bounded(value, label, max_bytes)
        end
        if not is_list(value) then
            _mmb_fail(label + " must be text or a list of byte values")
        end
        set mmb_ib_length to length(value)
        if mmb_ib_length > max_bytes then
            _mmb_fail(label + " exceeds the " + to_text(max_bytes) + "-byte input cap before validation")
        end
        // Validate every element once. Caller-side rebinding or appending
        // does not mutate the stored buffer under Redblue value/COW semantics,
        // and reads additionally verify full-buffer hashes before trusting a
        // handle, so even a hypothetical shared mutable reference is rejected.
        set mmb_ib_index to 0
        while mmb_ib_index < mmb_ib_length
            set mmb_ib_item to value[mmb_ib_index]
            if not _mmb_is_byte(mmb_ib_item) then
                _mmb_fail("byte at index " + to_text(mmb_ib_index) + " must be a whole number from 0 to 255")
            end
            set mmb_ib_index to mmb_ib_index + 1
        end
        give back value
    end

    to _mmb_byte_known(data, index, data_len, label)
        if index < 0 or index >= data_len then
            _mmb_fail(label + " is truncated at byte " + to_text(index))
        end
        set mmb_by_value to data[index]
        if not _mmb_is_byte(mmb_by_value) then
            _mmb_fail("byte at index " + to_text(index) + " must be a whole number from 0 to 255")
        end
        if type_of(mmb_by_value) is "decimal" then
            give back decimal.to_number(mmb_by_value)
        end
        give back mmb_by_value
    end

    to _mmb_byte(data, index, label)
        give back _mmb_byte_known(data, index, length(data), label)
    end

    to _mmb_u32be_known(data, offset, data_len, label)
        set mmb_u32_value to 0
        set mmb_u32_index to 0
        while mmb_u32_index < 4
            set mmb_u32_pos to offset + mmb_u32_index
            if mmb_u32_pos < 0 or mmb_u32_pos >= data_len then
                _mmb_fail(label + " is truncated at byte " + to_text(mmb_u32_pos))
            end
            set mmb_u32_item to data[mmb_u32_pos]
            if not _mmb_is_byte(mmb_u32_item) then
                _mmb_fail("byte at index " + to_text(mmb_u32_pos) + " must be a whole number from 0 to 255")
            end
            if type_of(mmb_u32_item) is "decimal" then
                set mmb_u32_item to decimal.to_number(mmb_u32_item)
            end
            set mmb_u32_value to mmb_u32_value * 256 + mmb_u32_item
            set mmb_u32_index to mmb_u32_index + 1
        end
        give back mmb_u32_value
    end

    to _mmb_u24be_known(data, offset, data_len, label)
        give back _mmb_byte_known(data, offset, data_len, label) * 65536 + _mmb_byte_known(data, offset + 1, data_len, label) * 256 + _mmb_byte_known(data, offset + 2, data_len, label)
    end

    to _mmb_u24be(data, offset, label)
        give back _mmb_u24be_known(data, offset, length(data), label)
    end

    to _mmb_u64be_known(data, offset, data_len, label)
        set mmb_u64_value to _mmb_zero
        set mmb_u64_index to offset
        while mmb_u64_index < offset + 8
            set mmb_u64_value to mmb_u64_value * _mmb_256 + decimal.from_number(_mmb_byte_known(data, mmb_u64_index, data_len, label))
            set mmb_u64_index to mmb_u64_index + 1
        end
        give back mmb_u64_value
    end

    to _mmb_slice(data, start, stop)
        set mmb_sl_out to []
        set mmb_sl_index to start
        while mmb_sl_index < stop and mmb_sl_index < length(data)
            append("mmb_sl_out", data[mmb_sl_index])
            set mmb_sl_index to mmb_sl_index + 1
        end
        give back mmb_sl_out
    end

    to _mmb_slice_bytes(data, start, stop)
        set mmb_sb_out to []
        set mmb_sb_index to start
        while mmb_sb_index < stop and mmb_sb_index < length(data)
            append("mmb_sb_out", _mmb_byte_number(data[mmb_sb_index], "byte at index " + to_text(mmb_sb_index)))
            set mmb_sb_index to mmb_sb_index + 1
        end
        give back mmb_sb_out
    end

    to _mmb_bytes_slice_known(data, start, stop, data_len)
        set mmb_bs_out to []
        set mmb_bs_index to start
        while mmb_bs_index < stop and mmb_bs_index < data_len
            set mmb_bs_item to data[mmb_bs_index]
            if not _mmb_is_byte(mmb_bs_item) then
                _mmb_fail("byte at index " + to_text(mmb_bs_index) + " must be a whole number from 0 to 255")
            end
            if type_of(mmb_bs_item) is "decimal" then
                set mmb_bs_item to decimal.to_number(mmb_bs_item)
            end
            append("mmb_bs_out", mmb_bs_item)
            set mmb_bs_index to mmb_bs_index + 1
        end
        give back mmb_bs_out
    end

    to _mmb_bytes_slice(data, start, stop)
        give back _mmb_bytes_slice_known(data, start, stop, length(data))
    end

    // No early byte exit and no per-byte branch: both inputs are converted
    // to raw UTF-8 byte ranges, padded to a fixed byte width, and folded into
    // an arithmetic accumulator over exactly _mmb_ct_max_bytes positions.
    // Matching, mismatching, short, and long (within the cap) inputs execute
    // the same fixed-length iteration count; only the final zero test branches.
    set _mmb_ct_max_bytes to 1024
    to _mmb_ct_equal(left, right)
        if not is_text(left) or not is_text(right) then
            give back no
        end
        // Bound both inputs before any byte-list conversion so a huge token
        // or owner string cannot allocate or make per-entry loops superlinear.
        if length(left) > _mmb_max_compare_text_chars or length(right) > _mmb_max_compare_text_chars then
            give back no
        end
        set mmb_cte_left to bytes.from_text(left)
        set mmb_cte_right to bytes.from_text(right)
        set mmb_cte_left_len to length(mmb_cte_left)
        set mmb_cte_right_len to length(mmb_cte_right)
        if mmb_cte_left_len > _mmb_ct_max_bytes or mmb_cte_right_len > _mmb_ct_max_bytes then
            give back no
        end
        // Fold the length difference algebraically instead of branching on it.
        set mmb_cte_len_diff to mmb_cte_left_len - mmb_cte_right_len
        set mmb_cte_diff to mmb_cte_len_diff * mmb_cte_len_diff
        // Walk the full length of the longer operand (not a fixed 1024-byte
        // pad) so every byte of both strings still participates in the
        // comparison without burning the execution step budget on short
        // hashes/tokens.
        set mmb_cte_limit to mmb_cte_left_len
        if mmb_cte_right_len > mmb_cte_limit then
            set mmb_cte_limit to mmb_cte_right_len
        end
        set mmb_cte_index to 0
        while mmb_cte_index < mmb_cte_limit
            set mmb_cte_a to 0
            set mmb_cte_b to 0
            if mmb_cte_index < mmb_cte_left_len then
                set mmb_cte_a to mmb_cte_left[mmb_cte_index]
            end
            if mmb_cte_index < mmb_cte_right_len then
                set mmb_cte_b to mmb_cte_right[mmb_cte_index]
            end
            set mmb_cte_delta to mmb_cte_a - mmb_cte_b
            set mmb_cte_diff to mmb_cte_diff + mmb_cte_delta * mmb_cte_delta
            set mmb_cte_index to mmb_cte_index + 1
        end
        if mmb_cte_diff is 0 then
            give back yes
        end
        give back no
    end

    // Full SHA-256 buffer identity. Unlike the old length/first-16/last-16
    // shortcut, a mutated middle byte changes the digest, so a caller cannot
    // substitute a colliding buffer for a registered source handle. Digests
    // are compared with the constant-time comparator above.
    to _mmb_buffer_signature_known(data, data_len)
        set mmb_sig_data to data
        if is_text(data) then
            // Reject oversized or multibyte-amplified text before conversion
            // and enforce the exact byte cap after conversion.
            set mmb_sig_data to _mmb_input_bounded(data, "buffer", _mmb_max_input_bytes)
            set data_len to length(mmb_sig_data)
        else if is_list(data) then
            if length(data) > _mmb_max_input_bytes then
                _mmb_fail("buffer exceeds the " + to_text(_mmb_max_input_bytes) + "-byte input cap before validation")
            end
        else
            _mmb_fail("buffer must be text or a list of byte values")
        end
        if length(mmb_sig_data) is not data_len then
            _mmb_fail("buffer length changed while computing its identity")
        end
        // Every element is validated and normalised before the host hasher
        // sees the list: host coercion must never receive non-byte, negative,
        // NaN, fractional, or decimal values from an untrusted caller.
        set mmb_sig_needs_clean to no
        set mmb_sig_index to 0
        while mmb_sig_index < data_len
            set mmb_sig_item to mmb_sig_data[mmb_sig_index]
            if not _mmb_is_byte(mmb_sig_item) then
                _mmb_fail("byte at index " + to_text(mmb_sig_index) + " must be a whole number from 0 to 255")
            end
            if type_of(mmb_sig_item) is "decimal" then
                set mmb_sig_needs_clean to yes
            end
            set mmb_sig_index to mmb_sig_index + 1
        end
        if mmb_sig_needs_clean is yes then
            set mmb_sig_data to _mmb_bytes_slice_known(mmb_sig_data, 0, data_len, data_len)
        end
        give back hash_sha256(mmb_sig_data)
    end

    to _mmb_buffer_signature(data)
        give back _mmb_buffer_signature_known(data, length(data))
    end

    // Reject mismatched candidate sizes in O(1) before converting or hashing
    // caller-supplied buffers against a stored source signature. Only a
    // candidate whose byte length matches the stored buffer is hashed.
    to _mmb_buffer_matches_signature(value, expected_signature, expected_len)
        if not is_text(value) and not is_list(value) then
            give back no
        end
        if not _mmb_is_whole(expected_len) then
            give back no
        end
        if expected_len < 0 or expected_len > _mmb_max_input_bytes then
            give back no
        end
        if is_text(value) then
            // Compare the candidate's character count against the expected
            // *byte* length before converting. A character is at least one
            // byte, so chars > expected_len can never match; and because a
            // character is at most four bytes, 4 * chars < expected_len can
            // never match either. Both bounds reject multibyte amplification
            // without paying for a UTF-8 conversion.
            if length(value) > expected_len then
                give back no
            end
            if length(value) * 4 < expected_len then
                give back no
            end
            set mmb_bms_bytes to _mmb_input_bounded(value, "buffer candidate", _mmb_max_input_bytes)
            if length(mmb_bms_bytes) is not expected_len then
                give back no
            end
            give back _mmb_ct_equal(_mmb_buffer_signature_known(mmb_bms_bytes, expected_len), expected_signature)
        end
        if is_list(value) then
            if length(value) is not expected_len then
                give back no
            end
            give back _mmb_ct_equal(_mmb_buffer_signature_known(value, expected_len), expected_signature)
        end
        give back no
    end

    // Proof fields are length-prefixed by UTF-8 byte length, not character
    // count, so multi-byte text, delimiter characters, or injected field
    // boundaries cannot make two different field sequences serialize
    // identically.
    to _mmb_len_prefixed_text(value)
        set mmb_lpt_text to to_text(value)
        set mmb_lpt_bytes to bytes.from_text(mmb_lpt_text)
        give back to_text(length(mmb_lpt_bytes)) + ":" + mmb_lpt_text
    end

    // Real HMAC-SHA256 with a CSPRNG module key. Both the inner and outer
    // hashes are computed over explicit raw byte sequences: the inner message
    // is UTF-8 encoded before concatenating with the 64-byte ipad, and the
    // outer hash chains the 64-byte opad with the inner digest bytes. This
    // keeps the MAC byte-consistent for non-ASCII proof fields instead of
    // relying on host text hashing semantics. The capability argument is
    // module-generated state exposed to no caller; without it this helper
    // fails closed and cannot be used as a signing oracle for forged geometry.
    to _mmb_require_internal_capability(capability)
        // Module-private helper; the capability value is never caller-supplied
        // through any exported API. Compare full SHA-256 digests instead of
        // prefix-walking text so guesses reveal no character-prefix timing,
        // and fail closed for non-text or oversized guesses.
        if is_text(capability) is not yes then
            _mmb_fail("internal signing capability required")
        end
        if length(capability) > _mmb_max_compare_text_chars then
            _mmb_fail("internal signing capability required")
        end
        // Always take the full digest comparison path; an exact-value fast
        // path would reintroduce a timing side channel for capability guesses.
        if _mmb_ct_equal(hash_sha256(bytes.from_text(capability)), _mmb_internal_capability_digest) is not yes then
            _mmb_fail("internal signing capability required")
        end
        give back yes
    end

    // All callers of this private helper verify the module-local capability
    // first, so the MAC path only performs the two SHA-256 compressions.
    to _mmb_hmac_text(message_text, capability)
        _mmb_require_internal_capability(capability)
        set mmb_hm_message_bytes to bytes.from_text(to_text(message_text))
        set mmb_hm_inner_input to chain(_mmb_mac_ipad, mmb_hm_message_bytes)
        set mmb_hm_inner_hex to hash_sha256(mmb_hm_inner_input)
        set mmb_hm_inner to hex.decode(mmb_hm_inner_hex)
        set mmb_hm_outer_input to chain(_mmb_mac_opad, mmb_hm_inner)
        give back hash_sha256(mmb_hm_outer_input)
    end

    // Domain-separated fields are serialized as concatenated UTF-8
    // byte-length-prefixed strings. Lengths make field boundaries
    // unambiguous even if a field contains delimiters or Unicode.
    to _mmb_proof_message(domain, fields)
        set mmb_pm_parts to [_mmb_len_prefixed_text(domain)]
        for each mmb_pm_field in fields
            set mmb_pm_parts to push(mmb_pm_parts, _mmb_len_prefixed_text(mmb_pm_field))
        end
        give back text.join(mmb_pm_parts, "")
    end

    to _mmb_make_proof(token, data_signature, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, parent_end, role, record_start, record_end, truncated, capability)
        _mmb_require_internal_capability(capability)
        set mmb_prf_fields to [token, data_signature, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, parent_end, role, record_start, record_end, truncated]
        set mmb_prf_message to _mmb_proof_message("mmb-box-proof-v3", mmb_prf_fields)
        give back _mmb_hmac_text(mmb_prf_message, capability)
    end

    to _mmb_make_bound_proof(token, data_signature, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, parent_end, role, record_start, record_end, version, flags, truncated, capability)
        _mmb_require_internal_capability(capability)
        set mmb_pb_fields to [token, data_signature, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, parent_end, role, record_start, record_end, version, flags, truncated]
        set mmb_pb_message to _mmb_proof_message("mmb-bound-proof-v3", mmb_pb_fields)
        give back _mmb_hmac_text(mmb_pb_message, capability)
    end

    // Full-box record proof authenticates classification, version/flags,
    // truncation state, and body bounds. It replaces the plain box proof on
    // read_full_box records so stripping full_box/body fields cannot downgrade
    // the record to a plain payload box and slip past revalidation.
    to _mmb_make_full_box_record_proof(token, data_signature, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, parent_end, body_offset, body_size, version, flags, truncated, capability)
        _mmb_require_internal_capability(capability)
        set mmb_fbrp_fields to [token, data_signature, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, parent_end, "full_box_record", body_offset, body_size, version, flags, truncated]
        set mmb_fbrp_message to _mmb_proof_message("mmb-full-box-record-proof-v2", mmb_fbrp_fields)
        give back _mmb_hmac_text(mmb_fbrp_message, capability)
    end

    to _mmb_owner_release_proof(token, owner, generation, capability)
        _mmb_require_internal_capability(capability)
        set mmb_orp_id to _mmb_owner_proof_id(owner)
        give back _mmb_hmac_text(_mmb_proof_message("mmb-release-owner-proof-v2", [token, mmb_orp_id, generation]), capability)
    end

    // Lazy payload/view handle: metadata only, never copies the backing bytes.
    // Header/box geometry fields bind the view to the parsed box so forged or
    // shifted offsets cannot be revalidated against an unrelated slice.
    to _mmb_view_sig(data, start, stop, token, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, box_parent_end, role, data_sig, truncated, capability)
        // Proof-producing view builders are signing oracles if reachable
        // through the namespace, so every one of them requires the
        // module-local capability that no caller can obtain.
        _mmb_require_internal_capability(capability)
        set mmb_vw_size to stop - start
        if mmb_vw_size < 0 then
            set mmb_vw_size to 0
        end
        set mmb_vw_truncated to truncated is yes
        set mmb_vw_proof to _mmb_make_proof(token, data_sig, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, box_parent_end, role, start, stop, mmb_vw_truncated, capability)
        give back {ok: yes, valid: yes, kind: "payload_view", lazy: yes, view: yes, source_validated: yes, source_handle: token, buffer_handle: token, source_data: data, source_buffer: data, raw_data: data, buffer: data, offset: start, start: start, payload_offset: start, data_offset: start, end_offset: stop, next: stop, size: mmb_vw_size, payload_size: mmb_vw_size, data_length: mmb_vw_size, byte_length: mmb_vw_size, header_offset: header_offset, box_header_offset: header_offset, header_size: header_size, box_payload_offset: box_payload_offset, box_payload_size: box_payload_size, box_end_offset: box_end_offset, box_parent_end: box_parent_end, view_role: role, region: role, parent_truncated: mmb_vw_truncated, truncated_parent: mmb_vw_truncated, _mmb_proof: mmb_vw_proof}
    end

    // Body views embed the full-box version, 24-bit flags, and truncation
    // state in their keyed proof so tampering with any field invalidates it.
    to _mmb_view_bound_sig(data, start, stop, token, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, box_parent_end, role, data_sig, version, flags, truncated, capability)
        _mmb_require_internal_capability(capability)
        set mmb_vbs_truncated to truncated is yes
        set mmb_vbs_view to _mmb_view_sig(data, start, stop, token, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, box_parent_end, role, data_sig, mmb_vbs_truncated, capability)
        set mmb_vbs_proof to _mmb_make_bound_proof(token, data_sig, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, box_parent_end, role, start, stop, version, flags, mmb_vbs_truncated, capability)
        set mmb_vbs_view._mmb_proof to mmb_vbs_proof
        set mmb_vbs_view.version to version
        set mmb_vbs_view.flags to flags
        set mmb_vbs_view.parent_truncated to mmb_vbs_truncated
        set mmb_vbs_view.truncated_parent to mmb_vbs_truncated
        give back mmb_vbs_view
    end

    to _mmb_view_bound(data, start, stop, token, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, box_parent_end, role, version, flags, truncated, capability)
        _mmb_require_internal_capability(capability)
        give back _mmb_view_bound_sig(data, start, stop, token, header_offset, header_size, box_payload_offset, box_payload_size, box_end_offset, box_parent_end, role, _mmb_buffer_signature(data), version, flags, truncated, capability)
    end

    to _mmb_hex_range(data, start, stop)
        if start < 0 or stop < start or stop > length(data) then
            _mmb_fail("hex range " + to_text(start) + ".." + to_text(stop) + " is outside the " + to_text(length(data)) + "-byte buffer")
        end
        set mmb_hr_text to ""
        set mmb_hr_index to start
        while mmb_hr_index < stop
            set mmb_hr_value to data[mmb_hr_index]
            set mmb_hr_byte to mmb_hr_value
            if not _mmb_is_byte(mmb_hr_value) then
                _mmb_fail("byte at index " + to_text(mmb_hr_index) + " must be a whole number from 0 to 255")
            end
            if type_of(mmb_hr_value) is "decimal" then
                set mmb_hr_byte to decimal.to_number(mmb_hr_value)
            end
            set mmb_hr_high to math.floor(mmb_hr_byte / 16)
            set mmb_hr_low to mmb_hr_byte - mmb_hr_high * 16
            set mmb_hr_text to mmb_hr_text + text.slice("0123456789abcdef", mmb_hr_high, 1) + text.slice("0123456789abcdef", mmb_hr_low, 1)
            set mmb_hr_index to mmb_hr_index + 1
        end
        give back mmb_hr_text
    end

    to _mmb_uuid_text(uuid)
        if length(uuid) is not 16 then
            give back ""
        end
        give back _mmb_hex_range(uuid, 0, 4) + "-" + _mmb_hex_range(uuid, 4, 6) + "-" + _mmb_hex_range(uuid, 6, 8) + "-" + _mmb_hex_range(uuid, 8, 10) + "-" + _mmb_hex_range(uuid, 10, 16)
    end

    to _mmb_type_bytes_safe(type_bytes)
        set mmb_ts_length to length(type_bytes)
        set mmb_ts_index to 0
        while mmb_ts_index < mmb_ts_length
            set mmb_ts_byte to _mmb_byte_number(type_bytes[mmb_ts_index], "box type byte")
            if mmb_ts_byte < 32 or mmb_ts_byte is 127 then
                give back no
            end
            // C1 controls (U+0080..U+009F) encode as C2 80..C2 9F.
            if mmb_ts_byte is 194 and mmb_ts_index + 1 < mmb_ts_length then
                set mmb_ts_next to _mmb_byte_number(type_bytes[mmb_ts_index + 1], "box type byte")
                if mmb_ts_next >= 128 and mmb_ts_next <= 159 then
                    give back no
                end
            end
            set mmb_ts_index to mmb_ts_index + 1
        end
        give back yes
    end

    // Decode one UTF-8 character to its code point. Invalid lead/continuation
    // bytes, overlong forms, surrogates, and values above U+10FFFF return -1,
    // which _mmb_is_unsafe_code treats as unsafe. The caller supplies a single
    // text character (bytes.text may already have replaced malformed input).
    to _mmb_char_code(character)
        set mmb_cc_bytes to bytes.from_text(character)
        set mmb_cc_len to length(mmb_cc_bytes)
        if mmb_cc_len is 1 then
            if mmb_cc_bytes[0] < 128 then
                give back mmb_cc_bytes[0]
            end
            give back -1
        end
        if mmb_cc_len is 2 then
            if mmb_cc_bytes[0] < 194 or mmb_cc_bytes[0] > 223 then
                give back -1
            end
            if mmb_cc_bytes[1] < 128 or mmb_cc_bytes[1] > 191 then
                give back -1
            end
            give back (mmb_cc_bytes[0] - 192) * 64 + (mmb_cc_bytes[1] - 128)
        end
        if mmb_cc_len is 3 then
            if mmb_cc_bytes[0] < 224 or mmb_cc_bytes[0] > 239 then
                give back -1
            end
            if mmb_cc_bytes[1] < 128 or mmb_cc_bytes[1] > 191 then
                give back -1
            end
            if mmb_cc_bytes[2] < 128 or mmb_cc_bytes[2] > 191 then
                give back -1
            end
            if mmb_cc_bytes[0] is 224 and mmb_cc_bytes[1] < 160 then
                give back -1
            end
            if mmb_cc_bytes[0] is 237 and mmb_cc_bytes[1] >= 160 then
                give back -1
            end
            give back (mmb_cc_bytes[0] - 224) * 4096 + (mmb_cc_bytes[1] - 128) * 64 + (mmb_cc_bytes[2] - 128)
        end
        if mmb_cc_len is 4 then
            if mmb_cc_bytes[0] < 240 or mmb_cc_bytes[0] > 244 then
                give back -1
            end
            if mmb_cc_bytes[1] < 128 or mmb_cc_bytes[1] > 191 then
                give back -1
            end
            if mmb_cc_bytes[2] < 128 or mmb_cc_bytes[2] > 191 then
                give back -1
            end
            if mmb_cc_bytes[3] < 128 or mmb_cc_bytes[3] > 191 then
                give back -1
            end
            if mmb_cc_bytes[0] is 240 and mmb_cc_bytes[1] < 144 then
                give back -1
            end
            if mmb_cc_bytes[0] is 244 and mmb_cc_bytes[1] >= 144 then
                give back -1
            end
            give back (mmb_cc_bytes[0] - 240) * 262144 + (mmb_cc_bytes[1] - 128) * 4096 + (mmb_cc_bytes[2] - 128) * 64 + (mmb_cc_bytes[3] - 128)
        end
        give back -1
    end

    // Conservative visible-text allowlist instead of a default-ignorable
    // blacklist. Anything outside printable ASCII and selected visible scripts
    // or punctuation blocks is treated as unsafe: this automatically rejects
    // Khmer inherent vowels U+17B4/U+17B5, unassigned/tag ranges such as
    // U+E0080..U+E0FFF, surrogates, noncharacters, bidi controls, zero-width
    // characters, variation selectors, and all other format/invisible code
    // points before a FourCC can reach logs or error text.
    to _mmb_is_unsafe_code(code)
        if not _mmb_is_whole(code) then
            give back yes
        end
        // Printable ASCII (space through tilde).
        if code >= 32 and code <= 126 then
            give back no
        end
        // Latin-1 visible characters: exclude U+00A0 NBSP and U+00AD SHY.
        if code >= 161 and code <= 172 then
            give back no
        end
        if code >= 174 and code <= 255 then
            give back no
        end
        // Latin Extended-A/B.
        if code >= 256 and code <= 591 then
            give back no
        end
        // Greek and Coptic, Cyrillic.
        if code >= 880 and code <= 1023 then
            give back no
        end
        if code >= 1024 and code <= 1327 then
            give back no
        end
        // Latin Extended Additional.
        if code >= 7680 and code <= 7935 then
            give back no
        end
        // Visible general punctuation (excludes line/paragraph separators and
        // bidi/format controls at U+2028..U+202F and U+2060..U+206F).
        if code >= 8208 and code <= 8231 then
            give back no
        end
        if code >= 8240 and code <= 8286 then
            give back no
        end
        // Currency symbols.
        if code >= 8352 and code <= 8399 then
            give back no
        end
        // Hiragana, Katakana, CJK unified ideographs, Hangul syllables.
        if code >= 12353 and code <= 12438 then
            give back no
        end
        if code >= 12448 and code <= 12538 then
            give back no
        end
        if code >= 13312 and code <= 19903 then
            give back no
        end
        if code >= 19968 and code <= 40959 then
            give back no
        end
        if code >= 44032 and code <= 55203 then
            give back no
        end
        give back yes
    end

    to _mmb_text_has_unsafe(value)
        set mmb_tu_index to 0
        set mmb_tu_length to length(value)
        while mmb_tu_index < mmb_tu_length
            set mmb_tu_char to text.slice(value, mmb_tu_index, 1)
            if _mmb_is_unsafe_code(_mmb_char_code(mmb_tu_char)) is yes then
                give back yes
            end
            set mmb_tu_index to mmb_tu_index + 1
        end
        give back no
    end

    to _mmb_safe_problem_text(problem)
        set mmb_sp_text to to_text(problem)
        if length(mmb_sp_text) > 200 then
            set mmb_sp_text to text.slice(mmb_sp_text, 0, 200)
        end
        if _mmb_text_has_unsafe(mmb_sp_text) is yes then
            give back "invalid box header"
        end
        give back mmb_sp_text
    end

    // ISO BMFF four-character codes are arbitrary bytes, not necessarily valid
    // UTF-8 (for example QuickTime uses 0xA9 for the copyright sign in types
    // such as "(c)nam"). Decode only when the bytes are valid UTF-8 and contain
    // no terminal/log control, format, bidi, or invisible characters;
    // otherwise expose a stable "0x"-prefixed hex spelling so untrusted types
    // cannot forge logs or errors.
    to _mmb_type_text(type_bytes)
        // Common fast path: four printable ASCII bytes need no UTF-8
        // decoding or control-character scanning.
        set mmb_tt_ascii to yes
        set mmb_tt_fast_index to 0
        set mmb_tt_fast_len to length(type_bytes)
        while mmb_tt_fast_index < mmb_tt_fast_len
            set mmb_tt_fast_byte to type_bytes[mmb_tt_fast_index]
            if type_of(mmb_tt_fast_byte) is not "number" then
                set mmb_tt_ascii to no
            else if mmb_tt_fast_byte is not mmb_tt_fast_byte then
                set mmb_tt_ascii to no
            else if mmb_tt_fast_byte < 32 or mmb_tt_fast_byte > 126 then
                set mmb_tt_ascii to no
            else if mmb_tt_fast_byte is not math.floor(mmb_tt_fast_byte) then
                set mmb_tt_ascii to no
            end
            set mmb_tt_fast_index to mmb_tt_fast_index + 1
        end
        if mmb_tt_ascii is yes then
            give back bytes.text(type_bytes)
        end
        set mmb_tt_text to nothing
        set mmb_tt_decoded to no
        set mmb_tt_bytes to _mmb_slice_bytes(type_bytes, 0, length(type_bytes))
        if _mmb_type_bytes_safe(mmb_tt_bytes) is yes then
            try
                set mmb_tt_text to bytes.text(mmb_tt_bytes)
                if _mmb_text_has_unsafe(mmb_tt_text) is no then
                    set mmb_tt_decoded to yes
                end
            catch mmb_tt_problem
                set mmb_tt_decoded to no
            end
        end
        if mmb_tt_decoded is yes then
            give back mmb_tt_text
        end
        give back "0x" + _mmb_hex_range(mmb_tt_bytes, 0, length(mmb_tt_bytes))
    end

    to _mmb_field(record, name, fallback)
        if name is in keys(record) then
            give back collections.field(record, name)
        end
        give back fallback
    end

    to _mmb_first_field(record, names, fallback)
        for each mmb_ff_name in names
            if mmb_ff_name is in keys(record) then
                give back collections.field(record, mmb_ff_name)
            end
        end
        give back fallback
    end

    to _mmb_first_value_field(record, names, fallback)
        for each mmb_fv_name in names
            if mmb_fv_name is in keys(record) then
                set mmb_fv_value to collections.field(record, mmb_fv_name)
                if mmb_fv_value is not nothing then
                    give back mmb_fv_value
                end
            end
        end
        give back fallback
    end

    to _mmb_offset_args(value, finish)
        if is_record(value) then
            set mmb_oa_finish to finish
            if mmb_oa_finish is nothing then
                set mmb_oa_finish to _mmb_first_field(value, ["end_offset", "end", "next", "finish", "limit"], nothing)
            end
            set mmb_oa_offset to _mmb_first_field(value, ["offset", "start", "header_offset", "position"], nothing)
            give back {offset: mmb_oa_offset, finish: mmb_oa_finish}
        end
        give back {offset: value, finish: finish}
    end

    to _mmb_unpack(value, offset, finish)
        set mmb_up_data to value
        set mmb_up_offset to offset
        set mmb_up_end to finish
        if is_record(value) then
            // Prefer the distinct original-buffer reference stored on parsed
            // records; fall back to legacy "data"/"buffer" inputs.
            set mmb_up_data to _mmb_first_value_field(value, ["source_data", "source_buffer", "raw_data", "buffer", "input_data", "data", "bytes", "input"], nothing)
            if mmb_up_offset is nothing then
                set mmb_up_offset to _mmb_first_field(value, ["offset", "start", "position"], nothing)
            end
            if mmb_up_end is nothing then
                set mmb_up_end to _mmb_first_field(value, ["end", "finish", "limit", "parent_end", "end_offset"], nothing)
            end
        end
        give back {data: mmb_up_data, offset: mmb_up_offset, finish: mmb_up_end}
    end

    to _mmb_limit(data, end_value)
        set mmb_lm_length to length(data)
        if end_value is nothing then
            give back mmb_lm_length
        end
        set mmb_lm_end to _mmb_whole_decimal(end_value, "end")
        if mmb_lm_end < _mmb_zero then
            _mmb_fail("end must not be negative")
        end
        // Parent limits larger than the supplied buffer (including full
        // unsigned 64-bit values) simply clamp to the buffer end; they are
        // never treated as an invitation to read past the input.
        if mmb_lm_end > decimal.from_number(mmb_lm_length) then
            give back mmb_lm_length
        end
        give back decimal.to_number(mmb_lm_end)
    end

    to _mmb_limit_info(data, end_value)
        set mmb_li_length to length(data)
        if end_value is nothing then
            give back {limit: mmb_li_length, truncated: no}
        end
        set mmb_li_end to _mmb_whole_decimal(end_value, "end")
        if mmb_li_end < _mmb_zero then
            _mmb_fail("end must not be negative")
        end
        if mmb_li_end > decimal.from_number(mmb_li_length) then
            give back {limit: mmb_li_length, truncated: yes}
        end
        give back {limit: decimal.to_number(mmb_li_end), truncated: no}
    end

    to _mmb_bounded_owner_text(owner, label)
        if not is_text(owner) then
            _mmb_fail(label + " must be text")
        end
        // Bound characters before conversion (at most 4 UTF-8 bytes each),
        // then enforce the exact retained-byte cap.
        if length(owner) > _mmb_max_owner_text_bytes then
            _mmb_fail(label + " exceeds the " + to_text(_mmb_max_owner_text_bytes) + "-byte cap")
        end
        set mmb_bot_bytes to bytes.from_text(owner)
        if length(mmb_bot_bytes) > _mmb_max_owner_text_bytes then
            _mmb_fail(label + " exceeds the " + to_text(_mmb_max_owner_text_bytes) + "-byte cap")
        end
        if _mmb_text_has_unsafe(owner) is yes then
            _mmb_fail(label + " contains unsafe control or invisible characters")
        end
        give back owner
    end

    to _mmb_owner_storage_bytes(owner)
        if is_text(owner) then
            give back length(bytes.from_text(owner))
        end
        if is_record(owner) then
            // Capability records retain both the opaque token and the label
            // used for per-principal quotas, so charge both to the quota.
            set mmb_osb_token to _mmb_field(owner, "token", nothing)
            set mmb_osb_label to _mmb_field(owner, "label", nothing)
            set mmb_osb_bytes to 0
            if is_text(mmb_osb_token) then
                set mmb_osb_bytes to mmb_osb_bytes + length(bytes.from_text(mmb_osb_token))
            end
            if is_text(mmb_osb_label) then
                set mmb_osb_bytes to mmb_osb_bytes + length(bytes.from_text(mmb_osb_label))
            end
            give back mmb_osb_bytes
        end
        give back 0
    end

    to _mmb_owner_proof_id(owner)
        if is_text(owner) then
            give back "text:" + owner
        end
        if is_record(owner) then
            set mmb_opi_token to _mmb_field(owner, "token", nothing)
            if is_text(mmb_opi_token) then
                give back "cap:" + mmb_opi_token
            end
        end
        give back "none"
    end

    to _mmb_hex_bucket(key)
        if not is_text(key) or length(key) < 2 then
            give back 0
        end
        set mmb_hb_bytes to bytes.from_text(text.slice(key, 0, 2))
        if length(mmb_hb_bytes) < 2 then
            give back 0
        end
        set mmb_hb_hi to mmb_hb_bytes[0]
        if mmb_hb_hi >= 48 and mmb_hb_hi <= 57 then
            set mmb_hb_hi to mmb_hb_hi - 48
        else
            set mmb_hb_hi to mmb_hb_hi - 87
        end
        set mmb_hb_lo to mmb_hb_bytes[1]
        if mmb_hb_lo >= 48 and mmb_hb_lo <= 57 then
            set mmb_hb_lo to mmb_hb_lo - 48
        else
            set mmb_hb_lo to mmb_hb_lo - 87
        end
        if mmb_hb_hi < 0 or mmb_hb_hi > 15 or mmb_hb_lo < 0 or mmb_hb_lo > 15 then
            give back 0
        end
        give back (mmb_hb_hi * 16 + mmb_hb_lo) % 64
    end

    to _mmb_bucket_table_set(table, index, value)
        set mmb_bts_out to []
        set mmb_bts_i to 0
        for each mmb_bts_item in table
            if mmb_bts_i is index then
                append("mmb_bts_out", value)
            else
                append("mmb_bts_out", mmb_bts_item)
            end
            set mmb_bts_i to mmb_bts_i + 1
        end
        give back mmb_bts_out
    end

    to _mmb_random_owner_id()
        // 256 bits of CSPRNG-seeded UUID text hashed to hex, truncated to a
        // 128-bit lowercase-hex identifier. Collisions are cryptographically
        // negligible and no monotonic counter can ever be exhausted.
        set mmb_roi_seed to uuid_generate() + "-" + uuid_generate()
        set mmb_roi_digest to hash_sha256(bytes.from_text(mmb_roi_seed))
        give back text.slice(mmb_roi_digest, 0, 32)
    end

    to _mmb_cap_issue_lookup(tag)
        set mmb_cil_bucket to _mmb_hex_bucket(tag)
        set mmb_cil_entries to _mmb_cap_issue_buckets[mmb_cil_bucket]
        set mmb_cil_index to 0
        while mmb_cil_index < length(mmb_cil_entries)
            if mmb_cil_entries[mmb_cil_index].tag is tag then
                give back {found: yes, bucket: mmb_cil_bucket, index: mmb_cil_index, count: mmb_cil_entries[mmb_cil_index].count}
            end
            set mmb_cil_index to mmb_cil_index + 1
        end
        give back {found: no, bucket: mmb_cil_bucket, index: 0, count: 0}
    end

    to _mmb_cap_issue_remove(tag)
        set mmb_cir_bucket to _mmb_hex_bucket(tag)
        set mmb_cir_entries to _mmb_cap_issue_buckets[mmb_cir_bucket]
        set mmb_cir_out to []
        for each mmb_cir_entry in mmb_cir_entries
            if mmb_cir_entry.tag is not tag then
                append("mmb_cir_out", mmb_cir_entry)
            end
        end
        set _mmb_cap_issue_buckets to _mmb_bucket_table_set(_mmb_cap_issue_buckets, mmb_cir_bucket, mmb_cir_out)
        give back yes
    end

    to _mmb_cap_issue_record(tag, capability)
        _mmb_require_internal_capability(capability)
        set mmb_cirp_found to _mmb_cap_issue_lookup(tag)
        if mmb_cirp_found.found is yes then
            if mmb_cirp_found.count >= _mmb_max_capabilities_per_tenant then
                _mmb_fail("owner capability issuance quota reached for this label")
            end
            set mmb_cirp_old_bucket to _mmb_cap_issue_buckets[mmb_cirp_found.bucket]
            set mmb_cirp_bucket_out to []
            set mmb_cirp_index to 0
            for each mmb_cirp_entry in mmb_cirp_old_bucket
                if mmb_cirp_index is mmb_cirp_found.index then
                    append("mmb_cirp_bucket_out", {tag: tag, count: mmb_cirp_found.count + 1})
                else
                    append("mmb_cirp_bucket_out", mmb_cirp_entry)
                end
                set mmb_cirp_index to mmb_cirp_index + 1
            end
            set _mmb_cap_issue_buckets to _mmb_bucket_table_set(_mmb_cap_issue_buckets, mmb_cirp_found.bucket, mmb_cirp_bucket_out)
            give back yes
        end
        // Bound the number of tracked label counters. Saturation fails
        // closed: retiring an old counter would reset its quota and let a
        // caller cycle labels to bypass the per-label issuance limit.
        if length(_mmb_cap_issue_queue) - _mmb_cap_issue_head >= _mmb_max_capability_labels then
            _mmb_fail("owner capability issuance label table is full")
        end
        set mmb_cirp_bucket to _mmb_cap_issue_buckets[mmb_cirp_found.bucket]
        set mmb_cirp_new_bucket to push(mmb_cirp_bucket, {tag: tag, count: 1})
        set _mmb_cap_issue_buckets to _mmb_bucket_table_set(_mmb_cap_issue_buckets, mmb_cirp_found.bucket, mmb_cirp_new_bucket)
        set _mmb_cap_issue_queue to push(_mmb_cap_issue_queue, tag)
        give back yes
    end

    // Full 256-bit SHA-256 hex digest of a capability label. The tag travels
    // inside the MAC-authenticated token and is compared against the caller's
    // label, so truncating it would make label substitution attacks
    // birthday-scaled; keep the full digest.
    to _mmb_cap_label_digest(label)
        if not is_text(label) then
            _mmb_fail("owner capability label must be text")
        end
        if length(label) > _mmb_max_owner_label_bytes then
            _mmb_fail("owner capability label exceeds the " + to_text(_mmb_max_owner_label_bytes) + "-byte cap")
        end
        set mmb_cld_label_bytes to bytes.from_text(label)
        if length(mmb_cld_label_bytes) > _mmb_max_owner_label_bytes then
            _mmb_fail("owner capability label exceeds the " + to_text(_mmb_max_owner_label_bytes) + "-byte cap")
        end
        set mmb_cld_message to _mmb_proof_message("mmb-owner-capability-label-v1", [label])
        give back hash_sha256(bytes.from_text(mmb_cld_message))
    end

    to _mmb_cap_token_mac(owner_id, label_digest, capability)
        _mmb_require_internal_capability(capability)
        if not is_text(owner_id) or not is_text(label_digest) then
            _mmb_fail("owner capability token fields must be text")
        end
        if length(owner_id) > _mmb_max_token_chars or length(label_digest) > _mmb_max_token_chars then
            _mmb_fail("owner capability token field exceeds cap")
        end
        set mmb_ctm_message to _mmb_proof_message("mmb-owner-capability-token-v2", [to_text(owner_id), label_digest])
        give back _mmb_hmac_text(mmb_ctm_message, capability)
    end

    to _mmb_revoked_lookup(owner_id)
        if not is_text(owner_id) then
            give back {found: no, bucket: 0, entries: []}
        end
        set mmb_rl_bucket to _mmb_hex_bucket(owner_id)
        set mmb_rl_entries to _mmb_revoked_buckets[mmb_rl_bucket]
        for each mmb_rl_entry in mmb_rl_entries
            if mmb_rl_entry.owner_id is owner_id then
                give back {found: yes, bucket: mmb_rl_bucket, entries: mmb_rl_entries}
            end
        end
        give back {found: no, bucket: mmb_rl_bucket, entries: mmb_rl_entries}
    end

    to _mmb_revoked_tenant_count(tag)
        set mmb_rtc_bucket to _mmb_hex_bucket(tag)
        set mmb_rtc_entries to _mmb_revocation_counts[mmb_rtc_bucket]
        set mmb_rtc_index to 0
        while mmb_rtc_index < length(mmb_rtc_entries)
            if mmb_rtc_entries[mmb_rtc_index].tag is tag then
                give back {found: yes, bucket: mmb_rtc_bucket, index: mmb_rtc_index, count: mmb_rtc_entries[mmb_rtc_index].count}
            end
            set mmb_rtc_index to mmb_rtc_index + 1
        end
        give back {found: no, bucket: mmb_rtc_bucket, index: 0, count: 0}
    end

    to _mmb_revoked_tenant_record(tag)
        set mmb_rtr_lookup to _mmb_revoked_tenant_count(tag)
        set mmb_rtr_entries to _mmb_revocation_counts[mmb_rtr_lookup.bucket]
        set mmb_rtr_out to []
        if mmb_rtr_lookup.found is yes then
            set mmb_rtr_i to 0
            for each mmb_rtr_entry in mmb_rtr_entries
                if mmb_rtr_i is mmb_rtr_lookup.index then
                    append("mmb_rtr_out", {tag: tag, count: mmb_rtr_lookup.count + 1})
                else
                    append("mmb_rtr_out", mmb_rtr_entry)
                end
                set mmb_rtr_i to mmb_rtr_i + 1
            end
        else
            set mmb_rtr_out to push(mmb_rtr_entries, {tag: tag, count: 1})
        end
        set _mmb_revocation_counts to _mmb_bucket_table_set(_mmb_revocation_counts, mmb_rtr_lookup.bucket, mmb_rtr_out)
        give back yes
    end

    to _mmb_revoked_remove_owner(owner_id)
        if not is_text(owner_id) then
            give back no
        end
        set mmb_rro_bucket to _mmb_hex_bucket(owner_id)
        set mmb_rro_entries to _mmb_revoked_buckets[mmb_rro_bucket]
        set mmb_rro_out to []
        set mmb_rro_removed to no
        for each mmb_rro_entry in mmb_rro_entries
            if mmb_rro_removed is no and mmb_rro_entry.owner_id is owner_id then
                set mmb_rro_removed to yes
            else
                set mmb_rro_out to push(mmb_rro_out, mmb_rro_entry)
            end
        end
        set _mmb_revoked_buckets to _mmb_bucket_table_set(_mmb_revoked_buckets, mmb_rro_bucket, mmb_rro_out)
        if mmb_rro_removed is yes then
            set _mmb_revoked_count to _mmb_revoked_count - 1
        end
        // Keep the per-principal revocation counters bounded alongside the
        // ledger: remove/decrement the evicted principal's counter entry.
        set mmb_rro_count_lookup to _mmb_revoked_tenant_count(owner_id)
        if mmb_rro_count_lookup.found is yes then
            set mmb_rro_count_entries to _mmb_revocation_counts[mmb_rro_count_lookup.bucket]
            set mmb_rro_count_out to []
            set mmb_rro_count_i to 0
            for each mmb_rro_count_entry in mmb_rro_count_entries
                if mmb_rro_count_i is mmb_rro_count_lookup.index then
                    if mmb_rro_count_lookup.count > 1 then
                        append("mmb_rro_count_out", {tag: owner_id, count: mmb_rro_count_lookup.count - 1})
                    end
                else
                    append("mmb_rro_count_out", mmb_rro_count_entry)
                end
                set mmb_rro_count_i to mmb_rro_count_i + 1
            end
            set _mmb_revocation_counts to _mmb_bucket_table_set(_mmb_revocation_counts, mmb_rro_count_lookup.bucket, mmb_rro_count_out)
        end
        give back mmb_rro_removed
    end

    // Decode and authenticate a capability token. Tokens embed a random
    // 128-bit hex owner id and a full label digest, both covered by the
    // module-key MAC, so an attacker cannot forge a principal or mutate a
    // label on a live token. Layout is exactly:
    // moc-<32 lowercase hex id>-<64 lowercase hex tag>-<64 lowercase hex mac>
    // for 166 characters total. Revocation lookup is a bucketed constant-size
    // lookup keyed by owner id; the decode path never mutates any table.
    to _mmb_cap_token_info(token, reject_revoked)
        if not is_text(token) or length(token) is not 166 then
            give back nothing
        end
        if text.slice(token, 0, 4) is not "moc-" then
            give back nothing
        end
        if text.slice(token, 36, 1) is not "-" or text.slice(token, 101, 1) is not "-" then
            give back nothing
        end
        set mmb_cti_id_text to text.slice(token, 4, 32)
        set mmb_cti_tag to text.slice(token, 37, 64)
        set mmb_cti_mac to text.slice(token, 102, 64)
        // Validate canonical lowercase hex in all three fields. Any
        // non-canonical encoding fails closed before MAC comparison.
        set mmb_cti_hex to mmb_cti_id_text + mmb_cti_tag + mmb_cti_mac
        set mmb_cti_hex_bytes to bytes.from_text(mmb_cti_hex)
        if length(mmb_cti_hex_bytes) is not 160 then
            give back nothing
        end
        set mmb_cti_hex_index to 0
        while mmb_cti_hex_index < 160
            set mmb_cti_byte to mmb_cti_hex_bytes[mmb_cti_hex_index]
            if not ((mmb_cti_byte >= 48 and mmb_cti_byte <= 57) or (mmb_cti_byte >= 97 and mmb_cti_byte <= 102)) then
                give back nothing
            end
            set mmb_cti_hex_index to mmb_cti_hex_index + 1
        end
        set mmb_cti_expected to _mmb_cap_token_mac(mmb_cti_id_text, mmb_cti_tag, _mmb_internal_capability)
        if _mmb_ct_equal(mmb_cti_mac, mmb_cti_expected) is not yes then
            give back nothing
        end
        if reject_revoked is yes then
            if _mmb_revoked_lookup(mmb_cti_id_text).found is yes then
                give back nothing
            end
        end
        give back {owner_id: mmb_cti_id_text, tag: mmb_cti_tag}
    end

    // Public records expose at most a capability label, never its secret
    // token. Internal tables retain the full key for ownership accounting.
    to _mmb_public_owner(owner)
        if is_text(owner) then
            give back owner
        end
        if is_record(owner) and _mmb_field(owner, "kind", nothing) is "owner_capability" then
            set mmb_po_token to _mmb_field(owner, "token", nothing)
            if is_text(mmb_po_token) and _mmb_ct_equal(mmb_po_token, _mmb_default_owner.token) is yes then
                give back "default"
            end
            set mmb_po_label to _mmb_field(owner, "label", "")
            if not is_text(mmb_po_label) then
                set mmb_po_label to ""
            end
            if length(mmb_po_label) > _mmb_max_owner_label_bytes or _mmb_text_has_unsafe(mmb_po_label) is yes then
                set mmb_po_label to ""
            end
            give back {kind: "owner_capability", label: mmb_po_label}
        end
        give back ""
    end

    to _mmb_owner_key(owner)
        give back _mmb_owner_key_mode(owner, yes)
    end

    to _mmb_owner_key_mode(owner, reject_revoked)
        if owner is nothing then
            give back _mmb_default_owner
        end
        if is_text(owner) then
            // Plain-text owner labels remain supported for compatibility, but
            // are byte-capped and reject control/bidi/invisible characters so
            // they cannot forge logs or widen ownership identities. The
            // literal text "default" is a distinct plain owner, not the
            // module-private default principal record.
            give back _mmb_bounded_owner_text(owner, "owner")
        end
        if is_record(owner) and _mmb_field(owner, "kind", nothing) is "owner_capability" then
            set mmb_ok_token to _mmb_field(owner, "token", nothing)
            if not is_text(mmb_ok_token) then
                _mmb_fail("owner capability token must be text")
            end
            if length(mmb_ok_token) > _mmb_max_token_chars then
                _mmb_fail("owner capability token is too long")
            end
            if _mmb_ct_equal(mmb_ok_token, _mmb_default_owner.token) is yes then
                give back _mmb_default_owner
            end
            set mmb_ok_info to _mmb_cap_token_info(mmb_ok_token, reject_revoked)
            if mmb_ok_info is nothing then
                _mmb_fail("unknown or stale owner capability")
            end
            set mmb_ok_label to _mmb_field(owner, "label", nothing)
            if not is_text(mmb_ok_label) then
                _mmb_fail("unknown or stale owner capability")
            end
            if length(mmb_ok_label) > _mmb_max_owner_label_bytes then
                _mmb_fail("owner capability label exceeds the " + to_text(_mmb_max_owner_label_bytes) + "-byte cap")
            end
            set mmb_ok_label_bytes to bytes.from_text(mmb_ok_label)
            if length(mmb_ok_label_bytes) > _mmb_max_owner_label_bytes then
                _mmb_fail("owner capability label exceeds the " + to_text(_mmb_max_owner_label_bytes) + "-byte cap")
            end
            if _mmb_text_has_unsafe(mmb_ok_label) is yes then
                _mmb_fail("owner capability label contains unsafe control or invisible characters")
            end
            set mmb_ok_digest to _mmb_cap_label_digest(mmb_ok_label)
            if _mmb_ct_equal(mmb_ok_digest, mmb_ok_info.tag) is not yes then
                _mmb_fail("unknown or stale owner capability")
            end
            give back {kind: "owner_capability", token: mmb_ok_token, label: mmb_ok_label, owner_id: mmb_ok_info.owner_id}
        end
        _mmb_fail("owner must be an authenticated owner capability or nothing")
    end

    to _mmb_revocation_position(owner_id)
        // Compatibility helper: report whether the owner id is revoked.
        if _mmb_revoked_lookup(owner_id).found is yes then
            give back {found: yes, index: 0}
        end
        give back {found: no, index: 0}
    end

    to create_owner_capability(label)
        set mmb_coc_label to label
        if mmb_coc_label is nothing then
            set mmb_coc_label to ""
        end
        if not is_text(mmb_coc_label) then
            _mmb_fail("owner capability label must be text or nothing")
        end
        if length(mmb_coc_label) > _mmb_max_owner_label_bytes then
            _mmb_fail("owner capability label exceeds the " + to_text(_mmb_max_owner_label_bytes) + "-byte cap")
        end
        set mmb_coc_label_bytes to bytes.from_text(mmb_coc_label)
        if length(mmb_coc_label_bytes) > _mmb_max_owner_label_bytes then
            _mmb_fail("owner capability label exceeds the " + to_text(_mmb_max_owner_label_bytes) + "-byte cap")
        end
        if _mmb_text_has_unsafe(mmb_coc_label) is yes then
            _mmb_fail("owner capability label contains unsafe control or invisible characters")
        end
        set mmb_coc_tag to _mmb_cap_label_digest(mmb_coc_label)
        // Issuance is self-authenticating and stateless; caller-chosen labels
        // are never used as a mutable security or quota principal.
        set mmb_coc_id to _mmb_random_owner_id()
        set mmb_coc_mac to _mmb_cap_token_mac(mmb_coc_id, mmb_coc_tag, _mmb_internal_capability)
        set mmb_coc_token to "moc-" + mmb_coc_id + "-" + mmb_coc_tag + "-" + mmb_coc_mac
        set mmb_coc_bytes to length(bytes.from_text(mmb_coc_token)) + length(mmb_coc_label_bytes)
        give back {kind: "owner_capability", token: mmb_coc_token, label: mmb_coc_label, bytes: mmb_coc_bytes, owner_id: mmb_coc_id}
    end

    to owner_capability(label)
        give back create_owner_capability(label)
    end

    to _mmb_revoke_owner_capability(value)
        set mmb_roc_token to nothing
        if is_text(value) then
            if length(value) <= _mmb_max_token_chars then
                set mmb_roc_token to value
            end
        else if is_record(value) then
            if _mmb_field(value, "kind", nothing) is "owner_capability" then
                set mmb_roc_candidate to _mmb_field(value, "token", nothing)
                if is_text(mmb_roc_candidate) then
                    if length(mmb_roc_candidate) <= _mmb_max_token_chars then
                        set mmb_roc_token to mmb_roc_candidate
                    end
                end
            end
        end
        if mmb_roc_token is nothing then
            give back no
        end
        set mmb_roc_info to _mmb_cap_token_info(mmb_roc_token, no)
        if mmb_roc_info is nothing then
            give back no
        end
        if _mmb_revoked_lookup(mmb_roc_info.owner_id).found is yes then
            give back no
        end
        // Quota accounting is bound to the authenticated owner id (the MAC-
        // authenticated principal inside the token), never to a caller-chosen
        // public label. Same-label capabilities therefore remain independent.
        set mmb_roc_tenant to _mmb_revoked_tenant_count(mmb_roc_info.owner_id)
        if mmb_roc_tenant.count >= _mmb_max_revoked_per_tenant then
            _mmb_fail("revocation quota exceeded for this authenticated principal")
        end
        // Global admission control: revocations are durable and fail closed
        // at capacity. Evicting the oldest entry would let a flood resurrect
        // a previously revoked credential, so saturation must reject the new
        // revocation rather than drop an old one.
        if _mmb_revoked_count >= _mmb_max_revoked_capabilities then
            _mmb_fail("revocation ledger is full; cannot record another revocation")
        end
        // Durable revocation: append to the bucket for the owner-id prefix
        // (O(1), no sorted-ledger rebuild) and record the per-principal count.
        set mmb_roc_record to {owner_id: mmb_roc_info.owner_id, tag: mmb_roc_info.tag}
        set mmb_roc_bucket to _mmb_revoked_lookup(mmb_roc_info.owner_id).bucket
        set mmb_roc_entries to push(_mmb_revoked_buckets[mmb_roc_bucket], mmb_roc_record)
        set _mmb_revoked_buckets to _mmb_bucket_table_set(_mmb_revoked_buckets, mmb_roc_bucket, mmb_roc_entries)
        set _mmb_revoked_queue to push(_mmb_revoked_queue, mmb_roc_info.owner_id)
        set _mmb_revoked_count to _mmb_revoked_count + 1
        _mmb_revoked_tenant_record(mmb_roc_info.owner_id)
        // Cascade-release every live resource owned by the revoked principal
        // so revocation cannot leave quota-charged handles/contexts stranded.
        _mmb_revoked_owner_release_by_id(mmb_roc_info.owner_id, _mmb_internal_capability)
        give back yes
    end

    to _mmb_revoked_owner_matches(owner, owner_id)
        // Match only an authenticated capability owner record by its
        // module-authenticated owner id. Never match raw text or trust a
        // caller-supplied id without the verified revocation record.
        if not is_record(owner) then
            give back no
        end
        if _mmb_field(owner, "kind", nothing) is not "owner_capability" then
            give back no
        end
        set mmb_rom_id to _mmb_field(owner, "owner_id", nothing)
        if is_text(mmb_rom_id) and is_text(owner_id) then
            if mmb_rom_id is owner_id then
                give back yes
            end
        end
        if is_number(mmb_rom_id) and is_number(owner_id) and mmb_rom_id is owner_id then
            give back yes
        end
        give back no
    end

    to _mmb_revoked_owner_release(token, capability)
        _mmb_require_internal_capability(capability)
        if not is_text(token) or length(token) > _mmb_max_token_chars then
            _mmb_fail("revocation release requires an authenticated capability token")
        end
        set mmb_ror_info to _mmb_cap_token_info(token, no)
        if mmb_ror_info is nothing then
            _mmb_fail("revocation release requires an authenticated capability token")
        end
        if _mmb_revoked_lookup(mmb_ror_info.owner_id).found is not yes then
            _mmb_fail("revocation release requires a recorded revocation")
        end
        give back _mmb_revoked_owner_release_by_id(mmb_ror_info.owner_id, capability)
    end

    to _mmb_revoked_owner_release_by_id(owner_id, capability)
        _mmb_require_internal_capability(capability)
        if _mmb_revoked_lookup(owner_id).found is not yes then
            _mmb_fail("revocation release requires a recorded revocation")
        end
        set mmb_ror_owner_id to owner_id
        // Remove source handles owned by the revoked principal and recompute
        // retained byte accounting in one pass.
        set mmb_ror_handles to []
        set mmb_ror_handle_bytes to 0
        for each mmb_ror_entry in _mmb_source_handles
            if _mmb_revoked_owner_matches(mmb_ror_entry.owner, mmb_ror_owner_id) is yes then
                // dropped
            else
                set mmb_ror_handles to push(mmb_ror_handles, mmb_ror_entry)
                set mmb_ror_handle_bytes to mmb_ror_handle_bytes + mmb_ror_entry.bytes
            end
        end
        set _mmb_source_handles to mmb_ror_handles
        set _mmb_source_handle_bytes to mmb_ror_handle_bytes
        // Remove contexts owned by the revoked principal, tombstone their
        // secrets, and release any bound source handle they still own.
        set mmb_ror_contexts to []
        set mmb_ror_context_bytes to 0
        set mmb_ror_released to []
        for each mmb_ror_ctx in _mmb_contexts
            if _mmb_revoked_owner_matches(mmb_ror_ctx.owner, mmb_ror_owner_id) is yes then
                set mmb_ror_released to push(mmb_ror_released, mmb_ror_ctx)
            else
                set mmb_ror_contexts to push(mmb_ror_contexts, mmb_ror_ctx)
                set mmb_ror_context_bytes to mmb_ror_context_bytes + mmb_ror_ctx.bytes
            end
        end
        set _mmb_contexts to mmb_ror_contexts
        set _mmb_context_bytes to mmb_ror_context_bytes
        for each mmb_ror_ctx in mmb_ror_released
            // Tombstone inline so released context ids/secrets cannot replay.
            if is_text(mmb_ror_ctx.id) and is_text(mmb_ror_ctx.secret) then
                if length(mmb_ror_ctx.id) <= _mmb_max_token_chars and length(mmb_ror_ctx.secret) <= _mmb_max_token_chars then
                    set mmb_ror_tombstones to push(_mmb_context_tombstones, {id: mmb_ror_ctx.id, secret: mmb_ror_ctx.secret})
                    while length(mmb_ror_tombstones) > _mmb_max_context_tombstones
                        set mmb_ror_tombstones to _mmb_slice(mmb_ror_tombstones, 1, length(mmb_ror_tombstones))
                    end
                    set _mmb_context_tombstones to mmb_ror_tombstones
                end
            end
        end
        give back yes
    end

    to revoke_owner_capability(value)
        give back _mmb_revoke_owner_capability(value)
    end

    to release_owner_capability(value)
        give back _mmb_revoke_owner_capability(value)
    end

    to revoke_capability(value)
        give back _mmb_revoke_owner_capability(value)
    end

    to _mmb_owner_equal(left, right)
        set mmb_oe_left to left
        set mmb_oe_right to right
        if mmb_oe_left is nothing then
            set mmb_oe_left to _mmb_default_owner
        end
        if mmb_oe_right is nothing then
            set mmb_oe_right to _mmb_default_owner
        end
        if is_text(mmb_oe_left) and is_text(mmb_oe_right) then
            if mmb_oe_left is mmb_oe_right then
                give back yes
            end
            give back no
        end
        if is_record(mmb_oe_left) and is_record(mmb_oe_right) then
            if _mmb_field(mmb_oe_left, "kind", nothing) is "owner_capability" and _mmb_field(mmb_oe_right, "kind", nothing) is "owner_capability" then
                set mmb_oe_left_id to _mmb_field(mmb_oe_left, "owner_id", nothing)
                set mmb_oe_right_id to _mmb_field(mmb_oe_right, "owner_id", nothing)
                if is_number(mmb_oe_left_id) and is_number(mmb_oe_right_id) then
                    give back mmb_oe_left_id is mmb_oe_right_id
                end
                if is_text(mmb_oe_left_id) and is_text(mmb_oe_right_id) then
                    // Owner ids are random public 128-bit identifiers; direct
                    // equality keeps hot quota/eviction scans bounded and
                    // still distinguishes distinct capabilities.
                    if mmb_oe_left_id is mmb_oe_right_id then
                        give back yes
                    end
                    give back no
                end
                set mmb_oe_left_token to _mmb_field(mmb_oe_left, "token", nothing)
                set mmb_oe_right_token to _mmb_field(mmb_oe_right, "token", nothing)
                if is_text(mmb_oe_left_token) and is_text(mmb_oe_right_token) then
                    give back _mmb_ct_equal(mmb_oe_left_token, mmb_oe_right_token)
                end
            end
        end
        give back no
    end

    to _mmb_list_remove_at(values, index)
        set mmb_lra_out to []
        set mmb_lra_index to 0
        for each mmb_lra_value in values
            if mmb_lra_index is not index then
                append("mmb_lra_out", mmb_lra_value)
            end
            set mmb_lra_index to mmb_lra_index + 1
        end
        give back mmb_lra_out
    end

    // Select one entry to evict from a full table. Policy:
    // 1. Prefer an older entry owned by the caller that is adding data. The
    //    newly appended entry is always last, so index < length - 1 keeps the
    //    caller's newest handle alive.
    // 2. Otherwise reclaim the oldest entry of the foreign owner that holds
    //    the most entries, and only when that owner keeps at least one entry
    //    afterwards.
    // 3. If every foreign owner holds a single entry, reclaim the newest
    //    single-entry foreign owner instead of rejecting the new tenant. This
    //    keeps admission live under a single-entry Sybil population cap while
    //    preserving the oldest established anchors (a victim created before a
    //    flood is never selected). The newly appended entry is never evicted.
    to _mmb_owner_identity_key(owner)
        if is_text(owner) then
            give back "t" + owner
        end
        if is_record(owner) then
            set mmb_oik_id to _mmb_field(owner, "owner_id", nothing)
            if is_number(mmb_oik_id) then
                give back "c" + to_text(mmb_oik_id)
            end
            if is_text(mmb_oik_id) then
                give back "c" + mmb_oik_id
            end
            set mmb_oik_token to _mmb_field(owner, "token", nothing)
            if is_text(mmb_oik_token) then
                give back "k" + mmb_oik_token
            end
        end
        give back "x"
    end

    to _mmb_entry_evict_index(entries, owner)
        set mmb_eei_last to length(entries) - 1
        if mmb_eei_last <= 0 then
            give back -1
        end
        set mmb_eei_owner_key to _mmb_owner_identity_key(owner)
        set mmb_eei_index to 0
        while mmb_eei_index < mmb_eei_last
            if _mmb_owner_identity_key(entries[mmb_eei_index].owner) is mmb_eei_owner_key then
                give back mmb_eei_index
            end
            set mmb_eei_index to mmb_eei_index + 1
        end
        // Count foreign owner entries once using cached owner identity keys
        // instead of repeatedly unpacking capability records inside an O(n^2)
        // scan; this keeps eviction fast even with a saturated table.
        set mmb_eei_unique to []
        set mmb_eei_i to 0
        while mmb_eei_i < mmb_eei_last
            set mmb_eei_key to _mmb_owner_identity_key(entries[mmb_eei_i].owner)
            set mmb_eei_found to -1
            set mmb_eei_k to 0
            while mmb_eei_k < length(mmb_eei_unique)
                if mmb_eei_unique[mmb_eei_k].key is mmb_eei_key then
                    set mmb_eei_found to mmb_eei_k
                end
                set mmb_eei_k to mmb_eei_k + 1
            end
            if mmb_eei_found < 0 then
                set mmb_eei_unique to push(mmb_eei_unique, {key: mmb_eei_key, count: 1, first: mmb_eei_i})
            else
                set mmb_eei_updated to []
                set mmb_eei_u to 0
                for each mmb_eei_rec in mmb_eei_unique
                    if mmb_eei_u is mmb_eei_found then
                        set mmb_eei_updated to push(mmb_eei_updated, {key: mmb_eei_rec.key, count: mmb_eei_rec.count + 1, first: mmb_eei_rec.first})
                    else
                        set mmb_eei_updated to push(mmb_eei_updated, mmb_eei_rec)
                    end
                    set mmb_eei_u to mmb_eei_u + 1
                end
                set mmb_eei_unique to mmb_eei_updated
            end
            set mmb_eei_i to mmb_eei_i + 1
        end
        // Largest foreign owner with at least two entries wins; ties keep the
        // oldest candidate index. If none exists, every old entry belongs to a
        // distinct foreign single-entry owner, so reclaim the newest one
        // (index last - 1). This preserves the oldest established anchors.
        set mmb_eei_best_count to 1
        set mmb_eei_best_first to -1
        for each mmb_eei_rec in mmb_eei_unique
            if mmb_eei_rec.count > mmb_eei_best_count then
                set mmb_eei_best_count to mmb_eei_rec.count
                set mmb_eei_best_first to mmb_eei_rec.first
            end
        end
        if mmb_eei_best_first >= 0 then
            give back mmb_eei_best_first
        end
        give back mmb_eei_last - 1
    end

    // Per-owner quota accounting used before the transactional staging loop.
    to _mmb_owner_totals(entries, owner)
        set mmb_ot_count to 0
        set mmb_ot_bytes to 0
        for each mmb_ot_entry in entries
            if _mmb_owner_equal(mmb_ot_entry.owner, owner) is yes then
                set mmb_ot_count to mmb_ot_count + 1
                set mmb_ot_bytes to mmb_ot_bytes + mmb_ot_entry.bytes
            end
        end
        give back {count: mmb_ot_count, bytes: mmb_ot_bytes}
    end

    // Check whether a new owner-scoped entry fits the global and per-owner
    // hard caps. Global pressure is resolved transactionally in the staging
    // loop: first reuse same-owner entries, then reclaim the oldest entry of
    // the largest multi-entry foreign owner, and finally reclaim the newest
    // single-entry foreign owner so new tenants keep getting admitted while
    // the oldest established anchors are preserved.
    to _mmb_owner_can_retain(entries, owner, new_bytes, max_entries, max_bytes, total_bytes, owner_max_entries, owner_max_bytes)
        if max_entries < 1 or new_bytes > max_bytes then
            give back no
        end
        if owner_max_entries < 1 or new_bytes > owner_max_bytes then
            give back no
        end
        give back yes
    end

    to _mmb_retention_exceeded(entries, owner, total_bytes, max_entries, max_bytes, owner_max_entries, owner_max_bytes)
        if length(entries) > max_entries or total_bytes > max_bytes then
            give back yes
        end
        set mmb_re_own to _mmb_owner_totals(entries, owner)
        if mmb_re_own.count > owner_max_entries or mmb_re_own.bytes > owner_max_bytes then
            give back yes
        end
        give back no
    end

    to _mmb_retention_check(label, byte_count, cap)
        if byte_count > cap then
            _mmb_fail(label + " of " + to_text(byte_count) + " bytes exceeds the " + to_text(cap) + "-byte retention cap")
        end
        give back yes
    end

    to _mmb_source_signature(token)
        if not is_text(token) then
            give back nothing
        end
        if length(token) > _mmb_max_token_chars then
            give back nothing
        end
        set mmb_ss_found to nothing
        for each mmb_ss_entry in _mmb_source_handles
            if _mmb_ct_equal(mmb_ss_entry.token, token) is yes then
                set mmb_ss_found to mmb_ss_entry.signature
            end
        end
        give back mmb_ss_found
    end

    to _mmb_register_source_handle_owned(data, owner)
        // Re-authenticate any owner presented to this internal helper so an
        // exposed-namespace caller cannot register under a forged owner id.
        set owner to _mmb_owner_key(owner)
        // Active owner population is bounded by the global 128-entry table,
        // and a saturated single-entry population reclaims its newest foreign
        // entry rather than rejecting new tenants forever.
        // Validate and cap the buffer in bytes before charging or hashing it.
        // Text is converted with the conservative UTF-8 pre-cap so multibyte
        // input can never expand past the retention cap; lists are validated
        // and length-checked before any element walk.
        set data to _mmb_input_bounded(data, "source buffer", _mmb_max_input_bytes)
        // Account retained data plus the stored owner token/text bytes.
        if is_text(data) then
            set mmb_rsh_data_bytes to length(bytes.from_text(data))
        else
            set mmb_rsh_data_bytes to length(data)
        end
        set mmb_rsh_bytes to mmb_rsh_data_bytes + _mmb_owner_storage_bytes(owner)
        // The hard cap includes a single buffer: an oversized buffer is never
        // retained even when it is the only handle in the store.
        _mmb_retention_check("source buffer", mmb_rsh_bytes, _mmb_max_source_handle_bytes)
        _mmb_retention_check("source buffer owner quota", mmb_rsh_bytes, _mmb_max_owner_source_handle_bytes)
        if _mmb_owner_can_retain(_mmb_source_handles, owner, mmb_rsh_bytes, _mmb_max_source_handles, _mmb_max_source_handle_bytes, _mmb_source_handle_bytes, _mmb_max_owner_source_handles, _mmb_max_owner_source_handle_bytes) is not yes then
            _mmb_fail("source handle retention is full for other owners; release or reuse existing handles")
        end
        set mmb_rsh_signature to _mmb_buffer_signature_known(data, mmb_rsh_data_bytes)
        set mmb_rsh_token to "mbh-" + uuid_generate() + "-" + uuid_generate()
        set mmb_rsh_generation to "hng-" + uuid_generate()
        // Stage every mutation locally, prove all evictions are same-owner or
        // a non-last foreign entry, and commit only after the final plan is
        // valid. A failure never leaves orphan signatures or incorrect byte
        // accounting in globals.
        set mmb_rsh_entries to push(_mmb_source_handles, {token: mmb_rsh_token, data: data, bytes: mmb_rsh_bytes, owner: owner, signature: mmb_rsh_signature, bound_secret: nothing, generation: mmb_rsh_generation})
        set mmb_rsh_total to _mmb_source_handle_bytes + mmb_rsh_bytes
        while _mmb_retention_exceeded(mmb_rsh_entries, owner, mmb_rsh_total, _mmb_max_source_handles, _mmb_max_source_handle_bytes, _mmb_max_owner_source_handles, _mmb_max_owner_source_handle_bytes) is yes
            set mmb_rsh_index to _mmb_entry_evict_index(mmb_rsh_entries, owner)
            if mmb_rsh_index < 0 then
                _mmb_fail("source handle retention cap cannot evict another owner's handle")
            end
            set mmb_rsh_evicted to mmb_rsh_entries[mmb_rsh_index]
            set mmb_rsh_total to mmb_rsh_total - mmb_rsh_evicted.bytes
            set mmb_rsh_entries to _mmb_list_remove_at(mmb_rsh_entries, mmb_rsh_index)
        end
        set _mmb_source_handles to mmb_rsh_entries
        set _mmb_source_handle_bytes to mmb_rsh_total
        give back mmb_rsh_token
    end

    to _mmb_register_source_handle(data)
        give back _mmb_register_source_handle_owned(data, nothing)
    end

    to _mmb_source_token_index(token)
        if not is_text(token) then
            give back -1
        end
        if length(token) > _mmb_max_token_chars then
            give back -1
        end
        set mmb_sti_index to 0
        set mmb_sti_found to -1
        while mmb_sti_index < length(_mmb_source_handles)
            if _mmb_ct_equal(_mmb_source_handles[mmb_sti_index].token, token) is yes then
                set mmb_sti_found to mmb_sti_index
            end
            set mmb_sti_index to mmb_sti_index + 1
        end
        give back mmb_sti_found
    end

    to _mmb_source_handle_entry_raw(token, capability)
        _mmb_require_internal_capability(capability)
        set mmb_she_index to _mmb_source_token_index(token)
        if mmb_she_index < 0 then
            give back nothing
        end
        give back _mmb_source_handles[mmb_she_index]
    end

    // Namespace-visible lookup returns only public fields so callers cannot
    // read private owner tokens or context secrets out of the internal table.
    to _mmb_source_handle_entry(token)
        set mmb_she_entry to _mmb_source_handle_entry_raw(token, _mmb_internal_capability)
        if mmb_she_entry is nothing then
            give back nothing
        end
        set mmb_she_has_bound to _mmb_field(mmb_she_entry, "bound_secret", nothing) is not nothing
        give back {token: mmb_she_entry.token, owner: _mmb_public_owner(mmb_she_entry.owner), bytes: mmb_she_entry.bytes, generation: _mmb_field(mmb_she_entry, "generation", ""), bound: mmb_she_has_bound}
    end

    to _mmb_source_handle_valid(token)
        give back _mmb_source_token_index(token) >= 0
    end

    // Bind a context-owned source handle to its context secret for release
    // authorization while keeping accounting charged to the context tenant.
    // Staged candidate entries are revalidated against global and per-owner
    // quotas before anything commits.
    to _mmb_source_handle_bind_context(token, owner, secret, capability)
        _mmb_require_internal_capability(capability)
        if not is_text(token) or not is_text(secret) then
            _mmb_fail("context source handle binding requires text token and secret")
        end
        set owner to _mmb_owner_key(owner)
        set mmb_shb_out to []
        set mmb_shb_total to 0
        set mmb_shb_found to no
        for each mmb_shb_entry in _mmb_source_handles
            set mmb_shb_next to mmb_shb_entry
            if _mmb_ct_equal(mmb_shb_entry.token, token) is yes then
                if _mmb_owner_equal(mmb_shb_entry.owner, owner) is not yes then
                    _mmb_fail("context source handle owner does not match its tenant")
                end
                set mmb_shb_existing to _mmb_field(mmb_shb_entry, "bound_secret", nothing)
                set mmb_shb_added to length(bytes.from_text(secret))
                if is_text(mmb_shb_existing) then
                    if _mmb_ct_equal(mmb_shb_existing, secret) is not yes then
                        _mmb_fail("context source handle is already bound to another secret")
                    end
                    set mmb_shb_added to 0
                end
                set mmb_shb_copy to mmb_shb_entry
                set mmb_shb_copy.bound_secret to secret
                // Charge the retained bound secret to the same owner quota as
                // the buffer; binding must not hide bytes from accounting.
                set mmb_shb_copy.bytes to mmb_shb_entry.bytes + mmb_shb_added
                set mmb_shb_next to mmb_shb_copy
                set mmb_shb_found to yes
            end
            set mmb_shb_out to push(mmb_shb_out, mmb_shb_next)
            set mmb_shb_total to mmb_shb_total + mmb_shb_next.bytes
        end
        if mmb_shb_found is not yes then
            _mmb_fail("context source handle is missing during binding")
        end
        if _mmb_retention_exceeded(mmb_shb_out, owner, mmb_shb_total, _mmb_max_source_handles, _mmb_max_source_handle_bytes, _mmb_max_owner_source_handles, _mmb_max_owner_source_handle_bytes) is yes then
            _mmb_fail("source handle retention exceeds quotas after context binding")
        end
        set _mmb_source_handles to mmb_shb_out
        set _mmb_source_handle_bytes to mmb_shb_total
    end

    to _mmb_release_source_handle(token, owner)
        if not is_text(token) then
            give back no
        end
        if length(token) > _mmb_max_token_chars then
            give back no
        end
        set mmb_rsh_owner to nothing
        try
            set mmb_rsh_owner to _mmb_owner_key(owner)
        catch mmb_rsh_owner_problem
            // A revoked capability is still an authenticated identity and may
            // clean up any stored handle it still owns.
            try
                set mmb_rsh_owner to _mmb_owner_key_mode(owner, no)
            catch mmb_rsh_cleanup_problem
                give back no
            end
        end
        set mmb_rsh_found to no
        set mmb_rsh_out to []
        set mmb_rsh_total to 0
        for each mmb_rsh_entry in _mmb_source_handles
            set mmb_rsh_token_match to _mmb_ct_equal(mmb_rsh_entry.token, token)
            set mmb_rsh_owner_match to _mmb_owner_equal(mmb_rsh_entry.owner, mmb_rsh_owner)
            set mmb_rsh_bound to _mmb_field(mmb_rsh_entry, "bound_secret", nothing) is not nothing
            if mmb_rsh_token_match is yes and mmb_rsh_owner_match is yes and mmb_rsh_bound is no then
                set mmb_rsh_found to yes
            else
                set mmb_rsh_out to push(mmb_rsh_out, mmb_rsh_entry)
                set mmb_rsh_total to mmb_rsh_total + mmb_rsh_entry.bytes
            end
        end
        if mmb_rsh_found is yes then
            set _mmb_source_handles to mmb_rsh_out
            set _mmb_source_handle_bytes to mmb_rsh_total
        end
        give back mmb_rsh_found
    end

    // Internal-only release for a context-bound handle; callers must present
    // the context secret that was bound at creation/remint time.
    to _mmb_release_bound_source_handle(token, secret, capability)
        _mmb_require_internal_capability(capability)
        if not is_text(token) or not is_text(secret) then
            give back no
        end
        if length(token) > _mmb_max_token_chars or length(secret) > _mmb_max_token_chars then
            give back no
        end
        set mmb_rbs_found to no
        set mmb_rbs_out to []
        set mmb_rbs_total to 0
        for each mmb_rbs_entry in _mmb_source_handles
            set mmb_rbs_token_match to _mmb_ct_equal(mmb_rbs_entry.token, token)
            set mmb_rbs_secret_match to no
            set mmb_rbs_bound to _mmb_field(mmb_rbs_entry, "bound_secret", nothing)
            if is_text(mmb_rbs_bound) then
                set mmb_rbs_secret_match to _mmb_ct_equal(mmb_rbs_bound, secret)
            end
            if mmb_rbs_token_match is yes and mmb_rbs_secret_match is yes then
                set mmb_rbs_found to yes
            else
                set mmb_rbs_out to push(mmb_rbs_out, mmb_rbs_entry)
                set mmb_rbs_total to mmb_rbs_total + mmb_rbs_entry.bytes
            end
        end
        if mmb_rbs_found is yes then
            set _mmb_source_handles to mmb_rbs_out
            set _mmb_source_handle_bytes to mmb_rbs_total
        end
        give back mmb_rbs_found
    end

    to release_source_handle(token, owner)
        give back _mmb_release_source_handle(token, owner)
    end

    to _mmb_provenance_guard(value)
        if not is_record(value) then
            give back yes
        end
        if _mmb_first_value_field(value, ["source_data", "source_buffer", "raw_data", "buffer", "input_data"], nothing) is not nothing then
            if _mmb_first_value_field(value, ["source_handle", "buffer_handle"], nothing) is nothing then
                _mmb_fail("payload record is stale: missing validated source handle")
            end
        end
        give back yes
    end

    // Resolve an already-validated backing buffer through its opaque handle.
    // The full SHA-256 identity of the supplied value is compared in constant
    // time with the canonical registered buffer, and the canonical buffer is
    // returned, so colliding caller data can never become the backing store.
    // Unknown explicit handles are stale rather than silently revalidated.
    to _mmb_source_bytes(value, token, label)
        if token is nothing then
            give back _mmb_input(value, label)
        end
        set mmb_sb_entry to _mmb_source_handle_entry_raw(token, _mmb_internal_capability)
        if mmb_sb_entry is nothing then
            _mmb_fail("payload record is stale: source handle is stale or unknown")
        end
        if not is_list(value) and not is_text(value) then
            _mmb_fail(label + " must be text or a list of byte values")
        end
        // Fast path: exact canonical buffer equality proves the full SHA-256
        // identity without rehashing on every page read. Any unequal value is
        // hashed in full and compared in constant time against the signature
        // stored when the handle was registered.
        if value is not mmb_sb_entry.data then
            if _mmb_buffer_matches_signature(value, mmb_sb_entry.signature, length(mmb_sb_entry.data)) is not yes then
                _mmb_fail("payload record is stale: source handle does not match its source buffer")
            end
        end
        give back mmb_sb_entry.data
    end

    to _mmb_geometry(data, start, limit)
        set mmb_ph_length to length(data)
        if start > limit then
            _mmb_fail("box offset " + to_text(start) + " is beyond the parent boundary " + to_text(limit))
        end
        if start >= mmb_ph_length or limit - start < 8 then
            _mmb_fail("box header is truncated: eight bytes are required for the size and type fields")
        end
        set mmb_ph_size32 to _mmb_u32be_known(data, start, mmb_ph_length, "box size")
        set mmb_ph_type_bytes to _mmb_bytes_slice_known(data, start + 4, start + 8, mmb_ph_length)
        set mmb_ph_type to _mmb_type_text(mmb_ph_type_bytes)
        set mmb_ph_type_hex to _mmb_hex_range(mmb_ph_type_bytes, 0, 4)
        set mmb_ph_header_size to 8
        set mmb_ph_is_large to no
        set mmb_ph_is_zero to no
        set mmb_ph_large to nothing
        set mmb_ph_size to _mmb_zero
        if mmb_ph_size32 is 1 then
            set mmb_ph_is_large to yes
            if limit - start < 16 then
                _mmb_fail("box largesize is truncated: sixteen bytes are required for size, type, and largesize")
            end
            set mmb_ph_large to _mmb_u64be_known(data, start + 8, mmb_ph_length, "box largesize")
            set mmb_ph_header_size to 16
            set mmb_ph_size to mmb_ph_large
        else if mmb_ph_size32 is 0 then
            set mmb_ph_is_zero to yes
            set mmb_ph_size to decimal.from_number(limit - start)
        else
            set mmb_ph_size to decimal.from_number(mmb_ph_size32)
        end
        set mmb_ph_has_uuid to no
        set mmb_ph_uuid to []
        if mmb_ph_type is "uuid" then
            set mmb_ph_has_uuid to yes
            if limit - start < mmb_ph_header_size + 16 then
                _mmb_fail("uuid box is truncated: sixteen extended type bytes are required after the header")
            end
            set mmb_ph_uuid to _mmb_bytes_slice_known(data, start + mmb_ph_header_size, start + mmb_ph_header_size + 16, mmb_ph_length)
            set mmb_ph_header_size to mmb_ph_header_size + 16
        end
        set mmb_ph_header_dec to decimal.from_number(mmb_ph_header_size)
        if mmb_ph_size < mmb_ph_header_dec then
            if mmb_ph_is_zero is yes then
                _mmb_fail("box is truncated before its payload: the parent ends inside the header")
            end
            _mmb_fail("box size " + to_text(mmb_ph_size) + " is smaller than its " + to_text(mmb_ph_header_size) + "-byte header")
        end
        set mmb_ph_start_dec to decimal.from_number(start)
        set mmb_ph_end_dec to mmb_ph_start_dec + mmb_ph_size
        if mmb_ph_end_dec > _mmb_u64_max then
            _mmb_fail("64-bit box size overflows: offset plus size exceeds the unsigned 64-bit range")
        end
        set mmb_ph_limit_dec to decimal.from_number(limit)
        if mmb_ph_end_dec > mmb_ph_limit_dec then
            _mmb_fail("box '" + mmb_ph_type + "' declares " + to_text(mmb_ph_size) + " bytes but only " + to_text(limit - start) + " bytes remain in the parent")
        end
        set mmb_ph_end to decimal.to_number(mmb_ph_end_dec)
        set mmb_ph_payload_offset to start + mmb_ph_header_size
        set mmb_ph_payload_size to mmb_ph_end - mmb_ph_payload_offset
        set mmb_ph_uuid_text to ""
        if mmb_ph_has_uuid is yes then
            set mmb_ph_uuid_text to _mmb_uuid_text(mmb_ph_uuid)
        end
        set mmb_ph_large_output to nothing
        if mmb_ph_large is not nothing then
            set mmb_ph_large_output to decimal.to_number(mmb_ph_large)
        end
        give back {ok: yes, valid: yes, offset: start, start: start, size: decimal.to_number(mmb_ph_size), box_size: decimal.to_number(mmb_ph_size), declared_size: mmb_ph_size32, raw_size: mmb_ph_size32, largesize: mmb_ph_large_output, large_size: mmb_ph_large_output, uses_largesize: mmb_ph_is_large, is_largesize: mmb_ph_is_large, large: mmb_ph_is_large, extends_to_end: mmb_ph_is_zero, switches_to_end: mmb_ph_is_zero, size_zero: mmb_ph_is_zero, to_end: mmb_ph_is_zero, size_zero_swallows_siblings: mmb_ph_is_zero, swallows_trailing_siblings: mmb_ph_is_zero, type: mmb_ph_type, box_type: mmb_ph_type, type_text: mmb_ph_type, fourcc: mmb_ph_type, type_hex: mmb_ph_type_hex, type_bytes: mmb_ph_type_bytes, uuid: mmb_ph_uuid, uuid_bytes: mmb_ph_uuid, user_type: mmb_ph_uuid, usertype: mmb_ph_uuid, user_type_bytes: mmb_ph_uuid, extended_type: mmb_ph_uuid, extended_type_bytes: mmb_ph_uuid, uuid_text: mmb_ph_uuid_text, has_uuid: mmb_ph_has_uuid, header_offset: start, box_header_offset: start, header_size: mmb_ph_header_size, header_length: mmb_ph_header_size, header_end: mmb_ph_payload_offset, payload_offset: mmb_ph_payload_offset, data_offset: mmb_ph_payload_offset, payload_size: mmb_ph_payload_size, data_length: mmb_ph_payload_size, end_offset: mmb_ph_end, next: mmb_ph_end, total_size: mmb_ph_end - start, parent_end: limit, source_limit: limit}
    end

    to _mmb_parse_header(data, start, limit, token, truncated, capability)
        _mmb_require_internal_capability(capability)
        set mmb_ph_sig to _mmb_source_signature(token)
        if mmb_ph_sig is nothing then
            set mmb_ph_sig to _mmb_buffer_signature_known(data, length(data))
        end
        give back _mmb_parse_header_sig(data, start, limit, token, truncated, mmb_ph_sig, capability)
    end

    to _mmb_parse_header_sig(data, start, limit, token, truncated, mmb_ph_sig, capability)
        _mmb_require_internal_capability(capability)
        set mmb_ph_length to length(data)
        set mmb_ph_geo to _mmb_geometry(data, start, limit)
        set mmb_ph_payload_offset to mmb_ph_geo.payload_offset
        set mmb_ph_payload_size to mmb_ph_geo.payload_size
        set mmb_ph_end to mmb_ph_geo.end_offset
        set mmb_ph_payload_view to _mmb_view_sig(data, mmb_ph_payload_offset, mmb_ph_end, token, mmb_ph_geo.header_offset, mmb_ph_geo.header_size, mmb_ph_payload_offset, mmb_ph_payload_size, mmb_ph_end, limit, "payload", mmb_ph_sig, truncated, capability)
        set mmb_ph_payload to mmb_ph_payload_view
        set mmb_ph_payload_eager to no
        if mmb_ph_payload_size <= _mmb_max_eager then
            set mmb_ph_payload to _mmb_bytes_slice_known(data, mmb_ph_payload_offset, mmb_ph_end, mmb_ph_length)
            set mmb_ph_payload_eager to yes
        end
        set mmb_ph_payload_preview to mmb_ph_payload
        if mmb_ph_payload_size > _mmb_preview_bytes then
            set mmb_ph_payload_preview to _mmb_bytes_slice_known(data, mmb_ph_payload_offset, mmb_ph_payload_offset + _mmb_preview_bytes, mmb_ph_length)
        end
        set mmb_ph_proof to _mmb_make_proof(token, mmb_ph_sig, start, mmb_ph_geo.header_size, mmb_ph_geo.payload_offset, mmb_ph_geo.payload_size, mmb_ph_geo.end_offset, limit, "box", start, mmb_ph_geo.end_offset, truncated is yes, capability)
        // Return a freshly constructed flat record. Mutating fields onto the
        // geometry record leaves persistent update chains that make repeated
        // collection into page lists needlessly expensive.
        give back {
            ok: mmb_ph_geo.ok,
            valid: mmb_ph_geo.valid,
            offset: mmb_ph_geo.offset,
            start: mmb_ph_geo.start,
            size: mmb_ph_geo.size,
            box_size: mmb_ph_geo.box_size,
            declared_size: mmb_ph_geo.declared_size,
            raw_size: mmb_ph_geo.raw_size,
            largesize: mmb_ph_geo.largesize,
            large_size: mmb_ph_geo.large_size,
            uses_largesize: mmb_ph_geo.uses_largesize,
            is_largesize: mmb_ph_geo.is_largesize,
            large: mmb_ph_geo.large,
            extends_to_end: mmb_ph_geo.extends_to_end,
            size_zero: mmb_ph_geo.size_zero,
            to_end: mmb_ph_geo.to_end,
            size_zero_swallows_siblings: mmb_ph_geo.size_zero_swallows_siblings,
            swallows_trailing_siblings: mmb_ph_geo.swallows_trailing_siblings,
            type: mmb_ph_geo.type,
            box_type: mmb_ph_geo.box_type,
            type_text: mmb_ph_geo.type_text,
            fourcc: mmb_ph_geo.fourcc,
            type_hex: mmb_ph_geo.type_hex,
            type_bytes: mmb_ph_geo.type_bytes,
            uuid: mmb_ph_geo.uuid,
            uuid_bytes: mmb_ph_geo.uuid_bytes,
            user_type: mmb_ph_geo.user_type,
            usertype: mmb_ph_geo.usertype,
            user_type_bytes: mmb_ph_geo.user_type_bytes,
            extended_type: mmb_ph_geo.extended_type,
            extended_type_bytes: mmb_ph_geo.extended_type_bytes,
            uuid_text: mmb_ph_geo.uuid_text,
            has_uuid: mmb_ph_geo.has_uuid,
            header_offset: mmb_ph_geo.header_offset,
            box_header_offset: mmb_ph_geo.box_header_offset,
            header_size: mmb_ph_geo.header_size,
            header_length: mmb_ph_geo.header_length,
            header_end: mmb_ph_geo.header_end,
            payload_offset: mmb_ph_geo.payload_offset,
            data_offset: mmb_ph_geo.data_offset,
            payload_size: mmb_ph_geo.payload_size,
            data_length: mmb_ph_geo.data_length,
            end_offset: mmb_ph_geo.end_offset,
            next: mmb_ph_geo.next,
            total_size: mmb_ph_geo.total_size,
            parent_end: mmb_ph_geo.parent_end,
            source_limit: mmb_ph_geo.source_limit,
            payload: mmb_ph_payload,
            data: mmb_ph_payload,
            payload_view: mmb_ph_payload_view,
            payload_preview: mmb_ph_payload_preview,
            payload_eager: mmb_ph_payload_eager,
            payload_lazy: not mmb_ph_payload_eager,
            source_validated: yes,
            source_handle: token,
            buffer_handle: token,
            source_data: data,
            source_buffer: data,
            raw_data: data,
            buffer: data,
            input_data: data,
            input_size: mmb_ph_length,
            input_length: mmb_ph_length,
            parent_truncated: truncated is yes,
            truncated_parent: truncated is yes,
            _mmb_proof: mmb_ph_proof
        }
    end

    to _mmb_resolve_record_owner(value, token, owner)
        if owner is not nothing then
            give back _mmb_owner_key(owner)
        end
        if is_record(value) then
            if is_text(token) then
                set mmb_rro_entry to _mmb_source_handle_entry_raw(token, _mmb_internal_capability)
                if mmb_rro_entry is not nothing then
                    give back mmb_rro_entry.owner
                end
            end
            set mmb_rro_public to _mmb_first_value_field(value, ["source_owner"], nothing)
            if mmb_rro_public is not nothing then
                give back _mmb_owner_key(mmb_rro_public)
            end
        end
        give back _mmb_owner_key(nothing)
    end

    to parse_box_header(value, offset, finish, owner)
        if is_record(value) then
            _mmb_provenance_guard(value)
        end
        set mmb_parse_args to _mmb_offset_args(offset, finish)
        set mmb_parse_unpacked to _mmb_unpack(value, mmb_parse_args.offset, mmb_parse_args.finish)
        set mmb_parse_token to nothing
        if is_record(value) then
            set mmb_parse_token to _mmb_first_field(value, ["source_handle", "buffer_handle"], nothing)
        end
        set mmb_parse_owner to _mmb_resolve_record_owner(value, mmb_parse_token, owner)
        set mmb_parse_data to _mmb_source_bytes(mmb_parse_unpacked.data, mmb_parse_token, "box data")
        set mmb_parse_owned to no
        if not _mmb_source_handle_valid(mmb_parse_token) then
            set mmb_parse_token to _mmb_register_source_handle_owned(mmb_parse_data, mmb_parse_owner)
            set mmb_parse_owned to yes
        end
        set mmb_parse_record to nothing
        set mmb_parse_ok to yes
        set mmb_parse_problem to ""
        try
            set mmb_parse_start to _mmb_index(mmb_parse_unpacked.offset, "offset", 0)
            set mmb_parse_limit_info to _mmb_limit_info(mmb_parse_data, mmb_parse_unpacked.finish)
            set mmb_parse_record to _mmb_parse_header(mmb_parse_data, mmb_parse_start, mmb_parse_limit_info.limit, mmb_parse_token, mmb_parse_limit_info.truncated, _mmb_internal_capability)
        catch error of Runtime failure
            set mmb_parse_ok to no
            set mmb_parse_problem to failure.message
        end
        if mmb_parse_ok is no then
            if mmb_parse_owned is yes then
                _mmb_release_source_handle(mmb_parse_token, mmb_parse_owner)
            end
            _mmb_fail(mmb_parse_problem)
        end
        set mmb_parse_record.source_owner to _mmb_public_owner(mmb_parse_owner)
        give back mmb_parse_record
    end

    to try_parse_box_header(value, offset, finish, owner)
        set mmb_try_result to nothing
        try
            set mmb_try_result to parse_box_header(value, offset, finish, owner)
        catch mmb_try_problem
            set mmb_try_text to _mmb_safe_problem_text(mmb_try_problem)
            give back {ok: no, valid: no, error_code: "invalid_box", code: "invalid_box", error: mmb_try_text, reason: mmb_try_text, message: mmb_try_text}
        end
        give back mmb_try_result
    end

    to read_full_box(value, offset, finish, owner)
        if is_record(value) then
            _mmb_provenance_guard(value)
        end
        set mmb_full_args to _mmb_offset_args(offset, finish)
        set mmb_full_unpacked to _mmb_unpack(value, mmb_full_args.offset, mmb_full_args.finish)
        set mmb_full_token to nothing
        if is_record(value) then
            set mmb_full_token to _mmb_first_field(value, ["source_handle", "buffer_handle"], nothing)
        end
        set mmb_full_owner to _mmb_resolve_record_owner(value, mmb_full_token, owner)
        set mmb_full_data to _mmb_source_bytes(mmb_full_unpacked.data, mmb_full_token, "box data")
        set mmb_full_owned to no
        if not _mmb_source_handle_valid(mmb_full_token) then
            set mmb_full_token to _mmb_register_source_handle_owned(mmb_full_data, mmb_full_owner)
            set mmb_full_owned to yes
        end
        set mmb_full_header to nothing
        set mmb_full_ok to yes
        set mmb_full_problem to ""
        try
            set mmb_full_start to _mmb_index(mmb_full_unpacked.offset, "offset", 0)
            set mmb_full_limit_info to _mmb_limit_info(mmb_full_data, mmb_full_unpacked.finish)
            set mmb_full_limit to mmb_full_limit_info.limit
            set mmb_full_header to _mmb_parse_header(mmb_full_data, mmb_full_start, mmb_full_limit, mmb_full_token, mmb_full_limit_info.truncated, _mmb_internal_capability)
            set mmb_full_header.source_owner to _mmb_public_owner(mmb_full_owner)
            set mmb_full_sig to _mmb_source_signature(mmb_full_token)
            if mmb_full_sig is nothing then
                set mmb_full_sig to _mmb_buffer_signature(mmb_full_data)
            end
            if mmb_full_header.payload_size < 4 then
                _mmb_fail("full box '" + mmb_full_header.type + "' is truncated before its version and flags")
            end
            set mmb_full_offset to mmb_full_header.payload_offset
            set mmb_full_version to _mmb_byte(mmb_full_data, mmb_full_offset, "full box version")
            set mmb_full_flags to _mmb_u24be(mmb_full_data, mmb_full_offset + 1, "full box flags")
            set mmb_full_body_offset to mmb_full_offset + 4
            set mmb_full_body_size to mmb_full_header.end_offset - mmb_full_body_offset
            set mmb_full_body_view to _mmb_view_bound_sig(mmb_full_data, mmb_full_body_offset, mmb_full_header.end_offset, mmb_full_token, mmb_full_header.header_offset, mmb_full_header.header_size, mmb_full_header.payload_offset, mmb_full_header.payload_size, mmb_full_header.end_offset, mmb_full_limit, "body", mmb_full_sig, mmb_full_version, mmb_full_flags, mmb_full_limit_info.truncated, _mmb_internal_capability)
            set mmb_full_body to mmb_full_body_view
            set mmb_full_body_eager to no
            if mmb_full_body_size <= _mmb_max_eager then
                set mmb_full_body to _mmb_bytes_slice(mmb_full_data, mmb_full_body_offset, mmb_full_header.end_offset)
                set mmb_full_body_eager to yes
            end
            set mmb_full_body_preview to mmb_full_body
            if mmb_full_body_size > _mmb_preview_bytes then
                set mmb_full_body_preview to _mmb_bytes_slice(mmb_full_data, mmb_full_body_offset, mmb_full_body_offset + _mmb_preview_bytes)
            end
            set mmb_full_header.version to mmb_full_version
            set mmb_full_header.flags to mmb_full_flags
            set mmb_full_header.full_box to yes
            set mmb_full_header.full_box_header_size to 4
            set mmb_full_header.version_flags_offset to mmb_full_offset
            set mmb_full_header.body_offset to mmb_full_body_offset
            set mmb_full_header.body_size to mmb_full_body_size
            set mmb_full_header.body to mmb_full_body
            set mmb_full_header.body_data to mmb_full_body
            set mmb_full_header.full_box_payload to mmb_full_body
            set mmb_full_header.body_view to mmb_full_body_view
            set mmb_full_header.body_preview to mmb_full_body_preview
            set mmb_full_header.body_eager to mmb_full_body_eager
            set mmb_full_header.body_lazy to not mmb_full_body_eager
            set mmb_full_header.parent_truncated to mmb_full_limit_info.truncated
            set mmb_full_header.truncated_parent to mmb_full_limit_info.truncated
            set mmb_full_header._mmb_full_proof to _mmb_make_bound_proof(mmb_full_token, mmb_full_sig, mmb_full_header.header_offset, mmb_full_header.header_size, mmb_full_header.payload_offset, mmb_full_header.payload_size, mmb_full_header.end_offset, mmb_full_limit, "full_box", mmb_full_body_offset, mmb_full_header.end_offset, mmb_full_version, mmb_full_flags, mmb_full_limit_info.truncated, _mmb_internal_capability)
            set mmb_full_header._mmb_proof to _mmb_make_full_box_record_proof(mmb_full_token, mmb_full_sig, mmb_full_header.header_offset, mmb_full_header.header_size, mmb_full_header.payload_offset, mmb_full_header.payload_size, mmb_full_header.end_offset, mmb_full_limit, mmb_full_body_offset, mmb_full_body_size, mmb_full_version, mmb_full_flags, mmb_full_limit_info.truncated, _mmb_internal_capability)
        catch error of Runtime failure
            set mmb_full_ok to no
            set mmb_full_problem to failure.message
        end
        if mmb_full_ok is no then
            if mmb_full_owned is yes then
                _mmb_release_source_handle(mmb_full_token, mmb_full_owner)
            end
            _mmb_fail(mmb_full_problem)
        end
        give back mmb_full_header
    end

    to _mmb_context_release_new_source(source_token, owns_source, owner)
        if owns_source is not yes then
            give back yes
        end
        set mmb_crns_released to _mmb_release_source_handle(source_token, owner)
        if mmb_crns_released is not yes then
            _mmb_fail("context registration cleanup failed to release its newly registered source handle")
        end
        give back yes
    end

    to _mmb_context_register(data, start, limit, source_token, owns_source, truncated, owner, capability)
        // Namespace-reachable, so require the module-local capability and
        // revalidate every argument before anything is staged. A forged call
        // can otherwise inject malformed buffers, out-of-range bounds, or a
        // foreign/unregistered source token into the context table.
        _mmb_require_internal_capability(capability)
        if truncated is not nothing and truncated is not yes and truncated is not no then
            _mmb_fail("iteration context truncation flag must be yes or no")
        end
        if owns_source is not nothing and owns_source is not yes and owns_source is not no then
            _mmb_fail("iteration context ownership flag must be yes or no")
        end
        set mmb_cr_data to _mmb_input(data, "iteration context data")
        set mmb_cr_start to _mmb_index(start, "iteration context start", 0)
        set mmb_cr_limit to _mmb_index(limit, "iteration context limit", length(mmb_cr_data))
        if mmb_cr_limit > length(mmb_cr_data) then
            _mmb_fail("iteration context limit exceeds its source buffer")
        end
        if mmb_cr_start > mmb_cr_limit then
            _mmb_fail("iteration context start is beyond its limit")
        end
        set mmb_cr_owns to owns_source is yes
        // Unguessable id plus secret token from the OS CSPRNG: a predicted id
        // or a live id copied from another caller without the matching secret
        // is rejected. Both comparisons are constant-time and scan all entries.
        set mmb_cr_owner to _mmb_owner_key(owner)
        // Any supplied source token must be a live registered handle. An
        // owned handle must belong to this tenant because the context binds
        // and releases it; a borrowed handle must not already be bound to a
        // different live context's secret.
        if mmb_cr_owns is yes or source_token is not nothing then
            if not is_text(source_token) then
                _mmb_fail("iteration context source token must be a registered handle")
            end
            set mmb_cr_source_entry to _mmb_source_handle_entry_raw(source_token, _mmb_internal_capability)
            if mmb_cr_source_entry is nothing then
                _mmb_fail("iteration context source token is stale or unknown")
            end
            if mmb_cr_owns is yes then
                if _mmb_owner_equal(mmb_cr_source_entry.owner, mmb_cr_owner) is not yes then
                    _mmb_fail("iteration context source token belongs to another owner")
                end
            end
            if mmb_cr_owns is not yes and _mmb_field(mmb_cr_source_entry, "bound_secret", nothing) is not nothing then
                _mmb_fail("iteration context borrowed source token is bound to another context")
            end
        end
        // Active owner population is bounded by the global 128-entry context
        // table, whose eviction policy reclaims the newest single-entry
        // foreign owner under saturation so new tenants are never permanently
        // starved while the oldest established anchors remain protected.
        // Account retained data plus the stored owner token/text bytes.
        set mmb_cr_bytes to length(mmb_cr_data) + _mmb_owner_storage_bytes(mmb_cr_owner)
        // Hard cap also applies to a single context buffer: never retain one
        // oversized buffer merely because it is the newest entry.
        if mmb_cr_bytes > _mmb_max_context_bytes then
            _mmb_context_release_new_source(source_token, mmb_cr_owns, mmb_cr_owner)
            _mmb_fail("iteration context buffer of " + to_text(mmb_cr_bytes) + " bytes exceeds the " + to_text(_mmb_max_context_bytes) + "-byte retention cap")
        end
        if mmb_cr_bytes > _mmb_max_owner_context_bytes then
            _mmb_context_release_new_source(source_token, mmb_cr_owns, mmb_cr_owner)
            _mmb_fail("iteration context owner quota of " + to_text(mmb_cr_bytes) + " bytes exceeds the " + to_text(_mmb_max_owner_context_bytes) + "-byte retention cap")
        end
        set mmb_cr_id to "ctx-" + uuid_generate()
        set mmb_cr_secret to "cts-" + uuid_generate() + "-" + uuid_generate()
        // Never evict a foreign owner's last live context. Per-owner quotas
        // reserve headroom so one tenant cannot occupy the whole table.
        if _mmb_owner_can_retain(_mmb_contexts, mmb_cr_owner, mmb_cr_bytes, _mmb_max_contexts, _mmb_max_context_bytes, _mmb_context_bytes, _mmb_max_owner_contexts, _mmb_max_owner_context_bytes) is not yes then
            _mmb_context_release_new_source(source_token, mmb_cr_owns, mmb_cr_owner)
            _mmb_fail("iteration context retention is full for other owners; release existing contexts")
        end
        // Stage all context evictions locally before touching globals. If any
        // bound cannot be met, nothing is mutated and the new source handle is
        // released cleanly.
        set mmb_cr_entries to push(_mmb_contexts, {id: mmb_cr_id, secret: mmb_cr_secret, owner: mmb_cr_owner, data: mmb_cr_data, start: mmb_cr_start, limit: mmb_cr_limit, source_token: source_token, owns_source: mmb_cr_owns, parent_truncated: truncated is yes, bytes: mmb_cr_bytes, boundaries: [mmb_cr_start]})
        set mmb_cr_total to _mmb_context_bytes + mmb_cr_bytes
        set mmb_cr_evicted_list to []
        while _mmb_retention_exceeded(mmb_cr_entries, mmb_cr_owner, mmb_cr_total, _mmb_max_contexts, _mmb_max_context_bytes, _mmb_max_owner_contexts, _mmb_max_owner_context_bytes) is yes
            set mmb_cr_index to _mmb_entry_evict_index(mmb_cr_entries, mmb_cr_owner)
            if mmb_cr_index < 0 then
                _mmb_context_release_new_source(source_token, mmb_cr_owns, mmb_cr_owner)
                _mmb_fail("iteration context retention cap cannot evict another owner's context")
            end
            set mmb_cr_evicted to mmb_cr_entries[mmb_cr_index]
            set mmb_cr_total to mmb_cr_total - mmb_cr_evicted.bytes
            set mmb_cr_evicted_list to push(mmb_cr_evicted_list, mmb_cr_evicted)
            set mmb_cr_entries to _mmb_list_remove_at(mmb_cr_entries, mmb_cr_index)
        end
        // Bind a context-owned source handle to its context secret while
        // keeping accounting charged to the context tenant. Revalidate all
        // quotas before committing the context table.
        if mmb_cr_owns is yes then
            set mmb_cr_bind_ok to yes
            set mmb_cr_bind_problem to ""
            try
                _mmb_source_handle_bind_context(source_token, mmb_cr_owner, mmb_cr_secret, _mmb_internal_capability)
            catch error of Runtime failure
                set mmb_cr_bind_ok to no
                set mmb_cr_bind_problem to failure.message
            end
            if mmb_cr_bind_ok is no then
                _mmb_context_release_new_source(source_token, mmb_cr_owns, mmb_cr_owner)
                _mmb_fail(mmb_cr_bind_problem)
            end
        end
        // Commit context table and accounting atomically, then release owned
        // source handles of evicted contexts through their bound secrets.
        set _mmb_contexts to mmb_cr_entries
        set _mmb_context_bytes to mmb_cr_total
        for each mmb_cr_evicted in mmb_cr_evicted_list
            if mmb_cr_evicted.owns_source is yes then
                _mmb_release_bound_source_handle(mmb_cr_evicted.source_token, mmb_cr_evicted.secret, _mmb_internal_capability)
            end
        end
        give back {id: mmb_cr_id, secret: mmb_cr_secret, owner: _mmb_public_owner(mmb_cr_owner)}
    end

    to _mmb_context_tombstone_push(id, secret)
        if not is_text(id) or not is_text(secret) then
            give back no
        end
        if length(id) > _mmb_max_token_chars or length(secret) > _mmb_max_token_chars then
            give back no
        end
        set mmb_ctp_out to push(_mmb_context_tombstones, {id: id, secret: secret})
        if length(mmb_ctp_out) > _mmb_max_context_tombstones then
            set mmb_ctp_out to _mmb_slice(mmb_ctp_out, length(mmb_ctp_out) - _mmb_max_context_tombstones, length(mmb_ctp_out))
        end
        set _mmb_context_tombstones to mmb_ctp_out
        give back yes
    end

    to _mmb_context_is_tombstoned(id, secret)
        if not is_text(id) or not is_text(secret) then
            give back no
        end
        if length(id) > _mmb_max_token_chars or length(secret) > _mmb_max_token_chars then
            give back no
        end
        for each mmb_ctt_entry in _mmb_context_tombstones
            if _mmb_ct_equal(mmb_ctt_entry.id, id) is yes and _mmb_ct_equal(mmb_ctt_entry.secret, secret) is yes then
                give back yes
            end
        end
        give back no
    end

    to _mmb_context_lookup_raw(id, secret, capability)
        _mmb_require_internal_capability(capability)
        if id is nothing or secret is nothing then
            give back nothing
        end
        if not is_text(id) or not is_text(secret) then
            give back nothing
        end
        if length(id) > _mmb_max_token_chars or length(secret) > _mmb_max_token_chars then
            give back nothing
        end
        set mmb_cl_found to nothing
        for each mmb_cl_entry in _mmb_contexts
            set mmb_cl_id_match to _mmb_ct_equal(mmb_cl_entry.id, id)
            set mmb_cl_secret_match to _mmb_ct_equal(mmb_cl_entry.secret, secret)
            if mmb_cl_id_match is yes and mmb_cl_secret_match is yes then
                set mmb_cl_found to mmb_cl_entry
            end
        end
        give back mmb_cl_found
    end

    // Namespace-visible lookup returns only public metadata. It never exposes
    // the context secret, the stored source token, the raw owner capability,
    // or the retained buffer, so a context handle cannot be escalated into an
    // owner capability or a raw trust object.
    to _mmb_context_lookup(id, secret)
        set mmb_cl_public to _mmb_context_lookup_raw(id, secret, _mmb_internal_capability)
        if mmb_cl_public is nothing then
            give back nothing
        end
        set mmb_cl_public_source to _mmb_field(mmb_cl_public, "source_token", nothing)
        give back {id: mmb_cl_public.id, owner: _mmb_public_owner(mmb_cl_public.owner), start: mmb_cl_public.start, limit: mmb_cl_public.limit, bytes: mmb_cl_public.bytes, parent_truncated: mmb_cl_public.parent_truncated, source_owned: mmb_cl_public.owns_source, has_source: _mmb_source_handle_valid(mmb_cl_public_source)}
    end

    to _mmb_context_release(id, secret)
        if id is nothing or secret is nothing then
            give back no
        end
        if not is_text(id) or not is_text(secret) then
            give back no
        end
        if length(id) > _mmb_max_token_chars or length(secret) > _mmb_max_token_chars then
            give back no
        end
        set mmb_crl_found to no
        set mmb_crl_owned_token to nothing
        set mmb_crl_owned_secret to nothing
        set mmb_crl_out to []
        set mmb_crl_bytes to 0
        for each mmb_crl_entry in _mmb_contexts
            set mmb_crl_id_match to _mmb_ct_equal(mmb_crl_entry.id, id)
            set mmb_crl_secret_match to _mmb_ct_equal(mmb_crl_entry.secret, secret)
            if mmb_crl_id_match is yes and mmb_crl_secret_match is yes then
                set mmb_crl_found to yes
                if mmb_crl_entry.owns_source is yes then
                    set mmb_crl_owned_token to mmb_crl_entry.source_token
                    set mmb_crl_owned_secret to mmb_crl_entry.secret
                end
            else
                set mmb_crl_out to push(mmb_crl_out, mmb_crl_entry)
                set mmb_crl_bytes to mmb_crl_bytes + mmb_crl_entry.bytes
            end
        end
        if mmb_crl_found is yes then
            set _mmb_contexts to mmb_crl_out
            set _mmb_context_bytes to mmb_crl_bytes
            // Tombstone the released capability before freeing its bound
            // handle so replays fail closed even if release is repeated.
            _mmb_context_tombstone_push(id, secret)
            if mmb_crl_owned_token is not nothing then
                _mmb_release_bound_source_handle(mmb_crl_owned_token, mmb_crl_owned_secret, _mmb_internal_capability)
            end
        end
        give back mmb_crl_found
    end

    to release_iter_context(context)
        if not is_record(context) then
            give back no
        end
        set mmb_ric_id to _mmb_field(context, "context_id", nothing)
        set mmb_ric_secret to _mmb_first_value_field(context, ["context_token", "context_secret"], nothing)
        give back _mmb_context_release(mmb_ric_id, mmb_ric_secret)
    end

    to release_context(context)
        give back release_iter_context(context)
    end

    to _mmb_list_has(values, wanted)
        for each mmb_lh_value in values
            if mmb_lh_value is wanted then
                give back yes
            end
        end
        give back no
    end

    to _mmb_boundary_push(boundaries, offset)
        if _mmb_list_has(boundaries, offset) is yes then
            give back boundaries
        end
        set mmb_bp_out to push(boundaries, offset)
        if length(mmb_bp_out) > _mmb_max_cursor_offsets then
            set mmb_bp_out to _mmb_slice(mmb_bp_out, length(mmb_bp_out) - _mmb_max_cursor_offsets, length(mmb_bp_out))
        end
        give back mmb_bp_out
    end

    // Authenticated-traversal state mutators. Both require the module-local
    // signing capability, which is unreachable through the module namespace,
    // so a caller holding a context id/secret cannot rewrite its source token,
    // ownership, or cursor boundaries to bypass boundary-walk validation.
    to _mmb_context_update_source(id, secret, source_token, owns_source, capability)
        _mmb_require_internal_capability(capability)
        if not is_text(id) or not is_text(secret) then
            give back no
        end
        if length(id) > _mmb_max_token_chars or length(secret) > _mmb_max_token_chars then
            give back no
        end
        set mmb_cus_out to []
        for each mmb_cus_entry in _mmb_contexts
            set mmb_cus_id_match to _mmb_ct_equal(mmb_cus_entry.id, id)
            set mmb_cus_secret_match to _mmb_ct_equal(mmb_cus_entry.secret, secret)
            if mmb_cus_id_match is yes and mmb_cus_secret_match is yes then
                set mmb_cus_copy to mmb_cus_entry
                set mmb_cus_copy.source_token to source_token
                set mmb_cus_copy.owns_source to owns_source
                set mmb_cus_out to push(mmb_cus_out, mmb_cus_copy)
            else
                set mmb_cus_out to push(mmb_cus_out, mmb_cus_entry)
            end
        end
        set _mmb_contexts to mmb_cus_out
    end

    to _mmb_payload_info(value)
        if not is_record(value) then
            _mmb_fail("payload slicing requires a parsed box or payload view record")
        end
        set mmb_pi_source to _mmb_first_value_field(value, ["source_data", "source_buffer", "raw_data", "buffer", "input_data"], nothing)
        if mmb_pi_source is nothing then
            _mmb_fail("payload record has no source buffer")
        end
        set mmb_pi_token to _mmb_first_value_field(value, ["source_handle", "buffer_handle"], nothing)
        set mmb_pi_base to _mmb_first_value_field(value, ["payload_offset", "data_offset", "offset", "start"], nothing)
        if mmb_pi_base is nothing then
            _mmb_fail("payload record has no payload offset")
        end
        set mmb_pi_size to _mmb_first_value_field(value, ["payload_size", "data_length", "size"], nothing)
        if mmb_pi_size is nothing then
            _mmb_fail("payload record has no payload size")
        end
        set mmb_pi_base_index to _mmb_index(mmb_pi_base, "payload offset", 0)
        set mmb_pi_size_index to _mmb_index(mmb_pi_size, "payload size", 0)
        // Resolve the one-time validated backing buffer through its opaque
        // handle. A known handle returns the canonical registered buffer; an
        // unknown or evicted handle is stale, never silently revalidated.
        set mmb_pi_data to _mmb_source_bytes(mmb_pi_source, mmb_pi_token, "box data")
        if mmb_pi_token is nothing then
            _mmb_fail("payload record is stale: missing validated source handle")
        end
        set mmb_pi_source_signature to _mmb_source_signature(mmb_pi_token)
        if mmb_pi_source_signature is nothing then
            set mmb_pi_source_signature to _mmb_buffer_signature(mmb_pi_data)
        end
        if mmb_pi_base_index > length(mmb_pi_data) then
            _mmb_fail("payload record is stale: payload offset exceeds its source buffer")
        end
        if mmb_pi_size_index > length(mmb_pi_data) - mmb_pi_base_index then
            _mmb_fail("payload record is stale: payload size exceeds its source buffer")
        end
        // Bind payload geometry to the authenticated box header. Caller
        // records that lost or forged header metadata cannot pass stale checks.
        set mmb_pi_header_offset_arg to _mmb_first_value_field(value, ["header_offset", "box_header_offset"], nothing)
        set mmb_pi_header_size_arg to _mmb_first_value_field(value, ["header_size", "header_length"], nothing)
        if mmb_pi_header_offset_arg is nothing or mmb_pi_header_size_arg is nothing then
            _mmb_fail("payload record is stale: missing validated box header geometry")
        end
        set mmb_pi_header_offset to _mmb_index(mmb_pi_header_offset_arg, "header offset", 0)
        set mmb_pi_header_size to _mmb_index(mmb_pi_header_size_arg, "header size", 0)
        set mmb_pi_parent_arg to _mmb_first_value_field(value, ["box_parent_end", "parent_end", "source_limit"], nothing)
        if mmb_pi_parent_arg is nothing then
            _mmb_fail("payload record is stale: missing validated parent boundary")
        end
        set mmb_pi_parent_limit to _mmb_limit(mmb_pi_data, mmb_pi_parent_arg)
        if _mmb_whole_decimal(mmb_pi_parent_arg, "parent end") is not decimal.from_number(mmb_pi_parent_limit) then
            _mmb_fail("payload record is stale: parent boundary does not match the validated range")
        end
        set mmb_pi_truncated to nothing
        if "parent_truncated" is in keys(value) then
            set mmb_pi_truncated to _mmb_field(value, "parent_truncated", nothing)
        end
        if "truncated_parent" is in keys(value) then
            set mmb_pi_truncated_alias to _mmb_field(value, "truncated_parent", nothing)
            if mmb_pi_truncated is nothing then
                set mmb_pi_truncated to mmb_pi_truncated_alias
            else if mmb_pi_truncated_alias is not mmb_pi_truncated then
                _mmb_fail("payload record is stale: conflicting truncation flags")
            end
        end
        if mmb_pi_truncated is not yes and mmb_pi_truncated is not no then
            _mmb_fail("payload record is stale: missing authenticated truncation state")
        end
        set mmb_pi_geo_ok to yes
        set mmb_pi_geo to nothing
        try
            set mmb_pi_geo to _mmb_geometry(mmb_pi_data, mmb_pi_header_offset, mmb_pi_parent_limit)
        catch mmb_pi_problem
            set mmb_pi_geo_ok to no
        end
        if mmb_pi_geo_ok is no then
            _mmb_fail("payload record is stale: box header geometry could not be revalidated")
        end
        if mmb_pi_header_size is not mmb_pi_geo.header_size then
            _mmb_fail("payload record is stale: header size does not match the declared box")
        end
        set mmb_pi_role to _mmb_field(value, "view_role", _mmb_field(value, "region", nothing))
        if mmb_pi_role is nothing then
            set mmb_pi_role to "box"
        end
        set mmb_pi_expected_offset to mmb_pi_geo.payload_offset
        set mmb_pi_expected_size to mmb_pi_geo.payload_size
        set mmb_pi_record_start to mmb_pi_base_index
        // Deferred: offset plus size can exceed 2^53 and lose precision for
        // caller-supplied extremes. It is computed only after the subtraction
        // bounds check proves the sum fits inside the authenticated box end.
        set mmb_pi_record_end to nothing
        set mmb_pi_full_box to no
        set mmb_pi_body_offset to nothing
        set mmb_pi_body_size to nothing
        set mmb_pi_version to nothing
        set mmb_pi_flags to nothing
        if mmb_pi_role is "box" then
            if not ("end_offset" is in keys(value)) then
                _mmb_fail("payload record is stale: missing box end offset")
            end
            set mmb_pi_record_end to _mmb_index(_mmb_field(value, "end_offset", nothing), "box end", 0)
            if mmb_pi_record_end is not mmb_pi_geo.end_offset then
                _mmb_fail("payload record is stale: box end does not match the declared box")
            end
            set mmb_pi_record_start to mmb_pi_header_offset
            // A full-box record is authenticated as a full box by its own
            // keyed proof. Classification/version/flags/body fields cannot be
            // stripped to downgrade it to a plain payload box, nor added to a
            // plain box without the matching proof.
            set mmb_pi_full_marker to no
            for each mmb_pi_full_name in ["full_box", "_mmb_full_proof", "body_offset", "body_size", "version", "flags", "full_box_header_size", "version_flags_offset", "body", "body_data", "full_box_payload", "body_view", "body_preview", "body_eager", "body_lazy"]
                if mmb_pi_full_name is in keys(value) then
                    set mmb_pi_full_marker to yes
                end
            end
            if mmb_pi_full_marker is yes then
                if _mmb_field(value, "full_box", no) is not yes then
                    _mmb_fail("payload record is stale: missing authenticated full-box classification")
                end
                if not ("body_offset" is in keys(value)) or not ("body_size" is in keys(value)) or not ("_mmb_full_proof" is in keys(value)) then
                    _mmb_fail("payload record is stale: missing authenticated full-box body bounds or proof")
                end
                set mmb_pi_body_offset to _mmb_index(_mmb_field(value, "body_offset", nothing), "body offset", 0)
                set mmb_pi_body_size to _mmb_index(_mmb_field(value, "body_size", nothing), "body size", 0)
                if mmb_pi_body_offset is not mmb_pi_geo.payload_offset + 4 then
                    _mmb_fail("payload record is stale: full-box body offset does not match the declared box")
                end
                if mmb_pi_body_size is not mmb_pi_geo.end_offset - mmb_pi_body_offset then
                    _mmb_fail("payload record is stale: full-box body size does not match the declared box")
                end
                if "full_box_header_size" is in keys(value) then
                    if _mmb_index(_mmb_field(value, "full_box_header_size", nothing), "full box header size", 0) is not 4 then
                        _mmb_fail("payload record is stale: full-box header size must be four bytes")
                    end
                end
                if "version_flags_offset" is in keys(value) then
                    if _mmb_index(_mmb_field(value, "version_flags_offset", nothing), "version flags offset", 0) is not mmb_pi_geo.payload_offset then
                        _mmb_fail("payload record is stale: version flags offset does not match the declared box")
                    end
                end
                set mmb_pi_version_arg to _mmb_field(value, "version", nothing)
                set mmb_pi_flags_arg to _mmb_field(value, "flags", nothing)
                if mmb_pi_version_arg is nothing or mmb_pi_flags_arg is nothing then
                    _mmb_fail("payload record is stale: missing authenticated full-box version or flags")
                end
                set mmb_pi_version to _mmb_index(mmb_pi_version_arg, "version", 0)
                set mmb_pi_flags to _mmb_index(mmb_pi_flags_arg, "flags", 0)
                if mmb_pi_version < 0 or mmb_pi_version > 255 or mmb_pi_flags < 0 or mmb_pi_flags > 16777215 then
                    _mmb_fail("payload record is stale: full-box version or flags are out of range")
                end
                set mmb_pi_expected_full_proof to _mmb_make_bound_proof(mmb_pi_token, mmb_pi_source_signature, mmb_pi_header_offset, mmb_pi_header_size, mmb_pi_geo.payload_offset, mmb_pi_geo.payload_size, mmb_pi_geo.end_offset, mmb_pi_parent_limit, "full_box", mmb_pi_body_offset, mmb_pi_geo.end_offset, mmb_pi_version, mmb_pi_flags, mmb_pi_truncated, _mmb_internal_capability)
                if _mmb_ct_equal(_mmb_field(value, "_mmb_full_proof", ""), mmb_pi_expected_full_proof) is not yes then
                    _mmb_fail("payload record is stale: full-box body proof does not match the authenticated box")
                end
                set mmb_pi_full_box to yes
            end
        else if mmb_pi_role is "payload" or mmb_pi_role is "body" then
            set mmb_pi_box_offset_arg to _mmb_first_value_field(value, ["box_payload_offset"], nothing)
            set mmb_pi_box_size_arg to _mmb_first_value_field(value, ["box_payload_size"], nothing)
            set mmb_pi_box_end_arg to _mmb_first_value_field(value, ["box_end_offset"], nothing)
            if mmb_pi_box_offset_arg is nothing or mmb_pi_box_size_arg is nothing or mmb_pi_box_end_arg is nothing then
                _mmb_fail("payload record is stale: missing validated view geometry")
            end
            if not ("end_offset" is in keys(value)) then
                _mmb_fail("payload record is stale: missing view end offset")
            end
            set mmb_pi_box_offset to _mmb_index(mmb_pi_box_offset_arg, "box payload offset", 0)
            set mmb_pi_box_size to _mmb_index(mmb_pi_box_size_arg, "box payload size", 0)
            set mmb_pi_box_end to _mmb_index(mmb_pi_box_end_arg, "box end offset", 0)
            set mmb_pi_view_end to _mmb_index(_mmb_field(value, "end_offset", nothing), "view end", 0)
            if mmb_pi_view_end < mmb_pi_base_index or mmb_pi_view_end - mmb_pi_base_index is not mmb_pi_size_index then
                _mmb_fail("payload record is stale: view end does not match its payload range")
            end
            set mmb_pi_record_end to mmb_pi_view_end
            if mmb_pi_box_offset is not mmb_pi_geo.payload_offset or mmb_pi_box_size is not mmb_pi_geo.payload_size or mmb_pi_box_end is not mmb_pi_geo.end_offset then
                _mmb_fail("payload record is stale: view bounds do not match the declared box")
            end
            if mmb_pi_role is "body" then
                if mmb_pi_geo.payload_size < 4 then
                    _mmb_fail("payload record is stale: full-box body is smaller than version and flags")
                end
                set mmb_pi_expected_offset to mmb_pi_geo.payload_offset + 4
                set mmb_pi_expected_size to mmb_pi_geo.payload_size - 4
            end
        else
            _mmb_fail("payload record is stale: unknown view role")
        end
        if mmb_pi_base_index is not mmb_pi_expected_offset or mmb_pi_size_index is not mmb_pi_expected_size then
            _mmb_fail("payload record is stale: payload offset or size does not match the declared box bounds")
        end
        // Compare base+size against the box end by subtraction so two values
        // each within the 2^53 safe range can never round their sum past the
        // authenticated boundary.
        if mmb_pi_base_index < mmb_pi_header_offset or mmb_pi_header_size > mmb_pi_base_index - mmb_pi_header_offset then
            _mmb_fail("payload record is stale: payload range is outside the declared box")
        end
        if mmb_pi_base_index > mmb_pi_geo.end_offset or mmb_pi_size_index > mmb_pi_geo.end_offset - mmb_pi_base_index then
            _mmb_fail("payload record is stale: payload range is outside the declared box")
        end
        if mmb_pi_record_end is nothing then
            // Safe now: base + size <= end_offset <= buffer length, so both
            // operands and the sum are exactly representable.
            set mmb_pi_record_end to mmb_pi_base_index + mmb_pi_size_index
        end
        // Verify the keyed HMAC provenance proof binding source token,
        // buffer signature, header geometry, parent boundary, role, record
        // span, and (for full-box bodies) version and flags. Missing, forged,
        // or deleted fields fail closed instead of widening.
        set mmb_pi_proof to _mmb_field(value, "_mmb_proof", nothing)
        if not is_text(mmb_pi_proof) then
            _mmb_fail("payload record is stale: missing provenance proof")
        end
        set mmb_pi_expected_proof to nothing
        if mmb_pi_role is "body" then
            set mmb_pi_version_arg to _mmb_field(value, "version", nothing)
            set mmb_pi_flags_arg to _mmb_field(value, "flags", nothing)
            if mmb_pi_version_arg is nothing or mmb_pi_flags_arg is nothing then
                _mmb_fail("payload record is stale: missing authenticated full-box version or flags")
            end
            set mmb_pi_version to _mmb_index(mmb_pi_version_arg, "version", 0)
            set mmb_pi_flags to _mmb_index(mmb_pi_flags_arg, "flags", 0)
            if mmb_pi_version < 0 or mmb_pi_version > 255 or mmb_pi_flags < 0 or mmb_pi_flags > 16777215 then
                _mmb_fail("payload record is stale: full-box version or flags are out of range")
            end
            set mmb_pi_expected_proof to _mmb_make_bound_proof(mmb_pi_token, mmb_pi_source_signature, mmb_pi_header_offset, mmb_pi_header_size, mmb_pi_geo.payload_offset, mmb_pi_geo.payload_size, mmb_pi_geo.end_offset, mmb_pi_parent_limit, mmb_pi_role, mmb_pi_record_start, mmb_pi_record_end, mmb_pi_version, mmb_pi_flags, mmb_pi_truncated, _mmb_internal_capability)
        else if mmb_pi_role is "box" and mmb_pi_full_box is yes then
            set mmb_pi_expected_proof to _mmb_make_full_box_record_proof(mmb_pi_token, mmb_pi_source_signature, mmb_pi_header_offset, mmb_pi_header_size, mmb_pi_geo.payload_offset, mmb_pi_geo.payload_size, mmb_pi_geo.end_offset, mmb_pi_parent_limit, mmb_pi_body_offset, mmb_pi_body_size, mmb_pi_version, mmb_pi_flags, mmb_pi_truncated, _mmb_internal_capability)
        else
            set mmb_pi_expected_proof to _mmb_make_proof(mmb_pi_token, mmb_pi_source_signature, mmb_pi_header_offset, mmb_pi_header_size, mmb_pi_geo.payload_offset, mmb_pi_geo.payload_size, mmb_pi_geo.end_offset, mmb_pi_parent_limit, mmb_pi_role, mmb_pi_record_start, mmb_pi_record_end, mmb_pi_truncated, _mmb_internal_capability)
        end
        if _mmb_ct_equal(mmb_pi_proof, mmb_pi_expected_proof) is not yes then
            _mmb_fail("payload record is stale: provenance proof does not match the authenticated box")
        end
        give back {source: mmb_pi_data, source_signature: mmb_pi_source_signature, offset: mmb_pi_base_index, size: mmb_pi_size_index, source_handle: mmb_pi_token, header_offset: mmb_pi_geo.header_offset, header_size: mmb_pi_geo.header_size, box_payload_offset: mmb_pi_geo.payload_offset, box_payload_size: mmb_pi_geo.payload_size, box_end_offset: mmb_pi_geo.end_offset, box_parent_end: mmb_pi_parent_limit, parent_truncated: mmb_pi_truncated is yes, view_role: mmb_pi_role, version: mmb_pi_version, flags: mmb_pi_flags, full_box: mmb_pi_full_box, body_offset: mmb_pi_body_offset, body_size: mmb_pi_body_size}
    end

    to _mmb_context_set_boundaries(id, secret, boundaries, capability)
        _mmb_require_internal_capability(capability)
        if not is_text(id) or not is_text(secret) then
            give back no
        end
        if length(id) > _mmb_max_token_chars or length(secret) > _mmb_max_token_chars then
            give back no
        end
        set mmb_csb_out to []
        for each mmb_csb_entry in _mmb_contexts
            set mmb_csb_id_match to _mmb_ct_equal(mmb_csb_entry.id, id)
            set mmb_csb_secret_match to _mmb_ct_equal(mmb_csb_entry.secret, secret)
            if mmb_csb_id_match is yes and mmb_csb_secret_match is yes then
                set mmb_csb_copy to mmb_csb_entry
                set mmb_csb_copy.boundaries to boundaries
                set mmb_csb_out to push(mmb_csb_out, mmb_csb_copy)
            else
                set mmb_csb_out to push(mmb_csb_out, mmb_csb_entry)
            end
        end
        set _mmb_contexts to mmb_csb_out
    end

    // Parent-record child iteration always starts inside the container's
    // payload/body and stops at its authenticated end_offset. This excludes
    // the container itself and never leaks into trailing sibling boxes.
    to _mmb_iter_parent_bounds(record)
        set mmb_ipb_info to _mmb_payload_info(record)
        set mmb_ipb_start to mmb_ipb_info.offset
        set mmb_ipb_limit to mmb_ipb_info.offset + mmb_ipb_info.size
        if mmb_ipb_info.view_role is "box" and mmb_ipb_info.full_box is yes then
            if mmb_ipb_info.box_payload_size < 4 then
                _mmb_fail("full box '" + to_text(_mmb_field(record, "type", "")) + "' is truncated before its version and flags")
            end
            if mmb_ipb_info.body_offset is not mmb_ipb_info.box_payload_offset + 4 then
                _mmb_fail("iteration parent is stale: body offset does not match the declared full box")
            end
            if mmb_ipb_info.body_size is not mmb_ipb_info.box_payload_size - 4 then
                _mmb_fail("iteration parent is stale: body size does not match the declared full box")
            end
            set mmb_ipb_start to mmb_ipb_info.body_offset
            set mmb_ipb_limit to mmb_ipb_info.box_end_offset
        end
        give back {data: mmb_ipb_info.source, start: mmb_ipb_start, limit: mmb_ipb_limit, token: mmb_ipb_info.source_handle, truncated: mmb_ipb_info.parent_truncated}
    end

    to _mmb_iter_context(value, offset, finish, persist, owner)
        if is_record(value) then
            _mmb_provenance_guard(value)
        end
        // Only handles with both a registered id and secret token are trusted.
        // Their canonical buffer, bounds, and boundary state are used, so
        // caller edits to the exposed context record cannot change anything.
        if is_record(value) then
            if _mmb_field(value, "kind", nothing) is "iter_context" then
                set mmb_ic_ctx_id to _mmb_field(value, "context_id", nothing)
                set mmb_ic_ctx_secret to _mmb_first_value_field(value, ["context_token", "context_secret"], nothing)
                if mmb_ic_ctx_id is not nothing or mmb_ic_ctx_secret is not nothing then
                    set mmb_ic_ctx_entry to _mmb_context_lookup_raw(mmb_ic_ctx_id, mmb_ic_ctx_secret, _mmb_internal_capability)
                    if mmb_ic_ctx_entry is nothing then
                        if _mmb_context_is_tombstoned(mmb_ic_ctx_id, mmb_ic_ctx_secret) is yes then
                            _mmb_fail("iteration context was released and cannot be replayed: stale or unknown")
                        end
                        _mmb_fail("iteration context is stale or unknown")
                    end
                    set mmb_ic_ctx_token to mmb_ic_ctx_entry.source_token
                    set mmb_ic_ctx_owned to mmb_ic_ctx_entry.owns_source
                    if not _mmb_source_handle_valid(mmb_ic_ctx_token) then
                        // Remint under the context tenant owner so global and
                        // per-owner handle quotas still charge this tenant.
                        set mmb_ic_ctx_token to _mmb_register_source_handle_owned(mmb_ic_ctx_entry.data, mmb_ic_ctx_entry.owner)
                        set mmb_ic_remint_ok to yes
                        set mmb_ic_remint_problem to ""
                        try
                            _mmb_source_handle_bind_context(mmb_ic_ctx_token, mmb_ic_ctx_entry.owner, mmb_ic_ctx_secret, _mmb_internal_capability)
                        catch error of Runtime failure
                            set mmb_ic_remint_ok to no
                            set mmb_ic_remint_problem to failure.message
                        end
                        if mmb_ic_remint_ok is no then
                            _mmb_release_source_handle(mmb_ic_ctx_token, mmb_ic_ctx_entry.owner)
                            _mmb_fail(mmb_ic_remint_problem)
                        end
                        set mmb_ic_ctx_owned to yes
                        _mmb_context_update_source(mmb_ic_ctx_id, mmb_ic_ctx_secret, mmb_ic_ctx_token, yes, _mmb_internal_capability)
                    end
                    give back {kind: "iter_context", validated: yes, reused: yes, context_id: mmb_ic_ctx_id, context_token: mmb_ic_ctx_secret, context_owner: _mmb_public_owner(mmb_ic_ctx_entry.owner), data: mmb_ic_ctx_entry.data, start: mmb_ic_ctx_entry.start, limit: mmb_ic_ctx_entry.limit, parent_truncated: mmb_ic_ctx_entry.parent_truncated, source_handle: mmb_ic_ctx_token, buffer_handle: mmb_ic_ctx_token, source_owned: mmb_ic_ctx_owned}
                end
            end
        end
        if is_record(value) then
            if _mmb_field(value, "kind", nothing) is "iter_context" then
                // A record that merely asserts it is already validated or
                // reused, but carries no registered id/secret pair, is an
                // unregistered capability. Reject it outright instead of
                // silently revalidating caller-claimed trust state; plain
                // buffer records and parsed box records keep working.
                if _mmb_field(value, "validated", no) is yes or _mmb_field(value, "reused", no) is yes then
                    _mmb_fail("iteration context is not registered; call create_iter_context")
                end
            end
        end
        if owner is not nothing then
            set mmb_ic_owner to _mmb_owner_key(owner)
        else
            set mmb_ic_owner to nothing
            if is_record(value) then
                set mmb_ic_owner_token to _mmb_first_value_field(value, ["source_handle", "buffer_handle"], nothing)
                if is_text(mmb_ic_owner_token) then
                    set mmb_ic_owner_entry to _mmb_source_handle_entry_raw(mmb_ic_owner_token, _mmb_internal_capability)
                    if mmb_ic_owner_entry is not nothing then
                        set mmb_ic_owner to mmb_ic_owner_entry.owner
                    end
                end
                if mmb_ic_owner is nothing then
                    set mmb_ic_owner_public to _mmb_first_value_field(value, ["context_owner", "source_owner"], nothing)
                    if mmb_ic_owner_public is not nothing then
                        set mmb_ic_owner to _mmb_owner_key(mmb_ic_owner_public)
                    end
                end
            end
            if mmb_ic_owner is nothing then
                set mmb_ic_owner to _mmb_default_owner
            end
        end
        set mmb_ic_data_value to value
        set mmb_ic_start_arg to offset
        set mmb_ic_end_arg to finish
        set mmb_ic_token to nothing
        set mmb_ic_owns_source to no
        set mmb_ic_forced_truncated to no
        if is_record(mmb_ic_start_arg) then
            // Buffer plus a parsed parent record: iterate the parent's
            // children, verifying the caller's buffer still matches the
            // authenticated parent's source before using canonical bytes.
            set mmb_ic_parent to _mmb_iter_parent_bounds(mmb_ic_start_arg)
            if not is_list(value) and not is_text(value) then
                _mmb_fail("box data must be text or a list of byte values")
            end
            if value is not mmb_ic_parent.data then
                set mmb_ic_parent_sig to _mmb_source_signature(mmb_ic_parent.token)
                if mmb_ic_parent_sig is nothing then
                    set mmb_ic_parent_sig to _mmb_buffer_signature_known(mmb_ic_parent.data, length(mmb_ic_parent.data))
                end
                if _mmb_buffer_matches_signature(value, mmb_ic_parent_sig, length(mmb_ic_parent.data)) is not yes then
                    _mmb_fail("iteration parent is stale: buffer does not match parent record source")
                end
            end
            set mmb_ic_data_value to mmb_ic_parent.data
            set mmb_ic_start_arg to mmb_ic_parent.start
            set mmb_ic_end_arg to mmb_ic_parent.limit
            set mmb_ic_token to mmb_ic_parent.token
            set mmb_ic_forced_truncated to mmb_ic_parent.truncated
        else if is_record(value) then
            if _mmb_field(value, "kind", nothing) is "iter_context" then
                // Legacy/self-asserted context-shaped record: never trust its
                // flags, but revalidate its data and explicit range fields.
                set mmb_ic_data_value to _mmb_first_value_field(value, ["source_data", "source_buffer", "raw_data", "buffer", "input_data", "data"], nothing)
                if mmb_ic_data_value is nothing then
                    _mmb_fail("iteration record has no source buffer")
                end
                if mmb_ic_start_arg is nothing then
                    set mmb_ic_start_arg to _mmb_first_field(value, ["offset", "start"], 0)
                end
                if mmb_ic_end_arg is nothing then
                    set mmb_ic_end_arg to _mmb_first_field(value, ["end", "finish", "limit", "parent_end", "end_offset"], nothing)
                end
                set mmb_ic_token to _mmb_first_value_field(value, ["source_handle", "buffer_handle"], nothing)
            else if mmb_ic_start_arg is nothing and mmb_ic_end_arg is nothing then
                // A parsed box/full-box/view record as the first argument
                // iterates its authenticated children rather than itself.
                set mmb_ic_parent to _mmb_iter_parent_bounds(value)
                set mmb_ic_data_value to mmb_ic_parent.data
                set mmb_ic_start_arg to mmb_ic_parent.start
                set mmb_ic_end_arg to mmb_ic_parent.limit
                set mmb_ic_token to mmb_ic_parent.token
                set mmb_ic_forced_truncated to mmb_ic_parent.truncated
            else
                // Explicit-offset iteration over a parsed record is bounded by
                // the record's authenticated end_offset rather than its outer
                // parent_end/source_limit, so trailing siblings cannot leak.
                set mmb_ic_record_info to _mmb_payload_info(value)
                set mmb_ic_data_value to mmb_ic_record_info.source
                set mmb_ic_token to mmb_ic_record_info.source_handle
                set mmb_ic_start_arg to offset
                set mmb_ic_forced_truncated to mmb_ic_record_info.parent_truncated
                set mmb_ic_record_end to mmb_ic_record_info.box_end_offset
                if finish is nothing then
                    set mmb_ic_end_arg to mmb_ic_record_end
                else
                    set mmb_ic_finish_info to _mmb_limit_info(mmb_ic_record_info.source, finish)
                    if mmb_ic_finish_info.limit > mmb_ic_record_end then
                        set mmb_ic_end_arg to mmb_ic_record_end
                    else
                        set mmb_ic_end_arg to mmb_ic_finish_info.limit
                    end
                end
            end
        end
        set mmb_ic_data to _mmb_source_bytes(mmb_ic_data_value, mmb_ic_token, "box data")
        // Validate range arguments before minting a temporary source handle so
        // malformed raw iteration cannot leak handles on failure paths.
        set mmb_ic_start to _mmb_index(mmb_ic_start_arg, "offset", 0)
        set mmb_ic_limit_info to _mmb_limit_info(mmb_ic_data, mmb_ic_end_arg)
        set mmb_ic_limit to mmb_ic_limit_info.limit
        set mmb_ic_truncated to mmb_ic_limit_info.truncated
        if mmb_ic_forced_truncated is yes then
            set mmb_ic_truncated to yes
        end
        if mmb_ic_start > mmb_ic_limit then
            _mmb_fail("box offset " + to_text(mmb_ic_start) + " is beyond the parent boundary " + to_text(mmb_ic_limit))
        end
        if mmb_ic_token is nothing then
            set mmb_ic_token to _mmb_register_source_handle_owned(mmb_ic_data, mmb_ic_owner)
            set mmb_ic_owns_source to yes
        end
        set mmb_ic_release_proof to nothing
        if mmb_ic_owns_source is yes then
            set mmb_ic_release_generation to ""
            set mmb_ic_release_entry to _mmb_source_handle_entry_raw(mmb_ic_token, _mmb_internal_capability)
            if mmb_ic_release_entry is not nothing then
                set mmb_ic_release_generation to _mmb_field(mmb_ic_release_entry, "generation", "")
            end
            set mmb_ic_release_proof to _mmb_owner_release_proof(mmb_ic_token, mmb_ic_owner, mmb_ic_release_generation, _mmb_internal_capability)
        end
        if persist is yes then
            set mmb_ic_ctx to _mmb_context_register(mmb_ic_data, mmb_ic_start, mmb_ic_limit, mmb_ic_token, mmb_ic_owns_source, mmb_ic_truncated, mmb_ic_owner, _mmb_internal_capability)
            give back {kind: "iter_context", validated: yes, reused: no, context_id: mmb_ic_ctx.id, context_token: mmb_ic_ctx.secret, context_owner: _mmb_public_owner(mmb_ic_owner), data: mmb_ic_data, start: mmb_ic_start, limit: mmb_ic_limit, parent_truncated: mmb_ic_truncated, source_handle: mmb_ic_token, buffer_handle: mmb_ic_token, source_owned: mmb_ic_owns_source, _mmb_release_proof: mmb_ic_release_proof}
        end
        give back {kind: "iter_context", validated: yes, reused: no, context_owner: _mmb_public_owner(mmb_ic_owner), data: mmb_ic_data, start: mmb_ic_start, limit: mmb_ic_limit, parent_truncated: mmb_ic_truncated, source_handle: mmb_ic_token, buffer_handle: mmb_ic_token, source_owned: mmb_ic_owns_source, _mmb_release_proof: mmb_ic_release_proof}
    end

    // Build a validated iteration handle once, then pass it to iter_boxes or
    // iter_boxes_page for O(boxes) traversal instead of O(pages x buffer).
    // The optional owner scopes context/source-handle eviction per caller.
    to create_iter_context(value, offset, finish, owner)
        give back _mmb_iter_context(value, offset, finish, yes, owner)
    end

    to iter_context(value, offset, finish, owner)
        give back create_iter_context(value, offset, finish, owner)
    end

    to _mmb_cursor_index(value, label, fallback)
        if is_record(value) then
            set mmb_ci_field to _mmb_first_value_field(value, ["cursor", "next_offset", "offset"], fallback)
            give back _mmb_index(mmb_ci_field, label, fallback)
        end
        give back _mmb_index(value, label, fallback)
    end

    // Only iteration-start and box-boundary offsets recorded on this exact
    // iteration handle are accepted. Unknown cursors are proven by a bounded
    // walk from the start; the walk memory is capped per context.
    to _mmb_cursor_validate(data, start, limit, cursor, boundaries)
        if cursor is start then
            give back boundaries
        end
        if _mmb_list_has(boundaries, cursor) is yes then
            give back boundaries
        end
        set mmb_cv_seen to boundaries
        set mmb_cv_pos to start
        set mmb_cv_steps to 0
        while mmb_cv_pos < cursor
            if mmb_cv_steps >= _mmb_max_cursor_walk_boxes then
                _mmb_fail("cursor validation walk exceeded " + to_text(_mmb_max_cursor_walk_boxes) + " boxes; stream sequentially with an iteration context")
            end
            if mmb_cv_pos >= length(data) or mmb_cv_pos >= limit or limit - mmb_cv_pos < 8 then
                _mmb_fail("cursor is not on a box boundary")
            end
            set mmb_cv_geo to _mmb_geometry(data, mmb_cv_pos, limit)
            if mmb_cv_geo.end_offset > cursor then
                _mmb_fail("cursor is not on a box boundary")
            end
            if mmb_cv_geo.end_offset <= mmb_cv_pos then
                _mmb_fail("box at offset " + to_text(mmb_cv_pos) + " did not advance the cursor")
            end
            set mmb_cv_seen to _mmb_boundary_push(mmb_cv_seen, mmb_cv_geo.end_offset)
            set mmb_cv_pos to mmb_cv_geo.end_offset
            set mmb_cv_steps to mmb_cv_steps + 1
        end
        if mmb_cv_pos is not cursor then
            _mmb_fail("cursor is not on a box boundary")
        end
        give back _mmb_boundary_push(mmb_cv_seen, cursor)
    end

    to _mmb_iter_page(context, cursor, page_size, capability)
        _mmb_require_internal_capability(capability)
        if not is_record(context) then
            _mmb_fail("iteration page requires a validated iteration context")
        end
        // Revalidate page size and cursor inside the helper as well as at the
        // public loader, so a direct namespace call can never materialise an
        // unbounded number of records or walk outside the context range.
        set mmb_ip_page_size to _mmb_index(page_size, "page_size", 0)
        if mmb_ip_page_size <= 0 then
            _mmb_fail("page_size must be positive")
        end
        if mmb_ip_page_size > _mmb_max_page_boxes then
            _mmb_fail("page_size must be at most " + to_text(_mmb_max_page_boxes))
        end
        set mmb_ip_data to context.data
        set mmb_ip_limit to _mmb_index(context.limit, "context limit", 0)
        set mmb_ip_start to _mmb_index(_mmb_field(context, "start", 0), "context start", 0)
        set mmb_ip_position to _mmb_index(cursor, "cursor", mmb_ip_start)
        if mmb_ip_start < 0 or mmb_ip_limit < mmb_ip_start then
            _mmb_fail("iteration context bounds are invalid")
        end
        if mmb_ip_limit > length(mmb_ip_data) then
            _mmb_fail("iteration context limit exceeds its source buffer")
        end
        if mmb_ip_position < mmb_ip_start or mmb_ip_position > mmb_ip_limit then
            _mmb_fail("iteration cursor is outside the context range")
        end
        set mmb_ip_token to _mmb_first_value_field(context, ["source_handle", "buffer_handle"], nothing)
        set mmb_ip_truncated to _mmb_field(context, "parent_truncated", no)
        // When the handle carries a registered id, always iterate the private
        // validated buffer rather than the exposed (possibly edited) fields.
        if is_record(context) then
            set mmb_ip_ctx_id to _mmb_field(context, "context_id", nothing)
            set mmb_ip_ctx_secret to _mmb_first_value_field(context, ["context_token", "context_secret"], nothing)
            if mmb_ip_ctx_id is not nothing or mmb_ip_ctx_secret is not nothing then
                // Supplied context credentials must resolve. Never fall back
                // to caller-supplied data, bounds, or a caller-supplied source
                // handle when authentication fails: that would sign attacker
                // bytes with a token's canonical signature and mint authentic
                // proofs for a buffer the token does not own.
                set mmb_ip_ctx_entry to _mmb_context_lookup_raw(mmb_ip_ctx_id, mmb_ip_ctx_secret, _mmb_internal_capability)
                if mmb_ip_ctx_entry is nothing then
                    if _mmb_context_is_tombstoned(mmb_ip_ctx_id, mmb_ip_ctx_secret) is yes then
                        _mmb_fail("iteration context was released and cannot be replayed: stale or unknown")
                    end
                    _mmb_fail("iteration context is stale or unknown")
                end
                // Bind the registered source handle to the registered buffer
                // before parsing. A context whose handle was swapped, evicted,
                // or bound to foreign bytes cannot authenticate those bytes.
                set mmb_ip_ctx_token to mmb_ip_ctx_entry.source_token
                if mmb_ip_ctx_token is not nothing then
                    if not is_text(mmb_ip_ctx_token) then
                        _mmb_fail("iteration context source handle is invalid")
                    end
                    set mmb_ip_ctx_source to _mmb_source_handle_entry_raw(mmb_ip_ctx_token, _mmb_internal_capability)
                    if mmb_ip_ctx_source is nothing then
                        _mmb_fail("iteration context source handle is stale or unknown")
                    end
                    if mmb_ip_ctx_source.data is not mmb_ip_ctx_entry.data then
                        _mmb_fail("iteration context source handle does not match its registered source")
                    end
                end
                set mmb_ip_data to mmb_ip_ctx_entry.data
                set mmb_ip_limit to mmb_ip_ctx_entry.limit
                set mmb_ip_start to mmb_ip_ctx_entry.start
                set mmb_ip_token to mmb_ip_ctx_entry.source_token
                set mmb_ip_truncated to mmb_ip_ctx_entry.parent_truncated
            end
        end
        set mmb_ip_sig to _mmb_source_signature(mmb_ip_token)
        if mmb_ip_sig is nothing then
            set mmb_ip_sig to _mmb_buffer_signature_known(mmb_ip_data, length(mmb_ip_data))
        end
        set mmb_ip_boxes to []
        set mmb_ip_count to 0
        set mmb_ip_lease to _mmb_iter_lease(context)
        while mmb_ip_position < mmb_ip_limit and mmb_ip_count < mmb_ip_page_size
            set mmb_ip_box to _mmb_parse_header_sig(mmb_ip_data, mmb_ip_position, mmb_ip_limit, mmb_ip_token, mmb_ip_truncated, mmb_ip_sig, _mmb_internal_capability)
            if mmb_ip_box.end_offset <= mmb_ip_position then
                _mmb_fail("box at offset " + to_text(mmb_ip_position) + " did not advance the cursor")
            end
            if mmb_ip_lease is not nothing then
                set mmb_ip_box.iter_lease to mmb_ip_lease
            end
            append("mmb_ip_boxes", mmb_ip_box)
            set mmb_ip_count to mmb_ip_count + 1
            set mmb_ip_position to mmb_ip_box.end_offset
        end
        set mmb_ip_swallowed to no
        for each mmb_ip_check in mmb_ip_boxes
            if mmb_ip_check.size_zero is yes then
                set mmb_ip_swallowed to yes
            end
        end
        give back {ok: yes, valid: yes, boxes: mmb_ip_boxes, count: length(mmb_ip_boxes), next_offset: mmb_ip_position, cursor: mmb_ip_position, done: mmb_ip_position >= mmb_ip_limit, has_more: mmb_ip_position < mmb_ip_limit, start_offset: mmb_ip_start, parent_end: mmb_ip_limit, parent_truncated: mmb_ip_truncated, truncated_parent: mmb_ip_truncated, page_size: mmb_ip_page_size, size_zero_swallows_siblings: mmb_ip_swallowed, swallows_trailing_siblings: mmb_ip_swallowed, context_reused: _mmb_field(context, "reused", no), validated_context: _mmb_field(context, "validated", no), iter_lease: mmb_ip_lease}
    end

    // Check the list-returning cap without materialising every box record.
    // On overflow this walks only box geometry, so a 4096-box cap failure
    // does not allocate thousands of records just to throw them away.
    to _mmb_iter_assert_cap(context, cap)
        set mmb_iac_pos to context.start
        set mmb_iac_count to 0
        while mmb_iac_pos < context.limit and mmb_iac_count < cap
            set mmb_iac_geo to _mmb_geometry(context.data, mmb_iac_pos, context.limit)
            if mmb_iac_geo.end_offset <= mmb_iac_pos then
                _mmb_fail("box at offset " + to_text(mmb_iac_pos) + " did not advance the cursor")
            end
            set mmb_iac_pos to mmb_iac_geo.end_offset
            set mmb_iac_count to mmb_iac_count + 1
        end
        if mmb_iac_pos < context.limit then
            _mmb_fail("box iteration exceeded the " + to_text(cap) + "-box cap with " + to_text(context.limit - mmb_iac_pos) + " bytes remaining (has_more=yes); use iter_boxes_page to stream remaining boxes")
        end
        give back yes
    end

    // A raw iteration over caller-supplied bytes mints a temporary source
    // handle so the returned records can be revalidated. That handle retains
    // the whole buffer, so expose an explicit lease the caller can release
    // instead of leaving reclamation to quota eviction alone.
    to _mmb_iter_lease(context)
        if not is_record(context) then
            give back nothing
        end
        if _mmb_field(context, "kind", nothing) is not "iter_context" then
            give back nothing
        end
        if _mmb_field(context, "reused", no) is yes then
            give back nothing
        end
        if _mmb_field(context, "source_owned", no) is not yes then
            give back nothing
        end
        // Registered contexts own their source handle and are released through
        // release_iter_context; only raw temporary handles get a lease.
        if _mmb_field(context, "context_id", nothing) is not nothing then
            give back nothing
        end
        if _mmb_first_value_field(context, ["context_token", "context_secret"], nothing) is not nothing then
            give back nothing
        end
        set mmb_il_token to _mmb_first_value_field(context, ["source_handle", "buffer_handle"], nothing)
        if not is_text(mmb_il_token) or length(mmb_il_token) > _mmb_max_token_chars then
            give back nothing
        end
        // Revalidate the handle itself: only a live, unbound handle whose
        // stored buffer is exactly this context's buffer may be leased. A
        // forged context pointing at a context-bound or foreign handle gets
        // no independent release path, and the release proof is recomputed
        // from the registered owner instead of trusted from the record.
        set mmb_il_entry to _mmb_source_handle_entry_raw(mmb_il_token, _mmb_internal_capability)
        if mmb_il_entry is nothing then
            give back nothing
        end
        if _mmb_field(mmb_il_entry, "bound_secret", nothing) is not nothing then
            give back nothing
        end
        if _mmb_field(context, "data", nothing) is not mmb_il_entry.data then
            give back nothing
        end
        set mmb_il_generation to _mmb_field(mmb_il_entry, "generation", "")
        if not is_text(mmb_il_generation) or length(mmb_il_generation) is 0 then
            give back nothing
        end
        set mmb_il_expected to _mmb_owner_release_proof(mmb_il_token, mmb_il_entry.owner, mmb_il_generation, _mmb_internal_capability)
        if _mmb_ct_equal(_mmb_field(context, "_mmb_release_proof", ""), mmb_il_expected) is not yes then
            give back nothing
        end
        give back {kind: "iter_lease", source_handle: mmb_il_token, buffer_handle: mmb_il_token, _mmb_release_proof: mmb_il_expected, _mmb_generation: mmb_il_generation}
    end

    to _mmb_release_iter_lease(lease)
        if not is_record(lease) then
            give back no
        end
        if _mmb_field(lease, "kind", nothing) is not "iter_lease" then
            give back no
        end
        set mmb_rl_token to _mmb_first_value_field(lease, ["source_handle", "buffer_handle"], nothing)
        set mmb_rl_proof to _mmb_field(lease, "_mmb_release_proof", nothing)
        if not is_text(mmb_rl_token) or not is_text(mmb_rl_proof) then
            give back no
        end
        if length(mmb_rl_token) > _mmb_max_token_chars or length(mmb_rl_proof) > _mmb_max_token_chars then
            give back no
        end
        set mmb_rl_entry to _mmb_source_handle_entry_raw(mmb_rl_token, _mmb_internal_capability)
        if mmb_rl_entry is nothing then
            give back no
        end
        if _mmb_field(mmb_rl_entry, "bound_secret", nothing) is not nothing then
            give back no
        end
        set mmb_rl_generation to _mmb_field(mmb_rl_entry, "generation", "")
        if not is_text(mmb_rl_generation) or length(mmb_rl_generation) is 0 then
            give back no
        end
        if _mmb_field(lease, "_mmb_generation", nothing) is not nothing then
            if _mmb_ct_equal(lease._mmb_generation, mmb_rl_generation) is not yes then
                give back no
            end
        else
            give back no
        end
        set mmb_rl_expected to _mmb_owner_release_proof(mmb_rl_token, mmb_rl_entry.owner, mmb_rl_generation, _mmb_internal_capability)
        if _mmb_ct_equal(mmb_rl_proof, mmb_rl_expected) is not yes then
            give back no
        end
        give back _mmb_release_source_handle(mmb_rl_token, mmb_rl_entry.owner)
    end

    to release_iter_lease(lease)
        give back _mmb_release_iter_lease(lease)
    end

    to _mmb_iter_release_temporary(context)
        if not is_record(context) then
            give back no
        end
        set mmb_irt_lease to _mmb_iter_lease(context)
        if mmb_irt_lease is nothing then
            give back no
        end
        give back _mmb_release_iter_lease(mmb_irt_lease)
    end

    // Bounded, list-returning iteration. The default cap prevents a file made
    // of many tiny boxes from amplifying into an unbounded list of records.
    // Use iter_boxes_page(value, offset, finish, cursor, page_size) to stream
    // arbitrarily many boxes in fixed-size batches.
    to iter_boxes(value, offset, finish, max_boxes)
        set mmb_iter_cap to _mmb_max_iter_boxes
        if max_boxes is not nothing then
            set mmb_iter_cap to _mmb_index(max_boxes, "max_boxes", _mmb_max_iter_boxes)
            if mmb_iter_cap <= 0 then
                _mmb_fail("max_boxes must be positive")
            end
            if mmb_iter_cap > _mmb_max_page_boxes then
                _mmb_fail("max_boxes must be at most " + to_text(_mmb_max_page_boxes))
            end
        end
        set mmb_iter_context to _mmb_iter_context(value, offset, finish, no, nothing)
        set mmb_iter_page to nothing
        set mmb_iter_ok to yes
        set mmb_iter_problem to ""
        try
            _mmb_iter_assert_cap(mmb_iter_context, mmb_iter_cap)
            set mmb_iter_page to _mmb_iter_page(mmb_iter_context, mmb_iter_context.start, mmb_iter_cap, _mmb_internal_capability)
        catch error of Runtime failure
            set mmb_iter_ok to no
            set mmb_iter_problem to failure.message
        end
        if mmb_iter_ok is no then
            _mmb_iter_release_temporary(mmb_iter_context)
            _mmb_fail(mmb_iter_problem)
        end
        if length(mmb_iter_page.boxes) is 0 then
            _mmb_iter_release_temporary(mmb_iter_context)
        end
        give back mmb_iter_page.boxes
    end

    to iter_boxes_page(value, offset, finish, cursor, page_size)
        // Multi-page streaming with a non-start cursor requires a registered
        // iteration context, checked before any full-buffer validation or
        // source-handle minting so raw callers cannot cause quadratic scans.
        if cursor is not nothing then
            set mmb_ipt_has_ctx to no
            if is_record(value) then
                if _mmb_field(value, "kind", nothing) is "iter_context" then
                    if _mmb_field(value, "context_id", nothing) is not nothing or _mmb_first_value_field(value, ["context_token", "context_secret"], nothing) is not nothing then
                        set mmb_ipt_has_ctx to yes
                    end
                end
            end
            if mmb_ipt_has_ctx is no then
                set mmb_ipt_raw_start to 0
                if is_record(offset) then
                    set mmb_ipt_raw_start to _mmb_index(_mmb_first_field(offset, ["body_offset", "payload_offset", "data_offset", "header_end", "offset", "start"], 0), "offset", 0)
                else if offset is not nothing then
                    set mmb_ipt_raw_start to _mmb_index(offset, "offset", 0)
                end
                set mmb_ipt_raw_cursor to _mmb_cursor_index(cursor, "cursor", mmb_ipt_raw_start)
                if mmb_ipt_raw_cursor is not mmb_ipt_raw_start then
                    _mmb_fail("multi-page box iteration requires an iteration context; call create_iter_context")
                end
            end
        end
        // Validate page_size before creating any temporary source handle.
        set mmb_ipt_size to 256
        if page_size is not nothing then
            set mmb_ipt_size to _mmb_index(page_size, "page_size", 256)
            if mmb_ipt_size <= 0 then
                _mmb_fail("page_size must be positive")
            end
            if mmb_ipt_size > _mmb_max_page_boxes then
                _mmb_fail("page_size must be at most " + to_text(_mmb_max_page_boxes))
            end
        end
        set mmb_ipt_context to _mmb_iter_context(value, offset, finish, no, nothing)
        set mmb_ipt_cursor to mmb_ipt_context.start
        set mmb_ipt_bounds to nothing
        set mmb_ipt_page to nothing
        set mmb_ipt_ok to yes
        set mmb_ipt_problem to ""
        try
            if mmb_ipt_context.reused is yes then
                set mmb_ipt_entry to _mmb_context_lookup_raw(mmb_ipt_context.context_id, mmb_ipt_context.context_token, _mmb_internal_capability)
                if mmb_ipt_entry is nothing then
                    _mmb_fail("iteration context is stale or unknown")
                end
                set mmb_ipt_bounds to mmb_ipt_entry.boundaries
            end
            if cursor is not nothing then
                set mmb_ipt_cursor to _mmb_cursor_index(cursor, "cursor", mmb_ipt_context.start)
                if mmb_ipt_cursor < mmb_ipt_context.start then
                    _mmb_fail("cursor must not precede the iteration start")
                end
                if mmb_ipt_cursor > mmb_ipt_context.limit then
                    _mmb_fail("cursor is beyond the parent boundary")
                end
                if mmb_ipt_cursor is not mmb_ipt_context.start then
                    if mmb_ipt_context.reused is not yes then
                        _mmb_fail("multi-page box iteration requires an iteration context; call create_iter_context")
                    end
                    set mmb_ipt_bounds to _mmb_cursor_validate(mmb_ipt_context.data, mmb_ipt_context.start, mmb_ipt_context.limit, mmb_ipt_cursor, mmb_ipt_bounds)
                end
            end
            set mmb_ipt_page to _mmb_iter_page(mmb_ipt_context, mmb_ipt_cursor, mmb_ipt_size, _mmb_internal_capability)
            if mmb_ipt_context.reused is yes then
                if mmb_ipt_bounds is nothing then
                    set mmb_ipt_bounds to [mmb_ipt_context.start]
                end
                // Append this page's boundaries to the per-context state and keep
                // only the most recent window, bounding memory across long streams.
                append("mmb_ipt_bounds", mmb_ipt_context.start)
                for each mmb_ipt_box in mmb_ipt_page.boxes
                    append("mmb_ipt_bounds", mmb_ipt_box.end_offset)
                end
                append("mmb_ipt_bounds", mmb_ipt_page.next_offset)
                // Keep the iteration start boundary pinned while trimming the
                // recent window, so a cursor that is still the start offset
                // (or a replay from the start) stays valid after truncation
                // instead of degrading into an unbounded boundary walk.
                if length(mmb_ipt_bounds) > _mmb_max_cursor_offsets - 1 then
                    set mmb_ipt_bounds to _mmb_slice(mmb_ipt_bounds, length(mmb_ipt_bounds) - (_mmb_max_cursor_offsets - 1), length(mmb_ipt_bounds))
                end
                set mmb_ipt_bounds to _mmb_boundary_push(mmb_ipt_bounds, mmb_ipt_context.start)
                _mmb_context_set_boundaries(mmb_ipt_context.context_id, mmb_ipt_context.context_token, mmb_ipt_bounds, _mmb_internal_capability)
            end
        catch error of Runtime failure
            set mmb_ipt_ok to no
            set mmb_ipt_problem to failure.message
        end
        if mmb_ipt_ok is no then
            _mmb_iter_release_temporary(mmb_ipt_context)
            _mmb_fail(mmb_ipt_problem)
        end
        if mmb_ipt_page.count is 0 then
            _mmb_iter_release_temporary(mmb_ipt_context)
        end
        give back mmb_ipt_page
    end

    to payload_view(value)
        // Always revalidate through payload_info against the declared header.
        set mmb_pv_info to _mmb_payload_info(value)
        set mmb_pv_end to mmb_pv_info.offset + mmb_pv_info.size
        if mmb_pv_end > length(mmb_pv_info.source) then
            _mmb_fail("payload view exceeds its source buffer")
        end
        set mmb_pv_role to "payload"
        if mmb_pv_info.view_role is "body" then
            set mmb_pv_role to "body"
        end
        if mmb_pv_role is "body" then
            give back _mmb_view_bound_sig(mmb_pv_info.source, mmb_pv_info.offset, mmb_pv_end, mmb_pv_info.source_handle, mmb_pv_info.header_offset, mmb_pv_info.header_size, mmb_pv_info.box_payload_offset, mmb_pv_info.box_payload_size, mmb_pv_info.box_end_offset, mmb_pv_info.box_parent_end, mmb_pv_role, mmb_pv_info.source_signature, mmb_pv_info.version, mmb_pv_info.flags, mmb_pv_info.parent_truncated, _mmb_internal_capability)
        end
        give back _mmb_view_sig(mmb_pv_info.source, mmb_pv_info.offset, mmb_pv_end, mmb_pv_info.source_handle, mmb_pv_info.header_offset, mmb_pv_info.header_size, mmb_pv_info.box_payload_offset, mmb_pv_info.box_payload_size, mmb_pv_info.box_end_offset, mmb_pv_info.box_parent_end, mmb_pv_role, mmb_pv_info.source_signature, mmb_pv_info.parent_truncated, _mmb_internal_capability)
    end

    to payload_slice(value, start, stop)
        set mmb_ps_info to _mmb_payload_info(value)
        set mmb_ps_start to 0
        if start is not nothing then
            set mmb_ps_start to _mmb_index(start, "payload start", 0)
        end
        set mmb_ps_stop to nothing
        if stop is not nothing then
            set mmb_ps_stop to _mmb_index(stop, "payload stop", mmb_ps_info.size)
        else
            // Never materialise an unbounded payload by default. Explicit
            // ranges are allowed, but an implicit full-payload copy is not.
            if mmb_ps_info.size - mmb_ps_start > _mmb_max_default_slice then
                _mmb_fail("payload_slice requires an explicit stop for ranges larger than " + to_text(_mmb_max_default_slice) + " bytes; use payload_page to stream")
            end
            set mmb_ps_stop to mmb_ps_info.size
        end
        if mmb_ps_start < 0 or mmb_ps_stop < mmb_ps_start or mmb_ps_stop > mmb_ps_info.size then
            _mmb_fail("payload slice range is out of bounds")
        end
        // Every list-returning slice is hard capped, not just implicit ones.
        // Otherwise an explicit stop could materialise a whole lazy mdat.
        if mmb_ps_stop - mmb_ps_start > _mmb_max_slice_bytes then
            _mmb_fail("payload slice range exceeds the " + to_text(_mmb_max_slice_bytes) + "-byte copy cap; use payload_page to stream")
        end
        set mmb_ps_base to mmb_ps_info.offset
        if mmb_ps_base + mmb_ps_stop > length(mmb_ps_info.source) then
            _mmb_fail("payload slice exceeds its source buffer")
        end
        give back _mmb_bytes_slice(mmb_ps_info.source, mmb_ps_base + mmb_ps_start, mmb_ps_base + mmb_ps_stop)
    end

    // Bounded page of payload bytes for streaming a large lazy payload without
    // materialising it all at once. Returns an empty page at the end.
    to payload_page(value, start, page_size)
        set mmb_pp_info to _mmb_payload_info(value)
        set mmb_pp_start to 0
        if start is not nothing then
            set mmb_pp_start to _mmb_index(start, "payload start", 0)
        end
        if mmb_pp_start < 0 or mmb_pp_start > mmb_pp_info.size then
            _mmb_fail("payload page start is out of bounds")
        end
        set mmb_pp_size to _mmb_max_default_slice
        if page_size is not nothing then
            set mmb_pp_size to _mmb_index(page_size, "page_size", _mmb_max_default_slice)
            if mmb_pp_size <= 0 then
                _mmb_fail("page_size must be positive")
            end
            if mmb_pp_size > _mmb_max_page_bytes then
                _mmb_fail("page_size must be at most " + to_text(_mmb_max_page_bytes))
            end
        end
        set mmb_pp_stop to mmb_pp_start + mmb_pp_size
        if mmb_pp_stop > mmb_pp_info.size then
            set mmb_pp_stop to mmb_pp_info.size
        end
        set mmb_pp_base to mmb_pp_info.offset
        if mmb_pp_base + mmb_pp_stop > length(mmb_pp_info.source) then
            _mmb_fail("payload page exceeds its source buffer")
        end
        set mmb_pp_bytes to _mmb_bytes_slice(mmb_pp_info.source, mmb_pp_base + mmb_pp_start, mmb_pp_base + mmb_pp_stop)
        give back {ok: yes, valid: yes, kind: "payload_page", lazy: no, offset: mmb_pp_start, start: mmb_pp_start, stop: mmb_pp_stop, next_offset: mmb_pp_stop, cursor: mmb_pp_stop, size: length(mmb_pp_bytes), payload_size: mmb_pp_info.size, page_size: mmb_pp_size, done: mmb_pp_stop >= mmb_pp_info.size, has_more: mmb_pp_stop < mmb_pp_info.size, data: mmb_pp_bytes, bytes: mmb_pp_bytes, payload: mmb_pp_bytes, source_offset: mmb_pp_base + mmb_pp_start}
    end

    to slice_payload(value, start, stop)
        give back payload_slice(value, start, stop)
    end

    to _mmb_box_type_from_data(data, offset)
        if length(data) is 4 and offset is 0 then
            give back _mmb_type_text(data)
        end
        set mmb_bfd_type_offset to offset + 4
        if mmb_bfd_type_offset + 4 > length(data) then
            _mmb_fail("box type field is truncated at byte " + to_text(mmb_bfd_type_offset))
        end
        give back _mmb_type_text(_mmb_slice_bytes(data, mmb_bfd_type_offset, mmb_bfd_type_offset + 4))
    end

    to _mmb_box_record_matches_hex(record, type_bytes, label)
        set mmb_bh_hex to _mmb_field(record, "type_hex", nothing)
        if mmb_bh_hex is not nothing then
            if not is_text(mmb_bh_hex) or length(mmb_bh_hex) is not 8 then
                _mmb_fail("box record " + label + " does not match its type_hex field")
            end
            set mmb_bh_expected to _mmb_hex_range(type_bytes, 0, length(type_bytes))
            if lowercase(mmb_bh_hex) is not mmb_bh_expected then
                _mmb_fail("box record " + label + " does not match its type_hex field")
            end
        end
        set mmb_bh_bytes to _mmb_field(record, "type_bytes", nothing)
        if mmb_bh_bytes is not nothing then
            set mmb_bh_ok to yes
            set mmb_bh_actual to []
            try
                set mmb_bh_actual to _mmb_input(mmb_bh_bytes, "box type bytes")
                if is_list(mmb_bh_actual) then
                    set mmb_bh_actual to _mmb_slice_bytes(mmb_bh_actual, 0, length(mmb_bh_actual))
                end
            catch mmb_bh_problem
                set mmb_bh_ok to no
            end
            if mmb_bh_ok is no or mmb_bh_actual is not type_bytes then
                _mmb_fail("box record " + label + " does not match its type_bytes field")
            end
        end
    end

    to _mmb_box_record_source_check(record, resolved_type)
        set mmb_bsrc_source to _mmb_first_value_field(record, ["source_data", "source_buffer", "raw_data", "buffer", "input_data"], nothing)
        set mmb_bsrc_header to _mmb_first_value_field(record, ["header_offset", "box_header_offset", "offset"], nothing)
        if mmb_bsrc_source is nothing or mmb_bsrc_header is nothing then
            _mmb_fail("box record is stale: missing source provenance")
        end
        set mmb_bsrc_token to _mmb_first_value_field(record, ["source_handle", "buffer_handle"], nothing)
        if mmb_bsrc_token is nothing then
            _mmb_fail("box record is stale: missing validated source handle")
        end
        set mmb_bsrc_data to _mmb_source_bytes(mmb_bsrc_source, mmb_bsrc_token, "box type source")
        set mmb_bsrc_offset to _mmb_index(mmb_bsrc_header, "header offset", 0)
        if mmb_bsrc_offset + 8 > length(mmb_bsrc_data) then
            _mmb_fail("box record type has no complete header in its source buffer")
        end
        set mmb_bsrc_actual to _mmb_type_text(_mmb_slice_bytes(mmb_bsrc_data, mmb_bsrc_offset + 4, mmb_bsrc_offset + 8))
        if mmb_bsrc_actual is not resolved_type then
            _mmb_fail("box record type does not match its source buffer")
        end
        // Authenticate the complete parsed record geometry and proof when the
        // record carries payload geometry. Minimal metadata records that only
        // name a source handle, header offset, and uuid still re-read the
        // type and extended type from the canonical source buffer and are
        // bounds checked against it, but do not claim a payload span.
        set mmb_bsrc_has_geo to no
        if _mmb_first_value_field(record, ["payload_offset", "data_offset", "offset", "start"], nothing) is not nothing then
            set mmb_bsrc_has_geo to yes
        end
        // Records asserting a four-character type must carry the full parsed
        // geometry/proof. Only the uuid-metadata fallback accepts a minimal
        // source-handle record, and it still re-reads the type and extended
        // type from the canonical source buffer below.
        if _mmb_first_field(record, ["type", "box_type", "fourcc"], nothing) is not nothing then
            set mmb_bsrc_has_geo to yes
        end
        set mmb_bsrc_info to nothing
        if mmb_bsrc_has_geo is yes then
            set mmb_bsrc_info to _mmb_payload_info(record)
            if mmb_bsrc_offset is not mmb_bsrc_info.header_offset then
                _mmb_fail("box record is stale: header offset does not match its source record")
            end
        else
            set mmb_bsrc_geo to _mmb_geometry(mmb_bsrc_data, mmb_bsrc_offset, length(mmb_bsrc_data))
            set mmb_bsrc_info to {header_offset: mmb_bsrc_geo.header_offset, header_size: mmb_bsrc_geo.header_size}
        end
        // A uuid metadata field must be exactly sixteen byte values and must
        // match the authenticated source box's own extended type.
        set mmb_bsrc_uuid_arg to _mmb_first_field(record, ["uuid", "user_type", "usertype", "extended_type"], nothing)
        if mmb_bsrc_uuid_arg is not nothing then
            // Parsed non-uuid boxes expose an empty uuid/alias list as a
            // present field; that is the absence of an extended type, not a
            // malformed metadata claim.
            set mmb_bsrc_skip_uuid to no
            if resolved_type is not "uuid" and is_list(mmb_bsrc_uuid_arg) and length(mmb_bsrc_uuid_arg) is 0 then
                set mmb_bsrc_skip_uuid to yes
            end
            if mmb_bsrc_skip_uuid is no then
                set mmb_bsrc_uuid_ok to yes
                set mmb_bsrc_uuid_bytes to []
                try
                    set mmb_bsrc_uuid_bytes to _mmb_input(mmb_bsrc_uuid_arg, "box uuid")
                catch mmb_bsrc_uuid_problem
                    set mmb_bsrc_uuid_ok to no
                end
                if mmb_bsrc_uuid_ok is no or length(mmb_bsrc_uuid_bytes) is not 16 then
                    _mmb_fail("box record uuid must be exactly sixteen byte values")
                end
                if resolved_type is not "uuid" or mmb_bsrc_info.header_size < 24 then
                    _mmb_fail("box record uuid metadata does not match its source box type")
                end
                set mmb_bsrc_uuid_start to mmb_bsrc_info.header_offset + mmb_bsrc_info.header_size - 16
                set mmb_bsrc_uuid_actual to _mmb_bytes_slice_known(mmb_bsrc_data, mmb_bsrc_uuid_start, mmb_bsrc_uuid_start + 16, length(mmb_bsrc_data))
                if mmb_bsrc_uuid_actual is not mmb_bsrc_uuid_bytes then
                    _mmb_fail("box record uuid metadata does not match its source buffer")
                end
            end
        end
        give back yes
    end

    to box_type(value, offset)
        if is_record(value) then
            _mmb_provenance_guard(value)
            // An explicit non-zero offset reads the FourCC from the record's
            // original buffer instead of trusting caller-asserted metadata.
            if offset is not nothing then
                set mmb_bt_explicit to _mmb_index(offset, "offset", 0)
                if mmb_bt_explicit is not 0 then
                    set mmb_bt_rec_source to _mmb_first_value_field(value, ["source_data", "source_buffer", "raw_data", "buffer", "input_data", "data", "bytes", "input"], nothing)
                    if mmb_bt_rec_source is not nothing then
                        set mmb_bt_rec_token to _mmb_first_value_field(value, ["source_handle", "buffer_handle"], nothing)
                        if mmb_bt_rec_token is not nothing then
                            set mmb_bt_rec_info to _mmb_payload_info(value)
                        else if _mmb_first_value_field(value, ["source_data", "source_buffer", "raw_data", "buffer", "input_data"], nothing) is not nothing then
                            _mmb_fail("box record is stale: missing validated source handle")
                        end
                        set mmb_bt_rec_data to _mmb_source_bytes(mmb_bt_rec_source, mmb_bt_rec_token, "box type source")
                        give back _mmb_box_type_from_data(mmb_bt_rec_data, mmb_bt_explicit)
                    end
                    _mmb_fail("box record has no source buffer for an explicit offset")
                end
            end
            set mmb_bt_record_type to _mmb_first_field(value, ["type", "box_type", "fourcc"], nothing)
            if mmb_bt_record_type is not nothing then
                if is_text(mmb_bt_record_type) then
                    // Pre-cap before UTF-8 conversion: the only valid text forms
                    // are a four-byte FourCC or a 10-character "0x" hex alias.
                    if length(mmb_bt_record_type) > 10 then
                        _mmb_fail("box record type must be exactly four bytes")
                    end
                    set mmb_bt_type_bytes to bytes.from_text(mmb_bt_record_type)
                    if length(mmb_bt_type_bytes) is 4 then
                        set mmb_bt_resolved to _mmb_type_text(mmb_bt_type_bytes)
                        _mmb_box_record_matches_hex(value, mmb_bt_type_bytes, "type")
                        _mmb_box_record_source_check(value, mmb_bt_resolved)
                        give back mmb_bt_resolved
                    end
                    set mmb_bt_hex to _mmb_field(value, "type_hex", nothing)
                    set mmb_bt_hex_text to nothing
                    if is_text(mmb_bt_hex) then
                        if length(mmb_bt_hex) is 8 then
                            set mmb_bt_hex_text to "0x" + mmb_bt_hex
                        end
                    end
                    if mmb_bt_hex_text is not nothing and mmb_bt_record_type is mmb_bt_hex_text then
                        set mmb_bt_hex_valid to yes
                        set mmb_bt_hex_index to 0
                        while mmb_bt_hex_index < 8
                            set mmb_bt_hex_code to _mmb_char_code(text.slice(mmb_bt_hex, mmb_bt_hex_index, 1))
                            if not ((mmb_bt_hex_code >= 48 and mmb_bt_hex_code <= 57) or (mmb_bt_hex_code >= 97 and mmb_bt_hex_code <= 102) or (mmb_bt_hex_code >= 65 and mmb_bt_hex_code <= 70)) then
                                set mmb_bt_hex_valid to no
                            end
                            set mmb_bt_hex_index to mmb_bt_hex_index + 1
                        end
                        if mmb_bt_hex_valid is yes then
                            set mmb_bt_resolved to "0x" + lowercase(mmb_bt_hex)
                            _mmb_box_record_source_check(value, mmb_bt_resolved)
                            give back mmb_bt_resolved
                        end
                    end
                    _mmb_fail("box record type must be exactly four bytes")
                end
                if is_list(mmb_bt_record_type) then
                    set mmb_bt_record_bytes to _mmb_input(mmb_bt_record_type, "box type")
                    if length(mmb_bt_record_bytes) is not 4 then
                        _mmb_fail("box record type must be exactly four bytes")
                    end
                    set mmb_bt_resolved to _mmb_type_text(mmb_bt_record_bytes)
                    _mmb_box_record_matches_hex(value, mmb_bt_record_bytes, "type")
                    _mmb_box_record_source_check(value, mmb_bt_resolved)
                    give back mmb_bt_resolved
                end
                _mmb_fail("box record type must be text or a list of four byte values")
            end
            if _mmb_first_field(value, ["uuid", "user_type", "usertype", "extended_type"], nothing) is not nothing then
                set mmb_bt_uuid to _mmb_first_field(value, ["uuid", "user_type", "usertype", "extended_type"], nothing)
                set mmb_bt_uuid_ok to yes
                set mmb_bt_uuid_bytes to []
                try
                    set mmb_bt_uuid_bytes to _mmb_input(mmb_bt_uuid, "box uuid")
                catch mmb_bt_uuid_problem
                    set mmb_bt_uuid_ok to no
                end
                if mmb_bt_uuid_ok is no or length(mmb_bt_uuid_bytes) is not 16 then
                    _mmb_fail("box record uuid must be exactly sixteen byte values")
                end
                _mmb_box_record_matches_hex(value, bytes.from_text("uuid"), "uuid")
                _mmb_box_record_source_check(value, "uuid")
                give back "uuid"
            end
            _mmb_fail("box record needs a type, box_type, fourcc, or uuid field")
        end
        set mmb_bt_data to nothing
        if is_text(value) then
            set mmb_bt_data to _mmb_input(value, "box type")
        else if is_list(value) then
            set mmb_bt_data to _mmb_input(value, "box type")
        else
            _mmb_fail("box type source must be text, a list of byte values, or a parsed box record")
        end
        set mmb_bt_start to _mmb_index(offset, "offset", 0)
        give back _mmb_box_type_from_data(mmb_bt_data, mmb_bt_start)
    end

    to _mmb_validate_failure(message, strict)
        if strict is yes then
            _mmb_fail(message)
        end
        give back no
    end

    to validate_box_size(value, header_size, parent_end, offset, strict)
        set mmb_val_strict to no
        if strict is yes then
            set mmb_val_strict to yes
        else if strict is not nothing and strict is not no then
            _mmb_fail("strict must be yes, no, or nothing")
        end
        set mmb_val_size_arg to value
        set mmb_val_header_arg to header_size
        set mmb_val_parent_arg to parent_end
        set mmb_val_offset_arg to offset
        if is_record(value) then
            set mmb_val_size_arg to _mmb_first_field(value, ["size", "box_size", "largesize", "large_size", "declared_size", "raw_size"], nothing)
            if mmb_val_header_arg is nothing then
                set mmb_val_header_arg to _mmb_first_field(value, ["header_size", "header_length"], nothing)
            end
            if mmb_val_parent_arg is nothing then
                set mmb_val_parent_arg to _mmb_first_field(value, ["parent_end", "limit", "file_size"], nothing)
            end
            if mmb_val_offset_arg is nothing then
                set mmb_val_offset_arg to _mmb_first_field(value, ["offset", "start"], nothing)
            end
        end
        if mmb_val_size_arg is nothing then
            give back _mmb_validate_failure("box size is required", mmb_val_strict)
        end
        set mmb_val_size to nothing
        set mmb_val_size_ok to yes
        try
            set mmb_val_size to _mmb_whole_decimal(mmb_val_size_arg, "box size")
        catch mmb_val_size_problem
            set mmb_val_size_ok to no
        end
        if mmb_val_size_ok is no then
            give back _mmb_validate_failure("box size must be a whole number", mmb_val_strict)
        end
        if mmb_val_size < _mmb_zero then
            give back _mmb_validate_failure("box size must not be negative", mmb_val_strict)
        end
        if mmb_val_size > _mmb_u64_max then
            give back _mmb_validate_failure("box size does not fit in 64 unsigned bits", mmb_val_strict)
        end
        set mmb_val_header to _mmb_zero
        if mmb_val_header_arg is not nothing then
            set mmb_val_header_ok to yes
            try
                set mmb_val_header to _mmb_whole_decimal(mmb_val_header_arg, "header size")
            catch mmb_val_header_problem
                set mmb_val_header_ok to no
            end
            if mmb_val_header_ok is no then
                give back _mmb_validate_failure("header size must be a whole number", mmb_val_strict)
            end
        else
            set mmb_val_header to decimal.from_number(8)
        end
        if mmb_val_header < _mmb_zero then
            give back _mmb_validate_failure("header size must not be negative", mmb_val_strict)
        end
        if mmb_val_header > _mmb_u64_max then
            give back _mmb_validate_failure("header size does not fit in 64 unsigned bits", mmb_val_strict)
        end
        if mmb_val_header < decimal.from_number(8) then
            give back _mmb_validate_failure("header size must be at least 8 bytes", mmb_val_strict)
        end
        set mmb_val_offset to _mmb_zero
        if mmb_val_offset_arg is not nothing then
            set mmb_val_offset_ok to yes
            try
                set mmb_val_offset to _mmb_whole_decimal(mmb_val_offset_arg, "offset")
            catch mmb_val_offset_problem
                set mmb_val_offset_ok to no
            end
            if mmb_val_offset_ok is no then
                give back _mmb_validate_failure("offset must be a whole number", mmb_val_strict)
            end
        end
        if mmb_val_offset < _mmb_zero then
            give back _mmb_validate_failure("offset must not be negative", mmb_val_strict)
        end
        if mmb_val_offset > _mmb_u64_max then
            give back _mmb_validate_failure("offset does not fit in 64 unsigned bits", mmb_val_strict)
        end
        if mmb_val_size is _mmb_zero then
            if mmb_val_parent_arg is nothing then
                give back _mmb_validate_failure("size-zero box requires a parent end to resolve its extent", mmb_val_strict)
            end
        else if mmb_val_size < mmb_val_header then
            give back _mmb_validate_failure("box size " + to_text(mmb_val_size) + " is smaller than its " + to_text(mmb_val_header) + "-byte header", mmb_val_strict)
        end
        set mmb_val_end to mmb_val_offset + mmb_val_size
        if mmb_val_end > _mmb_u64_max then
            give back _mmb_validate_failure("64-bit box size overflows: offset plus size exceeds the unsigned 64-bit range", mmb_val_strict)
        end
        if mmb_val_parent_arg is not nothing then
            set mmb_val_parent to nothing
            set mmb_val_parent_ok to yes
            try
                set mmb_val_parent to _mmb_whole_decimal(mmb_val_parent_arg, "parent end")
            catch mmb_val_parent_problem
                set mmb_val_parent_ok to no
            end
            if mmb_val_parent_ok is no then
                give back _mmb_validate_failure("parent end must be a whole number", mmb_val_strict)
            end
            if mmb_val_parent < _mmb_zero then
                give back _mmb_validate_failure("parent end must not be negative", mmb_val_strict)
            end
            if mmb_val_parent > _mmb_u64_max then
                give back _mmb_validate_failure("parent end does not fit in 64 unsigned bits", mmb_val_strict)
            end
            if mmb_val_parent < mmb_val_offset then
                give back _mmb_validate_failure("parent end is before the box offset", mmb_val_strict)
            end
            if mmb_val_size is _mmb_zero then
                set mmb_val_end to mmb_val_parent
                if mmb_val_parent - mmb_val_offset < mmb_val_header then
                    give back _mmb_validate_failure("size-zero box does not have room for its " + to_text(mmb_val_header) + "-byte header before the parent boundary", mmb_val_strict)
                end
            else if mmb_val_end > mmb_val_parent then
                give back _mmb_validate_failure("box exceeds its parent boundary", mmb_val_strict)
            end
        end
        give back yes
    end

    to try_validate_box_size(value, header_size, parent_end, offset)
        set mmb_tv_ok to validate_box_size(value, header_size, parent_end, offset, no)
        if mmb_tv_ok is yes then
            give back {ok: yes, valid: yes, error_code: "", error: "", reason: ""}
        end
        give back {ok: no, valid: no, error_code: "invalid_size", code: "invalid_size", error: "invalid box size", reason: "invalid box size", message: "invalid box size"}
    end

    export parse_box_header, try_parse_box_header, read_full_box
    export iter_boxes, iter_boxes_page, create_iter_context, iter_context, release_iter_context, release_context, release_iter_lease, release_source_handle, box_type, validate_box_size, try_validate_box_size
    export payload_view, payload_slice, payload_page, slice_payload, create_owner_capability, owner_capability
    export revoke_owner_capability, release_owner_capability, revoke_capability
end
