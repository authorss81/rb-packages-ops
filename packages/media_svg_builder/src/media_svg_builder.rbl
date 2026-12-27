// media_svg_builder — pure Redblue W3C SVG scene and shape serializer.
//
// A canvas is a record with width, height, shapes, viewBox, attributes and
// title. Shape helpers return a new canvas, so a caller can branch a scene
// without mutating the original. to_svg renders the scene as standalone SVG
// markup with deterministic attribute order and XML-escaped values.
//
// Security boundary: this module produces standalone SVG markup. Attribute
// names are restricted to a safe SVG presentation/accessibility allowlist,
// event handlers, styles and URL-bearing attributes are rejected, and values
// are validated and XML-escaped. Inputs are still bounded (shape counts,
// attribute counts, text lengths, and output size) to prevent resource
// exhaustion.
module media_svg_builder
    constant SVG_NAMESPACE to "http://www.w3.org/2000/svg"
    constant SVG_MAX_SHAPES to 4096
    constant SVG_MAX_ATTRS to 128
    constant SVG_MAX_ATTR_NAME to 64
    constant SVG_MAX_ATTR_VALUE to 4096
    constant SVG_MAX_TITLE to 8192
    constant SVG_MAX_VIEWBOX to 256
    constant SVG_MAX_OUTPUT to 2000000
    // Aggregate retained scene budget (shapes, shape options, canvas
    // attributes, and title) enforced both when shapes are appended and
    // before rendering. Together with per-value/per-attr limits this bounds
    // retained memory well below the per-record theoretical maximum.
    constant SVG_MAX_SCENE_BYTES to 4000000
    constant SVG_MAX_NUMBER_MAGNITUDE to 1000000000000000000
    constant SVG_MAX_PATH_BYTES to 1024
    constant SVG_MAX_PATH_COMMANDS to 128
    constant SVG_MAX_PATH_NUMBERS to 256
    constant SVG_MAX_PATH_COORDINATE to 1000000000
    constant SVG_MAX_TRANSFORM_BYTES to 512
    constant SVG_MAX_TRANSFORM_FUNCTIONS to 16
    constant SVG_MAX_SEMANTIC_NUMBER to 1000000
    constant SVG_MAX_DASH_ENTRIES to 64
    constant SVG_MAX_POINTS_NUMBERS to 256
    constant SVG_MAX_FILTER_REFERENCES to 8
    constant SVG_MAX_HAZARD_ATTR_BYTES to 1024
    constant SVG_MAX_CURSOR_BYTES to 128
    constant SVG_CURSOR_KEYWORDS to [
        "auto", "default", "none", "context-menu", "help", "pointer",
        "progress", "wait", "cell", "crosshair", "text", "vertical-text",
        "alias", "copy", "move", "no-drop", "not-allowed", "grab",
        "grabbing", "e-resize", "n-resize", "ne-resize", "nw-resize",
        "s-resize", "se-resize", "sw-resize", "w-resize", "ew-resize",
        "ns-resize", "nesw-resize", "nwse-resize", "col-resize",
        "row-resize", "all-scroll", "zoom-in", "zoom-out"
    ]
    constant SVG_SAFE_ATTRIBUTES to [
        "id", "class", "lang", "tabindex", "focusable", "role", "hidden",
        "fill", "fill-opacity", "fill-rule", "stroke", "stroke-width",
        "stroke-opacity", "stroke-linecap", "stroke-linejoin",
        "stroke-miterlimit", "stroke-dasharray", "stroke-dashoffset",
        "opacity", "color", "display", "visibility", "overflow", "transform",
        "transform-origin", "vector-effect", "clip-rule", "clip-path", "mask",
        "filter", "marker", "marker-start", "marker-mid", "marker-end",
        "paint-order", "shape-rendering", "text-rendering", "image-rendering",
        "color-interpolation", "color-interpolation-filters", "color-rendering",
        "pointer-events", "cursor", "isolation", "mix-blend-mode",
        "font-family", "font-size", "font-weight", "font-style", "font-variant",
        "text-anchor", "dominant-baseline", "alignment-baseline",
        "baseline-shift", "letter-spacing", "word-spacing", "text-decoration",
        "writing-mode", "direction", "unicode-bidi", "dx", "dy", "rotate",
        "textLength", "lengthAdjust", "startOffset", "method", "spacing",
        "side", "stop-color", "stop-opacity", "offset", "flood-color",
        "flood-opacity", "lighting-color", "rx", "ry", "x", "y", "width",
        "height", "cx", "cy", "r", "x1", "y1", "x2", "y2", "points", "d",
        "pathLength", "viewBox", "preserveAspectRatio", "version",
        "baseProfile"
    ]
    constant SVG_DANGEROUS_URL_PARTS to ["javascript:", "vbscript:", "livescript:", "mocha:", "expression(", "@import", "image(", "image-set(", "src(", "cross-fade(", "element(", "paint("]
    constant SVG_DATA_SCHEME_BYTES to [100, 97, 116, 97, 58]
    constant SVG_ESCAPE_BYTE_LENGTHS to [1, 1, 1, 1, 1, 1, 1, 1, 1, 4, 5, 1, 1, 5, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 6, 1, 1, 1, 5, 6, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 4, 1, 4, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
    constant SVG_HEX_NIBBLE_VALUES to [255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 10, 11, 12, 13, 14, 15, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255]
    // Process-local secret and lazy closure table for cache authentication.
    // All cryptographic/cache-forging helpers live lexically inside the
    // runtime factory below and are reachable only through this module-private
    // table, never through the import namespace. Caller cache records are
    // metadata only; hits are compared against the bounded private metadata
    // store, and store misses are reauthenticated by recomputing the keyed
    // HMAC token from fully revalidated fields and shape fingerprints.
    constant SVG_MAX_CACHE_MAC_KEY_BYTES to 4096
    constant SVG_MAX_CACHE_MAC_MESSAGE_BYTES to 65536
    constant SVG_MAX_CACHE_ENTRIES to 32
    // Strict aggregate cap for the private cache metadata table. Entries hold
    // only fixed-size digests and counters, never caller scene references.
    constant SVG_MAX_CACHE_ENTRY_BYTES to 1024
    constant SVG_MAX_CACHE_METADATA_BYTES to 32768
    // Module-private, fail-closed cache key derived from validated OS CSPRNG
    // UUIDv4 samples. Constants are not exposed through the import namespace,
    // and the runtime helpers below are never reachable from imported modules.
    constant _MVS_CACHE_KEY_FACTORY to to ()
        set mvs_kf_key to nothing
        set mvs_kf_attempt to 0
        while mvs_kf_attempt < 4 and mvs_kf_key is nothing
            set mvs_kf_samples to []
            set mvs_kf_failed to no
            set mvs_kf_sample_index to 0
            while mvs_kf_sample_index < 4 and mvs_kf_failed is no
                set mvs_kf_sample to nothing
                try
                    set mvs_kf_sample to uuid.generate()
                catch mvs_kf_uuid_problem
                    set mvs_kf_sample to nothing
                end
                if not is_text(mvs_kf_sample) then
                    set mvs_kf_failed to yes
                else if length(mvs_kf_sample) is not 36 then
                    set mvs_kf_failed to yes
                else
                    set mvs_kf_bytes to nothing
                    try
                        set mvs_kf_bytes to bytes.from_text(mvs_kf_sample)
                    catch mvs_kf_bytes_problem
                        set mvs_kf_bytes to nothing
                    end
                    if not is_list(mvs_kf_bytes) then
                        set mvs_kf_failed to yes
                    else if length(mvs_kf_bytes) is not 36 then
                        set mvs_kf_failed to yes
                    else
                        set mvs_kf_valid to yes
                        set mvs_kf_index to 0
                        while mvs_kf_index < 36
                            set mvs_kf_code to mvs_kf_bytes[mvs_kf_index]
                            if mvs_kf_index is 8 or mvs_kf_index is 13 or mvs_kf_index is 18 or mvs_kf_index is 23 then
                                if mvs_kf_code is not 45 then
                                    set mvs_kf_valid to no
                                end
                            else
                                set mvs_kf_hex to no
                                if (mvs_kf_code >= 48 and mvs_kf_code <= 57) or (mvs_kf_code >= 65 and mvs_kf_code <= 70) or (mvs_kf_code >= 97 and mvs_kf_code <= 102) then
                                    set mvs_kf_hex to yes
                                end
                                if mvs_kf_hex is no then
                                    set mvs_kf_valid to no
                                end
                                if mvs_kf_index is 14 and mvs_kf_code is not 52 then
                                    set mvs_kf_valid to no
                                end
                                if mvs_kf_index is 19 then
                                    if mvs_kf_code is not 56 and mvs_kf_code is not 57 and mvs_kf_code is not 65 and mvs_kf_code is not 66 and mvs_kf_code is not 97 and mvs_kf_code is not 98 then
                                        set mvs_kf_valid to no
                                    end
                                end
                            end
                            set mvs_kf_index to mvs_kf_index + 1
                        end
                        if mvs_kf_valid is yes then
                            set mvs_kf_lower to lowercase(mvs_kf_sample)
                            for each mvs_kf_seen in mvs_kf_samples
                                if mvs_kf_seen is mvs_kf_lower then
                                    set mvs_kf_valid to no
                                end
                            end
                            if mvs_kf_valid is yes then
                                append("mvs_kf_samples", mvs_kf_lower)
                            else
                                set mvs_kf_failed to yes
                            end
                        else
                            set mvs_kf_failed to yes
                        end
                    end
                end
                set mvs_kf_sample_index to mvs_kf_sample_index + 1
            end
            if mvs_kf_failed is no and length(mvs_kf_samples) is 4 then
                set mvs_kf_material to "media_svg_builder:cache-key:v4|" + to_text(length(mvs_kf_samples))
                for each mvs_kf_seen_sample in mvs_kf_samples
                    set mvs_kf_material to mvs_kf_material + "|" + mvs_kf_seen_sample
                end
                set mvs_kf_candidate to nothing
                try
                    set mvs_kf_candidate to hash_sha256(mvs_kf_material)
                catch mvs_kf_hash_problem
                    set mvs_kf_candidate to nothing
                end
                if is_text(mvs_kf_candidate) then
                    set mvs_kf_candidate_lower to lowercase(mvs_kf_candidate)
                    if length(mvs_kf_candidate_lower) is 64 then
                        set mvs_kf_hex_ok to yes
                        set mvs_kf_check_bytes to nothing
                        try
                            set mvs_kf_check_bytes to bytes.from_text(mvs_kf_candidate_lower)
                        catch mvs_kf_check_problem
                            set mvs_kf_check_bytes to nothing
                        end
                        if not is_list(mvs_kf_check_bytes) then
                            set mvs_kf_hex_ok to no
                        else if length(mvs_kf_check_bytes) is not 64 then
                            set mvs_kf_hex_ok to no
                        else
                            for each mvs_kf_check_byte in mvs_kf_check_bytes
                                if not ((mvs_kf_check_byte >= 48 and mvs_kf_check_byte <= 57) or (mvs_kf_check_byte >= 97 and mvs_kf_check_byte <= 102)) then
                                    set mvs_kf_hex_ok to no
                                end
                            end
                        end
                        if mvs_kf_hex_ok is yes then
                            set mvs_kf_key to mvs_kf_candidate_lower
                        end
                    end
                end
            end
            set mvs_kf_attempt to mvs_kf_attempt + 1
        end
        if mvs_kf_key is nothing then
            assert(no, "media_svg_builder: cache authentication key is unavailable")
        end
        give back mvs_kf_key
    end
    constant _MVS_CACHE_KEY to _MVS_CACHE_KEY_FACTORY()
    constant _MVS_CACHE_RUNTIME_FACTORY to to ()
        // Process-private bounded authenticated cache store. Nonces are
        // minted here with a monotonic counter; caller records only carry
        // public metadata and every hit is compared against this bounded store.
        // Parallel lists keep registration cheap; the oldest entry is evicted
        // at capacity, while evicted genuine records still verify via recomputed
        // HMAC below, so bounded retention never changes public behavior.
        set mvs_rt_cache_tokens to []
        set mvs_rt_cache_token_chunks to []
        set mvs_rt_cache_entries to []
        set mvs_rt_cache_sizes to []
        set mvs_rt_cache_bytes to 0
        set mvs_rt_counter to 0
        to _mvs_cache_secret()
            give back _MVS_CACHE_KEY
        end
        to _mvs_value_fingerprint(value)
            if value is nothing then
                give back "n"
            end
            if type_of(value) is "yes/no" then
                if value is yes then
                    give back "y"
                end
                give back "b"
            end
            if is_number(value) then
                if not _is_finite(value) then
                    give back nothing
                end
                set mvs_vf_number to to_text(value)
                give back "d:" + to_text(_byte_length(mvs_vf_number)) + ":" + mvs_vf_number
            end
            if is_text(value) then
                if length(value) > SVG_MAX_OUTPUT then
                    give back nothing
                end
                set mvs_vf_bytes to bytes.from_text(value)
                if length(mvs_vf_bytes) > SVG_MAX_OUTPUT then
                    give back nothing
                end
                set mvs_vf_digest to nothing
                try
                    set mvs_vf_digest to hash_sha256(value)
                catch mvs_vf_problem
                    give back nothing
                end
                if not _is_text_with_length(mvs_vf_digest, 64) then
                    give back nothing
                end
                give back "s:" + to_text(length(mvs_vf_bytes)) + ":" + lowercase(mvs_vf_digest)
            end
            give back nothing
        end
        to _mvs_attrs_fingerprint(attrs)
            // Canonical, type-tagged, length-prefixed single-pass digest. A
            // dense options record therefore costs one SHA-256 instead of two
            // hashes per attribute on every appended shape.
            if not is_record(attrs) then
                give back nothing
            end
            set mvs_af_keys to keys(attrs)
            if length(mvs_af_keys) > SVG_MAX_ATTRS then
                give back nothing
            end
            for each mvs_af_sort_key in mvs_af_keys
                if not is_text(mvs_af_sort_key) then
                    give back nothing
                end
            end
            set mvs_af_keys to sort(mvs_af_keys)
            set mvs_af_parts to ["attrs:v4|count=" + to_text(length(mvs_af_keys))]
            for each mvs_af_key in mvs_af_keys
                if not is_text(mvs_af_key) then
                    give back nothing
                end
                if length(mvs_af_key) is 0 or length(mvs_af_key) > SVG_MAX_ATTR_NAME then
                    give back nothing
                end
                set mvs_af_key_bytes to bytes.from_text(mvs_af_key)
                if length(mvs_af_key_bytes) is 0 or length(mvs_af_key_bytes) > SVG_MAX_ATTR_NAME then
                    give back nothing
                end
                set mvs_af_key_fp to _mvs_canonical_value(mvs_af_key)
                if mvs_af_key_fp is nothing then
                    give back nothing
                end
                set mvs_af_value to collections.field(attrs, mvs_af_key)
                if is_text(mvs_af_value) then
                    if length(mvs_af_value) > SVG_MAX_ATTR_VALUE then
                        give back nothing
                    end
                    if _byte_length(mvs_af_value) > SVG_MAX_ATTR_VALUE then
                        give back nothing
                    end
                end
                set mvs_af_value_fp to _mvs_canonical_value(mvs_af_value)
                if mvs_af_value_fp is nothing then
                    give back nothing
                end
                append("mvs_af_parts", _mvs_length_prefixed(mvs_af_key_fp) + "=" + _mvs_length_prefixed(mvs_af_value_fp))
            end
            set mvs_af_out to nothing
            try
                set mvs_af_out to hash_sha256(join(mvs_af_parts, "|"))
            catch mvs_af_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_af_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_af_out)
        end
        to _mvs_canonical_value(value)
            if value is nothing then
                give back "n"
            end
            if type_of(value) is "yes/no" then
                if value is yes then
                    give back "y"
                end
                give back "b"
            end
            if is_number(value) then
                if not _is_finite(value) then
                    give back nothing
                end
                set mvs_cv_number to to_text(value)
                give back "d" + to_text(_byte_length(mvs_cv_number)) + ":" + mvs_cv_number
            end
            if is_text(value) then
                if length(value) > SVG_MAX_OUTPUT then
                    give back nothing
                end
                set mvs_cv_bytes to bytes.from_text(value)
                if length(mvs_cv_bytes) > SVG_MAX_OUTPUT then
                    give back nothing
                end
                give back "t" + to_text(length(mvs_cv_bytes)) + ":" + value
            end
            give back nothing
        end
        to _mvs_length_prefixed(text)
            set mvs_lp_bytes to bytes.from_text(text)
            give back to_text(length(mvs_lp_bytes)) + ":" + text
        end
        set mvs_rt_key_text to _MVS_CACHE_KEY
        if not is_text(mvs_rt_key_text) then
            assert(no, "media_svg_builder: cache authentication key is invalid")
        end
        if length(mvs_rt_key_text) is not 64 then
            assert(no, "media_svg_builder: cache authentication key is invalid")
        end
        set mvs_rt_key_bytes to bytes.from_text(mvs_rt_key_text)
        if length(mvs_rt_key_bytes) is not 64 then
            assert(no, "media_svg_builder: cache authentication key is invalid")
        end
        to _mvs_xor8(left, right)
            if left < 0 or left > 255 or right < 0 or right > 255 then
                _fail("cache MAC byte is invalid")
            end
            set mvs_x8_result to 0
            set mvs_x8_bit to 1
            while mvs_x8_bit <= 128
                set mvs_x8_left to math.floor(left / mvs_x8_bit) % 2
                set mvs_x8_right to math.floor(right / mvs_x8_bit) % 2
                if mvs_x8_left is not mvs_x8_right then
                    set mvs_x8_result to mvs_x8_result + mvs_x8_bit
                end
                set mvs_x8_bit to mvs_x8_bit * 2
            end
            give back mvs_x8_result
        end
        // Derive the two HMAC-SHA256 pads once at runtime construction instead
        // of XORing the key on every cache token computation. The pads remain
        // private closure state inside this module-private runtime table.
        set mvs_rt_hmac_ipad to []
        set mvs_rt_hmac_opad to []
        set mvs_rt_hmac_index to 0
        while mvs_rt_hmac_index < 64
            set mvs_rt_hmac_byte to mvs_rt_key_bytes[mvs_rt_hmac_index]
            append("mvs_rt_hmac_ipad", _mvs_xor8(mvs_rt_hmac_byte, 54))
            append("mvs_rt_hmac_opad", _mvs_xor8(mvs_rt_hmac_byte, 92))
            set mvs_rt_hmac_index to mvs_rt_hmac_index + 1
        end
        to _mvs_hmac_sha256_hex(message_text)
            if not is_text(message_text) then
                _fail("cache MAC input is invalid")
            end
            if length(message_text) > SVG_MAX_CACHE_MAC_MESSAGE_BYTES then
                _fail("cache MAC input exceeds the supported maximum size")
            end
            set mvs_hm_message to bytes.from_text(message_text)
            if length(mvs_hm_message) > SVG_MAX_CACHE_MAC_MESSAGE_BYTES then
                _fail("cache MAC input exceeds the supported maximum size")
            end
            set mvs_hm_inner_material to chain(mvs_rt_hmac_ipad, mvs_hm_message)
            set mvs_hm_inner_hex to nothing
            try
                set mvs_hm_inner_hex to hash_sha256(mvs_hm_inner_material)
            catch mvs_hm_inner_hash_problem
                _fail("cache MAC derivation failed")
            end
            if not _is_text_with_length(mvs_hm_inner_hex, 64) then
                _fail("cache MAC derivation failed")
            end
            set mvs_hm_inner_digest to nothing
            try
                set mvs_hm_inner_digest to hex.decode(lowercase(mvs_hm_inner_hex))
            catch mvs_hm_inner_decode_problem
                _fail("cache MAC derivation failed")
            end
            if not _is_list_with_length(mvs_hm_inner_digest, 32) then
                _fail("cache MAC derivation failed")
            end
            set mvs_hm_outer_material to chain(mvs_rt_hmac_opad, mvs_hm_inner_digest)
            set mvs_hm_outer_hex to nothing
            try
                set mvs_hm_outer_hex to hash_sha256(mvs_hm_outer_material)
            catch mvs_hm_outer_hash_problem
                _fail("cache MAC derivation failed")
            end
            if not _is_text_with_length(mvs_hm_outer_hex, 64) then
                _fail("cache MAC derivation failed")
            end
            give back lowercase(mvs_hm_outer_hex)
        end
        to _mvs_constant_time_equal_score(expected_text, candidate_text, expected_bytes)
            if not is_text(expected_text) or not is_text(candidate_text) then
                give back 0
            end
            if expected_bytes < 0 or expected_bytes > SVG_MAX_CACHE_MAC_MESSAGE_BYTES then
                give back 0
            end
            if length(expected_text) > SVG_MAX_CACHE_MAC_MESSAGE_BYTES or length(candidate_text) > SVG_MAX_CACHE_MAC_MESSAGE_BYTES then
                give back 0
            end
            set mvs_cts_left to bytes.from_text(expected_text)
            set mvs_cts_right to bytes.from_text(candidate_text)
            if not is_list(mvs_cts_left) or not is_list(mvs_cts_right) then
                give back 0
            end
            if length(mvs_cts_left) is not expected_bytes or length(mvs_cts_right) is not expected_bytes then
                give back 0
            end
            // Fixed-length scan with branchless byte accumulation: every
            // position is visited regardless of where (or whether) a mismatch
            // occurs. math.abs of the byte delta keeps the accumulator
            // non-negative without a conditional branch or bigint squaring.
            set mvs_cts_accumulator to 0
            set mvs_cts_index to 0
            while mvs_cts_index < expected_bytes
                set mvs_cts_accumulator to mvs_cts_accumulator + math.abs(mvs_cts_left[mvs_cts_index] - mvs_cts_right[mvs_cts_index])
                set mvs_cts_index to mvs_cts_index + 1
            end
            // Convert the accumulated mismatch count to 0/1 without a
            // secret-dependent branch: 1 only when accumulator is zero.
            give back math.floor(1 / (1 + mvs_cts_accumulator))
        end
        to _mvs_constant_time_equal_fixed(expected_text, candidate_text, expected_bytes)
            set mvs_ct_score to _mvs_constant_time_equal_score(expected_text, candidate_text, expected_bytes)
            if mvs_ct_score is 1 then
                give back yes
            end
            give back no
        end
        to _mvs_empty_shapes_fingerprint()
            set mvs_esf_out to nothing
            try
                set mvs_esf_out to hash_sha256("media_svg_builder:shapes:v3:empty")
            catch mvs_esf_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_esf_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_esf_out)
        end
        to _mvs_empty_shapes_text_fingerprint()
            set mvs_estf_out to nothing
            try
                set mvs_estf_out to hash_sha256("media_svg_builder:shapes-text:v4:empty")
            catch mvs_estf_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_estf_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_estf_out)
        end
        to _mvs_shapes_extend_fingerprint(previous_fp, shape_fp)
            if not _is_text_with_length(previous_fp, 64) then
                give back nothing
            end
            if not _is_text_with_length(shape_fp, 64) then
                give back nothing
            end
            set mvs_sef_out to nothing
            try
                set mvs_sef_out to hash_sha256("media_svg_builder:shapes:v3:node|" + previous_fp + "|" + shape_fp)
            catch mvs_sef_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_sef_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_sef_out)
        end
        to _mvs_shapes_text_extend_fingerprint(previous_fp, shape_fp)
            if not _is_text_with_length(previous_fp, 64) then
                give back nothing
            end
            if not _is_text_with_length(shape_fp, 64) then
                give back nothing
            end
            set mvs_ste_out to nothing
            try
                set mvs_ste_out to hash_sha256("media_svg_builder:shapes-text:v4:node|" + previous_fp + "|" + shape_fp)
            catch mvs_ste_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_ste_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_ste_out)
        end
        to _mvs_shape_fingerprint_validated(shape)
            set mvs_sfp_kind to _field(shape, "kind", nothing)
            set mvs_sfp_kind_code to _mvs_canonical_value(mvs_sfp_kind)
            if mvs_sfp_kind_code is nothing then
                give back nothing
            end
            set mvs_sfp_digest to "shape:v3|kind=" + _mvs_length_prefixed(mvs_sfp_kind_code)
            set mvs_sfp_fields to _shape_allowed_fields(mvs_sfp_kind)
            for each mvs_sfp_key in mvs_sfp_fields
                if mvs_sfp_key is not "kind" and _has_field(shape, mvs_sfp_key) then
                    set mvs_sfp_key_code to _mvs_canonical_value(mvs_sfp_key)
                    if mvs_sfp_key_code is nothing then
                        give back nothing
                    end
                    set mvs_sfp_value to collections.field(shape, mvs_sfp_key)
                    set mvs_sfp_value_code to nothing
                    if mvs_sfp_key is "options" then
                        if mvs_sfp_value is nothing then
                            set mvs_sfp_value_code to "n"
                        else
                            set mvs_sfp_opt_fp to _mvs_attrs_fingerprint(mvs_sfp_value)
                            if mvs_sfp_opt_fp is nothing then
                                give back nothing
                            end
                            set mvs_sfp_value_code to "o:" + mvs_sfp_opt_fp
                        end
                    else
                        set mvs_sfp_value_code to _mvs_canonical_value(mvs_sfp_value)
                        if mvs_sfp_value_code is nothing then
                            give back nothing
                        end
                    end
                    set mvs_sfp_digest to mvs_sfp_digest + "|" + _mvs_length_prefixed(mvs_sfp_key_code) + "=" + _mvs_length_prefixed(mvs_sfp_value_code)
                end
            end
            set mvs_sfp_out to nothing
            try
                set mvs_sfp_out to hash_sha256(mvs_sfp_digest)
            catch mvs_sfp_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_sfp_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_sfp_out)
        end
        to _mvs_shape_fingerprint(shape)
            _validate_shape_storage_safe(shape)
            give back _mvs_shape_fingerprint_validated(shape)
        end
        to _mvs_shapes_fingerprint_pair(shapes)
            if not _is_list_with_max_length(shapes, SVG_MAX_SHAPES) then
                give back nothing
            end
            set mvs_sfp_pair_fp to _mvs_empty_shapes_fingerprint()
            set mvs_sfp_pair_text to _mvs_empty_shapes_text_fingerprint()
            if mvs_sfp_pair_fp is nothing or mvs_sfp_pair_text is nothing then
                give back nothing
            end
            for each mvs_sfp_pair_shape in shapes
                set mvs_sfp_pair_shape_fp to _mvs_shape_fingerprint(mvs_sfp_pair_shape)
                if mvs_sfp_pair_shape_fp is nothing then
                    give back nothing
                end
                set mvs_sfp_pair_fp to _mvs_shapes_extend_fingerprint(mvs_sfp_pair_fp, mvs_sfp_pair_shape_fp)
                set mvs_sfp_pair_text to _mvs_shapes_text_extend_fingerprint(mvs_sfp_pair_text, mvs_sfp_pair_shape_fp)
                if mvs_sfp_pair_fp is nothing or mvs_sfp_pair_text is nothing then
                    give back nothing
                end
            end
            give back {shapes_fp: mvs_sfp_pair_fp, shapes_text_fp: mvs_sfp_pair_text}
        end
        to _mvs_shapes_fingerprint(shapes)
            set mvs_sf_pair to _mvs_shapes_fingerprint_pair(shapes)
            if mvs_sf_pair is nothing then
                give back nothing
            end
            give back mvs_sf_pair.shapes_fp
        end
        to _mvs_cache_token(nonce, attrs_fp, shapes_fp, scene_bytes, shape_count, title_fp, view_box_fp, width_fp, height_fp, shapes_text_fp)
            if not is_number(nonce) then
                _fail("cache nonce is invalid")
            end
            if not _is_finite(nonce) then
                _fail("cache nonce is invalid")
            end
            if nonce < 1 then
                _fail("cache nonce is invalid")
            end
            if math.floor(nonce) is not nonce then
                _fail("cache nonce is invalid")
            end
            if not _is_text_with_length(attrs_fp, 64) then
                _fail("cache fingerprint is invalid")
            end
            if not _is_text_with_length(shapes_fp, 64) then
                _fail("cache fingerprint is invalid")
            end
            if not _is_text_with_length(shapes_text_fp, 64) then
                _fail("cache fingerprint is invalid")
            end
            set mvs_ct_material to "media_svg_builder:cache-token:v7|" + to_text(nonce) + "|" + attrs_fp + "|" + shapes_fp
            set mvs_ct_material to mvs_ct_material + "|" + to_text(scene_bytes) + "|" + to_text(shape_count)
            set mvs_ct_material to mvs_ct_material + "|" + title_fp + "|" + view_box_fp + "|" + width_fp + "|" + height_fp + "|" + shapes_text_fp
            give back _mvs_hmac_sha256_hex(mvs_ct_material)
        end
        to _mvs_cache_fields_exact(cache)
            if not is_record(cache) then
                give back no
            end
            set mvs_cfe_keys to keys(cache)
            if length(mvs_cfe_keys) is not 6 then
                give back no
            end
            for each mvs_cfe_key in ["attributes", "nonce", "scene_bytes", "token", "shapes_fp", "shapes_text_fp"]
                if not _has_field(cache, mvs_cfe_key) then
                    give back no
                end
            end
            give back yes
        end
        to _mvs_empty_shapes_json_digest()
            set mvs_esjd_out to nothing
            try
                set mvs_esjd_out to hash_sha256("media_svg_builder:shapes-json:v2:empty")
            catch mvs_esjd_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_esjd_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_esjd_out)
        end
        to _mvs_shape_json_digest_step(previous_digest, shape, validate_shape)
            if not _is_text_with_length(previous_digest, 64) then
                give back nothing
            end
            if validate_shape then
                set mvs_sjds_bytes to 0
                try
                    set mvs_sjds_bytes to _estimate_shape_bytes(shape)
                catch mvs_sjds_shape_problem
                    give back nothing
                end
                if mvs_sjds_bytes > SVG_MAX_SCENE_BYTES then
                    give back nothing
                end
            else if not is_record(shape) then
                give back nothing
            end
            set mvs_sjds_json to nothing
            try
                set mvs_sjds_json to json.stringify(shape)
            catch mvs_sjds_problem
                give back nothing
            end
            if not is_text(mvs_sjds_json) then
                give back nothing
            end
            if length(mvs_sjds_json) > SVG_MAX_SCENE_BYTES * 8 then
                give back nothing
            end
            set mvs_sjds_out to nothing
            try
                set mvs_sjds_out to hash_sha256("media_svg_builder:shapes-json:v2:step|" + previous_digest + "|" + to_text(length(mvs_sjds_json)) + "|" + mvs_sjds_json)
            catch mvs_sjds_hash_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_sjds_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_sjds_out)
        end
        to _mvs_shapes_json_digest(shapes)
            // Canonical whole-list JSON digest recomputed from immutable
            // bounded chunk snapshots. Each chunk is serialized and hashed in
            // one native call, bounding both interpreter steps and temporary
            // string size while still binding every shape value and key order.
            if not is_list(shapes) then
                give back nothing
            end
            set mvs_sjd_count to length(shapes)
            if mvs_sjd_count > SVG_MAX_SHAPES then
                give back nothing
            end
            if mvs_sjd_count is 0 then
                give back _mvs_empty_shapes_json_digest()
            end
            set mvs_sjd_total_json to 0
            set mvs_sjd_chunk_hashes to []
            set mvs_sjd_index to 0
            set mvs_sjd_chunk_size to 16
            while mvs_sjd_index < mvs_sjd_count
                set mvs_sjd_end to mvs_sjd_index + mvs_sjd_chunk_size
                if mvs_sjd_end > mvs_sjd_count then
                    set mvs_sjd_end to mvs_sjd_count
                end
                set mvs_sjd_chunk to skip(shapes, mvs_sjd_index)
                set mvs_sjd_chunk_len to mvs_sjd_end - mvs_sjd_index
                if length(mvs_sjd_chunk) > mvs_sjd_chunk_len then
                    set mvs_sjd_chunk to take(mvs_sjd_chunk, mvs_sjd_chunk_len)
                end
                set mvs_sjd_json to nothing
                try
                    set mvs_sjd_json to json.stringify(mvs_sjd_chunk)
                catch mvs_sjd_chunk_problem
                    give back nothing
                end
                if not is_text(mvs_sjd_json) then
                    give back nothing
                end
                if length(mvs_sjd_json) > SVG_MAX_SCENE_BYTES * 4 then
                    give back nothing
                end
                set mvs_sjd_total_json to mvs_sjd_total_json + length(mvs_sjd_json)
                if mvs_sjd_total_json > SVG_MAX_SCENE_BYTES * 8 then
                    give back nothing
                end
                set mvs_sjd_chunk_hash to hash_sha256("media_svg_builder:shapes-json:v3:chunk|" + to_text(mvs_sjd_chunk_len) + "|" + mvs_sjd_json)
                if not _is_text_with_length(mvs_sjd_chunk_hash, 64) then
                    give back nothing
                end
                append("mvs_sjd_chunk_hashes", lowercase(mvs_sjd_chunk_hash))
                set mvs_sjd_index to mvs_sjd_end
                if mvs_sjd_chunk_size < 4096 then
                    set mvs_sjd_chunk_size to mvs_sjd_chunk_size * 2
                end
            end
            set mvs_sjd_material to "media_svg_builder:shapes-json:v3:list|" + to_text(mvs_sjd_count) + "|" + join(mvs_sjd_chunk_hashes, "|")
            set mvs_sjd_out to nothing
            try
                set mvs_sjd_out to hash_sha256(mvs_sjd_material)
            catch mvs_sjd_hash_problem
                give back nothing
            end
            if not _is_text_with_length(mvs_sjd_out, 64) then
                give back nothing
            end
            give back lowercase(mvs_sjd_out)
        end
        to _mvs_token_chunks(token)
            // Group the 64 hex MAC bytes into five exact 52-bit-or-smaller
            // integer chunks (13 hex digits, then 12). Every grouping fits
            // exactly in IEEE-754 integer range, enabling fixed-work chunk
            // accumulation without string equality shortcuts.
            if not _is_text_with_length(token, 64) then
                give back nothing
            end
            set mvs_tc_bytes to bytes.from_text(token)
            if not _is_list_with_length(mvs_tc_bytes, 64) then
                give back nothing
            end
            set mvs_tc_out to []
            set mvs_tc_index to 0
            set mvs_tc_chunk_index to 0
            while mvs_tc_chunk_index < 5
                set mvs_tc_width to 13
                if mvs_tc_chunk_index is 4 then
                    set mvs_tc_width to 12
                end
                set mvs_tc_value to 0
                set mvs_tc_step to 0
                while mvs_tc_step < mvs_tc_width
                    set mvs_tc_nibble to SVG_HEX_NIBBLE_VALUES[mvs_tc_bytes[mvs_tc_index]]
                    if mvs_tc_nibble > 15 then
                        give back nothing
                    end
                    set mvs_tc_value to mvs_tc_value * 16 + mvs_tc_nibble
                    set mvs_tc_index to mvs_tc_index + 1
                    set mvs_tc_step to mvs_tc_step + 1
                end
                append("mvs_tc_out", mvs_tc_value)
                set mvs_tc_chunk_index to mvs_tc_chunk_index + 1
            end
            give back mvs_tc_out
        end
        to _mvs_token_chunk_score(left_chunks, right_chunks)
            if not _is_list_with_length(left_chunks, 5) or not _is_list_with_length(right_chunks, 5) then
                give back 0
            end
            set mvs_tcs_diff to math.abs(left_chunks[0] - right_chunks[0])
            set mvs_tcs_diff to mvs_tcs_diff + math.abs(left_chunks[1] - right_chunks[1])
            set mvs_tcs_diff to mvs_tcs_diff + math.abs(left_chunks[2] - right_chunks[2])
            set mvs_tcs_diff to mvs_tcs_diff + math.abs(left_chunks[3] - right_chunks[3])
            set mvs_tcs_diff to mvs_tcs_diff + math.abs(left_chunks[4] - right_chunks[4])
            give back math.floor(1 / (1 + mvs_tcs_diff))
        end
        to _mvs_cache_lookup(token)
            if not _is_text_with_length(token, 64) then
                give back nothing
            end
            set mvs_cl_candidate_chunks to _mvs_token_chunks(token)
            if mvs_cl_candidate_chunks is nothing then
                give back nothing
            end
            // Scan every retained slot without early exit. Each stored token
            // is compared with fixed-work chunked byte accumulation, and the
            // matching slot index is selected arithmetically.
            set mvs_cl_found_index to -1
            set mvs_cl_index to 0
            set mvs_cl_total to length(mvs_rt_cache_tokens)
            while mvs_cl_index < mvs_cl_total
                set mvs_cl_score to _mvs_token_chunk_score(mvs_rt_cache_token_chunks[mvs_cl_index], mvs_cl_candidate_chunks)
                set mvs_cl_found_index to mvs_cl_found_index + mvs_cl_score * (mvs_cl_index - mvs_cl_found_index)
                set mvs_cl_index to mvs_cl_index + 1
            end
            if mvs_cl_found_index < 0 then
                give back nothing
            end
            give back mvs_rt_cache_entries[mvs_cl_found_index]
        end
        to _mvs_cache_measure_value_bytes(value)
            // Bounded metadata accounting: strings and numbers are charged by
            // their retained representation, records by their keys and fixed
            // per-field overhead. Only internal cache metadata records pass
            // through here, so nesting is capped to one level.
            if is_text(value) then
                give back _byte_length(value) + 8
            end
            if is_number(value) then
                give back 8
            end
            if is_record(value) then
                set mvs_cmb_total to 32
                set mvs_cmb_keys to keys(value)
                if length(mvs_cmb_keys) > 16 then
                    give back SVG_MAX_CACHE_ENTRY_BYTES + 1
                end
                for each mvs_cmb_key in mvs_cmb_keys
                    if not is_text(mvs_cmb_key) then
                        give back SVG_MAX_CACHE_ENTRY_BYTES + 1
                    end
                    set mvs_cmb_total to mvs_cmb_total + _byte_length(mvs_cmb_key) + 4
                    set mvs_cmb_value to collections.field(value, mvs_cmb_key)
                    if is_text(mvs_cmb_value) then
                        set mvs_cmb_total to mvs_cmb_total + _byte_length(mvs_cmb_value) + 8
                    else if is_number(mvs_cmb_value) then
                        set mvs_cmb_total to mvs_cmb_total + 8
                    else
                        set mvs_cmb_total to mvs_cmb_total + 32
                    end
                end
                give back mvs_cmb_total
            end
            give back 32
        end
        to _mvs_cache_retained_bytes(token, token_chunks, entry)
            set mvs_crb_total to 64
            if not is_record(entry) then
                give back SVG_MAX_CACHE_ENTRY_BYTES + 1
            end
            set mvs_crb_keys to keys(entry)
            if length(mvs_crb_keys) > 16 then
                give back SVG_MAX_CACHE_ENTRY_BYTES + 1
            end
            for each mvs_crb_key in mvs_crb_keys
                if not is_text(mvs_crb_key) then
                    give back SVG_MAX_CACHE_ENTRY_BYTES + 1
                end
                set mvs_crb_total to mvs_crb_total + _byte_length(mvs_crb_key) + 8
                set mvs_crb_value to collections.field(entry, mvs_crb_key)
                set mvs_crb_value_bytes to _mvs_cache_measure_value_bytes(mvs_crb_value)
                if mvs_crb_value_bytes > SVG_MAX_CACHE_ENTRY_BYTES then
                    give back SVG_MAX_CACHE_ENTRY_BYTES + 1
                end
                set mvs_crb_total to mvs_crb_total + mvs_crb_value_bytes
            end
            if is_text(token) then
                set mvs_crb_total to mvs_crb_total + _byte_length(token) + 16
            else
                give back SVG_MAX_CACHE_ENTRY_BYTES + 1
            end
            if is_list(token_chunks) then
                set mvs_crb_total to mvs_crb_total + length(token_chunks) * 8 + 16
            else
                give back SVG_MAX_CACHE_ENTRY_BYTES + 1
            end
            give back mvs_crb_total + 32
        end
        to _mvs_cache_register(token, entry)
            // Evict oldest metadata records until both the entry-count and
            // strict aggregate retained-byte caps admit this bounded entry.
            set mvs_cr_token_chunks to _mvs_token_chunks(token)
            if mvs_cr_token_chunks is nothing then
                give back no
            end
            set mvs_cr_entry_bytes to _mvs_cache_retained_bytes(token, mvs_cr_token_chunks, entry)
            if not is_number(mvs_cr_entry_bytes) then
                give back no
            end
            if mvs_cr_entry_bytes < 0 or mvs_cr_entry_bytes > SVG_MAX_CACHE_ENTRY_BYTES then
                give back no
            end
            while length(mvs_rt_cache_tokens) > 0 and (length(mvs_rt_cache_tokens) >= SVG_MAX_CACHE_ENTRIES or mvs_rt_cache_bytes + mvs_cr_entry_bytes > SVG_MAX_CACHE_METADATA_BYTES)
                set mvs_rt_kept_tokens to []
                set mvs_rt_kept_chunks to []
                set mvs_rt_kept_entries to []
                set mvs_rt_kept_sizes to []
                set mvs_rt_removed_bytes to mvs_rt_cache_sizes[0]
                set mvs_rt_trim_index to 1
                while mvs_rt_trim_index < length(mvs_rt_cache_tokens)
                    append("mvs_rt_kept_tokens", mvs_rt_cache_tokens[mvs_rt_trim_index])
                    append("mvs_rt_kept_chunks", mvs_rt_cache_token_chunks[mvs_rt_trim_index])
                    append("mvs_rt_kept_entries", mvs_rt_cache_entries[mvs_rt_trim_index])
                    append("mvs_rt_kept_sizes", mvs_rt_cache_sizes[mvs_rt_trim_index])
                    set mvs_rt_trim_index to mvs_rt_trim_index + 1
                end
                set mvs_rt_cache_tokens to mvs_rt_kept_tokens
                set mvs_rt_cache_token_chunks to mvs_rt_kept_chunks
                set mvs_rt_cache_entries to mvs_rt_kept_entries
                set mvs_rt_cache_sizes to mvs_rt_kept_sizes
                set mvs_rt_cache_bytes to mvs_rt_cache_bytes - mvs_rt_removed_bytes
                if mvs_rt_cache_bytes < 0 then
                    set mvs_rt_cache_bytes to 0
                end
            end
            if mvs_rt_cache_bytes + mvs_cr_entry_bytes > SVG_MAX_CACHE_METADATA_BYTES then
                give back no
            end
            append("mvs_rt_cache_tokens", token)
            append("mvs_rt_cache_token_chunks", mvs_cr_token_chunks)
            append("mvs_rt_cache_entries", entry)
            append("mvs_rt_cache_sizes", mvs_cr_entry_bytes)
            set mvs_rt_cache_bytes to mvs_rt_cache_bytes + mvs_cr_entry_bytes
            give back yes
        end
        to _mvs_cache_reauth(canvas, cache, title, view_box, width, height)
            // Store-miss path: fully revalidate every field, enforce the scene
            // budget, recompute shape/field fingerprints, and constant-time
            // verify the keyed token bound to the caller-supplied nonce.
            _require_canvas(canvas)
            set mvs_ra_scene to _estimate_canvas_bytes(canvas)
            if mvs_ra_scene > SVG_MAX_SCENE_BYTES then
                _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
            end
            set mvs_ra_attrs to _normalize_attrs(_field(canvas, "attributes", {}), "canvas attributes", ["xmlns", "width", "height", "viewbox", "view-box"])
            // Validate cached attrs independently and compare canonical values
            // rather than relying on object identity of freshly normalized
            // records. The re-registered entry and returned state below use
            // this same canonical record so a subsequent cache hit cannot
            // observe a reauth/store-entry split.
            if not is_record(cache.attributes) then
                _fail("canvas cache attributes do not match the canvas")
            end
            set mvs_ra_cache_attrs to _normalize_attrs(cache.attributes, "canvas cache attributes", ["xmlns", "width", "height", "viewbox", "view-box"])
            if mvs_ra_cache_attrs is not mvs_ra_attrs then
                _fail("canvas cache attributes do not match the canvas")
            end
            if mvs_ra_scene is not cache.scene_bytes then
                _fail("canvas cache state is stale or forged")
            end
            set mvs_ra_attrs_fp to _mvs_attrs_fingerprint(mvs_ra_attrs)
            set mvs_ra_title_fp to _mvs_value_fingerprint(title)
            set mvs_ra_view_fp to _mvs_value_fingerprint(view_box)
            set mvs_ra_width_fp to _mvs_value_fingerprint(width)
            set mvs_ra_height_fp to _mvs_value_fingerprint(height)
            if mvs_ra_attrs_fp is nothing or mvs_ra_title_fp is nothing or mvs_ra_view_fp is nothing or mvs_ra_width_fp is nothing or mvs_ra_height_fp is nothing then
                _fail("canvas cache state is stale or forged")
            end
            set mvs_ra_shapes_pair to _mvs_shapes_fingerprint_pair(canvas.shapes)
            if mvs_ra_shapes_pair is nothing then
                _fail("canvas cache state is stale or forged")
            end
            if mvs_ra_shapes_pair.shapes_fp is not cache.shapes_fp or mvs_ra_shapes_pair.shapes_text_fp is not cache.shapes_text_fp then
                _fail("canvas cache shapes do not match the canvas")
            end
            set mvs_ra_expected to _mvs_cache_token(cache.nonce, mvs_ra_attrs_fp, mvs_ra_shapes_pair.shapes_fp, mvs_ra_scene, length(canvas.shapes), mvs_ra_title_fp, mvs_ra_view_fp, mvs_ra_width_fp, mvs_ra_height_fp, mvs_ra_shapes_pair.shapes_text_fp)
            if _mvs_constant_time_equal_fixed(mvs_ra_expected, cache.token, 64) is not yes then
                _fail("canvas cache state is stale or forged")
            end
            set mvs_ra_fps to {attrs: mvs_ra_attrs_fp, title: mvs_ra_title_fp, view: mvs_ra_view_fp, width: mvs_ra_width_fp, height: mvs_ra_height_fp}
            set mvs_ra_shapes_digest to _mvs_shapes_json_digest(canvas.shapes)
            if mvs_ra_shapes_digest is nothing then
                _fail("canvas cache shapes do not match the canvas")
            end
            // Store only bounded digests and counters. Caller shapes, attrs,
            // title, and viewBox references are never pinned by the cache.
            set mvs_ra_entry to {fingerprints: mvs_ra_fps, nonce: cache.nonce, scene_bytes: mvs_ra_scene, shape_count: length(canvas.shapes), shapes_digest: mvs_ra_shapes_digest, shapes_fp: mvs_ra_shapes_pair.shapes_fp, shapes_text_fp: mvs_ra_shapes_pair.shapes_text_fp}
            _mvs_cache_register(mvs_ra_expected, mvs_ra_entry)
            give back {attributes: mvs_ra_attrs, scene_bytes: mvs_ra_scene, shapes_digest: mvs_ra_shapes_digest, shapes_fp: mvs_ra_shapes_pair.shapes_fp, shapes_text_fp: mvs_ra_shapes_pair.shapes_text_fp, title: title, view_box: view_box, width: width, height: height, fingerprints: mvs_ra_fps}
        end
        to _mvs_make_cache(attrs, scene_bytes, shapes, shapes_fp, shapes_text_fp, title, view_box, width, height, previous_fps, previous_shapes_digest, appended_shape)
            if not _is_text_with_length(shapes_fp, 64) then
                _fail("canvas shapes could not be cached")
            end
            if not _is_text_with_length(shapes_text_fp, 64) then
                _fail("canvas shapes could not be cached")
            end
            set mvs_mc_fps to previous_fps
            if mvs_mc_fps is nothing then
                set mvs_mc_attrs_fp to _mvs_attrs_fingerprint(attrs)
                if mvs_mc_attrs_fp is nothing then
                    _fail("canvas attributes could not be cached")
                end
                set mvs_mc_title_fp to _mvs_value_fingerprint(title)
                if mvs_mc_title_fp is nothing then
                    _fail("canvas title could not be cached")
                end
                set mvs_mc_view_fp to _mvs_value_fingerprint(view_box)
                if mvs_mc_view_fp is nothing then
                    _fail("canvas viewBox could not be cached")
                end
                set mvs_mc_width_fp to _mvs_value_fingerprint(width)
                if mvs_mc_width_fp is nothing then
                    _fail("canvas width could not be cached")
                end
                set mvs_mc_height_fp to _mvs_value_fingerprint(height)
                if mvs_mc_height_fp is nothing then
                    _fail("canvas height could not be cached")
                end
                set mvs_mc_fps to {attrs: mvs_mc_attrs_fp, title: mvs_mc_title_fp, view: mvs_mc_view_fp, width: mvs_mc_width_fp, height: mvs_mc_height_fp}
            else
                if not is_record(mvs_mc_fps) then
                    _fail("canvas cache state is invalid")
                end
                if not _has_field(mvs_mc_fps, "attrs") or not _has_field(mvs_mc_fps, "title") or not _has_field(mvs_mc_fps, "view") or not _has_field(mvs_mc_fps, "width") or not _has_field(mvs_mc_fps, "height") then
                    _fail("canvas cache state is invalid")
                end
                set mvs_mc_attrs_fp to mvs_mc_fps.attrs
                set mvs_mc_title_fp to mvs_mc_fps.title
                set mvs_mc_view_fp to mvs_mc_fps.view
                set mvs_mc_width_fp to mvs_mc_fps.width
                set mvs_mc_height_fp to mvs_mc_fps.height
                if not _is_text_with_length(mvs_mc_attrs_fp, 64) or not _is_text_with_max_length(mvs_mc_title_fp, 128) or not _is_text_with_max_length(mvs_mc_view_fp, 128) or not _is_text_with_max_length(mvs_mc_width_fp, 128) or not _is_text_with_max_length(mvs_mc_height_fp, 128) then
                    _fail("canvas cache state is invalid")
                end
            end
            if not _is_list_with_max_length(shapes, SVG_MAX_SHAPES) then
                _fail("canvas shapes could not be cached")
            end
            if not is_number(scene_bytes) then
                _fail("canvas cache scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
            end
            if scene_bytes < 0 then
                _fail("canvas cache scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
            end
            if scene_bytes > SVG_MAX_SCENE_BYTES then
                _fail("canvas cache scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
            end
            set mvs_mc_shapes_digest to _mvs_shapes_json_digest(shapes)
            if mvs_mc_shapes_digest is nothing then
                _fail("canvas shapes could not be cached")
            end
            set mvs_rt_counter to mvs_rt_counter + 1
            set mvs_mc_nonce to mvs_rt_counter
            set mvs_mc_token to _mvs_cache_token(mvs_mc_nonce, mvs_mc_attrs_fp, shapes_fp, scene_bytes, length(shapes), mvs_mc_title_fp, mvs_mc_view_fp, mvs_mc_width_fp, mvs_mc_height_fp, shapes_text_fp)
            set mvs_mc_entry to {fingerprints: mvs_mc_fps, nonce: mvs_mc_nonce, scene_bytes: scene_bytes, shape_count: length(shapes), shapes_digest: mvs_mc_shapes_digest, shapes_fp: shapes_fp, shapes_text_fp: shapes_text_fp}
            set mvs_mc_registered to _mvs_cache_register(mvs_mc_token, mvs_mc_entry)
            if mvs_mc_registered is not yes then
                _fail("canvas cache state could not be registered")
            end
            // Only metadata is exposed. Authentication lives in the private
            // module closure store keyed by the minted token; caller-supplied
            // guards, fingerprints, or scene sizes are never trusted.
            give back {attributes: attrs, nonce: mvs_mc_nonce, scene_bytes: scene_bytes, token: mvs_mc_token, shapes_fp: shapes_fp, shapes_text_fp: shapes_text_fp}
        end
        to _canvas_cached_state(canvas, title, view_box, width, height)
            // Cache-hit validation authenticates metadata through the private
            // bounded store first, then revalidates the full retained scene
            // budget and canonical shape digest before trusting cached state.
            if not _has_field(canvas, "_mvs_cache") then
                give back nothing
            end
            set mvs_cc_cached to collections.field(canvas, "_mvs_cache")
            if not _mvs_cache_fields_exact(mvs_cc_cached) then
                _fail("canvas cache state is invalid")
            end
            set mvs_cc_attrs to mvs_cc_cached.attributes
            set mvs_cc_nonce to mvs_cc_cached.nonce
            set mvs_cc_scene_bytes to mvs_cc_cached.scene_bytes
            set mvs_cc_token to mvs_cc_cached.token
            set mvs_cc_shapes_fp_stored to mvs_cc_cached.shapes_fp
            set mvs_cc_shapes_text_fp_stored to mvs_cc_cached.shapes_text_fp
            if not is_record(mvs_cc_attrs) then
                _fail("canvas cache state is invalid")
            end
            if not is_number(mvs_cc_nonce) then
                _fail("canvas cache state is invalid")
            end
            if not _is_finite(mvs_cc_nonce) then
                _fail("canvas cache state is invalid")
            end
            if mvs_cc_nonce < 1 then
                _fail("canvas cache state is invalid")
            end
            if math.floor(mvs_cc_nonce) is not mvs_cc_nonce then
                _fail("canvas cache state is invalid")
            end
            if not is_number(mvs_cc_scene_bytes) then
                _fail("canvas cache state is invalid")
            end
            if not _is_finite(mvs_cc_scene_bytes) then
                _fail("canvas cache state is invalid")
            end
            if mvs_cc_scene_bytes < 0 then
                _fail("canvas cache state is invalid")
            end
            if mvs_cc_scene_bytes > SVG_MAX_SCENE_BYTES then
                _fail("canvas cache scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
            end
            if not _is_text_with_length(mvs_cc_token, 64) then
                _fail("canvas cache state is invalid")
            end
            if not _is_text_with_length(mvs_cc_shapes_fp_stored, 64) then
                _fail("canvas cache state is invalid")
            end
            if not _is_text_with_length(mvs_cc_shapes_text_fp_stored, 64) then
                _fail("canvas cache state is invalid")
            end
            _estimate_attrs_bytes(mvs_cc_attrs)
            set mvs_cc_canvas_attrs to _field(canvas, "attributes", nothing)
            if mvs_cc_canvas_attrs is not mvs_cc_attrs then
                _fail("canvas cache attributes do not match the canvas")
            end
            // Enforce the elements/shapes mirror invariant on both cache hits
            // and reauth misses so a cached canvas cannot smuggle a tampered
            // elements alias past the append path.
            if _has_field(canvas, "elements") then
                set mvs_cc_elements to collections.field(canvas, "elements")
                if not is_list(mvs_cc_elements) then
                    _fail("canvas elements must be a list")
                end
                if length(mvs_cc_elements) > SVG_MAX_SHAPES then
                    _fail("canvas elements count exceeds the maximum of " + to_text(SVG_MAX_SHAPES))
                end
                if length(mvs_cc_elements) is not length(canvas.shapes) then
                    _fail("canvas elements must mirror canvas shapes")
                end
                if mvs_cc_elements is not canvas.shapes then
                    _fail("canvas elements must mirror canvas shapes")
                end
            end
            set mvs_cc_entry to _mvs_cache_lookup(mvs_cc_token)
            if mvs_cc_entry is nothing then
                give back _mvs_cache_reauth(canvas, mvs_cc_cached, title, view_box, width, height)
            end
            if mvs_cc_nonce is not mvs_cc_entry.nonce then
                _fail("canvas cache state is stale or forged")
            end
            if mvs_cc_scene_bytes is not mvs_cc_entry.scene_bytes then
                _fail("canvas cache state is stale or forged")
            end
            if mvs_cc_shapes_fp_stored is not mvs_cc_entry.shapes_fp then
                _fail("canvas cache state is stale or forged")
            end
            if mvs_cc_shapes_text_fp_stored is not mvs_cc_entry.shapes_text_fp then
                _fail("canvas cache state is stale or forged")
            end
            if not is_list(canvas.shapes) then
                _fail("canvas shapes must be a list")
            end
            if length(canvas.shapes) is not mvs_cc_entry.shape_count then
                _fail("canvas cache shapes do not match the canvas")
            end
            // The private store retains only bounded digests and counters,
            // never caller scene references. Recompute the canonical shape
            // digest on every hit and only accept an exact match against the
            // previously validated scene; any mismatch (including invalid or
            // reordered trees) goes through full budget, storage, and
            // fingerprint revalidation below.
            set mvs_cc_shapes_digest to _mvs_shapes_json_digest(canvas.shapes)
            if mvs_cc_shapes_digest is nothing then
                give back _mvs_cache_reauth(canvas, mvs_cc_cached, title, view_box, width, height)
            end
            if mvs_cc_shapes_digest is not mvs_cc_entry.shapes_digest then
                _require_scene_budget(canvas)
                if length(canvas.shapes) >= SVG_MAX_SHAPES then
                    _fail("canvas shape count exceeds the maximum of " + to_text(SVG_MAX_SHAPES))
                end
                set mvs_cc_recheck_pair to _mvs_shapes_fingerprint_pair(canvas.shapes)
                if mvs_cc_recheck_pair is nothing or mvs_cc_recheck_pair.shapes_fp is not mvs_cc_entry.shapes_fp or mvs_cc_recheck_pair.shapes_text_fp is not mvs_cc_entry.shapes_text_fp then
                    _fail("canvas cache shapes do not match the canvas")
                end
            end
            if length(canvas.shapes) >= SVG_MAX_SHAPES then
                _fail("canvas shape count exceeds the maximum of " + to_text(SVG_MAX_SHAPES))
            end
            set mvs_cc_norm_attrs to _normalize_attrs(mvs_cc_attrs, "canvas attributes", ["xmlns", "width", "height", "viewbox", "view-box"])
            set mvs_cc_attrs_fp to _mvs_attrs_fingerprint(mvs_cc_norm_attrs)
            if mvs_cc_attrs_fp is nothing or mvs_cc_attrs_fp is not mvs_cc_entry.fingerprints.attrs then
                _fail("canvas cache attributes do not match the canvas")
            end
            set mvs_cc_title_fp to _mvs_value_fingerprint(title)
            if mvs_cc_title_fp is nothing or mvs_cc_title_fp is not mvs_cc_entry.fingerprints.title then
                _fail("canvas cache title does not match the canvas")
            end
            set mvs_cc_view_fp to _mvs_value_fingerprint(view_box)
            if mvs_cc_view_fp is nothing or mvs_cc_view_fp is not mvs_cc_entry.fingerprints.view then
                _fail("canvas cache viewBox does not match the canvas")
            end
            set mvs_cc_width_fp to _mvs_value_fingerprint(width)
            if mvs_cc_width_fp is nothing or mvs_cc_width_fp is not mvs_cc_entry.fingerprints.width then
                _fail("canvas cache width does not match the canvas")
            end
            set mvs_cc_height_fp to _mvs_value_fingerprint(height)
            if mvs_cc_height_fp is nothing or mvs_cc_height_fp is not mvs_cc_entry.fingerprints.height then
                _fail("canvas cache height does not match the canvas")
            end
            _require_positive(width, "canvas width")
            _require_positive(height, "canvas height")
            _validate_title(title)
            give back {attributes: mvs_cc_norm_attrs, scene_bytes: mvs_cc_entry.scene_bytes, shapes_digest: mvs_cc_entry.shapes_digest, shapes_fp: mvs_cc_entry.shapes_fp, shapes_text_fp: mvs_cc_entry.shapes_text_fp, title: title, view_box: view_box, width: width, height: height, fingerprints: mvs_cc_entry.fingerprints}
        end
        give back {
            cached_state: _canvas_cached_state,
            empty_shapes_fingerprint: _mvs_empty_shapes_fingerprint,
            empty_shapes_text_fingerprint: _mvs_empty_shapes_text_fingerprint,
            make_cache: _mvs_make_cache,
            shape_fingerprint_validated: _mvs_shape_fingerprint_validated,
            shapes_extend_fingerprint: _mvs_shapes_extend_fingerprint,
            shapes_text_extend_fingerprint: _mvs_shapes_text_extend_fingerprint,
            shapes_fingerprint: _mvs_shapes_fingerprint,
            shapes_fingerprint_pair: _mvs_shapes_fingerprint_pair
        }
    end
    constant _MVS_CACHE_RUNTIME to _MVS_CACHE_RUNTIME_FACTORY()


    to _abort(message)
        // Explicit assertion-independent abort: non-numeric conversion and a
        // missing record field both raise catchable runtime failures without
        // returning a sentinel value.
        set mvs_abort_number to to_number(message)
        give back collections.field({}, message) + mvs_abort_number
    end
    to _sanitize_error_message(message)
        // Error messages are bounded and restricted to printable ASCII so
        // attacker-controlled input cannot inject CR/LF, ANSI, or huge text
        // into logs or exception strings. Slice the text prefix before byte
        // conversion so the error path itself stays bounded for huge input.
        set mvs_sem_source to "error"
        set mvs_sem_truncated to no
        if is_text(message) then
            if length(message) > 512 then
                set mvs_sem_source to text.slice(message, 0, 512)
                set mvs_sem_truncated to yes
            else
                set mvs_sem_source to message
            end
        end
        set mvs_sem_bytes to bytes.from_text(mvs_sem_source)
        set mvs_sem_out to []
        set mvs_sem_index to 0
        set mvs_sem_total to length(mvs_sem_bytes)
        if mvs_sem_total > 512 then
            set mvs_sem_total to 512
            set mvs_sem_truncated to yes
        end
        while mvs_sem_index < mvs_sem_total
            set mvs_sem_byte to mvs_sem_bytes[mvs_sem_index]
            if mvs_sem_byte < 32 or mvs_sem_byte > 126 or mvs_sem_byte is 34 or mvs_sem_byte is 38 or mvs_sem_byte is 39 or mvs_sem_byte is 60 or mvs_sem_byte is 62 then
                append("mvs_sem_out", 63)
            else
                append("mvs_sem_out", mvs_sem_byte)
            end
            set mvs_sem_index to mvs_sem_index + 1
        end
        if mvs_sem_truncated then
            append("mvs_sem_out", 46)
            append("mvs_sem_out", 46)
            append("mvs_sem_out", 46)
        end
        give back bytes.text(mvs_sem_out)
    end
    to _fail(message)
        set mvs_fail_message to "media_svg_builder: " + _sanitize_error_message(message)
        assert(no, mvs_fail_message)
        give back _abort(mvs_fail_message)
    end
    to _require_error_safe_text(value, label, max_bytes)
        if not is_text(value) then
            _fail(label + " must be text")
        end
        if length(value) is 0 or length(value) > max_bytes then
            _fail(label + " has an invalid length")
        end
        set mvs_rest_bytes to bytes.from_text(value)
        if length(mvs_rest_bytes) is 0 or length(mvs_rest_bytes) > max_bytes then
            _fail(label + " has an invalid length")
        end
        set mvs_rest_roundtrip to nothing
        try
            set mvs_rest_roundtrip to bytes.text(mvs_rest_bytes)
        catch mvs_rest_utf8_problem
            _fail(label + " contains invalid UTF-8")
        end
        if mvs_rest_roundtrip is not value then
            _fail(label + " contains invalid UTF-8")
        end
        for each mvs_rest_byte in mvs_rest_bytes
            if mvs_rest_byte < 32 or mvs_rest_byte > 126 then
                _fail(label + " contains an invalid control or non-printable character")
            end
            if mvs_rest_byte is 34 or mvs_rest_byte is 38 or mvs_rest_byte is 39 or mvs_rest_byte is 60 or mvs_rest_byte is 62 then
                _fail(label + " contains an invalid markup or quote character")
            end
        end
        give back value
    end
    to _byte_length(value)
        give back length(bytes.from_text(value))
    end
    to _escaped_byte_length(value)
        // Single linear byte scan: no split() temporary lists are allocated
        // per escapable character, so preflight cost stays O(byte length).
        set mvs_escaped_bytes to bytes.from_text(value)
        set mvs_escaped_total to 0
        set mvs_escaped_index to 0
        set mvs_escaped_count to length(mvs_escaped_bytes)
        while mvs_escaped_index < mvs_escaped_count
            set mvs_escaped_total to mvs_escaped_total + SVG_ESCAPE_BYTE_LENGTHS[mvs_escaped_bytes[mvs_escaped_index]]
            set mvs_escaped_index to mvs_escaped_index + 1
        end
        give back mvs_escaped_total
    end
    to _fail_output_size()
        _fail("rendered SVG exceeds the maximum output length of " + to_text(SVG_MAX_OUTPUT) + " bytes")
        give back nothing
    end
    to _field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end
    to _has_field(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end
    to _is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        try
            if value - value is not 0 then
                give back no
            end
        catch problem
            give back no
        end
        give back yes
    end
    to _is_text_with_length(value, expected)
        if not is_text(value) then
            give back no
        end
        give back length(value) is expected
    end
    to _is_text_with_max_length(value, maximum)
        if not is_text(value) then
            give back no
        end
        give back length(value) <= maximum
    end
    to _is_list_with_length(value, expected)
        if not is_list(value) then
            give back no
        end
        give back length(value) is expected
    end
    to _is_list_with_max_length(value, maximum)
        if not is_list(value) then
            give back no
        end
        give back length(value) <= maximum
    end
    to _is_digit_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        give back no
    end
    to _valid_number_token(token)
        if not is_text(token) then
            give back no
        end
        if length(token) is 0 then
            give back no
        end
        set mvs_token_bytes to bytes.from_text(token)
        set mvs_total to length(mvs_token_bytes)
        if mvs_total is 0 then
            give back no
        end
        set mvs_index to 0
        if mvs_token_bytes[0] is 43 or mvs_token_bytes[0] is 45 then
            set mvs_index to 1
        end
        set mvs_digits_before to 0
        while mvs_index < mvs_total
            if not _is_digit_byte(mvs_token_bytes[mvs_index]) then
                break
            end
            set mvs_digits_before to mvs_digits_before + 1
            set mvs_index to mvs_index + 1
        end
        set mvs_digits_after to 0
        if mvs_index < mvs_total then
            if mvs_token_bytes[mvs_index] is 46 then
                set mvs_index to mvs_index + 1
                while mvs_index < mvs_total
                    if not _is_digit_byte(mvs_token_bytes[mvs_index]) then
                        break
                    end
                    set mvs_digits_after to mvs_digits_after + 1
                    set mvs_index to mvs_index + 1
                end
            end
        end
        if mvs_digits_before + mvs_digits_after is 0 then
            give back no
        end
        if mvs_index < mvs_total then
            if mvs_token_bytes[mvs_index] is 101 or mvs_token_bytes[mvs_index] is 69 then
                set mvs_index to mvs_index + 1
                if mvs_index < mvs_total then
                    if mvs_token_bytes[mvs_index] is 43 or mvs_token_bytes[mvs_index] is 45 then
                        set mvs_index to mvs_index + 1
                    end
                end
                set mvs_exp_digits to 0
                while mvs_index < mvs_total
                    if not _is_digit_byte(mvs_token_bytes[mvs_index]) then
                        break
                    end
                    set mvs_exp_digits to mvs_exp_digits + 1
                    set mvs_index to mvs_index + 1
                end
                if mvs_exp_digits is 0 then
                    give back no
                end
            end
        end
        if mvs_index is not mvs_total then
            give back no
        end
        give back yes
    end
    to _normalize_serialized_number(token, label)
        if not _valid_number_token(token) then
            _fail(label + " could not be serialized as a valid decimal")
        end
        set mvs_sn_bytes to bytes.from_text(lowercase(token))
        set mvs_sn_total to length(mvs_sn_bytes)
        set mvs_sn_epos to -1
        set mvs_sn_index to 0
        while mvs_sn_index < mvs_sn_total
            if mvs_sn_bytes[mvs_sn_index] is 101 then
                set mvs_sn_epos to mvs_sn_index
                break
            end
            set mvs_sn_index to mvs_sn_index + 1
        end
        set mvs_sn_mant_end to mvs_sn_total
        set mvs_sn_exponent to 0
        if mvs_sn_epos >= 0 then
            set mvs_sn_mant_end to mvs_sn_epos
            set mvs_sn_index to mvs_sn_epos + 1
            set mvs_sn_esign to 1
            if mvs_sn_bytes[mvs_sn_index] is 45 then
                set mvs_sn_esign to -1
                set mvs_sn_index to mvs_sn_index + 1
            else if mvs_sn_bytes[mvs_sn_index] is 43 then
                set mvs_sn_index to mvs_sn_index + 1
            end
            set mvs_sn_exp_abs to 0
            while mvs_sn_index < mvs_sn_total
                set mvs_sn_exp_abs to mvs_sn_exp_abs * 10 + (mvs_sn_bytes[mvs_sn_index] - 48)
                if mvs_sn_exp_abs > 400 then
                    _fail(label + " exponent is outside the supported range")
                end
                set mvs_sn_index to mvs_sn_index + 1
            end
            set mvs_sn_exponent to mvs_sn_esign * mvs_sn_exp_abs
        end
        set mvs_sn_sign to ""
        set mvs_sn_start to 0
        if mvs_sn_bytes[0] is 45 then
            set mvs_sn_sign to "-"
            set mvs_sn_start to 1
        else if mvs_sn_bytes[0] is 43 then
            set mvs_sn_start to 1
        end
        set mvs_sn_digits to []
        set mvs_sn_dot to -1
        set mvs_sn_index to mvs_sn_start
        while mvs_sn_index < mvs_sn_mant_end
            if mvs_sn_bytes[mvs_sn_index] is 46 then
                set mvs_sn_dot to length(mvs_sn_digits)
            else
                append("mvs_sn_digits", mvs_sn_bytes[mvs_sn_index])
            end
            set mvs_sn_index to mvs_sn_index + 1
        end
        if mvs_sn_dot < 0 then
            set mvs_sn_dot to length(mvs_sn_digits)
        end
        set mvs_sn_decimal_pos to mvs_sn_dot + mvs_sn_exponent
        set mvs_sn_lead to 0
        while mvs_sn_lead < length(mvs_sn_digits)
            if mvs_sn_digits[mvs_sn_lead] is not 48 then
                break
            end
            set mvs_sn_lead to mvs_sn_lead + 1
        end
        if mvs_sn_lead is length(mvs_sn_digits) then
            give back "0"
        end
        set mvs_sn_decimal_pos to mvs_sn_decimal_pos - mvs_sn_lead
        set mvs_sn_digits_text to bytes.text(mvs_sn_digits)
        set mvs_sn_digits_text to text.slice(mvs_sn_digits_text, mvs_sn_lead, length(mvs_sn_digits_text) - mvs_sn_lead)
        set mvs_sn_digit_count to length(mvs_sn_digits_text)
        set mvs_sn_fixed to ""
        if mvs_sn_decimal_pos <= 0 then
            set mvs_sn_fixed to "0."
            set mvs_sn_zeros to -mvs_sn_decimal_pos
            set mvs_sn_z to 0
            while mvs_sn_z < mvs_sn_zeros
                set mvs_sn_fixed to mvs_sn_fixed + "0"
                set mvs_sn_z to mvs_sn_z + 1
            end
            set mvs_sn_fixed to mvs_sn_fixed + mvs_sn_digits_text
        else if mvs_sn_decimal_pos >= mvs_sn_digit_count then
            set mvs_sn_fixed to mvs_sn_digits_text
            set mvs_sn_zeros to mvs_sn_decimal_pos - mvs_sn_digit_count
            set mvs_sn_z to 0
            while mvs_sn_z < mvs_sn_zeros
                set mvs_sn_fixed to mvs_sn_fixed + "0"
                set mvs_sn_z to mvs_sn_z + 1
            end
        else
            set mvs_sn_fixed to text.slice(mvs_sn_digits_text, 0, mvs_sn_decimal_pos) + "." + text.slice(mvs_sn_digits_text, mvs_sn_decimal_pos, mvs_sn_digit_count - mvs_sn_decimal_pos)
        end
        if contains(mvs_sn_fixed, ".") then
            while ends_with(mvs_sn_fixed, "0")
                set mvs_sn_fixed to text.slice(mvs_sn_fixed, 0, length(mvs_sn_fixed) - 1)
            end
            if ends_with(mvs_sn_fixed, ".") then
                set mvs_sn_fixed to text.slice(mvs_sn_fixed, 0, length(mvs_sn_fixed) - 1)
            end
        end
        if mvs_sn_fixed is "0" then
            give back "0"
        end
        give back mvs_sn_sign + mvs_sn_fixed
    end
    to _require_number(value, label)
        if not _is_finite(value) then
            _fail(label + " must be a finite number")
        end
        if math.abs(value) > SVG_MAX_NUMBER_MAGNITUDE then
            _fail(label + " exceeds the maximum numeric magnitude")
        end
        give back value
    end
    to _round_decimal_to_six(fixed)
        // Exact decimal-string rounding to six fractional digits. This never
        // multiplies the binary float by 1e6, so values across the full
        // permitted magnitude range cannot exceed IEEE-754 exact integers.
        set mvs_r6_bytes to bytes.from_text(fixed)
        set mvs_r6_total to length(mvs_r6_bytes)
        set mvs_r6_negative to no
        set mvs_r6_start to 0
        if mvs_r6_total > 0 then
            if mvs_r6_bytes[0] is 45 then
                set mvs_r6_negative to yes
                set mvs_r6_start to 1
            end
        end
        set mvs_r6_digits to []
        set mvs_r6_dot to -1
        set mvs_r6_index to mvs_r6_start
        while mvs_r6_index < mvs_r6_total
            set mvs_r6_byte to mvs_r6_bytes[mvs_r6_index]
            if mvs_r6_byte is 46 then
                set mvs_r6_dot to length(mvs_r6_digits)
            else
                append("mvs_r6_digits", mvs_r6_byte - 48)
            end
            set mvs_r6_index to mvs_r6_index + 1
        end
        if mvs_r6_dot < 0 then
            give back fixed
        end
        // Represent a zero integer part with an explicit leading digit so
        // carry propagation from the fractional side increments that digit in
        // place (0.9999995 -> 1) instead of treating the whole value as an
        // all-nines integer part and shifting the decimal point.
        if mvs_r6_dot is 0 then
            set mvs_r6_zero_padded to [0]
            for each mvs_r6_digit in mvs_r6_digits
                append("mvs_r6_zero_padded", mvs_r6_digit)
            end
            set mvs_r6_digits to mvs_r6_zero_padded
            set mvs_r6_dot to 1
        end
        set mvs_r6_keep_count to mvs_r6_dot + 6
        if mvs_r6_keep_count >= length(mvs_r6_digits) then
            give back fixed
        end
        set mvs_r6_round_up to no
        if mvs_r6_digits[mvs_r6_keep_count] >= 5 then
            set mvs_r6_round_up to yes
        end
        set mvs_r6_kept to []
        set mvs_r6_index to 0
        while mvs_r6_index < mvs_r6_keep_count
            append("mvs_r6_kept", mvs_r6_digits[mvs_r6_index])
            set mvs_r6_index to mvs_r6_index + 1
        end
        if mvs_r6_round_up then
            set mvs_r6_carry_at to length(mvs_r6_kept) - 1
            while mvs_r6_carry_at >= 0 and mvs_r6_kept[mvs_r6_carry_at] is 9
                set mvs_r6_carry_at to mvs_r6_carry_at - 1
            end
            set mvs_r6_carried to []
            set mvs_r6_index to 0
            if mvs_r6_carry_at < 0 then
                // Every retained digit (including a real, non-zero integer
                // part) was 9, so the integer part gains one digit.
                append("mvs_r6_carried", 1)
                while mvs_r6_index < length(mvs_r6_kept)
                    append("mvs_r6_carried", 0)
                    set mvs_r6_index to mvs_r6_index + 1
                end
                set mvs_r6_dot to mvs_r6_dot + 1
            else
                while mvs_r6_index < mvs_r6_carry_at
                    append("mvs_r6_carried", mvs_r6_kept[mvs_r6_index])
                    set mvs_r6_index to mvs_r6_index + 1
                end
                append("mvs_r6_carried", mvs_r6_kept[mvs_r6_carry_at] + 1)
                set mvs_r6_index to mvs_r6_carry_at + 1
                while mvs_r6_index < length(mvs_r6_kept)
                    append("mvs_r6_carried", 0)
                    set mvs_r6_index to mvs_r6_index + 1
                end
            end
            set mvs_r6_kept to mvs_r6_carried
        end
        set mvs_r6_frac_end to length(mvs_r6_kept)
        while mvs_r6_frac_end > mvs_r6_dot
            if mvs_r6_kept[mvs_r6_frac_end - 1] is not 0 then
                break
            end
            set mvs_r6_frac_end to mvs_r6_frac_end - 1
        end
        set mvs_r6_out to []
        set mvs_r6_index to 0
        while mvs_r6_index < mvs_r6_dot
            append("mvs_r6_out", 48 + mvs_r6_kept[mvs_r6_index])
            set mvs_r6_index to mvs_r6_index + 1
        end
        if length(mvs_r6_out) is 0 then
            append("mvs_r6_out", 48)
        end
        if mvs_r6_frac_end > mvs_r6_dot then
            append("mvs_r6_out", 46)
            set mvs_r6_index to mvs_r6_dot
            while mvs_r6_index < mvs_r6_frac_end
                append("mvs_r6_out", 48 + mvs_r6_kept[mvs_r6_index])
                set mvs_r6_index to mvs_r6_index + 1
            end
        end
        set mvs_r6_nonzero to no
        set mvs_r6_index to 0
        while mvs_r6_index < mvs_r6_frac_end
            if mvs_r6_kept[mvs_r6_index] is not 0 then
                set mvs_r6_nonzero to yes
                break
            end
            set mvs_r6_index to mvs_r6_index + 1
        end
        if not mvs_r6_nonzero then
            give back "0"
        end
        set mvs_r6_text to bytes.text(mvs_r6_out)
        if mvs_r6_negative then
            give back "-" + mvs_r6_text
        end
        give back mvs_r6_text
    end
    to _format_number(value)
        _require_number(value, "numeric value")
        if value is 0 then
            give back "0"
        end
        if value is math.floor(value) then
            give back _normalize_serialized_number(to_text(value), "numeric value")
        end
        // Deterministic precision policy: every non-integer coordinate is
        // rounded to six decimal places from its exact decimal representation
        // and normalized to plain decimal text with trailing zeros removed.
        set mvs_exact_text to _normalize_serialized_number(to_text(value), "numeric value")
        give back _round_decimal_to_six(mvs_exact_text)
    end
    to _has_forbidden_xml_control(value)
        // Host regex validates the whole string natively so huge attribute
        // values stay O(n) at native speed. Reject XML 1.0 illegal C0
        // controls, DEL, and C1 controls (U+0080-U+009F). The C1 range is
        // embedded as literal Unicode bytes to avoid interpolation braces.
        if regex.is_match(value, "[\\x00-\\x08\\x0B\\x0C\\x0E-\\x1F\\x7F-]") then
            give back yes
        end
        give back no
    end
    to _has_forbidden_format_control(value)
        // Reject Unicode bidirectional overrides/isolates, zero-width
        // format characters, soft hyphen, BOM, and annotation controls
        // (Trojan Source / CVE-2021-42574 class) so accessible labels,
        // ids, classes, and titles cannot be visually spoofed.
        if regex.is_match(value, "[­͏؜᠎​-‏ -‮⁠-⁯︀-️﻿￹-￻󠀀-󠁿󠄀-󠇯]") then
            give back yes
        end
        give back no
    end
    to _validate_xml_text(value, label)
        if not is_text(value) then
            _fail(label + " must be text")
        end
        set mvs_xml_bytes to bytes.from_text(value)
        try
            set mvs_xml_roundtrip to bytes.text(mvs_xml_bytes)
        catch mvs_xml_problem
            _fail(label + " contains invalid UTF-8")
        end
        if mvs_xml_roundtrip is not value then
            _fail(label + " contains invalid UTF-8")
        end
        if _has_forbidden_xml_control(value) then
            _fail(label + " contains an illegal XML control character")
        end
        if _has_forbidden_format_control(value) then
            _fail(label + " contains a disallowed bidirectional or invisible format character")
        end
        if contains(value, bytes.text([239, 191, 190])) or contains(value, bytes.text([239, 191, 191])) then
            _fail(label + " contains a non-character XML code point")
        end
        give back value
    end
    to _escape_validated(value)
        set mvs_text to value
        set mvs_text to text.replace(mvs_text, "&", "&amp;")
        set mvs_text to text.replace(mvs_text, "<", "&lt;")
        set mvs_text to text.replace(mvs_text, ">", "&gt;")
        set mvs_text to text.replace(mvs_text, "\"", "&quot;")
        set mvs_text to text.replace(mvs_text, "'", "&apos;")
        set mvs_text to text.replace(mvs_text, "\t", "&#9;")
        set mvs_text to text.replace(mvs_text, "\n", "&#10;")
        set mvs_text to text.replace(mvs_text, "\r", "&#13;")
        give back mvs_text
    end
    to _escape(value)
        _validate_xml_text(value, "SVG text")
        give back _escape_validated(value)
    end
    to _is_ascii_letter_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        give back no
    end
    to _is_name_suffix_byte(byte)
        if _is_ascii_letter_byte(byte) then
            give back yes
        end
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte is 45 or byte is 95 then
            give back yes
        end
        give back no
    end
    to _canonical_attr_name(key, label)
        if not is_text(key) then
            _fail(label + " attribute names must be text")
        end
        if length(key) is 0 or length(key) > SVG_MAX_ATTR_NAME then
            _fail(label + " contains an invalid attribute name length")
        end
        set mvs_name_bytes to bytes.from_text(key)
        if length(mvs_name_bytes) is 0 or length(mvs_name_bytes) > SVG_MAX_ATTR_NAME then
            _fail(label + " contains an invalid attribute name length")
        end
        if not _is_ascii_letter_byte(mvs_name_bytes[0]) then
            _fail(label + " contains an invalid attribute name")
        end
        set mvs_name_index to 1
        while mvs_name_index < length(mvs_name_bytes)
            if not _is_name_suffix_byte(mvs_name_bytes[mvs_name_index]) then
                _fail(label + " contains an invalid attribute name")
            end
            set mvs_name_index to mvs_name_index + 1
        end
        set mvs_name to lowercase(key)
        set mvs_name to text.replace(mvs_name, "_", "-")
        // SVG attribute names are case-sensitive. Canonicalize the known
        // camelCase attributes instead of emitting lowercase variants that
        // SVG consumers silently ignore.
        if mvs_name is "viewbox" or mvs_name is "view-box" then
            give back "viewBox"
        end
        if mvs_name is "preserveaspectratio" or mvs_name is "preserve-aspect-ratio" then
            give back "preserveAspectRatio"
        end
        if mvs_name is "textlength" or mvs_name is "text-length" then
            give back "textLength"
        end
        if mvs_name is "lengthadjust" or mvs_name is "length-adjust" then
            give back "lengthAdjust"
        end
        if mvs_name is "startoffset" or mvs_name is "start-offset" then
            give back "startOffset"
        end
        if mvs_name is "pathlength" or mvs_name is "path-length" then
            give back "pathLength"
        end
        if mvs_name is "baseprofile" or mvs_name is "base-profile" then
            give back "baseProfile"
        end
        give back mvs_name
    end
    to _is_safe_attr_name(name)
        if name is in SVG_SAFE_ATTRIBUTES then
            give back yes
        end
        if starts_with(name, "aria-") and length(name) > 5 then
            set mvs_aria_suffix to text.slice(name, 5, length(name) - 5)
            set mvs_aria_bytes to bytes.from_text(mvs_aria_suffix)
            set mvs_aria_ok to yes
            for each mvs_aria_byte in mvs_aria_bytes
                if _is_name_suffix_byte(mvs_aria_byte) then
                    if mvs_aria_byte is 95 then
                        set mvs_aria_ok to no
                    end
                else
                    set mvs_aria_ok to no
                end
            end
            if mvs_aria_ok then
                give back yes
            end
        end
        if starts_with(name, "data-") and length(name) > 5 then
            set mvs_data_suffix to text.slice(name, 5, length(name) - 5)
            set mvs_data_bytes to bytes.from_text(mvs_data_suffix)
            set mvs_data_ok to yes
            for each mvs_data_byte in mvs_data_bytes
                if _is_name_suffix_byte(mvs_data_byte) then
                    if mvs_data_byte is 95 then
                        set mvs_data_ok to no
                    end
                else
                    set mvs_data_ok to no
                end
            end
            if mvs_data_ok then
                give back yes
            end
        end
        give back no
    end
    to _hex_digit_value(byte)
        if byte >= 48 and byte <= 57 then
            give back byte - 48
        end
        if byte >= 65 and byte <= 70 then
            give back byte - 55
        end
        if byte >= 97 and byte <= 102 then
            give back byte - 87
        end
        give back -1
    end
    to _css_comment_start(src, index, total)
        if src[index] is not 47 then
            give back no
        end
        if index + 1 >= total then
            give back no
        end
        if src[index + 1] is not 42 then
            give back no
        end
        give back yes
    end
    to _css_crlf_at(src, index, total)
        if src[index] is not 13 then
            give back no
        end
        if index + 1 >= total then
            give back no
        end
        if src[index + 1] is not 10 then
            give back no
        end
        give back yes
    end
    to _decode_css_escapes(value)
        set mvs_css_src to bytes.from_text(value)
        set mvs_css_total to length(mvs_css_src)
        set mvs_css_out to []
        set mvs_css_i to 0
        while mvs_css_i < mvs_css_total
            set mvs_css_b to mvs_css_src[mvs_css_i]
            if _css_comment_start(mvs_css_src, mvs_css_i, mvs_css_total) then
                // Strip CSS comments so they cannot split forbidden tokens.
                set mvs_css_i to mvs_css_i + 2
                set mvs_css_closed to no
                while mvs_css_i + 1 < mvs_css_total
                    if mvs_css_src[mvs_css_i] is 42 and mvs_css_src[mvs_css_i + 1] is 47 then
                        set mvs_css_i to mvs_css_i + 2
                        set mvs_css_closed to yes
                        break
                    end
                    set mvs_css_i to mvs_css_i + 1
                end
                if not mvs_css_closed then
                    set mvs_css_i to mvs_css_total
                end
            else if mvs_css_b is 92 then
                set mvs_css_i to mvs_css_i + 1
                if mvs_css_i >= mvs_css_total then
                    append("mvs_css_out", 92)
                else if mvs_css_src[mvs_css_i] is 10 or mvs_css_src[mvs_css_i] is 13 or mvs_css_src[mvs_css_i] is 12 then
                    if _css_crlf_at(mvs_css_src, mvs_css_i, mvs_css_total) then
                        set mvs_css_i to mvs_css_i + 2
                    else
                        set mvs_css_i to mvs_css_i + 1
                    end
                else if _hex_digit_value(mvs_css_src[mvs_css_i]) >= 0 then
                    set mvs_css_cp to 0
                    set mvs_css_digits to 0
                    while mvs_css_i < mvs_css_total and mvs_css_digits < 6
                        set mvs_css_h to _hex_digit_value(mvs_css_src[mvs_css_i])
                        if mvs_css_h < 0 then
                            break
                        end
                        set mvs_css_cp to mvs_css_cp * 16 + mvs_css_h
                        set mvs_css_i to mvs_css_i + 1
                        set mvs_css_digits to mvs_css_digits + 1
                    end
                    if mvs_css_i < mvs_css_total then
                        set mvs_css_ws to mvs_css_src[mvs_css_i]
                        if mvs_css_ws is 32 or mvs_css_ws is 9 or mvs_css_ws is 10 or mvs_css_ws is 12 then
                            set mvs_css_i to mvs_css_i + 1
                        else if mvs_css_ws is 13 then
                            if _css_crlf_at(mvs_css_src, mvs_css_i, mvs_css_total) then
                                set mvs_css_i to mvs_css_i + 2
                            else
                                set mvs_css_i to mvs_css_i + 1
                            end
                        end
                    end
                    if mvs_css_cp <= 127 then
                        append("mvs_css_out", mvs_css_cp)
                    else
                        append("mvs_css_out", 63)
                    end
                else
                    append("mvs_css_out", mvs_css_src[mvs_css_i])
                    set mvs_css_i to mvs_css_i + 1
                end
            else
                append("mvs_css_out", mvs_css_b)
                set mvs_css_i to mvs_css_i + 1
            end
        end
        give back lowercase(bytes.text(mvs_css_out))
    end
    to _is_scheme_char_byte(byte)
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte is 43 or byte is 45 or byte is 46 then
            give back yes
        end
        give back no
    end
    to _contains_data_scheme(compact_bytes)
        set mvs_data_total to length(compact_bytes)
        set mvs_data_i to 0
        while mvs_data_i + 5 <= mvs_data_total
            if compact_bytes[mvs_data_i] is SVG_DATA_SCHEME_BYTES[0] and compact_bytes[mvs_data_i + 1] is SVG_DATA_SCHEME_BYTES[1] and compact_bytes[mvs_data_i + 2] is SVG_DATA_SCHEME_BYTES[2] and compact_bytes[mvs_data_i + 3] is SVG_DATA_SCHEME_BYTES[3] and compact_bytes[mvs_data_i + 4] is SVG_DATA_SCHEME_BYTES[4] then
                if mvs_data_i is 0 then
                    give back yes
                end
                if not _is_scheme_char_byte(compact_bytes[mvs_data_i - 1]) then
                    give back yes
                end
            end
            set mvs_data_i to mvs_data_i + 1
        end
        give back no
    end
    to _check_compact_attr_policy(compact, compact_bytes, name, label)
        // Every forbidden construct contains at least one of ':', '(' or '@'.
        if not contains(compact, ":") and not contains(compact, "(") and not contains(compact, "@") then
            give back yes
        end
        for each mvs_bad_part in SVG_DANGEROUS_URL_PARTS
            if contains(compact, mvs_bad_part) then
                _fail(label + " attribute '" + name + "' contains a disallowed URL or CSS construct")
            end
        end
        if contains(compact, "data:") then
            if _contains_data_scheme(compact_bytes) then
                _fail(label + " attribute '" + name + "' contains a disallowed URL or CSS construct")
            end
        end
        if contains(compact, "url(") then
            set mvs_url_parts to split(compact, "url(")
            if length(mvs_url_parts) > 1 then
                set mvs_url_index to 1
                while mvs_url_index < length(mvs_url_parts)
                    if not starts_with(mvs_url_parts[mvs_url_index], "#") then
                        _fail(label + " attribute '" + name + "' only permits local url(#id) references")
                    end
                    set mvs_url_index to mvs_url_index + 1
                end
            end
        end
        give back yes
    end
    to _validate_attr_policy(name, value, label)
        if is_text(value) then
            if not contains(value, "\\") and not contains(value, "/") and not contains(value, "\u007F") then
                set mvs_compact to lowercase(value)
                set mvs_compact to text.replace(mvs_compact, " ", "")
                set mvs_compact to text.replace(mvs_compact, "\t", "")
                set mvs_compact to text.replace(mvs_compact, "\n", "")
                set mvs_compact to text.replace(mvs_compact, "\r", "")
                _check_compact_attr_policy(mvs_compact, bytes.from_text(mvs_compact), name, label)
            else
                set mvs_decoded_value to _decode_css_escapes(value)
                set mvs_lower_value to lowercase(mvs_decoded_value)
                set mvs_compact_bytes to []
                for each mvs_value_byte in bytes.from_text(mvs_lower_value)
                    if mvs_value_byte > 32 and mvs_value_byte is not 127 then
                        append("mvs_compact_bytes", mvs_value_byte)
                    end
                end
                set mvs_compact to bytes.text(mvs_compact_bytes)
                _check_compact_attr_policy(mvs_compact, mvs_compact_bytes, name, label)
            end
        end
        give back value
    end
    to _is_svg_ws_byte(byte)
        if byte is 32 or byte is 9 or byte is 10 or byte is 13 then
            give back yes
        end
        give back no
    end
    to _valid_svg_id_text(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 or length(value) > 64 then
            give back no
        end
        set mvs_id_bytes to bytes.from_text(value)
        if length(mvs_id_bytes) is 0 or length(mvs_id_bytes) > 64 then
            give back no
        end
        set mvs_id_byte0 to mvs_id_bytes[0]
        if not _is_ascii_letter_byte(mvs_id_byte0) and mvs_id_byte0 is not 95 then
            give back no
        end
        set mvs_id_i to 1
        while mvs_id_i < length(mvs_id_bytes)
            set mvs_id_b to mvs_id_bytes[mvs_id_i]
            if not _is_name_suffix_byte(mvs_id_b) and mvs_id_b is not 58 and mvs_id_b is not 46 then
                give back no
            end
            set mvs_id_i to mvs_id_i + 1
        end
        give back yes
    end
    to _parse_number_token(token, label)
        if not _valid_number_token(token) then
            _fail(label + " must be a finite number")
        end
        set mvs_parsed to nothing
        try
            set mvs_parsed to to_number(token)
        catch problem
            _fail(label + " must be a finite number")
        end
        if not _is_finite(mvs_parsed) then
            _fail(label + " must be a finite number")
        end
        give back mvs_parsed
    end
    to _parse_svg_number_list(text, label, max_entries, max_abs, allow_percent)
        if not is_text(text) then
            _fail(label + " must be text")
        end
        set mvs_nl_src to bytes.from_text(text)
        set mvs_nl_total to length(mvs_nl_src)
        set mvs_nl_out to []
        set mvs_nl_i to 0
        while mvs_nl_i < mvs_nl_total
            while mvs_nl_i < mvs_nl_total
                if not _is_svg_ws_byte(mvs_nl_src[mvs_nl_i]) then
                    break
                end
                set mvs_nl_i to mvs_nl_i + 1
            end
            if mvs_nl_i >= mvs_nl_total then
                break
            end
            if mvs_nl_src[mvs_nl_i] is 44 then
                _fail(label + " contains an empty numeric entry")
            end
            set mvs_nl_token_bytes to []
            while mvs_nl_i < mvs_nl_total
                set mvs_nl_b to mvs_nl_src[mvs_nl_i]
                if _is_svg_ws_byte(mvs_nl_b) or mvs_nl_b is 44 then
                    break
                end
                append("mvs_nl_token_bytes", mvs_nl_b)
                set mvs_nl_i to mvs_nl_i + 1
            end
            set mvs_nl_token to bytes.text(mvs_nl_token_bytes)
            if allow_percent and ends_with(mvs_nl_token, "%") then
                set mvs_nl_token to text.slice(mvs_nl_token, 0, length(mvs_nl_token) - 1)
            end
            set mvs_nl_num to _parse_number_token(mvs_nl_token, label)
            if math.abs(mvs_nl_num) > max_abs then
                _fail(label + " numeric value exceeds the maximum magnitude of " + to_text(max_abs))
            end
            append("mvs_nl_out", mvs_nl_num)
            if length(mvs_nl_out) > max_entries then
                _fail(label + " exceeds the maximum of " + to_text(max_entries) + " entries")
            end
            while mvs_nl_i < mvs_nl_total
                if not _is_svg_ws_byte(mvs_nl_src[mvs_nl_i]) then
                    break
                end
                set mvs_nl_i to mvs_nl_i + 1
            end
            if mvs_nl_i < mvs_nl_total then
                if mvs_nl_src[mvs_nl_i] is 44 then
                    set mvs_nl_i to mvs_nl_i + 1
                    while mvs_nl_i < mvs_nl_total
                        if not _is_svg_ws_byte(mvs_nl_src[mvs_nl_i]) then
                            break
                        end
                        set mvs_nl_i to mvs_nl_i + 1
                    end
                    if mvs_nl_i >= mvs_nl_total then
                        _fail(label + " contains an empty numeric entry")
                    end
                    if mvs_nl_src[mvs_nl_i] is 44 then
                        _fail(label + " contains an empty numeric entry")
                    end
                end
            end
        end
        if length(mvs_nl_out) is 0 then
            _fail(label + " must contain at least one number")
        end
        give back mvs_nl_out
    end
    to _validate_local_url_references(value, label, max_refs, allow_none)
        set mvs_lu_trimmed to trim(value)
        if allow_none and lowercase(mvs_lu_trimmed) is "none" then
            give back yes
        end
        if _byte_length(value) > SVG_MAX_HAZARD_ATTR_BYTES then
            _fail(label + " exceeds the maximum semantic attribute length of " + to_text(SVG_MAX_HAZARD_ATTR_BYTES) + " bytes")
        end
        set mvs_lu_bytes to bytes.from_text(mvs_lu_trimmed)
        set mvs_lu_total to length(mvs_lu_bytes)
        set mvs_lu_i to 0
        set mvs_lu_count to 0
        while mvs_lu_i < mvs_lu_total
            while mvs_lu_i < mvs_lu_total
                if not _is_svg_ws_byte(mvs_lu_bytes[mvs_lu_i]) then
                    break
                end
                set mvs_lu_i to mvs_lu_i + 1
            end
            if mvs_lu_i >= mvs_lu_total then
                break
            end
            set mvs_lu_token_bytes to []
            while mvs_lu_i < mvs_lu_total
                if _is_svg_ws_byte(mvs_lu_bytes[mvs_lu_i]) then
                    break
                end
                append("mvs_lu_token_bytes", mvs_lu_bytes[mvs_lu_i])
                set mvs_lu_i to mvs_lu_i + 1
            end
            set mvs_lu_token to bytes.text(mvs_lu_token_bytes)
            if not starts_with(lowercase(mvs_lu_token), "url(#") or not ends_with(mvs_lu_token, ")") then
                _fail(label + " only permits 'none' or local url(#id) references")
            end
            if length(mvs_lu_token) > 70 then
                _fail(label + " local url(#id) reference is too long")
            end
            set mvs_lu_id to text.slice(mvs_lu_token, 5, length(mvs_lu_token) - 6)
            if not _valid_svg_id_text(mvs_lu_id) then
                _fail(label + " local url(#id) reference has an invalid id")
            end
            set mvs_lu_count to mvs_lu_count + 1
            if mvs_lu_count > max_refs then
                _fail(label + " exceeds the maximum of " + to_text(max_refs) + " local url references")
            end
        end
        if mvs_lu_count is 0 then
            _fail(label + " must contain a local url(#id) reference")
        end
        give back yes
    end
    to _validate_cursor_semantic(value, label)
        if _byte_length(value) > SVG_MAX_CURSOR_BYTES then
            _fail(label + " exceeds the maximum cursor length of " + to_text(SVG_MAX_CURSOR_BYTES) + " bytes")
        end
        set mvs_cur_trimmed to trim(value)
        if lowercase(mvs_cur_trimmed) is in SVG_CURSOR_KEYWORDS then
            give back yes
        end
        _validate_local_url_references(mvs_cur_trimmed, label, 1, no)
        give back yes
    end
    to _validate_stroke_dasharray_semantic(value, label)
        set mvs_da_trimmed to trim(value)
        if lowercase(mvs_da_trimmed) is "none" then
            give back yes
        end
        if _byte_length(value) > SVG_MAX_HAZARD_ATTR_BYTES then
            _fail(label + " exceeds the maximum semantic attribute length of " + to_text(SVG_MAX_HAZARD_ATTR_BYTES) + " bytes")
        end
        set mvs_da_numbers to _parse_svg_number_list(value, label, SVG_MAX_DASH_ENTRIES, SVG_MAX_SEMANTIC_NUMBER, yes)
        for each mvs_da_num in mvs_da_numbers
            if mvs_da_num < 0 then
                _fail(label + " must not contain negative dash lengths")
            end
        end
        give back yes
    end
    to _validate_points_semantic(value, label)
        if _byte_length(value) > SVG_MAX_HAZARD_ATTR_BYTES then
            _fail(label + " exceeds the maximum semantic attribute length of " + to_text(SVG_MAX_HAZARD_ATTR_BYTES) + " bytes")
        end
        set mvs_pts_numbers to _parse_svg_number_list(value, label, SVG_MAX_POINTS_NUMBERS, SVG_MAX_SEMANTIC_NUMBER, no)
        if length(mvs_pts_numbers) < 2 or (length(mvs_pts_numbers) % 2) is not 0 then
            _fail(label + " must contain an even number of coordinates with at least one point")
        end
        give back yes
    end
    to _is_path_command_byte(byte)
        set mvs_pc_char to bytes.text([byte])
        if contains("MmZzLlHhVvCcSsQqTtAa", mvs_pc_char) then
            give back yes
        end
        give back no
    end
    to _is_number_token_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte is 43 or byte is 45 or byte is 46 or byte is 101 or byte is 69 then
            give back yes
        end
        give back no
    end
    to _path_command_arity(cmd)
        set mvs_pca_lower to lowercase(cmd)
        if mvs_pca_lower is "z" then
            give back 0
        end
        if mvs_pca_lower is "m" or mvs_pca_lower is "l" or mvs_pca_lower is "t" then
            give back 2
        end
        if mvs_pca_lower is "h" or mvs_pca_lower is "v" then
            give back 1
        end
        if mvs_pca_lower is "s" or mvs_pca_lower is "q" then
            give back 4
        end
        if mvs_pca_lower is "c" then
            give back 6
        end
        if mvs_pca_lower is "a" then
            give back 7
        end
        give back -1
    end
    to _validate_path_data_semantic(value, label)
        if _byte_length(value) > SVG_MAX_PATH_BYTES then
            _fail(label + " exceeds the maximum path data length of " + to_text(SVG_MAX_PATH_BYTES) + " bytes")
        end
        set mvs_path_src to bytes.from_text(trim(value))
        set mvs_path_total to length(mvs_path_src)
        if mvs_path_total is 0 then
            _fail(label + " must not be empty")
        end
        set mvs_path_i to 0
        set mvs_path_commands to 0
        set mvs_path_numbers to 0
        set mvs_path_arity to -1
        set mvs_path_cmd to ""
        set mvs_path_since_cmd to 0
        set mvs_path_last_was_number to no
        while mvs_path_i < mvs_path_total
            set mvs_path_b to mvs_path_src[mvs_path_i]
            if _is_svg_ws_byte(mvs_path_b) then
                set mvs_path_i to mvs_path_i + 1
            else if mvs_path_b is 44 then
                if not mvs_path_last_was_number then
                    _fail(label + " contains an invalid comma separator")
                end
                set mvs_path_i to mvs_path_i + 1
                while mvs_path_i < mvs_path_total
                    if not _is_svg_ws_byte(mvs_path_src[mvs_path_i]) then
                        break
                    end
                    set mvs_path_i to mvs_path_i + 1
                end
                if mvs_path_i >= mvs_path_total then
                    _fail(label + " contains an invalid comma separator")
                end
                if not _is_number_token_byte(mvs_path_src[mvs_path_i]) then
                    _fail(label + " contains an invalid comma separator")
                end
            else if _is_path_command_byte(mvs_path_b) then
                if mvs_path_arity >= 0 then
                    if mvs_path_arity is 0 then
                        if mvs_path_since_cmd is not 0 then
                            _fail(label + " command '" + mvs_path_cmd + "' has an invalid number of coordinates")
                        end
                    else if mvs_path_since_cmd < mvs_path_arity or (mvs_path_since_cmd % mvs_path_arity) is not 0 then
                        _fail(label + " command '" + mvs_path_cmd + "' has an invalid number of coordinates")
                    end
                end
                set mvs_path_cmd to bytes.text([mvs_path_b])
                if mvs_path_commands is 0 and mvs_path_cmd is not "M" and mvs_path_cmd is not "m" then
                    _fail(label + " must begin with a moveto command")
                end
                set mvs_path_arity to _path_command_arity(mvs_path_cmd)
                if mvs_path_arity < 0 then
                    _fail(label + " contains an unsupported path command")
                end
                set mvs_path_commands to mvs_path_commands + 1
                if mvs_path_commands > SVG_MAX_PATH_COMMANDS then
                    _fail(label + " exceeds the maximum of " + to_text(SVG_MAX_PATH_COMMANDS) + " path commands")
                end
                set mvs_path_since_cmd to 0
                set mvs_path_last_was_number to no
                set mvs_path_i to mvs_path_i + 1
            else if _is_number_token_byte(mvs_path_b) then
                if mvs_path_arity < 0 then
                    _fail(label + " must begin with a moveto command")
                end
                if mvs_path_arity is 0 then
                    _fail(label + " command '" + mvs_path_cmd + "' must not be followed by coordinates")
                end
                set mvs_path_token_bytes to []
                while mvs_path_i < mvs_path_total
                    set mvs_path_nb to mvs_path_src[mvs_path_i]
                    if _is_svg_ws_byte(mvs_path_nb) or mvs_path_nb is 44 or _is_path_command_byte(mvs_path_nb) or not _is_number_token_byte(mvs_path_nb) then
                        break
                    end
                    if (mvs_path_nb is 43 or mvs_path_nb is 45) and length(mvs_path_token_bytes) > 0 then
                        set mvs_path_prev to mvs_path_token_bytes[length(mvs_path_token_bytes) - 1]
                        if mvs_path_prev is not 101 and mvs_path_prev is not 69 then
                            break
                        end
                    end
                    append("mvs_path_token_bytes", mvs_path_nb)
                    set mvs_path_i to mvs_path_i + 1
                end
                set mvs_path_token to bytes.text(mvs_path_token_bytes)
                set mvs_path_num to _parse_number_token(mvs_path_token, label)
                if math.abs(mvs_path_num) > SVG_MAX_PATH_COORDINATE then
                    _fail(label + " coordinate exceeds the maximum magnitude of " + to_text(SVG_MAX_PATH_COORDINATE))
                end
                set mvs_path_numbers to mvs_path_numbers + 1
                if mvs_path_numbers > SVG_MAX_PATH_NUMBERS then
                    _fail(label + " exceeds the maximum of " + to_text(SVG_MAX_PATH_NUMBERS) + " path coordinates")
                end
                set mvs_path_since_cmd to mvs_path_since_cmd + 1
                set mvs_path_arg_index to (mvs_path_since_cmd - 1) % mvs_path_arity
                if lowercase(mvs_path_cmd) is "a" and (mvs_path_arg_index is 3 or mvs_path_arg_index is 4) then
                    if mvs_path_num is not 0 and mvs_path_num is not 1 then
                        _fail(label + " arc flags must be 0 or 1")
                    end
                end
                set mvs_path_last_was_number to yes
            else
                _fail(label + " contains an invalid path data token")
            end
        end
        if mvs_path_commands is 0 or mvs_path_numbers is 0 then
            _fail(label + " must contain at least one command and coordinate")
        end
        if mvs_path_arity is 0 then
            if mvs_path_since_cmd is not 0 then
                _fail(label + " command '" + mvs_path_cmd + "' has an invalid number of coordinates")
            end
        else if mvs_path_since_cmd < mvs_path_arity or (mvs_path_since_cmd % mvs_path_arity) is not 0 then
            _fail(label + " command '" + mvs_path_cmd + "' has an invalid number of coordinates")
        end
        give back yes
    end
    to _validate_transform_semantic(value, label)
        if _byte_length(value) > SVG_MAX_TRANSFORM_BYTES then
            _fail(label + " exceeds the maximum transform length of " + to_text(SVG_MAX_TRANSFORM_BYTES) + " bytes")
        end
        set mvs_tr_src to bytes.from_text(trim(value))
        set mvs_tr_total to length(mvs_tr_src)
        if mvs_tr_total is 0 then
            _fail(label + " must not be empty")
        end
        set mvs_tr_i to 0
        set mvs_tr_count to 0
        while mvs_tr_i < mvs_tr_total
            while mvs_tr_i < mvs_tr_total
                if not _is_svg_ws_byte(mvs_tr_src[mvs_tr_i]) then
                    break
                end
                set mvs_tr_i to mvs_tr_i + 1
            end
            if mvs_tr_i >= mvs_tr_total then
                break
            end
            set mvs_tr_name_bytes to []
            while mvs_tr_i < mvs_tr_total
                if not _is_ascii_letter_byte(mvs_tr_src[mvs_tr_i]) then
                    break
                end
                append("mvs_tr_name_bytes", mvs_tr_src[mvs_tr_i])
                set mvs_tr_i to mvs_tr_i + 1
            end
            if length(mvs_tr_name_bytes) is 0 then
                _fail(label + " contains an invalid transform function")
            end
            set mvs_tr_name to bytes.text(mvs_tr_name_bytes)
            while mvs_tr_i < mvs_tr_total
                if not _is_svg_ws_byte(mvs_tr_src[mvs_tr_i]) then
                    break
                end
                set mvs_tr_i to mvs_tr_i + 1
            end
            if mvs_tr_i >= mvs_tr_total then
                _fail(label + " transform function must be followed by '('")
            end
            if mvs_tr_src[mvs_tr_i] is not 40 then
                _fail(label + " transform function must be followed by '('")
            end
            set mvs_tr_i to mvs_tr_i + 1
            set mvs_tr_args_bytes to []
            while mvs_tr_i < mvs_tr_total
                set mvs_tr_args_b to mvs_tr_src[mvs_tr_i]
                if mvs_tr_args_b is 41 then
                    break
                end
                if mvs_tr_args_b is 40 then
                    _fail(label + " transform functions must not be nested")
                end
                append("mvs_tr_args_bytes", mvs_tr_args_b)
                set mvs_tr_i to mvs_tr_i + 1
            end
            if mvs_tr_i >= mvs_tr_total then
                _fail(label + " transform function is missing ')'")
            end
            set mvs_tr_i to mvs_tr_i + 1
            set mvs_tr_args to _parse_svg_number_list(bytes.text(mvs_tr_args_bytes), label, 6, SVG_MAX_SEMANTIC_NUMBER, no)
            set mvs_tr_argc to length(mvs_tr_args)
            if mvs_tr_name is "matrix" then
                if mvs_tr_argc is not 6 then
                    _fail(label + " matrix() requires 6 numbers")
                end
            else if mvs_tr_name is "translate" or mvs_tr_name is "scale" then
                if mvs_tr_argc < 1 or mvs_tr_argc > 2 then
                    _fail(label + " " + mvs_tr_name + "() requires 1 or 2 numbers")
                end
            else if mvs_tr_name is "rotate" then
                if mvs_tr_argc is not 1 and mvs_tr_argc is not 3 then
                    _fail(label + " rotate() requires 1 or 3 numbers")
                end
            else if mvs_tr_name is "skewX" or mvs_tr_name is "skewY" then
                if mvs_tr_argc is not 1 then
                    _fail(label + " " + mvs_tr_name + "() requires 1 number")
                end
            else
                _fail(label + " contains an unsupported transform function '" + mvs_tr_name + "'")
            end
            set mvs_tr_count to mvs_tr_count + 1
            if mvs_tr_count > SVG_MAX_TRANSFORM_FUNCTIONS then
                _fail(label + " exceeds the maximum of " + to_text(SVG_MAX_TRANSFORM_FUNCTIONS) + " transform functions")
            end
            set mvs_tr_had_ws to no
            while mvs_tr_i < mvs_tr_total
                if not _is_svg_ws_byte(mvs_tr_src[mvs_tr_i]) then
                    break
                end
                set mvs_tr_had_ws to yes
                set mvs_tr_i to mvs_tr_i + 1
            end
            if mvs_tr_i < mvs_tr_total then
                if mvs_tr_src[mvs_tr_i] is 44 then
                    set mvs_tr_i to mvs_tr_i + 1
                    while mvs_tr_i < mvs_tr_total
                        if not _is_svg_ws_byte(mvs_tr_src[mvs_tr_i]) then
                            break
                        end
                        set mvs_tr_i to mvs_tr_i + 1
                    end
                    if mvs_tr_i >= mvs_tr_total then
                        _fail(label + " contains a trailing transform separator")
                    end
                else if not mvs_tr_had_ws then
                    _fail(label + " transform functions must be separated by whitespace or a comma")
                end
            end
        end
        if mvs_tr_count is 0 then
            _fail(label + " must contain at least one transform function")
        end
        give back yes
    end
    to _is_hazard_text_only_attr(name)
        if name is "filter" or name is "clip-path" or name is "mask" or name is "marker" or name is "marker-start" or name is "marker-mid" or name is "marker-end" then
            give back yes
        end
        if name is "transform" or name is "transform-origin" or name is "d" or name is "points" or name is "stroke-dasharray" or name is "cursor" then
            give back yes
        end
        give back no
    end
    to _validate_attr_semantics(name, value, label)
        set mvs_sem_trimmed to trim(value)
        if name is "filter" then
            _validate_local_url_references(value, label + " attribute '" + name + "'", SVG_MAX_FILTER_REFERENCES, yes)
        else if name is "clip-path" or name is "mask" or name is "marker" or name is "marker-start" or name is "marker-mid" or name is "marker-end" then
            _validate_local_url_references(value, label + " attribute '" + name + "'", 1, yes)
        else if name is "transform" then
            _validate_transform_semantic(value, label + " attribute '" + name + "'")
        else if name is "transform-origin" then
            if _byte_length(value) > SVG_MAX_CURSOR_BYTES then
                _fail(label + " attribute '" + name + "' exceeds the maximum semantic length")
            end
            if contains(mvs_sem_trimmed, "(") or contains(mvs_sem_trimmed, ")") then
                _fail(label + " attribute '" + name + "' contains a disallowed transform-origin function")
            end
        else if name is "d" then
            _validate_path_data_semantic(value, label + " attribute '" + name + "'")
        else if name is "points" then
            _validate_points_semantic(value, label + " attribute '" + name + "'")
        else if name is "stroke-dasharray" then
            _validate_stroke_dasharray_semantic(value, label + " attribute '" + name + "'")
        else if name is "cursor" then
            _validate_cursor_semantic(value, label + " attribute '" + name + "'")
        end
        give back value
    end
    to _normalize_attr_value(value, name, label)
        if value is nothing then
            give back nothing
        end
        if type_of(value) is "yes/no" then
            if _is_hazard_text_only_attr(name) then
                _fail(label + "." + name + " must be text for this attribute")
            end
            give back value
        end
        if is_number(value) then
            _require_number(value, label + "." + name)
            if _is_hazard_text_only_attr(name) then
                _fail(label + "." + name + " must be text for this attribute")
            end
            give back value
        end
        if is_text(value) then
            if length(value) > SVG_MAX_ATTR_VALUE then
                _fail(label + "." + name + " exceeds the maximum attribute value length of " + to_text(SVG_MAX_ATTR_VALUE))
            end
            _validate_xml_text(value, label + "." + name)
            if _byte_length(value) > SVG_MAX_ATTR_VALUE then
                _fail(label + "." + name + " exceeds the maximum attribute value length of " + to_text(SVG_MAX_ATTR_VALUE))
            end
            set mvs_policy_value to _validate_attr_policy(name, value, label)
            _validate_attr_semantics(name, mvs_policy_value, label)
            give back mvs_policy_value
        end
        _fail(label + "." + name + " must be text, a finite number, yes/no, or nothing")
        give back nothing
    end
    to _skip_name(skip_names, name)
        if not is_list(skip_names) then
            give back no
        end
        set mvs_target to lowercase(text.replace(to_text(name), "_", "-"))
        if mvs_target is in skip_names then
            give back yes
        end
        give back text.replace(mvs_target, "-", "_") is in skip_names
    end
    to _normalize_attrs(record, label, skip_names)
        if record is nothing then
            give back {}
        end
        if not is_record(record) then
            _fail(label + " must be a record")
        end
        set mvs_record_keys to keys(record)
        if length(mvs_record_keys) > SVG_MAX_ATTRS then
            _fail(label + " exceeds the maximum attribute count of " + to_text(SVG_MAX_ATTRS))
        end
        set mvs_out_names to []
        set mvs_out_values to []
        set mvs_seen_names to []
        for each mvs_key in mvs_record_keys
            set mvs_name to _canonical_attr_name(mvs_key, label)
            if mvs_name is in mvs_seen_names then
                _fail(label + " contains duplicate normalized attribute '" + mvs_name + "'")
            end
            append("mvs_seen_names", mvs_name)
            if not _skip_name(skip_names, mvs_name) then
                set mvs_raw_value to collections.field(record, mvs_key)
                set mvs_value to _normalize_attr_value(mvs_raw_value, mvs_name, label)
                if starts_with(mvs_name, "on") and length(mvs_name) > 2 then
                    _fail(label + " event-handler attribute '" + mvs_name + "' is not allowed")
                end
                if not _is_safe_attr_name(mvs_name) then
                    _fail(label + " attribute '" + mvs_name + "' is not in the safe SVG allowlist")
                end
                append("mvs_out_names", mvs_name)
                append("mvs_out_values", mvs_value)
            end
        end
        give back collections.namedtuple(mvs_out_names, mvs_out_values)
    end
    to _attr_text(key, value, max_bytes)
        set mvs_attr_name to _canonical_attr_name(key, "rendered SVG")
        if starts_with(lowercase(mvs_attr_name), "on") and length(mvs_attr_name) > 2 then
            _fail("rendered SVG event-handler attribute '" + mvs_attr_name + "' is not allowed")
        end
        if not _is_safe_attr_name(mvs_attr_name) then
            _fail("rendered SVG attribute '" + mvs_attr_name + "' is not in the safe SVG allowlist")
        end
        if value is nothing then
            give back ""
        end
        set mvs_normalized to _normalize_attr_value(value, mvs_attr_name, "rendered SVG")
        if mvs_normalized is nothing then
            give back ""
        end
        set mvs_value to ""
        if type_of(mvs_normalized) is "yes/no" then
            if mvs_normalized is yes then
                set mvs_value to "true"
            else
                set mvs_value to "false"
            end
        else if is_number(mvs_normalized) then
            set mvs_value to _format_number(mvs_normalized)
        else if is_text(mvs_normalized) then
            set mvs_value to mvs_normalized
        else
            _fail("attribute '" + mvs_attr_name + "' has an unsupported value type")
        end
        set mvs_prefix to " " + mvs_attr_name + "=\""
        set mvs_total_size to _byte_length(mvs_prefix) + _escaped_byte_length(mvs_value) + 1
        if max_bytes is not nothing then
            if mvs_total_size > max_bytes then
                _fail_output_size()
            end
        end
        give back mvs_prefix + _escape_validated(mvs_value) + "\""
    end
    to _options_attrs(options, skip_names, max_bytes)
        set mvs_out to ""
        if options is nothing then
            give back mvs_out
        end
        if not is_record(options) then
            _fail("attribute options must be a record")
        end
        set mvs_record_keys to keys(options)
        if length(mvs_record_keys) > SVG_MAX_ATTRS then
            _fail("rendered attributes exceeds the maximum attribute count of " + to_text(SVG_MAX_ATTRS))
        end
        set mvs_seen_names to []
        set mvs_used to 0
        for each mvs_key in mvs_record_keys
            set mvs_name to _canonical_attr_name(mvs_key, "rendered attributes")
            if mvs_name is in mvs_seen_names then
                _fail("rendered attributes contains duplicate normalized attribute '" + mvs_name + "'")
            end
            append("mvs_seen_names", mvs_name)
            if not _skip_name(skip_names, mvs_name) then
                set mvs_remaining to nothing
                if max_bytes is not nothing then
                    set mvs_remaining to max_bytes - mvs_used
                    if mvs_remaining < 0 then
                        _fail_output_size()
                    end
                end
                set mvs_attr_chunk to _attr_text(mvs_key, collections.field(options, mvs_key), mvs_remaining)
                set mvs_chunk_size to _byte_length(mvs_attr_chunk)
                if max_bytes is not nothing then
                    if mvs_used + mvs_chunk_size > max_bytes then
                        _fail_output_size()
                    end
                end
                set mvs_out to mvs_out + mvs_attr_chunk
                set mvs_used to mvs_used + mvs_chunk_size
            end
        end
        give back mvs_out
    end
    to _require_positive(value, label)
        _require_number(value, label)
        if value <= 0 then
            _fail(label + " must be greater than zero")
        end
        // A positive value that rounds to "0" would produce invalid zero-sized
        // root geometry or a viewBox that this serializer itself rejects.
        // Values at or above one always serialize as nonzero, so the expensive
        // decimal normalization is only needed for sub-unit magnitudes.
        if value < 1 then
            if _format_number(value) is "0" then
                _fail(label + " is too small and would serialize as zero")
            end
        end
        give back value
    end
    to _require_non_negative(value, label)
        _require_number(value, label)
        if value < 0 then
            _fail(label + " must not be negative")
        end
        give back value
    end
    to _validate_title(value)
        if value is nothing then
            give back nothing
        end
        if not is_text(value) then
            _fail("canvas title must be text or nothing")
        end
        if length(value) > SVG_MAX_TITLE then
            _fail("canvas title exceeds the maximum length of " + to_text(SVG_MAX_TITLE))
        end
        _validate_xml_text(value, "canvas title")
        if _byte_length(value) > SVG_MAX_TITLE then
            _fail("canvas title exceeds the maximum length of " + to_text(SVG_MAX_TITLE))
        end
        give back value
    end
    to _estimate_value_bytes(value)
        if value is nothing then
            give back 0
        end
        if is_text(value) then
            give back _byte_length(value)
        end
        if is_number(value) then
            if not _is_finite(value) then
                _fail("retained scene contains a non-finite number")
            end
            give back 24
        end
        if type_of(value) is "yes/no" then
            give back 8
        end
        _fail("retained scene contains an unsupported nested or composite value")
        give back 0
    end
    to _estimate_attrs_bytes(record)
        if record is nothing then
            give back 0
        end
        if not is_record(record) then
            _fail("retained scene attributes must be a record")
        end
        set mvs_est_keys to keys(record)
        if length(mvs_est_keys) > SVG_MAX_ATTRS then
            _fail("retained scene attributes exceeds the maximum attribute count of " + to_text(SVG_MAX_ATTRS))
        end
        set mvs_est_total to length(mvs_est_keys) * 4
        if mvs_est_total > SVG_MAX_SCENE_BYTES then
            _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
        end
        for each mvs_est_key in mvs_est_keys
            if not is_text(mvs_est_key) then
                _fail("retained scene attribute names must be text")
            end
            if length(mvs_est_key) is 0 or length(mvs_est_key) > SVG_MAX_ATTR_NAME then
                _fail("retained scene attribute names have an invalid length")
            end
            set mvs_est_key_bytes to bytes.from_text(mvs_est_key)
            if length(mvs_est_key_bytes) is 0 or length(mvs_est_key_bytes) > SVG_MAX_ATTR_NAME then
                _fail("retained scene attribute names have an invalid length")
            end
            set mvs_est_total to mvs_est_total + length(mvs_est_key_bytes) + 4
            set mvs_est_value to collections.field(record, mvs_est_key)
            if is_text(mvs_est_value) then
                if length(mvs_est_value) > SVG_MAX_ATTR_VALUE then
                    _fail("retained scene attribute value exceeds the maximum attribute value length of " + to_text(SVG_MAX_ATTR_VALUE))
                end
                set mvs_est_value_bytes to bytes.from_text(mvs_est_value)
                if length(mvs_est_value_bytes) > SVG_MAX_ATTR_VALUE then
                    _fail("retained scene attribute value exceeds the maximum attribute value length of " + to_text(SVG_MAX_ATTR_VALUE))
                end
                set mvs_est_total to mvs_est_total + length(mvs_est_value_bytes)
            else if mvs_est_value is nothing then
                set mvs_est_total to mvs_est_total
            else if is_number(mvs_est_value) then
                if not _is_finite(mvs_est_value) then
                    _fail("retained scene contains a non-finite number")
                end
                set mvs_est_total to mvs_est_total + 24
            else if type_of(mvs_est_value) is "yes/no" then
                set mvs_est_total to mvs_est_total + 8
            else
                _fail("retained scene contains an unsupported nested or composite value")
            end
            if mvs_est_total > SVG_MAX_SCENE_BYTES then
                _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
            end
        end
        give back mvs_est_total
    end
    to _shape_allowed_fields(kind)
        if kind is "rect" then
            give back ["kind", "x", "y", "width", "height", "w", "h", "options"]
        end
        if kind is "circle" then
            give back ["kind", "cx", "cy", "x", "y", "r", "radius", "options"]
        end
        if kind is "line" then
            give back ["kind", "x1", "y1", "x2", "y2", "from_x", "from_y", "to_x", "to_y", "options"]
        end
        give back []
    end
    to _shape_skip_names(kind)
        if kind is "rect" then
            give back ["kind", "x", "y", "width", "height", "w", "h"]
        end
        if kind is "circle" then
            give back ["kind", "cx", "cy", "x", "y", "r", "radius"]
        end
        give back ["kind", "x1", "y1", "x2", "y2", "from_x", "from_y", "to_x", "to_y"]
    end
    to _field_in_keys(record, record_keys, key, fallback)
        if key is in record_keys then
            give back collections.field(record, key)
        end
        give back fallback
    end
    to _record_keys_bounded(record, label, max_keys)
        if not is_record(record) then
            _fail(label + " must be a record")
        end
        set mvs_rkb_keys to keys(record)
        if length(mvs_rkb_keys) > max_keys then
            _fail(label + " exceeds the maximum field count of " + to_text(max_keys))
        end
        for each mvs_rkb_key in mvs_rkb_keys
            if not is_text(mvs_rkb_key) then
                _fail(label + " field names must be text")
            end
            _require_error_safe_text(mvs_rkb_key, label + " field name", SVG_MAX_ATTR_NAME)
        end
        give back mvs_rkb_keys
    end
    to _field_from_aliases_in_keys(record, record_keys, aliases, fallback, label)
        set mvs_found to no
        set mvs_value to fallback
        for each mvs_alias in aliases
            if mvs_alias is in record_keys then
                if mvs_found then
                    _fail(label + " must not combine conflicting aliases")
                end
                set mvs_found to yes
                set mvs_value to collections.field(record, mvs_alias)
            end
        end
        give back mvs_value
    end
    to _field_from_aliases(record, aliases, fallback, label)
        if is_record(record) then
            set mvs_record_keys to keys(record)
            give back _field_from_aliases_in_keys(record, mvs_record_keys, aliases, fallback, label)
        end
        give back fallback
    end
    to _validate_shape_storage_safe(shape)
        if not is_record(shape) then
            _fail("canvas shape entries must be records")
        end
        set mvs_vss_kind to _field(shape, "kind", nothing)
        if not is_text(mvs_vss_kind) then
            _fail("shape kind must be text")
        end
        _require_error_safe_text(mvs_vss_kind, "shape kind", SVG_MAX_ATTR_NAME)
        if mvs_vss_kind is not "rect" and mvs_vss_kind is not "circle" and mvs_vss_kind is not "line" then
            _fail("unsupported shape kind '" + mvs_vss_kind + "'")
        end
        set mvs_vss_allowed to _shape_allowed_fields(mvs_vss_kind)
        set mvs_vss_skip_names to _shape_skip_names(mvs_vss_kind)
        set mvs_vss_keys to keys(shape)
        if length(mvs_vss_keys) > length(mvs_vss_allowed) then
            _fail("shape contains too many fields")
        end
        for each mvs_vss_key in mvs_vss_keys
            if not is_text(mvs_vss_key) then
                _fail("shape field names must be text")
            end
            _require_error_safe_text(mvs_vss_key, "shape field name", SVG_MAX_ATTR_NAME)
            if not (mvs_vss_key is in mvs_vss_allowed) then
                _fail("shape field '" + mvs_vss_key + "' is not allowed for " + mvs_vss_kind)
            end
            set mvs_vss_value to collections.field(shape, mvs_vss_key)
            if mvs_vss_key is "options" then
                if mvs_vss_value is not nothing then
                    if not is_record(mvs_vss_value) then
                        _fail(mvs_vss_kind + " options must be a record")
                    end
                    set mvs_vss_opt_keys to keys(mvs_vss_value)
                    if length(mvs_vss_opt_keys) > SVG_MAX_ATTRS then
                        _fail(mvs_vss_kind + " options exceeds the maximum attribute count of " + to_text(SVG_MAX_ATTRS))
                    end
                    set mvs_vss_seen_names to []
                    for each mvs_vss_opt_key in mvs_vss_opt_keys
                        if not is_text(mvs_vss_opt_key) then
                            _fail(mvs_vss_kind + " option names must be text")
                        end
                        _require_error_safe_text(mvs_vss_opt_key, mvs_vss_kind + " option name", SVG_MAX_ATTR_NAME)
                        set mvs_vss_opt_name to _canonical_attr_name(mvs_vss_opt_key, mvs_vss_kind + " options")
                        if mvs_vss_opt_name is in mvs_vss_seen_names then
                            _fail(mvs_vss_kind + " options contains duplicate normalized attribute '" + mvs_vss_opt_name + "'")
                        end
                        append("mvs_vss_seen_names", mvs_vss_opt_name)
                        if not _skip_name(mvs_vss_skip_names, mvs_vss_opt_name) then
                            if starts_with(lowercase(mvs_vss_opt_name), "on") and length(mvs_vss_opt_name) > 2 then
                                _fail(mvs_vss_kind + " options event-handler attribute '" + mvs_vss_opt_name + "' is not allowed")
                            end
                            if not _is_safe_attr_name(mvs_vss_opt_name) then
                                _fail(mvs_vss_kind + " options attribute '" + mvs_vss_opt_name + "' is not in the safe SVG allowlist")
                            end
                        end
                        set mvs_vss_opt_value to collections.field(mvs_vss_value, mvs_vss_opt_key)
                        if not _skip_name(mvs_vss_skip_names, mvs_vss_opt_name) then
                            set mvs_vss_normalized to _normalize_attr_value(mvs_vss_opt_value, mvs_vss_opt_name, mvs_vss_kind + " options")
                        else if mvs_vss_opt_value is not nothing and not is_number(mvs_vss_opt_value) and type_of(mvs_vss_opt_value) is not "yes/no" and not is_text(mvs_vss_opt_value) then
                            _fail(mvs_vss_kind + " option values must be text, a finite number, yes/no, or nothing")
                        else if is_text(mvs_vss_opt_value) then
                            if length(mvs_vss_opt_value) > SVG_MAX_ATTR_VALUE then
                                _fail(mvs_vss_kind + " option value exceeds the maximum attribute value length of " + to_text(SVG_MAX_ATTR_VALUE))
                            end
                            if _byte_length(mvs_vss_opt_value) > SVG_MAX_ATTR_VALUE then
                                _fail(mvs_vss_kind + " option value exceeds the maximum attribute value length of " + to_text(SVG_MAX_ATTR_VALUE))
                            end
                            _validate_xml_text(mvs_vss_opt_value, mvs_vss_kind + " options")
                        else if is_number(mvs_vss_opt_value) then
                            _require_number(mvs_vss_opt_value, mvs_vss_kind + " options")
                        end
                    end
                end
            else if mvs_vss_key is not "kind" then
                _require_number(mvs_vss_value, mvs_vss_kind + " shape " + mvs_vss_key)
            end
        end
        // Reject hand-built shapes that cannot be rendered: required sizes and
        // endpoints must be present, aliases cannot conflict, and geometric
        // extents must be non-negative just as serialization requires.
        if mvs_vss_kind is "rect" then
            set mvs_vss_x to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["x"], 0, "rect shape x")
            set mvs_vss_y to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["y"], 0, "rect shape y")
            set mvs_vss_w to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["width", "w"], nothing, "rect shape width")
            set mvs_vss_h to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["height", "h"], nothing, "rect shape height")
            _require_number(mvs_vss_x, "rect shape x")
            _require_number(mvs_vss_y, "rect shape y")
            _require_non_negative(mvs_vss_w, "rect shape width")
            _require_non_negative(mvs_vss_h, "rect shape height")
        else if mvs_vss_kind is "circle" then
            set mvs_vss_cx to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["cx", "x"], 0, "circle shape cx")
            set mvs_vss_cy to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["cy", "y"], 0, "circle shape cy")
            set mvs_vss_r to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["r", "radius"], nothing, "circle shape r")
            _require_number(mvs_vss_cx, "circle shape cx")
            _require_number(mvs_vss_cy, "circle shape cy")
            _require_non_negative(mvs_vss_r, "circle shape r")
        else
            set mvs_vss_x1 to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["x1", "from_x"], 0, "line shape x1")
            set mvs_vss_y1 to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["y1", "from_y"], 0, "line shape y1")
            set mvs_vss_x2 to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["x2", "to_x"], nothing, "line shape x2")
            set mvs_vss_y2 to _field_from_aliases_in_keys(shape, mvs_vss_keys, ["y2", "to_y"], nothing, "line shape y2")
            _require_number(mvs_vss_x1, "line shape x1")
            _require_number(mvs_vss_y1, "line shape y1")
            _require_number(mvs_vss_x2, "line shape x2")
            _require_number(mvs_vss_y2, "line shape y2")
        end
        give back yes
    end
    to _validate_shape_storage(shape)
        _validate_shape_storage_safe(shape)
        give back yes
    end
    to _estimate_shape_bytes_validated(shape)
        set mvs_est_total to 160
        for each mvs_est_key in keys(shape)
            set mvs_est_value to collections.field(shape, mvs_est_key)
            set mvs_est_total to mvs_est_total + _byte_length(mvs_est_key) + 4
            if mvs_est_key is "options" then
                set mvs_est_total to mvs_est_total + _estimate_attrs_bytes(mvs_est_value)
            else if mvs_est_key is "kind" then
                set mvs_est_total to mvs_est_total + _byte_length(mvs_est_value)
            else
                set mvs_est_total to mvs_est_total + _estimate_value_bytes(mvs_est_value)
            end
        end
        give back mvs_est_total
    end
    to _estimate_shape_bytes(shape)
        _validate_shape_storage(shape)
        give back _estimate_shape_bytes_validated(shape)
    end
    to _estimate_canvas_bytes(canvas)
        if not is_record(canvas) then
            give back 0
        end
        set mvs_est_total to 128
        if _has_field(canvas, "attributes") then
            set mvs_est_total to mvs_est_total + _estimate_attrs_bytes(_field(canvas, "attributes", nothing))
        end
        if _has_field(canvas, "title") then
            set mvs_est_total to mvs_est_total + _estimate_value_bytes(_field(canvas, "title", nothing))
        end
        if mvs_est_total > SVG_MAX_SCENE_BYTES then
            _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
        end
        if _has_field(canvas, "shapes") then
            if is_list(canvas.shapes) then
                for each mvs_est_shape in canvas.shapes
                    set mvs_est_total to mvs_est_total + _estimate_shape_bytes(mvs_est_shape)
                    if mvs_est_total > SVG_MAX_SCENE_BYTES then
                        _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
                    end
                end
            end
        end
        if _has_field(canvas, "elements") then
            if is_list(canvas.elements) then
                set mvs_est_total to mvs_est_total + length(canvas.elements) * 8
                if mvs_est_total > SVG_MAX_SCENE_BYTES then
                    _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
                end
            end
        end
        give back mvs_est_total
    end
    to _require_scene_budget(canvas)
        set mvs_est_scene to _estimate_canvas_bytes(canvas)
        if mvs_est_scene > SVG_MAX_SCENE_BYTES then
            _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
        end
        give back mvs_est_scene
    end
    to _require_canvas_elements(canvas, check_contents)
        if not _has_field(canvas, "elements") then
            give back yes
        end
        set mvs_elements to collections.field(canvas, "elements")
        if not is_list(mvs_elements) then
            _fail("canvas elements must be a list")
        end
        if length(mvs_elements) > SVG_MAX_SHAPES then
            _fail("canvas elements count exceeds the maximum of " + to_text(SVG_MAX_SHAPES))
        end
        if length(mvs_elements) is not length(canvas.shapes) then
            _fail("canvas elements must mirror canvas shapes")
        end
        if check_contents and mvs_elements is not canvas.shapes then
            _fail("canvas elements must mirror canvas shapes")
        end
        give back yes
    end
    to _view_box_text(value)
        if value is nothing then
            give back nothing
        end
        if is_text(value) then
            if length(value) > SVG_MAX_VIEWBOX then
                _fail("viewBox text exceeds the maximum length of " + to_text(SVG_MAX_VIEWBOX))
            end
            _validate_xml_text(value, "viewBox")
            if _byte_length(value) > SVG_MAX_VIEWBOX then
                _fail("viewBox text exceeds the maximum length of " + to_text(SVG_MAX_VIEWBOX))
            end
            set mvs_trimmed to trim(value)
            if length(mvs_trimmed) is 0 then
                give back nothing
            end
            set mvs_vb_bytes to bytes.from_text(mvs_trimmed)
            set mvs_vb_total to length(mvs_vb_bytes)
            set mvs_vb_tokens to []
            set mvs_vb_token to []
            set mvs_vb_index to 0
            while mvs_vb_index < mvs_vb_total
                set mvs_vb_byte to mvs_vb_bytes[mvs_vb_index]
                if mvs_vb_byte is 32 or mvs_vb_byte is 9 or mvs_vb_byte is 10 or mvs_vb_byte is 13 then
                    if length(mvs_vb_token) > 0 then
                        append("mvs_vb_tokens", bytes.text(mvs_vb_token))
                        set mvs_vb_token to []
                    end
                    set mvs_vb_index to mvs_vb_index + 1
                else if mvs_vb_byte is 44 then
                    if length(mvs_vb_token) > 0 then
                        append("mvs_vb_tokens", bytes.text(mvs_vb_token))
                        set mvs_vb_token to []
                    end
                    if length(mvs_vb_tokens) is 0 then
                        _fail("viewBox text must contain four valid numbers")
                    end
                    set mvs_vb_index to mvs_vb_index + 1
                    while mvs_vb_index < mvs_vb_total
                        set mvs_vb_ws_byte to mvs_vb_bytes[mvs_vb_index]
                        if mvs_vb_ws_byte is not 32 and mvs_vb_ws_byte is not 9 and mvs_vb_ws_byte is not 10 and mvs_vb_ws_byte is not 13 then
                            break
                        end
                        set mvs_vb_index to mvs_vb_index + 1
                    end
                    if mvs_vb_index >= mvs_vb_total then
                        _fail("viewBox text must contain four valid numbers")
                    end
                    if mvs_vb_bytes[mvs_vb_index] is 44 then
                        _fail("viewBox text must contain four valid numbers")
                    end
                else if _is_number_token_byte(mvs_vb_byte) then
                    append("mvs_vb_token", mvs_vb_byte)
                    set mvs_vb_index to mvs_vb_index + 1
                else
                    _fail("viewBox text must contain four valid numbers")
                end
            end
            if length(mvs_vb_token) > 0 then
                append("mvs_vb_tokens", bytes.text(mvs_vb_token))
            end
            if length(mvs_vb_tokens) is not 4 then
                _fail("viewBox text must contain exactly four numbers")
            end
            set mvs_vb_x to _parse_number_token(mvs_vb_tokens[0], "viewBox x")
            set mvs_vb_y to _parse_number_token(mvs_vb_tokens[1], "viewBox y")
            set mvs_vb_w to _require_positive(_parse_number_token(mvs_vb_tokens[2], "viewBox width"), "viewBox width")
            set mvs_vb_h to _require_positive(_parse_number_token(mvs_vb_tokens[3], "viewBox height"), "viewBox height")
            give back _format_number(mvs_vb_x) + " " + _format_number(mvs_vb_y) + " " + _format_number(mvs_vb_w) + " " + _format_number(mvs_vb_h)
        end
        if is_list(value) then
            if length(value) is not 4 then
                _fail("viewBox list must contain four numbers")
            end
            set mvs_vb_x to _require_number(value[0], "viewBox x")
            set mvs_vb_y to _require_number(value[1], "viewBox y")
            set mvs_vb_w to _require_positive(value[2], "viewBox width")
            set mvs_vb_h to _require_positive(value[3], "viewBox height")
            give back _format_number(mvs_vb_x) + " " + _format_number(mvs_vb_y) + " " + _format_number(mvs_vb_w) + " " + _format_number(mvs_vb_h)
        end
        if is_record(value) then
            set mvs_vb_record_keys to _record_keys_bounded(value, "viewBox record", 10)
            set mvs_vb_allowed_keys to ["x", "min_x", "minX", "y", "min_y", "minY", "width", "w", "height", "h"]
            for each mvs_vb_record_key in mvs_vb_record_keys
                if not (mvs_vb_record_key is in mvs_vb_allowed_keys) then
                    _fail("viewBox record contains unknown field '" + mvs_vb_record_key + "'")
                end
            end
            set mvs_vb_x to _field_from_aliases_in_keys(value, mvs_vb_record_keys, ["x", "min_x", "minX"], 0, "viewBox record x")
            set mvs_vb_y to _field_from_aliases_in_keys(value, mvs_vb_record_keys, ["y", "min_y", "minY"], 0, "viewBox record y")
            set mvs_vb_w to _field_from_aliases_in_keys(value, mvs_vb_record_keys, ["width", "w"], nothing, "viewBox record width")
            set mvs_vb_h to _field_from_aliases_in_keys(value, mvs_vb_record_keys, ["height", "h"], nothing, "viewBox record height")
            set mvs_vb_x to _require_number(mvs_vb_x, "viewBox x")
            set mvs_vb_y to _require_number(mvs_vb_y, "viewBox y")
            set mvs_vb_w to _require_positive(mvs_vb_w, "viewBox width")
            set mvs_vb_h to _require_positive(mvs_vb_h, "viewBox height")
            give back _format_number(mvs_vb_x) + " " + _format_number(mvs_vb_y) + " " + _format_number(mvs_vb_w) + " " + _format_number(mvs_vb_h)
        end
        _fail("viewBox must be text, a list of four numbers, or a record")
        give back nothing
    end
    to _canvas_view_box(canvas)
        set mvs_found_any to no
        set mvs_resolved to nothing
        set mvs_previous_raw to nothing
        set mvs_cv_keys to []
        if is_record(canvas) then
            set mvs_cv_keys to keys(canvas)
        end
        for each mvs_alias in ["viewBox", "view_box", "viewbox"]
            if mvs_alias is in mvs_cv_keys then
                set mvs_raw_candidate to collections.field(canvas, mvs_alias)
                if mvs_found_any and mvs_raw_candidate is mvs_previous_raw then
                    // Identical alias spellings resolve to the same canonical
                    // viewBox; avoid reparsing the same value on every append.
                else
                    set mvs_candidate to _view_box_text(mvs_raw_candidate)
                    if not mvs_found_any then
                        set mvs_found_any to yes
                        set mvs_resolved to mvs_candidate
                    else if mvs_candidate is not mvs_resolved then
                        _fail("canvas must not combine conflicting viewBox aliases")
                    end
                    set mvs_previous_raw to mvs_raw_candidate
                end
            end
        end
        give back mvs_resolved
    end
    to _require_canvas(canvas)
        if not is_record(canvas) then
            _fail("canvas must be a record")
        end
        if not _has_field(canvas, "shapes") then
            _fail("canvas is missing shapes")
        end
        if not is_list(canvas.shapes) then
            _fail("canvas shapes must be a list")
        end
        if length(canvas.shapes) > SVG_MAX_SHAPES then
            _fail("canvas shape count exceeds the maximum of " + to_text(SVG_MAX_SHAPES))
        end
        _require_canvas_elements(canvas, yes)
        _require_positive(_field(canvas, "width", nothing), "canvas width")
        _require_positive(_field(canvas, "height", nothing), "canvas height")
        if _has_field(canvas, "attributes") then
            set mvs_canvas_attrs to collections.field(canvas, "attributes")
            if mvs_canvas_attrs is not nothing then
                if not is_record(mvs_canvas_attrs) then
                    _fail("canvas attributes must be a record or nothing")
                end
                _estimate_attrs_bytes(mvs_canvas_attrs)
            end
        end
        if _has_field(canvas, "title") then
            _validate_title(collections.field(canvas, "title"))
        end
        _canvas_view_box(canvas)
        give back canvas
    end
    to _require_canvas_for_append(canvas)
        if not is_record(canvas) then
            _fail("canvas must be a record")
        end
        if not _has_field(canvas, "shapes") then
            _fail("canvas is missing shapes")
        end
        if not is_list(canvas.shapes) then
            _fail("canvas shapes must be a list")
        end
        if length(canvas.shapes) > SVG_MAX_SHAPES then
            _fail("canvas shape count exceeds the maximum of " + to_text(SVG_MAX_SHAPES))
        end
        _require_canvas_elements(canvas, yes)
        set mvs_width to _require_positive(_field(canvas, "width", nothing), "canvas width")
        set mvs_height to _require_positive(_field(canvas, "height", nothing), "canvas height")
        set mvs_title to _validate_title(_field(canvas, "title", nothing))
        set mvs_view_box to _canvas_view_box(canvas)
        if _has_field(canvas, "attributes") then
            set mvs_canvas_attrs_check to collections.field(canvas, "attributes")
            if mvs_canvas_attrs_check is not nothing and not is_record(mvs_canvas_attrs_check) then
                _fail("canvas attributes must be a record or nothing")
            end
        end
        if _has_field(canvas, "_mvs_cache") then
            // Cache-hit fast path: caller dimensions/title/viewBox/elements
            // were validated above, and the opaque token plus private store
            // comparison authenticates shapes, attributes and metadata before
            // cached fingerprints or size are trusted. A bounded-store miss
            // is fully revalidated and HMAC-verified inside cached_state.
            set mvs_rt_cached_state to _MVS_CACHE_RUNTIME.cached_state
            set mvs_cached to mvs_rt_cached_state(canvas, mvs_title, mvs_view_box, mvs_width, mvs_height)
            if mvs_cached is nothing then
                _fail("canvas cache state is invalid")
            end
            give back {attributes: mvs_cached.attributes, scene_bytes: mvs_cached.scene_bytes, shapes_digest: mvs_cached.shapes_digest, shapes_fp: mvs_cached.shapes_fp, shapes_text_fp: mvs_cached.shapes_text_fp, title: mvs_cached.title, view_box: mvs_cached.view_box, width: mvs_cached.width, height: mvs_cached.height, fingerprints: mvs_cached.fingerprints}
        end
        if _has_field(canvas, "attributes") then
            set mvs_canvas_attrs to collections.field(canvas, "attributes")
            if mvs_canvas_attrs is not nothing then
                if not is_record(mvs_canvas_attrs) then
                    _fail("canvas attributes must be a record or nothing")
                end
                _estimate_attrs_bytes(mvs_canvas_attrs)
            end
        end
        set mvs_scene_bytes to _estimate_canvas_bytes(canvas)
        if mvs_scene_bytes > SVG_MAX_SCENE_BYTES then
            _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
        end
        set mvs_attrs to _normalize_attrs(_field(canvas, "attributes", {}), "canvas attributes", ["xmlns", "width", "height", "viewbox", "view-box"])
        set mvs_rt_shapes_pair to _MVS_CACHE_RUNTIME.shapes_fingerprint_pair
        set mvs_shapes_pair to mvs_rt_shapes_pair(canvas.shapes)
        if mvs_shapes_pair is nothing then
            _fail("canvas shapes could not be cached")
        end
        give back {attributes: mvs_attrs, scene_bytes: mvs_scene_bytes, shapes_digest: nothing, shapes_fp: mvs_shapes_pair.shapes_fp, shapes_text_fp: mvs_shapes_pair.shapes_text_fp, title: mvs_title, view_box: mvs_view_box, width: mvs_width, height: mvs_height, fingerprints: nothing}
    end
    to _with_shape(canvas, shape)
        set mvs_state to _require_canvas_for_append(canvas)
        if length(canvas.shapes) >= SVG_MAX_SHAPES then
            _fail("canvas shape count exceeds the maximum of " + to_text(SVG_MAX_SHAPES))
        end
        set mvs_scene_bytes to mvs_state.scene_bytes + _estimate_shape_bytes_validated(shape) + 8
        if mvs_scene_bytes > SVG_MAX_SCENE_BYTES then
            _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
        end
        // Redblue lists and records use copy-on-write value semantics, so
        // appending to each view shares nothing mutable and avoids quadratic
        // deep cloning or re-hashing of the entire retained scene.
        set mvs_rt_shape_fp to _MVS_CACHE_RUNTIME.shape_fingerprint_validated
        set mvs_shape_fp to mvs_rt_shape_fp(shape)
        if mvs_shape_fp is nothing then
            _fail("canvas shapes could not be cached")
        end
        set mvs_rt_extend_fp to _MVS_CACHE_RUNTIME.shapes_extend_fingerprint
        set mvs_shapes_fp to mvs_rt_extend_fp(mvs_state.shapes_fp, mvs_shape_fp)
        if mvs_shapes_fp is nothing then
            _fail("canvas shapes could not be cached")
        end
        set mvs_rt_text_extend_fp to _MVS_CACHE_RUNTIME.shapes_text_extend_fingerprint
        set mvs_shapes_text_fp to mvs_rt_text_extend_fp(mvs_state.shapes_text_fp, mvs_shape_fp)
        if mvs_shapes_text_fp is nothing then
            _fail("canvas shapes could not be cached")
        end
        set mvs_shapes to canvas.shapes
        append("mvs_shapes", shape)
        set mvs_elements to mvs_shapes
        set mvs_rt_make_cache to _MVS_CACHE_RUNTIME.make_cache
        set mvs_cache to mvs_rt_make_cache(mvs_state.attributes, mvs_scene_bytes, mvs_shapes, mvs_shapes_fp, mvs_shapes_text_fp, mvs_state.title, mvs_state.view_box, mvs_state.width, mvs_state.height, mvs_state.fingerprints, mvs_state.shapes_digest, shape)
        give back {width: mvs_state.width, height: mvs_state.height, shapes: mvs_shapes, elements: mvs_elements, viewBox: mvs_state.view_box, view_box: mvs_state.view_box, attributes: mvs_state.attributes, title: mvs_state.title, _mvs_cache: mvs_cache}
    end
    to _validate_canvas_option_keys(options, option_keys, allow_geometry)
        set mvs_view_alias_count to 0
        set mvs_opt_max_keys to 5
        if allow_geometry then
            set mvs_opt_max_keys to 7
        end
        if not is_list(option_keys) then
            _fail("canvas option keys are invalid")
        end
        if length(option_keys) > mvs_opt_max_keys then
            _fail("canvas options exceeds the maximum option count of " + to_text(mvs_opt_max_keys))
        end
        for each mvs_opt_key in option_keys
            if not is_text(mvs_opt_key) then
                _fail("canvas option names must be text")
            end
            _require_error_safe_text(mvs_opt_key, "canvas option name", SVG_MAX_ATTR_NAME)
            if mvs_opt_key is "width" or mvs_opt_key is "height" then
                if not allow_geometry then
                    _fail("canvas options must not include width or height alongside positional dimensions")
                end
            else if mvs_opt_key is not "viewBox" and mvs_opt_key is not "view_box" and mvs_opt_key is not "viewbox" and mvs_opt_key is not "attributes" and mvs_opt_key is not "title" then
                _fail("unknown canvas option '" + mvs_opt_key + "'")
            end
            if mvs_opt_key is "viewBox" or mvs_opt_key is "view_box" or mvs_opt_key is "viewbox" then
                set mvs_view_alias_count to mvs_view_alias_count + 1
            end
        end
        if mvs_view_alias_count > 1 then
            _fail("canvas options must not combine conflicting viewBox aliases")
        end
        give back yes
    end
    to new_canvas(width, height, options)
        set mvs_width to width
        set mvs_height to height
        set mvs_options to options
        set mvs_record_spec to no
        set mvs_option_keys to []
        if is_record(width) then
            if options is not nothing then
                _fail("new_canvas cannot combine a record spec with a separate options argument")
            end
            if height is not nothing then
                _fail("new_canvas record spec does not accept a separate height argument")
            end
            set mvs_options to width
            set mvs_record_spec to yes
            set mvs_option_keys to keys(width)
            if length(mvs_option_keys) > 7 then
                _fail("canvas record spec exceeds the maximum option count of 7")
            end
            _validate_canvas_option_keys(width, mvs_option_keys, yes)
            set mvs_width to _field_in_keys(width, mvs_option_keys, "width", nothing)
            set mvs_height to _field_in_keys(width, mvs_option_keys, "height", nothing)
        else if mvs_options is not nothing and not is_record(mvs_options) then
            _fail("canvas options must be a record or nothing")
        else if is_record(mvs_options) then
            set mvs_option_keys to keys(mvs_options)
            if length(mvs_option_keys) > 5 then
                _fail("canvas options exceeds the maximum option count of 5")
            end
            _validate_canvas_option_keys(mvs_options, mvs_option_keys, no)
        end
        _require_positive(mvs_width, "canvas width")
        _require_positive(mvs_height, "canvas height")
        set mvs_view_box to nothing
        set mvs_attributes to {}
        set mvs_title to nothing
        if is_record(mvs_options) then
            set mvs_view_box to _field_in_keys(mvs_options, mvs_option_keys, "viewBox", _field_in_keys(mvs_options, mvs_option_keys, "view_box", _field_in_keys(mvs_options, mvs_option_keys, "viewbox", nothing)))
            set mvs_attributes to _normalize_attrs(_field_in_keys(mvs_options, mvs_option_keys, "attributes", {}), "canvas attributes", ["xmlns", "width", "height", "viewbox", "view-box"])
            set mvs_title to _validate_title(_field_in_keys(mvs_options, mvs_option_keys, "title", nothing))
        end
        set mvs_view_text to _view_box_text(mvs_view_box)
        set mvs_scene_bytes to _estimate_attrs_bytes(mvs_attributes) + _estimate_value_bytes(mvs_title) + 128
        if mvs_scene_bytes > SVG_MAX_SCENE_BYTES then
            _fail("retained scene size exceeds the maximum of " + to_text(SVG_MAX_SCENE_BYTES) + " bytes")
        end
        set mvs_empty_shapes to []
        set mvs_rt_empty to _MVS_CACHE_RUNTIME.empty_shapes_fingerprint
        set mvs_empty_shapes_fp to mvs_rt_empty()
        if mvs_empty_shapes_fp is nothing then
            _fail("canvas shapes could not be cached")
        end
        set mvs_rt_empty_text to _MVS_CACHE_RUNTIME.empty_shapes_text_fingerprint
        set mvs_empty_shapes_text_fp to mvs_rt_empty_text()
        if mvs_empty_shapes_text_fp is nothing then
            _fail("canvas shapes could not be cached")
        end
        set mvs_rt_make_cache to _MVS_CACHE_RUNTIME.make_cache
        set mvs_cache to mvs_rt_make_cache(mvs_attributes, mvs_scene_bytes, mvs_empty_shapes, mvs_empty_shapes_fp, mvs_empty_shapes_text_fp, mvs_title, mvs_view_text, mvs_width, mvs_height, nothing, nothing, nothing)
        give back {width: mvs_width, height: mvs_height, shapes: mvs_empty_shapes, elements: mvs_empty_shapes, viewBox: mvs_view_text, view_box: mvs_view_text, attributes: mvs_attributes, title: mvs_title, _mvs_cache: mvs_cache}
    end
    to rect(canvas, x, y, width, height, options)
        set mvs_x to x
        set mvs_y to y
        set mvs_w to width
        set mvs_h to height
        set mvs_options to options
        if is_record(x) then
            if mvs_options is not nothing then
                if y is not nothing or width is not nothing or height is not nothing then
                    _fail("rect record spec does not accept extra positional arguments with options")
                end
            else if is_record(y) then
                if width is not nothing or height is not nothing then
                    _fail("rect record spec does not accept extra positional arguments with options")
                end
                set mvs_options to y
            else
                if y is not nothing or width is not nothing or height is not nothing then
                    _fail("rect record spec does not accept extra positional arguments")
                end
                set mvs_options to x
            end
            set mvs_x to _field(x, "x", 0)
            set mvs_y to _field(x, "y", 0)
            set mvs_w to _field_from_aliases(x, ["width", "w"], nothing, "rect record width")
            set mvs_h to _field_from_aliases(x, ["height", "h"], nothing, "rect record height")
        end
        _require_number(mvs_x, "rect x")
        _require_number(mvs_y, "rect y")
        _require_non_negative(mvs_w, "rect width")
        _require_non_negative(mvs_h, "rect height")
        if mvs_options is not nothing and not is_record(mvs_options) then
            _fail("rect options must be a record")
        end
        set mvs_clean_options to _normalize_attrs(mvs_options, "rect options", ["kind", "x", "y", "width", "height", "w", "h"])
        set mvs_shape to {kind: "rect", x: mvs_x, y: mvs_y, width: mvs_w, height: mvs_h, options: mvs_clean_options}
        give back _with_shape(canvas, mvs_shape)
    end
    to circle(canvas, cx, cy, r, options)
        set mvs_cx to cx
        set mvs_cy to cy
        set mvs_r to r
        set mvs_options to options
        if is_record(cx) then
            if mvs_options is not nothing then
                if cy is not nothing or r is not nothing then
                    _fail("circle record spec does not accept extra positional arguments with options")
                end
            else if is_record(cy) then
                if r is not nothing then
                    _fail("circle record spec does not accept extra positional arguments with options")
                end
                set mvs_options to cy
            else
                if cy is not nothing or r is not nothing then
                    _fail("circle record spec does not accept extra positional arguments")
                end
                set mvs_options to cx
            end
            set mvs_cx to _field_from_aliases(cx, ["cx", "x"], 0, "circle record cx")
            set mvs_cy to _field_from_aliases(cx, ["cy", "y"], 0, "circle record cy")
            set mvs_r to _field_from_aliases(cx, ["r", "radius"], nothing, "circle record r")
        end
        _require_number(mvs_cx, "circle cx")
        _require_number(mvs_cy, "circle cy")
        _require_non_negative(mvs_r, "circle r")
        if mvs_options is not nothing and not is_record(mvs_options) then
            _fail("circle options must be a record")
        end
        set mvs_clean_options to _normalize_attrs(mvs_options, "circle options", ["kind", "cx", "cy", "x", "y", "r", "radius"])
        set mvs_shape to {kind: "circle", cx: mvs_cx, cy: mvs_cy, r: mvs_r, options: mvs_clean_options}
        give back _with_shape(canvas, mvs_shape)
    end
    to line(canvas, x1, y1, x2, y2, options)
        set mvs_x1 to x1
        set mvs_y1 to y1
        set mvs_x2 to x2
        set mvs_y2 to y2
        set mvs_options to options
        if is_record(x1) then
            if mvs_options is not nothing then
                if y1 is not nothing or x2 is not nothing or y2 is not nothing then
                    _fail("line record spec does not accept extra positional arguments with options")
                end
            else if is_record(y1) then
                if x2 is not nothing or y2 is not nothing then
                    _fail("line record spec does not accept extra positional arguments with options")
                end
                set mvs_options to y1
            else
                if y1 is not nothing or x2 is not nothing or y2 is not nothing then
                    _fail("line record spec does not accept extra positional arguments")
                end
                set mvs_options to x1
            end
            set mvs_x1 to _field_from_aliases(x1, ["x1", "from_x"], 0, "line record x1")
            set mvs_y1 to _field_from_aliases(x1, ["y1", "from_y"], 0, "line record y1")
            set mvs_x2 to _field_from_aliases(x1, ["x2", "to_x"], nothing, "line record x2")
            set mvs_y2 to _field_from_aliases(x1, ["y2", "to_y"], nothing, "line record y2")
        end
        _require_number(mvs_x1, "line x1")
        _require_number(mvs_y1, "line y1")
        _require_number(mvs_x2, "line x2")
        _require_number(mvs_y2, "line y2")
        if mvs_options is not nothing and not is_record(mvs_options) then
            _fail("line options must be a record")
        end
        set mvs_clean_options to _normalize_attrs(mvs_options, "line options", ["kind", "x1", "y1", "x2", "y2", "from_x", "from_y", "to_x", "to_y"])
        set mvs_shape to {kind: "line", x1: mvs_x1, y1: mvs_y1, x2: mvs_x2, y2: mvs_y2, options: mvs_clean_options}
        give back _with_shape(canvas, mvs_shape)
    end
    to _finish_shape(prefix, options, skip_names, max_bytes)
        set mvs_suffix to " />"
        set mvs_prefix_size to _byte_length(prefix)
        if max_bytes is not nothing then
            if mvs_prefix_size + 3 > max_bytes then
                _fail_output_size()
            end
        end
        set mvs_attr_budget to nothing
        if max_bytes is not nothing then
            set mvs_attr_budget to max_bytes - mvs_prefix_size - 3
        end
        set mvs_attr_text to _options_attrs(options, skip_names, mvs_attr_budget)
        set mvs_shape_line to prefix + mvs_attr_text + mvs_suffix
        if max_bytes is not nothing then
            if _byte_length(mvs_shape_line) > max_bytes then
                _fail_output_size()
            end
        end
        give back mvs_shape_line
    end
    to _shape_to_svg(shape, max_bytes)
        if not is_record(shape) then
            _fail("canvas shape entries must be records")
        end
        set mvs_kind to _field(shape, "kind", nothing)
        if not is_text(mvs_kind) then
            _fail("shape kind must be text")
        end
        _require_error_safe_text(mvs_kind, "shape kind", SVG_MAX_ATTR_NAME)
        if mvs_kind is not "rect" and mvs_kind is not "circle" and mvs_kind is not "line" then
            _fail("unsupported shape kind '" + mvs_kind + "'")
        end
        if mvs_kind is "rect" then
            set mvs_x to _require_number(_field(shape, "x", 0), "rect x")
            set mvs_y to _require_number(_field(shape, "y", 0), "rect y")
            set mvs_w to _require_non_negative(_field_from_aliases(shape, ["width", "w"], nothing, "rect shape width"), "rect width")
            set mvs_h to _require_non_negative(_field_from_aliases(shape, ["height", "h"], nothing, "rect shape height"), "rect height")
            set mvs_prefix to "<rect x=\"" + _format_number(mvs_x) + "\" y=\"" + _format_number(mvs_y) + "\" width=\"" + _format_number(mvs_w) + "\" height=\"" + _format_number(mvs_h) + "\""
            give back _finish_shape(mvs_prefix, _field(shape, "options", nothing), ["kind", "x", "y", "width", "height", "w", "h"], max_bytes)
        end
        if mvs_kind is "circle" then
            set mvs_cx to _require_number(_field_from_aliases(shape, ["cx", "x"], 0, "circle shape cx"), "circle cx")
            set mvs_cy to _require_number(_field_from_aliases(shape, ["cy", "y"], 0, "circle shape cy"), "circle cy")
            set mvs_r to _require_non_negative(_field_from_aliases(shape, ["r", "radius"], nothing, "circle shape r"), "circle r")
            set mvs_prefix to "<circle cx=\"" + _format_number(mvs_cx) + "\" cy=\"" + _format_number(mvs_cy) + "\" r=\"" + _format_number(mvs_r) + "\""
            give back _finish_shape(mvs_prefix, _field(shape, "options", nothing), ["kind", "cx", "cy", "x", "y", "r", "radius"], max_bytes)
        end
        if mvs_kind is "line" then
            set mvs_x1 to _require_number(_field_from_aliases(shape, ["x1", "from_x"], 0, "line shape x1"), "line x1")
            set mvs_y1 to _require_number(_field_from_aliases(shape, ["y1", "from_y"], 0, "line shape y1"), "line y1")
            set mvs_x2 to _require_number(_field_from_aliases(shape, ["x2", "to_x"], nothing, "line shape x2"), "line x2")
            set mvs_y2 to _require_number(_field_from_aliases(shape, ["y2", "to_y"], nothing, "line shape y2"), "line y2")
            set mvs_prefix to "<line x1=\"" + _format_number(mvs_x1) + "\" y1=\"" + _format_number(mvs_y1) + "\" x2=\"" + _format_number(mvs_x2) + "\" y2=\"" + _format_number(mvs_y2) + "\""
            give back _finish_shape(mvs_prefix, _field(shape, "options", nothing), ["kind", "x1", "y1", "x2", "y2", "from_x", "from_y", "to_x", "to_y"], max_bytes)
        end
        _fail("unsupported shape kind '" + mvs_kind + "'")
        give back ""
    end
    to to_svg(canvas)
        _require_canvas(canvas)
        _require_scene_budget(canvas)
        set mvs_width to _require_positive(_field(canvas, "width", nothing), "canvas width")
        set mvs_height to _require_positive(_field(canvas, "height", nothing), "canvas height")
        set mvs_lines to []
        set mvs_root_base to "<svg xmlns=\"" + SVG_NAMESPACE + "\" width=\"" + _format_number(mvs_width) + "\" height=\"" + _format_number(mvs_height) + "\""
        set mvs_view_box to _canvas_view_box(canvas)
        if mvs_view_box is not nothing then
            if length(mvs_view_box) > 0 then
                set mvs_root_base to mvs_root_base + " viewBox=\"" + _escape_validated(mvs_view_box) + "\""
            end
        end
        set mvs_attrs to _field(canvas, "attributes", {})
        set mvs_root_base_size to _byte_length(mvs_root_base) + 1
        if mvs_root_base_size > SVG_MAX_OUTPUT then
            _fail_output_size()
        end
        set mvs_root_attr_budget to SVG_MAX_OUTPUT - mvs_root_base_size
        set mvs_root_line to mvs_root_base + _options_attrs(mvs_attrs, ["xmlns", "width", "height", "viewbox", "view-box"], mvs_root_attr_budget) + ">"
        set mvs_used to _byte_length(mvs_root_line)
        if mvs_used > SVG_MAX_OUTPUT then
            _fail_output_size()
        end
        set mvs_lines to push(mvs_lines, mvs_root_line)
        // Reserve the newline plus the fixed closing tag for every optional line.
        set mvs_closing_size to 7
        set mvs_title to _validate_title(_field(canvas, "title", nothing))
        if mvs_title is not nothing then
            if length(mvs_title) > 0 then
                set mvs_title_line_size to _byte_length("  <title>") + _escaped_byte_length(mvs_title) + _byte_length("</title>")
                if mvs_used + 1 + mvs_title_line_size + mvs_closing_size > SVG_MAX_OUTPUT then
                    _fail_output_size()
                end
                set mvs_title_line to "  <title>" + _escape_validated(mvs_title) + "</title>"
                set mvs_used to mvs_used + 1 + _byte_length(mvs_title_line)
                set mvs_lines to push(mvs_lines, mvs_title_line)
            end
        end
        set mvs_shape_count to 0
        for each mvs_shape in canvas.shapes
            set mvs_shape_count to mvs_shape_count + 1
            if mvs_shape_count > SVG_MAX_SHAPES then
                _fail("canvas shape count exceeds the maximum of " + to_text(SVG_MAX_SHAPES))
            end
            set mvs_available_line to SVG_MAX_OUTPUT - mvs_used - 1 - mvs_closing_size
            if mvs_available_line < 2 then
                _fail_output_size()
            end
            set mvs_shape_svg to _shape_to_svg(mvs_shape, mvs_available_line - 2)
            set mvs_shape_line to "  " + mvs_shape_svg
            set mvs_shape_line_size to _byte_length(mvs_shape_line)
            if mvs_shape_line_size > mvs_available_line then
                _fail_output_size()
            end
            set mvs_used to mvs_used + 1 + mvs_shape_line_size
            set mvs_lines to push(mvs_lines, mvs_shape_line)
        end
        if mvs_used + 1 + 6 > SVG_MAX_OUTPUT then
            _fail_output_size()
        end
        set mvs_lines to push(mvs_lines, "</svg>")
        set mvs_output to join(mvs_lines, "\n")
        if _byte_length(mvs_output) > SVG_MAX_OUTPUT then
            _fail_output_size()
        end
        give back mvs_output
    end
    to render(canvas)
        give back to_svg(canvas)
    end

    export SVG_NAMESPACE, new_canvas, rect, circle, line, to_svg, render
end
