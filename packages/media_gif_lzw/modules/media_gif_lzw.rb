// media_gif_lzw - pure Redblue variable-width LZW codec for GIF data streams.
//
// The format is the GIF interpretation of LZW described by the GIF89a
// specification, Appendix F. Codes are packed least-significant-bit first,
// the initial code width is min_code_size + 1, the clear code is
// 1 << min_code_size and the end-of-information code is clear + 1. The
// dictionary grows to a hard ceiling of twelve bits (4096 entries); when it
// is full the encoder emits a clear code and both sides restart from the
// literal alphabet.
//
// Public API:
//   validate_min_code_size(value)       predicate for the 2..8 range
//   code_width(value, min_code_size)    initial or next-code bit width
//   reset_dictionary(min_code_size)     fresh codec state record
//   lzw_encode(indices, min_code_size)  pixel indices -> packed bytes
//   lzw_decode(data, min_code_size, options) packed bytes -> pixel indices
//   lzw_decode_codes(codes, min_code_size, options) unpacked integer codes -> indices
//
// Strict decoding is the default: a stream must start with a clear code, and
// extra bytes or codes after the end-of-information code are rejected. Leftover
// padding bits in the final EOI byte are ignored per GIF89a Appendix F, even in
// strict mode. Callers that intentionally tolerate missing initial clears or
// trailing data (for example a concatenated container) must opt out with an
// explicit `{strict: no}`.
//
// reset_dictionary always returns an initial (post-clear) state. The
// code_width record form additionally accepts grown live states: next_code /
// next / entries may be any value from clear_code + 2 through 4096, and the
// table / dictionary / reverse / transitions collections must then contain
// exactly next_code - (clear_code + 2) entries. Positional code_width applies
// the same next-code domain and minimum checks.
//
// The algorithm follows the public LZW description in the GIF specification
// and the BSD-3-Clause Go compress/lzw package. The implementation is an
// original pure Redblue port with no copied source, native shims, or FFI.
module media_gif_lzw
    constant MG_MIN_CODE_SIZE to 2
    constant MG_MAX_MIN_CODE_SIZE to 8
    constant MG_MAX_CODE_SIZE to 12
    constant MG_MAX_CODE to 4095
    // The VM enforces a fixed 32,000,000-step budget per program. Bounded
    // calls stay inside that budget at the default envelope; expansion bombs
    // hit these package limits instead of a raw step-budget RuntimeError.
    // A full 512x512 8-bit frame is 262,144 input symbols and can expand to
    // at most about 393,216 bytes of 12-bit codes plus clear-code headroom, so
    // encode output and packed decode input use the wider 397,312-byte
    // envelope (262,144 * 12 / 8 + 4,096). Unpacked code streams carry one item
    // per code plus clear/EOI overhead, so their default input envelope is
    // 266,240 codes (262,144 + 4,096).
    // Encode input symbols and decoded output symbols (the pixel frame) stay
    // at 262,144. Explicit limits are validated through MG_MAX_LIMIT, but the
    // hard per-call work ceilings below always bound actual work: larger
    // requested limits do not raise the 262,144-symbol / 266,240-code /
    // 397,312-byte envelope and fail closed at the ceiling instead of
    // exhausting the VM step budget.
    // Explicit nothing is rejected for every security limit rather than
    // silently disabling one bound while the derived code budget still applies.
    constant MG_MAX_LIMIT to 1000000000
    // Bound option/record key enumeration before validation loops can spend
    // unbounded work on hostile records.
    constant MG_MAX_OPTION_KEYS to 64
    // Bound attacker-supplied labels/key names and failure reasons before they
    // are concatenated into error text.
    constant MG_MAX_LABEL_LENGTH to 64
    constant MG_MAX_ERROR_REASON to 512
    // Largest integer (2^53 - 1) for which IEEE-754 arithmetic is exact.
    constant MG_MAX_SAFE_INTEGER to 9007199254740991
    // Bound direct-helper list copies so checks/copies stay well inside the
    // VM loop budget and package work ceilings.
    constant MG_MAX_STATE_LIST_COPY to 4096
    // The encoder keeps its transition table in fixed shards so persistent
    // map updates copy a small bucket instead of the full 4096-entry table.
    // A hard per-bucket entry cap bounds worst-case copy cost even when an
    // adversarial symbol stream concentrates every transition in one shard;
    // reaching the cap triggers a valid early clear-code dictionary reset.
    constant MG_ENCODE_BUCKETS to 128
    constant MG_ENCODE_BUCKET_LIMIT to 128
    // Immutable template: collections.put/get never mutate the original map,
    // so every dictionary reset can reuse this shared empty shard table in
    // O(1) instead of rebuilding buckets inside the encode loop.
    constant MG_ENCODE_EMPTY_BUCKET to collections.defaultdict(nothing)
    constant MG_ENCODE_EMPTY_BUCKETS to collections.defaultdict(MG_ENCODE_EMPTY_BUCKET)
    // Bound iterative structural alias comparisons for untrusted nested
    // collections so deep/cyclic/wide records fail closed with a package error.
    constant MG_MAX_ALIAS_DEPTH to 16
    constant MG_MAX_ALIAS_NODES to 16384
    constant MG_MAX_ALIAS_TEXT to 4096
    // Redblue enforces a hard 1,000,000-iteration ceiling per while loop. The
    // decoder consumes one code per iteration, so cap the code budget one
    // below that ceiling; the extra iteration lets the package max_codes guard
    // raise a catchable media_gif_lzw: error before the raw VM loop failure.
    constant MG_MAX_CODES to 999999
    // Derived default code budgets are capped lower than the explicit ceiling:
    // enough for the full 262,144-symbol default output plus dictionary/control
    // headroom (4096 + 96), while guaranteeing the package max_codes guard fires
    // with a catchable media_gif_lzw: error before the VM step budget is spent.
    constant MG_DERIVED_MAX_CODES to 266240
    // Hard per-call work ceilings couple explicit limits to the VM budgets.
    // Requested limits may be larger (and are validated up to MG_MAX_LIMIT),
    // but actual work above these ceilings fails with a catchable package
    // error before a while-loop iteration or step-budget RuntimeError can fire.
    // The decode code ceiling matches the derived default code budget so a
    // full 512x512 frame (262,144 symbols plus dictionary/control codes) can
    // always round-trip; it stays below the VM's 1,000,000-iteration ceiling.
    constant MG_MAX_WORK_CODES to 266240
    constant MG_MAX_WORK_OUTPUT to 262144
    constant MG_MAX_WORK_INPUT_BYTES to 397312
    constant MG_MAX_WORK_INPUT_CODES to 266240
    constant MG_MAX_WORK_INPUT_SYMBOLS to 262144
    constant MG_DEFAULT_MAX_OUTPUT to 262144
    constant MG_DEFAULT_MAX_INPUT to 262144
    constant MG_DEFAULT_ENCODE_MAX_OUTPUT to 397312
    constant MG_DEFAULT_DECODE_MAX_INPUT to 397312
    constant MG_DEFAULT_UNPACKED_MAX_INPUT to 266240
    // max_codes bounds loop iterations, not just emitted symbols: a stream
    // spends one code on the initial clear code and one on EOI, and a
    // legitimate encoder may emit additional clear codes whenever the
    // 4096-entry dictionary fills. The effective default is therefore derived
    // per call from the larger of the effective max_output plus full
    // dictionary/control-code headroom and the code capacity of the effective
    // max_input (up to floor(max_input * 8 / (min_code_size + 1)) codes for
    // packed bytes, or max_input for unpacked codes). Raising either bound
    // raises the derived code budget up to MG_DERIVED_MAX_CODES. Explicit
    // max_codes may be supplied up to MG_MAX_CODES; explicit nothing is
    // rejected for every security limit, explicit max_codes above MG_MAX_CODES
    // is rejected, and a caller-supplied max_codes takes precedence within that
    // ceiling.
    to _mg_safe_reason(reason)
        // Bound and sanitize failure reasons before concatenation so direct
        // helper calls cannot inject control characters or force large text
        // allocations. Printable ASCII is preserved; everything else becomes
        // '?' and the result is capped at MG_MAX_ERROR_REASON characters.
        set mg_sr_text to "invalid input"
        if is_text(reason) then
            set mg_sr_len to length(reason)
            set mg_sr_take to mg_sr_len
            set mg_sr_truncated to no
            if mg_sr_take > MG_MAX_ERROR_REASON then
                set mg_sr_take to MG_MAX_ERROR_REASON
                set mg_sr_truncated to yes
                if MG_MAX_ERROR_REASON >= 3 then
                    set mg_sr_take to MG_MAX_ERROR_REASON - 3
                end
            end
            set mg_sr_out to ""
            set mg_sr_index to 0
            while mg_sr_index < mg_sr_take
                set mg_sr_char to text.slice(reason, mg_sr_index, 1)
                set mg_sr_byte to -1
                try
                    set mg_sr_bytes to bytes.from_text(mg_sr_char)
                    if length(mg_sr_bytes) is 1 then
                        set mg_sr_byte to mg_sr_bytes[0]
                    end
                catch mg_sr_problem
                    set mg_sr_byte to -1
                end
                if mg_sr_byte >= 32 and mg_sr_byte <= 126 then
                    set mg_sr_out to mg_sr_out + mg_sr_char
                else
                    set mg_sr_out to mg_sr_out + "?"
                end
                set mg_sr_index to mg_sr_index + 1
            end
            if mg_sr_truncated and MG_MAX_ERROR_REASON >= 3 then
                set mg_sr_out to mg_sr_out + "..."
            end
            set mg_sr_text to mg_sr_out
        end
        give back mg_sr_text
    end
    // Adding +0 turns any numeric negative-zero element into positive zero.
    // Kept at module scope with a minimal body so map() stays cheap on
    // cap-size byte buffers.
    to _mg_plus_zero(value)
        give back value + 0
    end
    to _mg_abort(message)
        // Assertion-independent, structurally non-returning primitive. A
        // non-numeric package-prefixed conversion and an out-of-range empty
        // list index are both unconditional runtime failures on every
        // conforming host, including hosts where checks are stripped or
        // IEEE-754 division would yield a non-finite value.
        set mg_ab_number to to_number(message)
        set mg_ab_empty to []
        set mg_ab_impossible to mg_ab_empty[0]
        give back mg_ab_number + mg_ab_impossible
    end
    to _mg_fail_closed(reason)
        set mg_fc_reason to _mg_safe_reason(reason)
        set mg_fc_message to "media_gif_lzw: " + mg_fc_reason
        // Carry the package prefix through the assertion in normal hosts,
        // while the abort helper below remains an unconditional non-returning
        // guard independent of assertion support or host floating semantics.
        assert(no, mg_fc_message)
        give back _mg_abort(mg_fc_message)
    end
    to _mg_fail(reason)
        set mg_f_reason to _mg_safe_reason(reason)
        assert(no, "media_gif_lzw: " + mg_f_reason)
        // Assertions supply the descriptive message, but they are not the
        // fail-closed primitive. If a host strips or disables them, the
        // structurally non-returning guard still raises a catchable runtime
        // failure instead of returning nothing.
        give back _mg_fail_closed(mg_f_reason)
    end
    to _mg_decimal_exact_whole(value)
        // Convert through IEEE-754 first (bounded output) and confirm the
        // exact decimal round-trips. This rejects fractional values such as
        // 2.000000000000000001 without materializing arbitrary-precision
        // decimal.to_text output.
        set mg_dew_ok to yes
        set mg_dew_number to nothing
        try
            set mg_dew_number to decimal.to_number(value)
        catch mg_dew_problem
            set mg_dew_ok to no
        end
        if mg_dew_ok is no then
            give back nothing
        end
        if not is_number(mg_dew_number) then
            give back nothing
        end
        if mg_dew_number is not mg_dew_number then
            give back nothing
        end
        if mg_dew_number - mg_dew_number is not 0 then
            give back nothing
        end
        if mg_dew_number is not math.floor(mg_dew_number) then
            give back nothing
        end
        set mg_dew_roundtrip to nothing
        try
            set mg_dew_roundtrip to decimal.from_number(mg_dew_number)
        catch mg_dew_problem
            give back nothing
        end
        if mg_dew_roundtrip is not value then
            give back nothing
        end
        // Normalize negative zero to positive zero on acceptance.
        give back mg_dew_number + 0
    end
    to _mg_sanitize_token(value, max_chars, allow_space)
        // Conservative printable token: [A-Za-z0-9_.-] plus optional ASCII
        // space for human-readable labels. Validate direct-helper arguments so
        // the scan is always bounded and non-text input cannot leak a host
        // exception before producing a package-prefixed failure.
        if not is_text(value) then
            give back _mg_fail("token value must be text")
        end
        // Validate max_chars inline (not via _mg_to_whole) because
        // _mg_check_label calls back into this helper.
        if type_of(max_chars) is "decimal" then
            set mg_san_max to _mg_decimal_exact_whole(max_chars)
            if mg_san_max is nothing then
                give back _mg_fail("max token length must be a whole number")
            end
        else if is_number(max_chars) then
            if max_chars is not max_chars or max_chars - max_chars is not 0 then
                give back _mg_fail("max token length must be a finite number")
            end
            if max_chars is not math.floor(max_chars) then
                give back _mg_fail("max token length must be a whole number")
            end
            set mg_san_max to max_chars
        else
            give back _mg_fail("max token length must be a number")
        end
        if mg_san_max < 0 or mg_san_max > MG_MAX_LABEL_LENGTH then
            give back _mg_fail("max token length must be from 0 to " + to_text(MG_MAX_LABEL_LENGTH))
        end
        if allow_space is not yes and allow_space is not no then
            give back _mg_fail("allow_space must be yes or no")
        end
        set mg_san_len to length(value)
        set mg_san_take to mg_san_len
        set mg_san_truncated to no
        if mg_san_take > mg_san_max then
            set mg_san_take to mg_san_max
            set mg_san_truncated to yes
            if mg_san_max >= 3 then
                set mg_san_take to mg_san_max - 3
            end
        end
        set mg_san_out to ""
        set mg_san_index to 0
        while mg_san_index < mg_san_take
            set mg_san_char to text.slice(value, mg_san_index, 1)
            set mg_san_byte to -1
            try
                set mg_san_bytes to bytes.from_text(mg_san_char)
                if length(mg_san_bytes) is 1 then
                    set mg_san_byte to mg_san_bytes[0]
                end
            catch mg_san_problem
                set mg_san_byte to -1
            end
            set mg_san_safe to no
            if mg_san_byte is 45 or mg_san_byte is 46 or mg_san_byte is 95 or (mg_san_byte >= 48 and mg_san_byte <= 57) or (mg_san_byte >= 65 and mg_san_byte <= 90) or (mg_san_byte >= 97 and mg_san_byte <= 122) then
                set mg_san_safe to yes
            end
            if allow_space and mg_san_byte is 32 then
                set mg_san_safe to yes
            end
            if mg_san_safe then
                set mg_san_out to mg_san_out + mg_san_char
            else
                set mg_san_out to mg_san_out + "?"
            end
            set mg_san_index to mg_san_index + 1
        end
        if mg_san_truncated and mg_san_max >= 3 then
            set mg_san_out to mg_san_out + "..."
        end
        give back mg_san_out
    end
    to _mg_check_label(label, noun)
        // Internal helpers are reachable through normal module imports, so
        // their label/key arguments are bounded and sanitized before any
        // error message concatenation can amplify attacker-controlled text or
        // inject CR/LF/ANSI/control bytes into diagnostics.
        set mg_cl_noun to "label"
        if is_text(noun) then
            if length(noun) <= MG_MAX_LABEL_LENGTH then
                set mg_cl_noun to _mg_sanitize_token(noun, MG_MAX_LABEL_LENGTH, yes)
            end
        end
        if not is_text(label) then
            give back _mg_fail(mg_cl_noun + " must be text")
        end
        if length(label) > MG_MAX_LABEL_LENGTH then
            give back _mg_fail(mg_cl_noun + " exceeds limit of " + to_text(MG_MAX_LABEL_LENGTH) + " characters")
        end
        give back _mg_sanitize_token(label, MG_MAX_LABEL_LENGTH, yes)
    end
    to _mg_decimal_whole(value, label)
        set label to _mg_check_label(label, "value label")
        set mg_dw_number to _mg_decimal_exact_whole(value)
        if mg_dw_number is nothing then
            give back _mg_fail(label + " must be a whole number")
        end
        give back mg_dw_number
    end
    to _mg_to_whole(value, label)
        set label to _mg_check_label(label, "value label")
        if type_of(value) is "decimal" then
            set value to _mg_decimal_whole(value, label)
        end
        if not is_number(value) then
            give back _mg_fail(label + " must be a number")
        end
        if value is not value then
            give back _mg_fail(label + " must be a finite number")
        end
        if value - value is not 0 then
            give back _mg_fail(label + " must be a finite number")
        end
        if value is not math.floor(value) then
            give back _mg_fail(label + " must be a whole number")
        end
        // Normalize negative zero so accepted byte/code widths and limits
        // never retain a signed zero in returned normalized values.
        give back value + 0
    end
    to _mg_require_min(value, label)
        set label to _mg_check_label(label, "value label")
        set mg_rm_min to _mg_to_whole(value, label)
        if mg_rm_min < MG_MIN_CODE_SIZE or mg_rm_min > MG_MAX_MIN_CODE_SIZE then
            give back _mg_fail(label + " must be from 2 to 8")
        end
        give back mg_rm_min
    end
    to _mg_require_width(value, label)
        set label to _mg_check_label(label, "value label")
        set mg_rw_width to _mg_to_whole(value, label)
        if mg_rw_width < MG_MIN_CODE_SIZE + 1 or mg_rw_width > MG_MAX_CODE_SIZE then
            give back _mg_fail(label + " must be from 3 to 12")
        end
        give back mg_rw_width
    end
    to _mg_safe_key(value)
        // Render attacker-controlled record keys as a short printable token so
        // control characters, ANSI escapes, quotes, and huge keys cannot break
        // error frames or inflate error allocations.
        set mg_sk_text to ""
        set mg_sk_ok to yes
        if is_text(value) then
            // Text keys need no conversion; scan only a bounded prefix.
            set mg_sk_text to value
        else if value is nothing or type_of(value) is "yes/no" or is_number(value) then
            // Fixed-width scalar conversion output is bounded. Arbitrary
            // records, lists, dictionaries, and objects are not converted
            // because to_text could allocate unbounded output.
            try
                set mg_sk_text to to_text(value)
            catch mg_sk_problem
                set mg_sk_ok to no
            end
        else if type_of(value) is "decimal" then
            // Never materialize arbitrary-precision decimal text as a key.
            // Convert to a finite IEEE-754 number first so display text stays
            // bounded regardless of decimal precision or scale.
            try
                set mg_sk_number to decimal.to_number(value)
                if is_number(mg_sk_number) and mg_sk_number is mg_sk_number and mg_sk_number - mg_sk_number is 0 then
                    set mg_sk_text to to_text(mg_sk_number)
                else
                    set mg_sk_ok to no
                end
            catch mg_sk_problem
                set mg_sk_ok to no
            end
        else
            set mg_sk_ok to no
        end
        if mg_sk_ok is no or not is_text(mg_sk_text) then
            give back "<unprintable>"
        end
        give back _mg_sanitize_token(mg_sk_text, 64, no)
    end
    to _mg_is_identifier_text(value)
        // Keys that can name record fields are restricted to safe ASCII
        // identifiers. Never pass untrusted text to host record constructors.
        if not is_text(value) then
            give back no
        end
        set mg_it_len to length(value)
        if mg_it_len is 0 or mg_it_len > MG_MAX_LABEL_LENGTH then
            give back no
        end
        set mg_it_index to 0
        while mg_it_index < mg_it_len
            set mg_it_char to text.slice(value, mg_it_index, 1)
            set mg_it_byte to -1
            try
                set mg_it_bytes to bytes.from_text(mg_it_char)
                if length(mg_it_bytes) is 1 then
                    set mg_it_byte to mg_it_bytes[0]
                end
            catch mg_it_problem
                set mg_it_byte to -1
            end
            set mg_it_ok to no
            if mg_it_index is 0 then
                if mg_it_byte is 95 or (mg_it_byte >= 65 and mg_it_byte <= 90) or (mg_it_byte >= 97 and mg_it_byte <= 122) then
                    set mg_it_ok to yes
                end
            else
                if mg_it_byte is 95 or (mg_it_byte >= 48 and mg_it_byte <= 57) or (mg_it_byte >= 65 and mg_it_byte <= 90) or (mg_it_byte >= 97 and mg_it_byte <= 122) then
                    set mg_it_ok to yes
                end
            end
            if mg_it_ok is no then
                give back no
            end
            set mg_it_index to mg_it_index + 1
        end
        give back yes
    end
    to _mg_probe_record_keys(record, candidates, label, remaining_nodes, max_key_chars, max_keys)
        // Bounded key/shape validation without keys(record): probe only the
        // validated candidate field names with direct field lookups, then
        // confirm the record has no extra keys via native record identity
        // comparison against a record built from the same fetched value
        // references. Native record equality rejects mismatched key counts
        // before touching values, so hostile wide records never enumerate or
        // materialize an unbounded key list; valid records compare only the
        // already-fetched references (identity short-circuits nested/cyclic
        // payloads).
        if not is_record(record) then
            give back _mg_fail("keys validation target must be a record")
        end
        set mg_pk_label to _mg_check_label(label, "keys validation label")
        set mg_pk_budget to remaining_nodes
        if mg_pk_budget is not nothing then
            set mg_pk_budget to _mg_to_whole(mg_pk_budget, "key scan budget")
            if mg_pk_budget < 0 then
                give back _mg_fail(mg_pk_label + " key scan budget must not be negative")
            end
        end
        set mg_pk_max_key to MG_MAX_LABEL_LENGTH
        if max_key_chars is not nothing then
            set mg_pk_max_key to _mg_to_whole(max_key_chars, "key length limit")
            if mg_pk_max_key < 0 or mg_pk_max_key > MG_MAX_ALIAS_TEXT then
                give back _mg_fail("key length limit must be from 0 to " + to_text(MG_MAX_ALIAS_TEXT))
            end
        end
        set mg_pk_max_keys to MG_MAX_OPTION_KEYS
        if max_keys is not nothing then
            set mg_pk_max_keys to _mg_to_whole(max_keys, "key count limit")
            if mg_pk_max_keys < 0 or mg_pk_max_keys > MG_MAX_CODE + 1 then
                give back _mg_fail("key count limit must be from 0 to " + to_text(MG_MAX_CODE + 1))
            end
        end
        if not is_list(candidates) then
            give back _mg_fail("keys validation candidates must be a list")
        end
        if length(candidates) > MG_MAX_OPTION_KEYS then
            give back _mg_fail("keys validation candidates exceed limit of " + to_text(MG_MAX_OPTION_KEYS))
        end
        set mg_pk_index to 0
        while mg_pk_index < length(candidates)
            set mg_pk_candidate to candidates[mg_pk_index]
            if not is_text(mg_pk_candidate) then
                give back _mg_fail("keys validation candidates must be text")
            end
            if length(mg_pk_candidate) > mg_pk_max_key then
                // A candidate longer than the record key ceiling can never be
                // a valid record key; report the bounded key-length error.
                give back _mg_fail(mg_pk_label + " key exceeds limit of " + to_text(mg_pk_max_key) + " characters")
            end
            if _mg_is_identifier_text(mg_pk_candidate) is no then
                give back _mg_fail("keys validation candidate key must be a valid identifier")
            end
            set mg_pk_index to mg_pk_index + 1
        end
        set mg_pk_keys to []
        set mg_pk_values to []
        set mg_pk_index to 0
        while mg_pk_index < length(candidates)
            set mg_pk_candidate to candidates[mg_pk_index]
            if not (mg_pk_candidate is in mg_pk_keys) then
                set mg_pk_value to nothing
                set mg_pk_found to yes
                try
                    set mg_pk_value to collections.field(record, mg_pk_candidate)
                catch mg_pk_problem
                    set mg_pk_found to no
                end
                if mg_pk_found then
                    if length(mg_pk_keys) >= mg_pk_max_keys then
                        give back _mg_fail(mg_pk_label + " has too many keys: at most " + to_text(mg_pk_max_keys) + " allowed")
                    end
                    append("mg_pk_keys", mg_pk_candidate)
                    append("mg_pk_values", mg_pk_value)
                end
            end
            set mg_pk_index to mg_pk_index + 1
        end
        if length(mg_pk_keys) > 0 then
            set mg_pk_expected to collections.namedtuple(mg_pk_keys, mg_pk_values)
        else
            set mg_pk_expected to {}
        end
        if record is not mg_pk_expected then
            // Key-count mismatch is checked natively before values, so extra
            // or unknown fields fail closed without value inspection.
            give back _mg_fail("unknown " + mg_pk_label + " key or has too many keys: at most " + to_text(mg_pk_max_keys) + " allowed")
        end
        if mg_pk_budget is not nothing then
            if length(mg_pk_keys) > mg_pk_budget then
                give back _mg_fail(mg_pk_label + " alias comparison exceeds node limit of " + to_text(MG_MAX_ALIAS_NODES))
            end
        end
        give back mg_pk_keys
    end
    to _mg_record_key_probes(label)
        // Complete union of option/state-record key names used by the module,
        // plus the direct-helper compatibility names exercised by tests. Every
        // name is validated below at most MG_MAX_OPTION_KEYS entries long.
        give back ["code_width", "code_size", "min_code_size", "min", "mode", "clear_code", "clear", "end_code", "eoi_code", "end_of_information", "next_code", "next", "width", "overflow", "table", "dictionary", "reverse", "transitions", "literal_reverse", "reverse_literals", "entries", "factory", "codes", "data", "bytes", "unpacked", "max_input", "max_output", "max_codes", "strict", "a", "b"]
    end
    to _mg_bounded_keys(record, label, remaining_nodes, max_key_chars, max_keys)
        // Bounded key validation without keys(record): probe the canonical
        // state-dictionary field names and confirm the record shape by native
        // identity comparison. This caps work/allocation before any key list
        // exists.
        set mg_bk_label to _mg_check_label(label, "keys validation label")
        if not is_record(record) then
            give back _mg_fail("keys validation target must be a record")
        end
        give back _mg_probe_record_keys(record, ["entries", "factory"], mg_bk_label, remaining_nodes, max_key_chars, max_keys)
    end
    to _mg_record_keys(record, allowed, label)
        if record is nothing then
            give back []
        end
        if not is_record(record) then
            give back _mg_fail("keys validation target must be a record or nothing")
        end
        if not is_list(allowed) then
            give back _mg_fail("keys validation allowed keys must be a list")
        end
        set mg_vk_label to _mg_check_label(label, "keys validation label")
        if length(allowed) > MG_MAX_OPTION_KEYS then
            give back _mg_fail("keys validation allowed keys exceed limit of " + to_text(MG_MAX_OPTION_KEYS))
        end
        set mg_vk_allowed_index to 0
        while mg_vk_allowed_index < length(allowed)
            set mg_vk_allowed to allowed[mg_vk_allowed_index]
            if not is_text(mg_vk_allowed) then
                give back _mg_fail("keys validation allowed keys must be text")
            end
            if length(mg_vk_allowed) > MG_MAX_LABEL_LENGTH then
                give back _mg_fail("keys validation allowed keys exceed limit of " + to_text(MG_MAX_LABEL_LENGTH) + " characters")
            end
            set mg_vk_allowed_index to mg_vk_allowed_index + 1
        end
        if length(allowed) is 0 then
            // With no allowed keys, only the empty record is valid. Native
            // record comparison rejects any populated record by key count
            // without enumerating keys or comparing values.
            if record is not {} then
                give back _mg_fail(mg_vk_label + " has too many keys: at most " + to_text(MG_MAX_OPTION_KEYS) + " allowed")
            end
            give back []
        end
        give back _mg_probe_record_keys(record, allowed, mg_vk_label, nothing, MG_MAX_ALIAS_TEXT, nothing)
    end
    to _mg_validate_keys(record, allowed, label)
        if record is nothing then
            give back yes
        end
        _mg_record_keys(record, allowed, label)
        give back yes
    end
    to _mg_alias_equal(left, right, context)
        // Compare alias collection contents with an explicit work deque and
        // hard depth/node/text budgets. This avoids deep recursive structural
        // `is` comparisons on attacker-controlled nested or cyclic values.
        // Each queued node is charged exactly once when dequeued, and record
        // key lookups use an indexed map instead of quadratic scans.
        set mg_ae_context to _mg_check_label(context, "alias comparison context")
        set mg_ae_work to collections.deque([[left, right, 0]])
        set mg_ae_nodes to 0
        while length(mg_ae_work) > 0
            set mg_ae_popped to collections.pop_right(mg_ae_work)
            set mg_ae_work to mg_ae_popped.deque
            set mg_ae_task to mg_ae_popped.value
            set mg_ae_nodes to mg_ae_nodes + 1
            if mg_ae_nodes > MG_MAX_ALIAS_NODES then
                give back _mg_fail(mg_ae_context + " alias comparison exceeds node limit of " + to_text(MG_MAX_ALIAS_NODES))
            end
            set mg_ae_left to mg_ae_task[0]
            set mg_ae_right to mg_ae_task[1]
            set mg_ae_depth to mg_ae_task[2]
            if mg_ae_depth > MG_MAX_ALIAS_DEPTH then
                give back _mg_fail(mg_ae_context + " alias comparison exceeds depth limit of " + to_text(MG_MAX_ALIAS_DEPTH))
            end
            if is_list(mg_ae_left) or is_list(mg_ae_right) then
                if not is_list(mg_ae_left) or not is_list(mg_ae_right) then
                    give back no
                end
                set mg_ae_left_len to length(mg_ae_left)
                if mg_ae_left_len is not length(mg_ae_right) then
                    give back no
                end
                if mg_ae_left_len > MG_MAX_ALIAS_NODES - mg_ae_nodes then
                    give back _mg_fail(mg_ae_context + " alias comparison exceeds node limit of " + to_text(MG_MAX_ALIAS_NODES))
                end
                set mg_ae_index to 0
                while mg_ae_index < mg_ae_left_len
                    set mg_ae_work to collections.push_right(mg_ae_work, [mg_ae_left[mg_ae_index], mg_ae_right[mg_ae_index], mg_ae_depth + 1])
                    set mg_ae_index to mg_ae_index + 1
                end
            else if is_record(mg_ae_left) or is_record(mg_ae_right) then
                if not is_record(mg_ae_left) or not is_record(mg_ae_right) then
                    give back no
                end
                set mg_ae_left_keys to _mg_probe_record_keys(mg_ae_left, _mg_record_key_probes(), mg_ae_context, MG_MAX_ALIAS_NODES - mg_ae_nodes, MG_MAX_LABEL_LENGTH, MG_MAX_CODE + 1)
                set mg_ae_nodes to mg_ae_nodes + length(mg_ae_left_keys)
                set mg_ae_right_keys to _mg_probe_record_keys(mg_ae_right, _mg_record_key_probes(), mg_ae_context, MG_MAX_ALIAS_NODES - mg_ae_nodes, MG_MAX_LABEL_LENGTH, MG_MAX_CODE + 1)
                set mg_ae_nodes to mg_ae_nodes + length(mg_ae_right_keys)
                if length(mg_ae_left_keys) is not length(mg_ae_right_keys) then
                    give back no
                end
                // Build an indexed right-key map once per record pair so key
                // matching is linear instead of O(n^2).
                set mg_ae_right_index to collections.defaultdict(nothing)
                set mg_ae_key_index to 0
                while mg_ae_key_index < length(mg_ae_right_keys)
                    set mg_ae_key to mg_ae_right_keys[mg_ae_key_index]
                    set mg_ae_right_value to nothing
                    set mg_ae_fields_ok to yes
                    try
                        set mg_ae_right_value to collections.field(mg_ae_right, mg_ae_key)
                    catch mg_ae_problem
                        set mg_ae_fields_ok to no
                    end
                    if mg_ae_fields_ok is no then
                        give back _mg_fail(mg_ae_context + " alias record field access failed")
                    end
                    set mg_ae_right_index to collections.put(mg_ae_right_index, mg_ae_key, {found: yes, item: mg_ae_right_value})
                    set mg_ae_key_index to mg_ae_key_index + 1
                end
                if length(mg_ae_left_keys) > MG_MAX_ALIAS_NODES - mg_ae_nodes then
                    give back _mg_fail(mg_ae_context + " alias comparison exceeds node limit of " + to_text(MG_MAX_ALIAS_NODES))
                end
                set mg_ae_key_index to 0
                while mg_ae_key_index < length(mg_ae_left_keys)
                    set mg_ae_key to mg_ae_left_keys[mg_ae_key_index]
                    set mg_ae_right_hit to collections.get(mg_ae_right_index, mg_ae_key)
                    if mg_ae_right_hit.value is nothing then
                        give back no
                    end
                    set mg_ae_left_value to nothing
                    set mg_ae_fields_ok to yes
                    try
                        set mg_ae_left_value to collections.field(mg_ae_left, mg_ae_key)
                    catch mg_ae_problem
                        set mg_ae_fields_ok to no
                    end
                    if mg_ae_fields_ok is no then
                        give back _mg_fail(mg_ae_context + " alias record field access failed")
                    end
                    set mg_ae_work to collections.push_right(mg_ae_work, [mg_ae_left_value, mg_ae_right_hit.value.item, mg_ae_depth + 1])
                    set mg_ae_key_index to mg_ae_key_index + 1
                end
            else if is_text(mg_ae_left) or is_text(mg_ae_right) then
                if not is_text(mg_ae_left) or not is_text(mg_ae_right) then
                    give back no
                end
                if length(mg_ae_left) > MG_MAX_ALIAS_TEXT or length(mg_ae_right) > MG_MAX_ALIAS_TEXT then
                    give back _mg_fail(mg_ae_context + " alias comparison text exceeds limit of " + to_text(MG_MAX_ALIAS_TEXT) + " characters")
                end
                if mg_ae_left is not mg_ae_right then
                    give back no
                end
            else if is_number(mg_ae_left) or is_number(mg_ae_right) or type_of(mg_ae_left) is "decimal" or type_of(mg_ae_right) is "decimal" then
                set mg_ae_left_numeric to is_number(mg_ae_left) or type_of(mg_ae_left) is "decimal"
                set mg_ae_right_numeric to is_number(mg_ae_right) or type_of(mg_ae_right) is "decimal"
                if mg_ae_left_numeric is no or mg_ae_right_numeric is no then
                    give back no
                end
                // Convert both operands to exact decimal values before
                // comparing. Float normalization would round distinct
                // high-precision entries (for example 2^53 vs 2^53 + 1 or
                // 2.000000000000000001 vs 2) to equal aliases.
                if type_of(mg_ae_left) is "decimal" then
                    set mg_ae_dec_ok to yes
                    set mg_ae_left_num to nothing
                    try
                        set mg_ae_left_num to decimal.to_number(mg_ae_left)
                    catch mg_ae_problem
                        set mg_ae_dec_ok to no
                    end
                    if mg_ae_dec_ok is no then
                        give back _mg_fail(mg_ae_context + " alias numeric value must be a finite number")
                    end
                    if not is_number(mg_ae_left_num) or mg_ae_left_num is not mg_ae_left_num or mg_ae_left_num - mg_ae_left_num is not 0 then
                        give back _mg_fail(mg_ae_context + " alias numeric value must be a finite number")
                    end
                    set mg_ae_left_dec to mg_ae_left
                else
                    if mg_ae_left is not mg_ae_left or mg_ae_left - mg_ae_left is not 0 then
                        give back _mg_fail(mg_ae_context + " alias numeric value must be a finite number")
                    end
                    set mg_ae_dec_ok to yes
                    set mg_ae_left_dec to nothing
                    try
                        set mg_ae_left_dec to decimal.from_number(mg_ae_left + 0)
                    catch mg_ae_problem
                        set mg_ae_dec_ok to no
                    end
                    if mg_ae_dec_ok is no then
                        give back _mg_fail(mg_ae_context + " alias numeric value must be a finite number")
                    end
                end
                if type_of(mg_ae_right) is "decimal" then
                    set mg_ae_dec_ok to yes
                    set mg_ae_right_num to nothing
                    try
                        set mg_ae_right_num to decimal.to_number(mg_ae_right)
                    catch mg_ae_problem
                        set mg_ae_dec_ok to no
                    end
                    if mg_ae_dec_ok is no then
                        give back _mg_fail(mg_ae_context + " alias numeric value must be a finite number")
                    end
                    if not is_number(mg_ae_right_num) or mg_ae_right_num is not mg_ae_right_num or mg_ae_right_num - mg_ae_right_num is not 0 then
                        give back _mg_fail(mg_ae_context + " alias numeric value must be a finite number")
                    end
                    set mg_ae_right_dec to mg_ae_right
                else
                    if mg_ae_right is not mg_ae_right or mg_ae_right - mg_ae_right is not 0 then
                        give back _mg_fail(mg_ae_context + " alias numeric value must be a finite number")
                    end
                    set mg_ae_dec_ok to yes
                    set mg_ae_right_dec to nothing
                    try
                        set mg_ae_right_dec to decimal.from_number(mg_ae_right + 0)
                    catch mg_ae_problem
                        set mg_ae_dec_ok to no
                    end
                    if mg_ae_dec_ok is no then
                        give back _mg_fail(mg_ae_context + " alias numeric value must be a finite number")
                    end
                end
                // Decimal equality is exact and scale-insensitive, and treats
                // negative zero as equal to zero, matching existing aliases.
                if mg_ae_left_dec is not mg_ae_right_dec then
                    give back no
                end
            else if mg_ae_left is nothing or mg_ae_right is nothing or type_of(mg_ae_left) is "yes/no" or type_of(mg_ae_right) is "yes/no" then
                if mg_ae_left is mg_ae_right then
                    // Equal safe scalar values.
                else
                    give back no
                end
            else
                give back _mg_fail(mg_ae_context + " alias collection contains an unsupported value")
            end
        end
        give back yes
    end
    to _mg_min_or_default(value)
        give back _mg_require_min(value, "minimum code size")
    end
    to _mg_pow2(exponent)
        set mg_p2_exp to _mg_to_whole(exponent, "exponent")
        if mg_p2_exp < 0 or mg_p2_exp > 30 then
            give back _mg_fail("exponent must be from 0 to 30")
        end
        give back math.pow(2, mg_p2_exp)
    end
    to validate_min_code_size(value, strict)
        set mg_vm_strict to no
        if strict is yes then
            set mg_vm_strict to yes
        else if strict is no then
            set mg_vm_strict to no
        else if strict is not nothing then
            give back _mg_fail("strict must be yes or no")
        end
        set mg_vm_number to value
        if type_of(value) is "decimal" then
            set mg_vm_number to _mg_decimal_exact_whole(value)
            if mg_vm_number is nothing then
                if mg_vm_strict is yes then
                    give back _mg_fail("minimum code size must be a whole number from 2 to 8")
                end
                give back no
            end
        end
        if not is_number(mg_vm_number) then
            if mg_vm_strict is yes then
                give back _mg_fail("minimum code size must be a whole number from 2 to 8")
            end
            give back no
        end
        if mg_vm_number is not mg_vm_number then
            if mg_vm_strict is yes then
                give back _mg_fail("minimum code size must be a finite whole number from 2 to 8")
            end
            give back no
        end
        if mg_vm_number - mg_vm_number is not 0 then
            if mg_vm_strict is yes then
                give back _mg_fail("minimum code size must be a finite whole number from 2 to 8")
            end
            give back no
        end
        if mg_vm_number is not math.floor(mg_vm_number) then
            if mg_vm_strict is yes then
                give back _mg_fail("minimum code size must be a whole number from 2 to 8")
            end
            give back no
        end
        if mg_vm_number < MG_MIN_CODE_SIZE or mg_vm_number > MG_MAX_MIN_CODE_SIZE then
            if mg_vm_strict is yes then
                give back _mg_fail("minimum code size must be from 2 to 8")
            end
            give back no
        end
        give back yes
    end
    to _mg_width_for_next(next_code, min_code_size)
        set mg_wn_next to _mg_to_whole(next_code, "next_code")
        if mg_wn_next < 0 or mg_wn_next > MG_MAX_CODE + 1 then
            give back _mg_fail("next_code must be from 0 to 4096")
        end
        set mg_wn_min to _mg_require_min(min_code_size, "minimum code size")
        set mg_wn_width to mg_wn_min + 1
        while mg_wn_width < MG_MAX_CODE_SIZE and mg_wn_next >= _mg_pow2(mg_wn_width)
            set mg_wn_width to mg_wn_width + 1
        end
        give back mg_wn_width
    end
    to _mg_reset_mode(value)
        if value is nothing then
            give back "both"
        end
        if not is_text(value) then
            give back _mg_fail("mode must be encode, decode, or both")
        end
        // Bound the text before trimming/lowercasing so attacker-controlled
        // huge values cannot force native allocation amplification.
        if length(value) > 16 then
            give back _mg_fail("mode must be encode, decode, or both")
        end
        set mg_rmode_trimmed to text.trim(value)
        if length(mg_rmode_trimmed) > 8 then
            give back _mg_fail("mode must be encode, decode, or both")
        end
        set mg_rmode_text to lowercase(mg_rmode_trimmed)
        if mg_rmode_text is not "encode" and mg_rmode_text is not "decode" and mg_rmode_text is not "both" then
            give back _mg_fail("mode must be encode, decode, or both")
        end
        give back mg_rmode_text
    end
    to _mg_min_for_clear(clear_code)
        set mg_mfc_clear to _mg_to_whole(clear_code, "clear_code")
        if mg_mfc_clear is 4 then
            give back 2
        end
        if mg_mfc_clear is 8 then
            give back 3
        end
        if mg_mfc_clear is 16 then
            give back 4
        end
        if mg_mfc_clear is 32 then
            give back 5
        end
        if mg_mfc_clear is 64 then
            give back 6
        end
        if mg_mfc_clear is 128 then
            give back 7
        end
        if mg_mfc_clear is 256 then
            give back 8
        end
        give back _mg_fail("clear_code must be a power of two from 4 to 256")
        give back 2
    end
    to _mg_required_field(record, key, context)
        // Fail-closed named field access for attacker-supplied records:
        // shape errors and missing/unreadable fields become package-prefixed
        // failures instead of leaking host exceptions.
        set mg_rf_context to _mg_check_label(context, "field context")
        if not is_record(record) then
            give back _mg_fail(mg_rf_context + " must be a record")
        end
        set mg_rf_raw_key to key
        if not is_text(key) then
            give back _mg_fail(mg_rf_context + " field key must be text")
        end
        set mg_rf_key to _mg_check_label(key, "field key")
        set mg_rf_found to no
        set mg_rf_value to nothing
        try
            set mg_rf_value to collections.field(record, mg_rf_raw_key)
            set mg_rf_found to yes
        catch mg_rf_problem
            set mg_rf_found to no
        end
        if mg_rf_found is no then
            give back _mg_fail(mg_rf_context + " is missing field '" + mg_rf_key + "'")
        end
        give back mg_rf_value
    end
    to _mg_cw_list_field(record, key, expected_len)
        if not is_record(record) then
            give back _mg_fail("code_width record must be a record")
        end
        set mg_clf_raw_key to key
        set key to _mg_check_label(key, "code_width field key")
        if expected_len is not nothing then
            set mg_clf_expected to _mg_to_whole(expected_len, "expected length")
            if mg_clf_expected < 0 then
                give back _mg_fail("expected length must not be negative")
            end
            set expected_len to mg_clf_expected
        end
        set mg_clf_found to yes
        set mg_clf_value to nothing
        try
            set mg_clf_value to collections.field(record, mg_clf_raw_key)
        catch mg_clf_problem
            set mg_clf_found to no
        end
        if mg_clf_found is no or not is_list(mg_clf_value) then
            give back _mg_fail("code_width record " + key + " must be a list")
        end
        if length(mg_clf_value) > MG_MAX_CODE + 1 then
            give back _mg_fail("code_width record " + key + " exceeds dictionary ceiling")
        end
        if expected_len is not nothing and length(mg_clf_value) is not expected_len then
            give back _mg_fail("code_width record " + key + " has inconsistent length")
        end
        give back yes
    end
    to _mg_cw_dict_field(record, key, expected_len)
        if not is_record(record) then
            give back _mg_fail("code_width record must be a record")
        end
        set mg_cdf_raw_key to key
        set key to _mg_check_label(key, "code_width field key")
        if expected_len is not nothing then
            set mg_cdf_expected to _mg_to_whole(expected_len, "expected length")
            if mg_cdf_expected < 0 then
                give back _mg_fail("expected length must not be negative")
            end
            set expected_len to mg_cdf_expected
        end
        // Access the nested dictionary only through named fields. Never call
        // keys() on attacker-controlled nested records: hostile key counts
        // then cost O(1) rather than forcing a full key-list allocation.
        set mg_cdf_found to yes
        set mg_cdf_value to nothing
        try
            set mg_cdf_value to collections.field(record, mg_cdf_raw_key)
        catch mg_cdf_problem
            set mg_cdf_found to no
        end
        if mg_cdf_found is no or not is_record(mg_cdf_value) then
            give back _mg_fail("code_width record " + key + " must be a dictionary")
        end
        set mg_cdf_entries_found to yes
        set mg_cdf_entries to nothing
        try
            set mg_cdf_entries to collections.field(mg_cdf_value, "entries")
        catch mg_cdf_entries_problem
            set mg_cdf_entries_found to no
        end
        if mg_cdf_entries_found is no then
            give back _mg_fail("code_width record " + key + " must be a dictionary")
        end
        if not is_list(mg_cdf_entries) then
            give back _mg_fail("code_width record " + key + " entries must be a list")
        end
        // Cap nested dictionary key counts too; the entries field was fetched
        // by name first so shape errors fail before scanning the key list.
        // State dictionaries built by collections.defaultdict carry a factory
        // field and may hold up to MG_MAX_CODE + 1 entries; ordinary record
        // fields retain the 64-key validation cap.
        set mg_cdf_has_factory to yes
        try
            collections.field(mg_cdf_value, "factory")
        catch mg_cdf_factory_problem
            set mg_cdf_has_factory to no
        end
        if mg_cdf_has_factory then
            _mg_bounded_keys(mg_cdf_value, "code_width record " + key, nothing, MG_MAX_ALIAS_TEXT, MG_MAX_CODE + 1)
        else
            _mg_bounded_keys(mg_cdf_value, "code_width record " + key, nothing, MG_MAX_ALIAS_TEXT, nothing)
        end
        if length(mg_cdf_entries) > MG_MAX_CODE + 1 then
            give back _mg_fail("code_width record " + key + " exceeds dictionary ceiling")
        end
        if expected_len is not nothing and length(mg_cdf_entries) is not expected_len then
            give back _mg_fail("code_width record " + key + " has inconsistent length")
        end
        give back yes
    end
    to code_width(value, min_code_size)
        if min_code_size is nothing then
            if is_record(value) then
                // Every recognized field in the record is validated, even when
                // another field already supplies the answer. Conflicting aliases
                // (code_width/code_size/width, min/min_code_size, clear/clear_code,
                // end code aliases, next aliases, overflow, mode, and collection
                // shapes) or an impossible width for the stated minimum code size
                // are rejected instead of silently ignored.
                set mg_cw_keys to _mg_record_keys(value, ["code_width", "code_size", "min_code_size", "min", "mode", "clear_code", "clear", "end_code", "eoi_code", "end_of_information", "next_code", "next", "width", "overflow", "table", "dictionary", "reverse", "transitions", "literal_reverse", "reverse_literals", "entries"], "code_width record")
                set mg_cw_found to no
                set mg_cw_width to nothing
                if "code_width" is in mg_cw_keys then
                    set mg_cw_width to _mg_require_width(_mg_required_field(value, "code_width", "code_width record"), "code width")
                    set mg_cw_found to yes
                end
                if "code_size" is in mg_cw_keys then
                    set mg_cw_size to _mg_require_width(_mg_required_field(value, "code_size", "code_width record"), "code size")
                    if mg_cw_found is yes and mg_cw_size is not mg_cw_width then
                        give back _mg_fail("code_width and code_size must match when both are given")
                    end
                    set mg_cw_width to mg_cw_size
                    set mg_cw_found to yes
                end
                if "width" is in mg_cw_keys then
                    set mg_cw_width_alias to _mg_require_width(_mg_required_field(value, "width", "code_width record"), "width")
                    if mg_cw_found is yes and mg_cw_width_alias is not mg_cw_width then
                        give back _mg_fail("code_width, code_size, and width must match when given together")
                    end
                    set mg_cw_width to mg_cw_width_alias
                    set mg_cw_found to yes
                end
                set mg_cw_min_found to no
                set mg_cw_min_explicit to no
                set mg_cw_min to nothing
                if "min_code_size" is in mg_cw_keys then
                    set mg_cw_min to _mg_require_min(_mg_required_field(value, "min_code_size", "code_width record"), "minimum code size")
                    set mg_cw_min_found to yes
                    set mg_cw_min_explicit to yes
                end
                if "min" is in mg_cw_keys then
                    set mg_cw_min_alias to _mg_require_min(_mg_required_field(value, "min", "code_width record"), "minimum code size")
                    if mg_cw_min_found is yes and mg_cw_min_alias is not mg_cw_min then
                        give back _mg_fail("min and min_code_size must match when both are given")
                    end
                    set mg_cw_min to mg_cw_min_alias
                    set mg_cw_min_found to yes
                    set mg_cw_min_explicit to yes
                end
                if "mode" is in mg_cw_keys then
                    set mg_cw_mode to _mg_reset_mode(_mg_required_field(value, "mode", "code_width record"))
                end
                set mg_cw_clear_found to no
                set mg_cw_clear_value to nothing
                if "clear_code" is in mg_cw_keys then
                    set mg_cw_cc to _mg_to_whole(_mg_required_field(value, "clear_code", "code_width record"), "clear_code")
                    if mg_cw_cc < 4 or mg_cw_cc > 256 then
                        give back _mg_fail("clear_code must be from 4 to 256")
                    end
                    if mg_cw_min_found is yes then
                        if mg_cw_cc is not _mg_pow2(mg_cw_min) then
                            give back _mg_fail("clear_code must match minimum code size")
                        end
                    end
                    set mg_cw_clear_value to mg_cw_cc
                    set mg_cw_clear_found to yes
                end
                if "clear" is in mg_cw_keys then
                    set mg_cw_clear_alias to _mg_to_whole(_mg_required_field(value, "clear", "code_width record"), "clear")
                    if mg_cw_clear_alias < 4 or mg_cw_clear_alias > 256 then
                        give back _mg_fail("clear must be from 4 to 256")
                    end
                    if mg_cw_clear_found is yes and mg_cw_clear_alias is not mg_cw_clear_value then
                        give back _mg_fail("clear and clear_code must match when both are given")
                    end
                    if mg_cw_min_found is yes then
                        if mg_cw_clear_alias is not _mg_pow2(mg_cw_min) then
                            give back _mg_fail("clear must match minimum code size")
                        end
                    end
                    set mg_cw_clear_value to mg_cw_clear_alias
                    set mg_cw_clear_found to yes
                end
                if mg_cw_min_found is no and mg_cw_clear_found is yes then
                    set mg_cw_min to _mg_min_for_clear(mg_cw_clear_value)
                    set mg_cw_min_found to yes
                end
                set mg_cw_clear to nothing
                if mg_cw_min_found is yes then
                    set mg_cw_clear to _mg_pow2(mg_cw_min)
                else if mg_cw_clear_found is yes then
                    set mg_cw_clear to mg_cw_clear_value
                end
                set mg_cw_end_found to no
                set mg_cw_end_value to nothing
                if "end_code" is in mg_cw_keys then
                    set mg_cw_ec to _mg_to_whole(_mg_required_field(value, "end_code", "code_width record"), "end_code")
                    if mg_cw_ec < 5 or mg_cw_ec > 257 then
                        give back _mg_fail("end_code must be from 5 to 257")
                    end
                    if mg_cw_clear is not nothing then
                        if mg_cw_ec is not mg_cw_clear + 1 then
                            give back _mg_fail("end_code must equal clear_code + 1")
                        end
                    end
                    set mg_cw_end_value to mg_cw_ec
                    set mg_cw_end_found to yes
                end
                if "eoi_code" is in mg_cw_keys then
                    set mg_cw_eoi to _mg_to_whole(_mg_required_field(value, "eoi_code", "code_width record"), "eoi_code")
                    if mg_cw_eoi < 5 or mg_cw_eoi > 257 then
                        give back _mg_fail("eoi_code must be from 5 to 257")
                    end
                    if mg_cw_end_found is yes and mg_cw_eoi is not mg_cw_end_value then
                        give back _mg_fail("eoi_code and end_code must match when both are given")
                    end
                    if mg_cw_clear is not nothing then
                        if mg_cw_eoi is not mg_cw_clear + 1 then
                            give back _mg_fail("eoi_code must equal clear_code + 1")
                        end
                    end
                    set mg_cw_end_value to mg_cw_eoi
                    set mg_cw_end_found to yes
                end
                if "end_of_information" is in mg_cw_keys then
                    set mg_cw_eoi_name to _mg_to_whole(_mg_required_field(value, "end_of_information", "code_width record"), "end_of_information")
                    if mg_cw_eoi_name < 5 or mg_cw_eoi_name > 257 then
                        give back _mg_fail("end_of_information must be from 5 to 257")
                    end
                    if mg_cw_end_found is yes and mg_cw_eoi_name is not mg_cw_end_value then
                        give back _mg_fail("end_of_information and end_code must match when both are given")
                    end
                    if mg_cw_clear is not nothing then
                        if mg_cw_eoi_name is not mg_cw_clear + 1 then
                            give back _mg_fail("end_of_information must equal clear_code + 1")
                        end
                    end
                    set mg_cw_end_value to mg_cw_eoi_name
                    set mg_cw_end_found to yes
                end
                if mg_cw_end_found is yes and mg_cw_clear is nothing then
                    // An end code on its own still determines the only clear
                    // code that could be valid (clear = end - 1), so reject
                    // non-power-of-two implied clear codes instead of
                    // accepting a contradictory state record.
                    set mg_cw_end_clear to mg_cw_end_value - 1
                    if mg_cw_end_clear < 4 or mg_cw_end_clear > 256 then
                        give back _mg_fail("end_code must equal clear_code + 1")
                    end
                    set mg_cw_end_min to _mg_min_for_clear(mg_cw_end_clear)
                    set mg_cw_clear to mg_cw_end_clear
                    set mg_cw_clear_value to mg_cw_end_clear
                    set mg_cw_clear_found to yes
                    set mg_cw_min to mg_cw_end_min
                    set mg_cw_min_found to yes
                end
                set mg_cw_next_found to no
                set mg_cw_next_value to nothing
                if "next_code" is in mg_cw_keys then
                    set mg_cw_nc to _mg_to_whole(_mg_required_field(value, "next_code", "code_width record"), "next_code")
                    if mg_cw_nc < 0 or mg_cw_nc > MG_MAX_CODE + 1 then
                        give back _mg_fail("next_code must be from 0 to 4096")
                    end
                    if mg_cw_clear is not nothing then
                        if mg_cw_nc < mg_cw_clear + 2 then
                            give back _mg_fail("next_code must be at least clear_code + 2")
                        end
                    end
                    set mg_cw_next_value to mg_cw_nc
                    set mg_cw_next_found to yes
                end
                if "next" is in mg_cw_keys then
                    set mg_cw_next_alias to _mg_to_whole(_mg_required_field(value, "next", "code_width record"), "next")
                    if mg_cw_next_alias < 0 or mg_cw_next_alias > MG_MAX_CODE + 1 then
                        give back _mg_fail("next must be from 0 to 4096")
                    end
                    if mg_cw_next_found is yes and mg_cw_next_alias is not mg_cw_next_value then
                        give back _mg_fail("next and next_code must match when both are given")
                    end
                    if mg_cw_clear is not nothing then
                        if mg_cw_next_alias < mg_cw_clear + 2 then
                            give back _mg_fail("next must be at least clear_code + 2")
                        end
                    end
                    set mg_cw_next_value to mg_cw_next_alias
                    set mg_cw_next_found to yes
                end
                if "entries" is in mg_cw_keys then
                    set mg_cw_entries to _mg_to_whole(_mg_required_field(value, "entries", "code_width record"), "entries")
                    if mg_cw_entries < 0 or mg_cw_entries > MG_MAX_CODE + 1 then
                        give back _mg_fail("entries must be from 0 to 4096")
                    end
                    if mg_cw_next_found is yes and mg_cw_entries is not mg_cw_next_value then
                        give back _mg_fail("entries and next_code must match when both are given")
                    end
                    if mg_cw_clear is not nothing then
                        if mg_cw_entries < mg_cw_clear + 2 then
                            give back _mg_fail("entries must be at least clear_code + 2")
                        end
                    end
                    set mg_cw_next_value to mg_cw_entries
                    set mg_cw_next_found to yes
                end
                set mg_cw_overflow_found to no
                set mg_cw_overflow_value to nothing
                if "overflow" is in mg_cw_keys then
                    set mg_cw_overflow to _mg_to_whole(_mg_required_field(value, "overflow", "code_width record"), "overflow")
                    if mg_cw_overflow < 8 or mg_cw_overflow > 4096 then
                        give back _mg_fail("overflow must be from 8 to 4096")
                    end
                    set mg_cw_overflow_ok to no
                    set mg_cw_probe_width to 3
                    while mg_cw_probe_width <= MG_MAX_CODE_SIZE
                        if mg_cw_overflow is _mg_pow2(mg_cw_probe_width) then
                            set mg_cw_overflow_ok to yes
                        end
                        set mg_cw_probe_width to mg_cw_probe_width + 1
                    end
                    if mg_cw_overflow_ok is no then
                        give back _mg_fail("overflow must be a power of two from 8 to 4096")
                    end
                    if mg_cw_found is yes then
                        if mg_cw_overflow is not _mg_pow2(mg_cw_width) then
                            give back _mg_fail("overflow must equal 2^code_width")
                        end
                    end
                    set mg_cw_overflow_value to mg_cw_overflow
                    set mg_cw_overflow_found to yes
                end
                // Shape-check every collection and remember its length so
                // states whose clear code is only implied by next_code can
                // still be validated against a single candidate minimum.
                set mg_cw_table_len to nothing
                if "table" is in mg_cw_keys then
                    _mg_cw_list_field(value, "table", nothing)
                    set mg_cw_table_len to length(_mg_required_field(value, "table", "code_width record"))
                end
                set mg_cw_dictionary_len to nothing
                if "dictionary" is in mg_cw_keys then
                    _mg_cw_list_field(value, "dictionary", nothing)
                    set mg_cw_dictionary_len to length(_mg_required_field(value, "dictionary", "code_width record"))
                end
                set mg_cw_reverse_len to nothing
                if "reverse" is in mg_cw_keys then
                    _mg_cw_dict_field(value, "reverse", nothing)
                    set mg_cw_reverse_len to length(_mg_required_field(_mg_required_field(value, "reverse", "code_width record"), "entries", "code_width reverse"))
                end
                set mg_cw_transitions_len to nothing
                if "transitions" is in mg_cw_keys then
                    _mg_cw_dict_field(value, "transitions", nothing)
                    set mg_cw_transitions_len to length(_mg_required_field(_mg_required_field(value, "transitions", "code_width record"), "entries", "code_width transitions"))
                end
                set mg_cw_literal_observed to nothing
                if "literal_reverse" is in mg_cw_keys then
                    _mg_cw_dict_field(value, "literal_reverse", nothing)
                    set mg_cw_literal_observed to length(_mg_required_field(_mg_required_field(value, "literal_reverse", "code_width record"), "entries", "code_width literal_reverse"))
                end
                set mg_cw_reverse_literals_observed to nothing
                if "reverse_literals" is in mg_cw_keys then
                    _mg_cw_dict_field(value, "reverse_literals", nothing)
                    set mg_cw_reverse_literals_observed to length(_mg_required_field(_mg_required_field(value, "reverse_literals", "code_width record"), "entries", "code_width reverse_literals"))
                end
                if mg_cw_literal_observed is not nothing and mg_cw_reverse_literals_observed is not nothing then
                    if mg_cw_literal_observed is not mg_cw_reverse_literals_observed then
                        give back _mg_fail("code_width record literal_reverse and reverse_literals must match when both are given")
                    end
                end
                set mg_cw_inferred_literal_len to mg_cw_literal_observed
                if mg_cw_inferred_literal_len is nothing then
                    set mg_cw_inferred_literal_len to mg_cw_reverse_literals_observed
                end
                if mg_cw_clear is nothing and mg_cw_inferred_literal_len is not nothing then
                    // The inverse literal table has exactly clear_code
                    // entries, so its length also implies the clear code
                    // rather than skipping the length check entirely.
                    if mg_cw_inferred_literal_len < 4 or mg_cw_inferred_literal_len > 256 then
                        give back _mg_fail("code_width record literal_reverse has inconsistent length")
                    end
                    set mg_cw_literal_min to _mg_min_for_clear(mg_cw_inferred_literal_len)
                    set mg_cw_clear to mg_cw_inferred_literal_len
                    set mg_cw_clear_value to mg_cw_inferred_literal_len
                    set mg_cw_clear_found to yes
                    set mg_cw_min to mg_cw_literal_min
                    set mg_cw_min_found to yes
                    if mg_cw_next_found is yes then
                        if mg_cw_next_value < mg_cw_clear + 2 then
                            give back _mg_fail("next_code must be at least clear_code + 2")
                        end
                    end
                end
                // With no next_code/next/entries supplied, the record is an
                // initial post-clear state whose dictionary collections must
                // all be empty (expected length 0). Make that explicit instead
                // of leaving the expected length implicit.
                set mg_cw_dict_len to 0
                if mg_cw_next_found is yes then
                    if mg_cw_clear is not nothing then
                        set mg_cw_dict_len to mg_cw_next_value - (mg_cw_clear + 2)
                    else
                        // Deferred to the candidate-minimum loop below.
                        set mg_cw_dict_len to nothing
                    end
                end
                set mg_cw_literal_len to nothing
                if mg_cw_clear is not nothing then
                    set mg_cw_literal_len to mg_cw_clear
                end
                if mg_cw_dict_len is not nothing then
                    if mg_cw_table_len is not nothing and mg_cw_table_len is not mg_cw_dict_len then
                        give back _mg_fail("code_width record table has inconsistent length")
                    end
                    if mg_cw_dictionary_len is not nothing and mg_cw_dictionary_len is not mg_cw_dict_len then
                        give back _mg_fail("code_width record dictionary has inconsistent length")
                    end
                    if mg_cw_reverse_len is not nothing and mg_cw_reverse_len is not mg_cw_dict_len then
                        give back _mg_fail("code_width record reverse has inconsistent length")
                    end
                    if mg_cw_transitions_len is not nothing and mg_cw_transitions_len is not mg_cw_dict_len then
                        give back _mg_fail("code_width record transitions has inconsistent length")
                    end
                end
                if mg_cw_literal_len is not nothing then
                    if mg_cw_literal_observed is not nothing and mg_cw_literal_observed is not mg_cw_literal_len then
                        give back _mg_fail("code_width record literal_reverse has inconsistent length")
                    end
                    if mg_cw_reverse_literals_observed is not nothing and mg_cw_reverse_literals_observed is not mg_cw_literal_len then
                        give back _mg_fail("code_width record reverse_literals has inconsistent length")
                    end
                end
                // Alias pairs describe the same logical state, so equal lengths
                // are not enough: contradictory contents must fail closed. Use a
                // bounded iterative comparison instead of deep structural `is`
                // so nested or alias-heavy records cannot exhaust the stack.
                if "table" is in mg_cw_keys and "dictionary" is in mg_cw_keys then
                    set mg_cw_table_value to _mg_required_field(value, "table", "code_width record")
                    set mg_cw_dictionary_value to _mg_required_field(value, "dictionary", "code_width record")
                    if _mg_alias_equal(mg_cw_table_value, mg_cw_dictionary_value, "code_width record table and dictionary") is no then
                        give back _mg_fail("code_width record table and dictionary must match when both are given")
                    end
                end
                if "reverse" is in mg_cw_keys and "transitions" is in mg_cw_keys then
                    set mg_cw_rev_entries to _mg_required_field(_mg_required_field(value, "reverse", "code_width record"), "entries", "code_width reverse")
                    set mg_cw_trans_entries to _mg_required_field(_mg_required_field(value, "transitions", "code_width record"), "entries", "code_width transitions")
                    if _mg_alias_equal(mg_cw_rev_entries, mg_cw_trans_entries, "code_width record reverse and transitions") is no then
                        give back _mg_fail("code_width record reverse and transitions must match when both are given")
                    end
                end
                if "literal_reverse" is in mg_cw_keys and "reverse_literals" is in mg_cw_keys then
                    set mg_cw_lit_entries to _mg_required_field(_mg_required_field(value, "literal_reverse", "code_width record"), "entries", "code_width literal_reverse")
                    set mg_cw_rlit_entries to _mg_required_field(_mg_required_field(value, "reverse_literals", "code_width record"), "entries", "code_width reverse_literals")
                    if _mg_alias_equal(mg_cw_lit_entries, mg_cw_rlit_entries, "code_width record literal_reverse and reverse_literals") is no then
                        give back _mg_fail("code_width record literal_reverse and reverse_literals must match when both are given")
                    end
                end
                if mg_cw_min_found is yes then
                    if mg_cw_next_found is yes and mg_cw_clear is not nothing then
                        if mg_cw_next_value < mg_cw_clear + 2 then
                            give back _mg_fail("next_code must be at least clear_code + 2")
                        end
                    end
                    if mg_cw_found is yes then
                        if mg_cw_width < mg_cw_min + 1 then
                            give back _mg_fail("code width " + to_text(mg_cw_width) + " is narrower than minimum code size " + to_text(mg_cw_min) + " allows")
                        end
                        if mg_cw_min_explicit is no and mg_cw_clear_found is yes and mg_cw_next_found is no and mg_cw_width is not mg_cw_min + 1 then
                            give back _mg_fail("code width " + to_text(mg_cw_width) + " contradicts clear_code " + to_text(mg_cw_clear_value))
                        end
                        if mg_cw_next_found is yes then
                            set mg_cw_expected_width to _mg_width_for_next(mg_cw_next_value, mg_cw_min)
                            if mg_cw_width is not mg_cw_expected_width then
                                give back _mg_fail("code width " + to_text(mg_cw_width) + " contradicts next_code " + to_text(mg_cw_next_value))
                            end
                        end
                    else
                        if mg_cw_next_found is yes then
                            set mg_cw_width to _mg_width_for_next(mg_cw_next_value, mg_cw_min)
                        else
                            set mg_cw_width to mg_cw_min + 1
                        end
                        set mg_cw_found to yes
                    end
                else if mg_cw_found is yes and mg_cw_next_found is yes then
                    // Without an explicit minimum or clear code, accept the
                    // pair only when at least one minimum code size makes the
                    // next-code value, width, and every supplied collection
                    // length consistent together.
                    set mg_cw_candidate_ok to no
                    set mg_cw_candidate_min to MG_MIN_CODE_SIZE
                    while mg_cw_candidate_min <= MG_MAX_MIN_CODE_SIZE and mg_cw_candidate_ok is no
                        set mg_cw_candidate_clear to _mg_pow2(mg_cw_candidate_min)
                        if mg_cw_next_value >= mg_cw_candidate_clear + 2 and mg_cw_next_value <= MG_MAX_CODE + 1 then
                            if mg_cw_width is _mg_width_for_next(mg_cw_next_value, mg_cw_candidate_min) then
                                if mg_cw_width >= mg_cw_candidate_min + 1 then
                                    set mg_cw_candidate_dict_len to mg_cw_next_value - (mg_cw_candidate_clear + 2)
                                    set mg_cw_candidate_ok to yes
                                    if mg_cw_table_len is not nothing and mg_cw_table_len is not mg_cw_candidate_dict_len then
                                        set mg_cw_candidate_ok to no
                                    end
                                    if mg_cw_dictionary_len is not nothing and mg_cw_dictionary_len is not mg_cw_candidate_dict_len then
                                        set mg_cw_candidate_ok to no
                                    end
                                    if mg_cw_reverse_len is not nothing and mg_cw_reverse_len is not mg_cw_candidate_dict_len then
                                        set mg_cw_candidate_ok to no
                                    end
                                    if mg_cw_transitions_len is not nothing and mg_cw_transitions_len is not mg_cw_candidate_dict_len then
                                        set mg_cw_candidate_ok to no
                                    end
                                    if mg_cw_literal_observed is not nothing and mg_cw_literal_observed is not mg_cw_candidate_clear then
                                        set mg_cw_candidate_ok to no
                                    end
                                    if mg_cw_reverse_literals_observed is not nothing and mg_cw_reverse_literals_observed is not mg_cw_candidate_clear then
                                        set mg_cw_candidate_ok to no
                                    end
                                end
                            end
                        end
                        set mg_cw_candidate_min to mg_cw_candidate_min + 1
                    end
                    if mg_cw_candidate_ok is no then
                        give back _mg_fail("code width " + to_text(mg_cw_width) + " contradicts next_code " + to_text(mg_cw_next_value))
                    end
                end
                if mg_cw_found is yes and mg_cw_overflow_found is yes then
                    if mg_cw_overflow_value is not _mg_pow2(mg_cw_width) then
                        give back _mg_fail("overflow must equal 2^code_width")
                    end
                end
                if mg_cw_found is yes then
                    give back mg_cw_width
                end
            end
            set mg_cw_single to _mg_require_min(value, "minimum code size")
            if mg_cw_single >= 3 and mg_cw_single <= 7 then
                give back _mg_fail("code_width argument " + to_text(mg_cw_single) + " is ambiguous: pass a record for a width or pass next code and minimum code size")
            end
            give back mg_cw_single + 1
        end
        set mg_cw_first to _mg_to_whole(value, "code width argument")
        set mg_cw_second to _mg_require_min(min_code_size, "minimum code size")
        set mg_cw_next to mg_cw_first
        set mg_cw_min to mg_cw_second
        if mg_cw_first >= MG_MIN_CODE_SIZE and mg_cw_first <= MG_MAX_MIN_CODE_SIZE then
            if mg_cw_first < mg_cw_second then
                give back _mg_fail("code_width arguments are ambiguous: pass next code first and minimum code size second")
            end
        end
        set mg_cw_pos_clear to _mg_pow2(mg_cw_min)
        if mg_cw_next < 0 then
            give back _mg_fail("next code must not be negative")
        end
        if mg_cw_next < mg_cw_pos_clear + 2 then
            give back _mg_fail("next code must be at least clear_code + 2")
        end
        if mg_cw_next > MG_MAX_CODE + 1 then
            give back _mg_fail("next code must be from 0 to 4096")
        end
        give back _mg_width_for_next(mg_cw_next, mg_cw_min)
    end
    to _mg_decode_table(clear_code)
        // The decoder table is a list indexed by code - (clear_code + 2).
        // Literal codes are resolved directly, so a freshly reset dictionary
        // has no appended entries yet.
        set mg_dt_clear to _mg_to_whole(clear_code, "clear_code")
        if mg_dt_clear is not 4 and mg_dt_clear is not 8 and mg_dt_clear is not 16 and mg_dt_clear is not 32 and mg_dt_clear is not 64 and mg_dt_clear is not 128 and mg_dt_clear is not 256 then
            give back _mg_fail("clear_code must be a power of two from 4 to 256")
        end
        give back []
    end
    to _mg_table_entry(table, code, clear_code)
        if not is_list(table) then
            give back _mg_fail("decoder table must be a list")
        end
        set mg_te_code to _mg_to_whole(code, "code")
        set mg_te_clear to _mg_to_whole(clear_code, "clear_code")
        if mg_te_clear is not 4 and mg_te_clear is not 8 and mg_te_clear is not 16 and mg_te_clear is not 32 and mg_te_clear is not 64 and mg_te_clear is not 128 and mg_te_clear is not 256 then
            give back _mg_fail("clear_code must be a power of two from 4 to 256")
        end
        if mg_te_code < 0 or mg_te_code > MG_MAX_CODE then
            give back nothing
        end
        if mg_te_code < mg_te_clear then
            give back [mg_te_code]
        end
        set mg_te_index to mg_te_code - (mg_te_clear + 2)
        if mg_te_index < 0 or mg_te_index >= length(table) then
            give back nothing
        end
        give back table[mg_te_index]
    end
    to _mg_option_allowed_keys(allowed)
        // Per-call option allowlist validation. Direct historical helper
        // calls without an explicit allowlist retain only the a/b probe keys
        // used by the hardening tests; public entry points and internal
        // callers always pass their exact API option key set.
        if allowed is nothing then
            give back ["a", "b"]
        end
        if not is_list(allowed) then
            give back _mg_fail("option allowed keys must be a list")
        end
        if length(allowed) > MG_MAX_OPTION_KEYS then
            give back _mg_fail("option allowed keys exceed limit of " + to_text(MG_MAX_OPTION_KEYS))
        end
        set mg_oak_index to 0
        while mg_oak_index < length(allowed)
            set mg_oak_key to allowed[mg_oak_index]
            if not is_text(mg_oak_key) then
                give back _mg_fail("option allowed keys must be text")
            end
            if _mg_is_identifier_text(mg_oak_key) is no then
                give back _mg_fail("option allowed key must be a valid identifier")
            end
            set mg_oak_index to mg_oak_index + 1
        end
        give back allowed
    end
    to _mg_option(options, key, fallback, allowed)
        if options is not nothing and not is_record(options) then
            give back _mg_fail("options must be a record or nothing")
        end
        set mg_o_raw_key to key
        set key to _mg_check_label(key, "option key")
        if _mg_is_identifier_text(mg_o_raw_key) is no then
            give back _mg_fail(key + " must be a valid identifier")
        end
        set mg_o_allowed to _mg_option_allowed_keys(allowed)
        if is_record(options) then
            // Absent option keys use the fallback, but the option record's
            // entire key set must be within the caller's explicit allowlist.
            // Bounded probing rejects smuggled union keys without enumerating
            // attacker-controlled records.
            set mg_o_keys to _mg_probe_record_keys(options, mg_o_allowed, "option record", nothing, MG_MAX_LABEL_LENGTH, nothing)
            if not (mg_o_raw_key is in mg_o_keys) then
                give back fallback
            end
            set mg_o_value to nothing
            set mg_o_found to yes
            try
                set mg_o_value to collections.field(options, mg_o_raw_key)
            catch mg_o_problem
                set mg_o_found to no
            end
            if mg_o_found is no then
                give back _mg_fail("option key '" + key + "' could not be read")
            end
            give back mg_o_value
        end
        give back fallback
    end
    to _mg_limit(options, key, fallback, allowed)
        set mg_lim_raw_key to key
        set key to _mg_check_label(key, "option key")
        set mg_lim_value to _mg_option(options, mg_lim_raw_key, fallback, allowed)
        // Explicit nothing is not a disable switch for untrusted options: it
        // falls through to whole-number validation and fails closed. The
        // upper bound keeps every derived cap (max_input * 8 and
        // max_output + 4096) finite and exact for huge finite literals.
        set mg_lim_number to _mg_to_whole(mg_lim_value, key)
        if mg_lim_number < 0 then
            give back _mg_fail(key + " must not be negative")
        end
        if mg_lim_number > MG_MAX_LIMIT then
            give back _mg_fail(key + " must be at most " + to_text(MG_MAX_LIMIT))
        end
        give back mg_lim_number
    end
    to _mg_literal_reverse_table(clear_code)
        // Inverse of the initial decoder table: each single-symbol sequence is
        // keyed by its decimal literal text and maps to its code. Dictionary
        // transitions built while encoding use pair keys ("prefix_code,symbol")
        // and are deliberately kept in a separate table below.
        set mg_rt_clear to _mg_to_whole(clear_code, "clear_code")
        if mg_rt_clear is not 4 and mg_rt_clear is not 8 and mg_rt_clear is not 16 and mg_rt_clear is not 32 and mg_rt_clear is not 64 and mg_rt_clear is not 128 and mg_rt_clear is not 256 then
            give back _mg_fail("clear_code must be a power of two from 4 to 256")
        end
        set mg_rt_table to collections.defaultdict(nothing)
        set mg_rt_index to 0
        while mg_rt_index < mg_rt_clear
            set mg_rt_table to collections.put(mg_rt_table, to_text(mg_rt_index), mg_rt_index)
            set mg_rt_index to mg_rt_index + 1
        end
        give back mg_rt_table
    end
    to _mg_empty_pair_table()
        give back collections.defaultdict(nothing)
    end
    to _mg_empty_encode_buckets()
        give back MG_ENCODE_EMPTY_BUCKETS
    end
    to _mg_copy_list(source)
        if not is_list(source) then
            give back _mg_fail("state list source must be a list")
        end
        if length(source) > MG_MAX_STATE_LIST_COPY then
            give back _mg_fail("state list source exceeds ceiling of " + to_text(MG_MAX_STATE_LIST_COPY) + " items")
        end
        set mg_cpl_out to []
        set mg_cpl_index to 0
        while mg_cpl_index < length(source)
            append("mg_cpl_out", source[mg_cpl_index])
            set mg_cpl_index to mg_cpl_index + 1
        end
        give back mg_cpl_out
    end
    to _mg_pair_table_key(key)
        // Pair-table keys are internal decimal/transition labels or safe
        // finite numbers. Reject unhashable collections, records, non-finite
        // numbers, and oversized text before collections.put can see them.
        if is_text(key) then
            if length(key) > MG_MAX_LABEL_LENGTH then
                give back _mg_fail("state dictionary source key exceeds limit of " + to_text(MG_MAX_LABEL_LENGTH) + " characters")
            end
            give back key
        end
        if is_number(key) then
            if key is not key or key - key is not 0 then
                give back _mg_fail("state dictionary source numeric key must be finite")
            end
            if key > MG_MAX_SAFE_INTEGER or key < -MG_MAX_SAFE_INTEGER then
                give back _mg_fail("state dictionary source numeric key exceeds safe integer ceiling")
            end
            give back key
        end
        give back _mg_fail("state dictionary source key must be bounded text or a safe number")
    end
    to _mg_copy_pair_table(source)
        if not is_record(source) then
            give back _mg_fail("state dictionary source must be a dictionary")
        end
        set mg_cpt_entries to _mg_required_field(source, "entries", "state dictionary source")
        if not is_list(mg_cpt_entries) then
            give back _mg_fail("state dictionary source entries must be a list")
        end
        if length(mg_cpt_entries) > MG_MAX_CODE + 1 then
            give back _mg_fail("state dictionary source exceeds dictionary ceiling")
        end
        set mg_cpt_out to collections.defaultdict(nothing)
        set mg_cpt_index to 0
        while mg_cpt_index < length(mg_cpt_entries)
            set mg_cpt_entry to mg_cpt_entries[mg_cpt_index]
            if not is_list(mg_cpt_entry) or length(mg_cpt_entry) is not 2 then
                give back _mg_fail("state dictionary source entries must be key/value pairs")
            end
            set mg_cpt_key to _mg_pair_table_key(mg_cpt_entry[0])
            try
                set mg_cpt_out to collections.put(mg_cpt_out, mg_cpt_key, mg_cpt_entry[1])
            catch mg_cpt_problem
                give back _mg_fail("state dictionary source key could not be stored")
            end
            set mg_cpt_index to mg_cpt_index + 1
        end
        give back mg_cpt_out
    end
    to reset_dictionary(min_code_size, mode)
        set mg_rd_arg to min_code_size
        set mg_rd_mode_arg to mode
        if is_record(mg_rd_arg) then
            set mg_rd_record to mg_rd_arg
            set mg_rd_record_keys to _mg_record_keys(mg_rd_record, ["min_code_size", "min", "mode"], "reset_dictionary record")
            if mg_rd_mode_arg is not nothing then
                give back _mg_fail("minimum code size record cannot be combined with a mode argument")
            end
            if "mode" is in mg_rd_record_keys then
                set mg_rd_mode_arg to _mg_required_field(mg_rd_record, "mode", "reset_dictionary record")
            end
            set mg_rd_min_found to no
            set mg_rd_min_value to nothing
            if "min_code_size" is in mg_rd_record_keys then
                set mg_rd_min_value to _mg_require_min(_mg_required_field(mg_rd_record, "min_code_size", "reset_dictionary record"), "minimum code size")
                set mg_rd_min_found to yes
            end
            if "min" is in mg_rd_record_keys then
                set mg_rd_min_alias to _mg_require_min(_mg_required_field(mg_rd_record, "min", "reset_dictionary record"), "minimum code size")
                if mg_rd_min_found is yes and mg_rd_min_alias is not mg_rd_min_value then
                    give back _mg_fail("min and min_code_size must match when both are given")
                end
                set mg_rd_min_value to mg_rd_min_alias
                set mg_rd_min_found to yes
            end
            if mg_rd_min_found is no then
                give back _mg_fail("minimum code size record must contain min_code_size or min")
            end
            set mg_rd_arg to mg_rd_min_value
        else if is_record(mg_rd_mode_arg) then
            give back _mg_fail("mode must be encode, decode, or both")
        end
        set mg_rd_mode to _mg_reset_mode(mg_rd_mode_arg)
        set mg_rd_min to 8
        if mg_rd_arg is not nothing then
            set mg_rd_min to _mg_require_min(mg_rd_arg, "minimum code size")
        end
        set mg_rd_clear to _mg_pow2(mg_rd_min)
        set mg_rd_end to mg_rd_clear + 1
        set mg_rd_next to mg_rd_clear + 2
        set mg_rd_width to mg_rd_min + 1
        set mg_rd_table to _mg_decode_table(mg_rd_clear)
        set mg_rd_dictionary to _mg_copy_list(mg_rd_table)
        set mg_rd_literal_reverse to _mg_literal_reverse_table(mg_rd_clear)
        set mg_rd_reverse_literals to _mg_copy_pair_table(mg_rd_literal_reverse)
        set mg_rd_reverse to _mg_empty_pair_table()
        set mg_rd_transitions to _mg_copy_pair_table(mg_rd_reverse)
        // Alias fields hold independent copies so mutating one alias can never
        // silently rewrite another state view.
        give back {mode: mg_rd_mode, min_code_size: mg_rd_min, clear_code: mg_rd_clear, clear: mg_rd_clear, end_code: mg_rd_end, eoi_code: mg_rd_end, end_of_information: mg_rd_end, next_code: mg_rd_next, next: mg_rd_next, code_size: mg_rd_width, code_width: mg_rd_width, width: mg_rd_width, overflow: _mg_pow2(mg_rd_width), table: mg_rd_table, dictionary: mg_rd_dictionary, reverse: mg_rd_reverse, transitions: mg_rd_transitions, literal_reverse: mg_rd_literal_reverse, reverse_literals: mg_rd_reverse_literals, entries: mg_rd_next}
    end
    to _mg_option_bool(options, key, fallback, allowed)
        set mg_ob_raw_key to key
        set key to _mg_check_label(key, "option key")
        set mg_ob_value to _mg_option(options, mg_ob_raw_key, fallback, allowed)
        if mg_ob_value is yes then
            give back yes
        end
        if mg_ob_value is no then
            give back no
        end
        give back _mg_fail(key + " must be yes or no")
    end
    to _mg_option_has(options, key, allowed)
        if options is not nothing and not is_record(options) then
            give back _mg_fail("options must be a record or nothing")
        end
        set mg_oh_raw_key to key
        set key to _mg_check_label(key, "option key")
        if _mg_is_identifier_text(mg_oh_raw_key) is no then
            give back _mg_fail(key + " must be a valid identifier")
        end
        set mg_oh_allowed to _mg_option_allowed_keys(allowed)
        if is_record(options) then
            // Presence is decided by bounded probing against the caller's
            // explicit allowlist; extra keys fail closed instead of being
            // silently ignored.
            set mg_oh_keys to _mg_probe_record_keys(options, mg_oh_allowed, "option record", nothing, MG_MAX_LABEL_LENGTH, nothing)
            if not (mg_oh_raw_key is in mg_oh_keys) then
                give back no
            end
            set mg_oh_found to no
            try
                collections.field(options, mg_oh_raw_key)
                set mg_oh_found to yes
            catch mg_oh_problem
                set mg_oh_found to no
            end
            if mg_oh_found is no then
                give back _mg_fail("option key '" + key + "' could not be read")
            end
            give back yes
        end
        give back no
    end
    to _mg_option_alias_bool(options, first_key, second_key, fallback, allowed)
        set mg_oab_first_raw_key to first_key
        set mg_oab_second_raw_key to second_key
        set first_key to _mg_check_label(first_key, "option key")
        set second_key to _mg_check_label(second_key, "option key")
        set mg_oab_first to _mg_option_bool(options, mg_oab_first_raw_key, fallback, allowed)
        set mg_oab_second to _mg_option_bool(options, mg_oab_second_raw_key, fallback, allowed)
        if _mg_option_has(options, mg_oab_first_raw_key, allowed) and _mg_option_has(options, mg_oab_second_raw_key, allowed) then
            if mg_oab_first is not mg_oab_second then
                give back _mg_fail(first_key + " and " + second_key + " options must match when both are given")
            end
        end
        if _mg_option_has(options, mg_oab_first_raw_key, allowed) then
            give back mg_oab_first
        end
        give back mg_oab_second
    end
    to _mg_text_bytes(data, max_input, label)
        set label to _mg_check_label(label, "text input label")
        if not is_text(data) then
            give back _mg_fail("text input must be text")
        end
        if max_input is not nothing then
            set mg_tb_max to _mg_to_whole(max_input, "max_input")
            if mg_tb_max < 0 then
                give back _mg_fail("max_input must not be negative")
            end
            set max_input to mg_tb_max
        end
        set mg_tb_chars to length(data)
        set mg_tb_work to MG_MAX_WORK_INPUT_BYTES
        if label is "symbols" or label is "pixel indices" then
            set mg_tb_work to MG_MAX_WORK_INPUT_SYMBOLS
        end
        if max_input is not nothing then
            if mg_tb_chars > max_input then
                give back _mg_fail("input exceeds max_input of " + to_text(max_input) + " " + label)
            end
        end
        if mg_tb_chars > mg_tb_work then
            give back _mg_fail("input exceeds work budget of " + to_text(mg_tb_work) + " " + label)
        end
        if mg_tb_chars is 0 then
            give back []
        end
        // Establish the active byte ceiling before any conversion. A UTF-8
        // character expands to at most four bytes, so when even the worst
        // case fits, a single native pass is safe; otherwise encode in
        // budget-sized chunks so hostile multibyte text is rejected without
        // allocating far beyond the active limit.
        set mg_tb_limit to mg_tb_work
        if max_input is not nothing then
            if max_input < mg_tb_limit then
                set mg_tb_limit to max_input
            end
        end
        if mg_tb_chars * 4 <= mg_tb_limit then
            set mg_tb_out to nothing
            set mg_tb_ok to yes
            try
                set mg_tb_out to bytes.from_text(data)
            catch mg_tb_problem
                set mg_tb_ok to no
            end
            if mg_tb_ok is no then
                give back _mg_fail(label + " must be valid Unicode text")
            end
            give back mg_tb_out
        end
        set mg_tb_out to []
        set mg_tb_total to 0
        set mg_tb_start to 0
        while mg_tb_start < mg_tb_chars
            set mg_tb_remaining to mg_tb_limit - mg_tb_total
            if mg_tb_remaining <= 0 then
                if max_input is not nothing then
                    if mg_tb_total >= max_input then
                        give back _mg_fail("input exceeds max_input of " + to_text(max_input) + " " + label)
                    end
                end
                give back _mg_fail("input exceeds work budget of " + to_text(mg_tb_work) + " " + label)
            end
            // Never request more characters than the remaining budget can
            // hold at four bytes each; small budgets still convert one
            // character at a time so rejection stays bounded to <= 4 bytes.
            set mg_tb_take to math.floor(mg_tb_remaining / 4)
            if mg_tb_take < 1 then
                set mg_tb_take to 1
            end
            if mg_tb_take > 16384 then
                set mg_tb_take to 16384
            end
            set mg_tb_left to mg_tb_chars - mg_tb_start
            if mg_tb_left < mg_tb_take then
                set mg_tb_take to mg_tb_left
            end
            set mg_tb_chunk to text.slice(data, mg_tb_start, mg_tb_take)
            set mg_tb_chunk_bytes to nothing
            set mg_tb_ok to yes
            try
                set mg_tb_chunk_bytes to bytes.from_text(mg_tb_chunk)
            catch mg_tb_problem
                set mg_tb_ok to no
            end
            if mg_tb_ok is no then
                give back _mg_fail(label + " must be valid Unicode text")
            end
            set mg_tb_total to mg_tb_total + length(mg_tb_chunk_bytes)
            if max_input is not nothing then
                if mg_tb_total > max_input then
                    give back _mg_fail("input exceeds max_input of " + to_text(max_input) + " " + label)
                end
            end
            if mg_tb_total > mg_tb_work then
                give back _mg_fail("input exceeds work budget of " + to_text(mg_tb_work) + " " + label)
            end
            set mg_tb_out to chain(mg_tb_out, mg_tb_chunk_bytes)
            set mg_tb_start to mg_tb_start + mg_tb_take
        end
        give back mg_tb_out
    end
    to _mg_bytes(data, label)
        set label to _mg_check_label(label, "byte input label")
        if is_text(data) then
            // Route every text conversion through the bounded helper so direct
            // underscore-helper calls cannot bypass the work ceilings.
            give back _mg_text_bytes(data, nothing, label)
        end
        if not is_list(data) then
            give back _mg_fail(label + " must be text or a list of byte values")
        end
        set mg_b_data_len to length(data)
        set mg_b_work to MG_MAX_WORK_INPUT_BYTES
        if label is "pixel indices" or label is "symbols" then
            set mg_b_work to MG_MAX_WORK_INPUT_SYMBOLS
        end
        if mg_b_data_len > mg_b_work then
            give back _mg_fail("input exceeds work budget of " + to_text(mg_b_work) + " " + label)
        end
        set mg_b_needs_copy to no
        set mg_b_has_decimal to no
        set mg_b_index to 0
        while mg_b_index < mg_b_data_len
            set mg_b_raw to data[mg_b_index]
            if type_of(mg_b_raw) is "decimal" then
                set mg_b_dec_ok to yes
                set mg_b_dec_num to nothing
                try
                    set mg_b_dec_num to decimal.to_number(mg_b_raw)
                catch mg_b_dec_problem
                    set mg_b_dec_ok to no
                end
                if mg_b_dec_ok then
                    if not is_number(mg_b_dec_num) then
                        set mg_b_dec_ok to no
                    else if mg_b_dec_num is not mg_b_dec_num then
                        set mg_b_dec_ok to no
                    else if mg_b_dec_num - mg_b_dec_num is not 0 then
                        set mg_b_dec_ok to no
                    else if mg_b_dec_num is not math.floor(mg_b_dec_num) then
                        set mg_b_dec_ok to no
                    end
                end
                if mg_b_dec_ok then
                    try
                        if decimal.from_number(mg_b_dec_num) is not mg_b_raw then
                            set mg_b_dec_ok to no
                        end
                    catch mg_b_dec_problem
                        set mg_b_dec_ok to no
                    end
                end
                if mg_b_dec_ok is no then
                    give back _mg_fail("byte at index " + to_text(mg_b_index) + " must be a whole number")
                end
                set mg_b_value to mg_b_dec_num + 0
                set mg_b_needs_copy to yes
                set mg_b_has_decimal to yes
            else
                if not is_number(mg_b_raw) then
                    give back _mg_fail("byte at index " + to_text(mg_b_index) + " must be a number")
                end
                if mg_b_raw - mg_b_raw is not 0 then
                    give back _mg_fail("byte at index " + to_text(mg_b_index) + " must be a finite number")
                end
                if mg_b_raw % 1 is not 0 then
                    give back _mg_fail("byte at index " + to_text(mg_b_index) + " must be a whole number")
                end
                set mg_b_value to mg_b_raw
            end
            // Normalize negative zero on accepted byte values.
            set mg_b_value to mg_b_value + 0
            if mg_b_value is 0 then
                // A numeric zero may carry a signed-zero bit pattern; force
                // the rebuild path so the caller's list is never returned with
                // an unnormalized signed zero.
                set mg_b_needs_copy to yes
            end
            if mg_b_value < 0 or mg_b_value > 255 then
                give back _mg_fail("byte at index " + to_text(mg_b_index) + " must be from 0 to 255")
            end
            set mg_b_index to mg_b_index + 1
        end
        // Always return a defensive normalized copy so retaining a result
        // never aliases the caller's mutable input list.
        if mg_b_has_decimal is no then
            give back map(data, _mg_plus_zero)
        end
        set mg_b_out to []
        set mg_b_index to 0
        while mg_b_index < mg_b_data_len
            set mg_b_raw to data[mg_b_index]
            if type_of(mg_b_raw) is "decimal" then
                append("mg_b_out", decimal.to_number(mg_b_raw) + 0)
            else
                append("mg_b_out", mg_b_raw + 0)
            end
            set mg_b_index to mg_b_index + 1
        end
        give back mg_b_out
    end
    to _mg_indices(data, clear_code, max_input)
        set mg_i_clear to _mg_to_whole(clear_code, "clear_code")
        if mg_i_clear is not 4 and mg_i_clear is not 8 and mg_i_clear is not 16 and mg_i_clear is not 32 and mg_i_clear is not 64 and mg_i_clear is not 128 and mg_i_clear is not 256 then
            give back _mg_fail("clear_code must be a power of two from 4 to 256")
        end
        if max_input is not nothing then
            set mg_i_max to _mg_to_whole(max_input, "max_input")
            if mg_i_max < 0 then
                give back _mg_fail("max_input must not be negative")
            end
            set max_input to mg_i_max
        end
        if is_text(data) then
            set mg_i_bytes to _mg_text_bytes(data, max_input, "symbols")
        else
            if not is_list(data) then
                give back _mg_fail("pixel indices must be text or a list of byte values")
            end
            if max_input is not nothing then
                if length(data) > max_input then
                    give back _mg_fail("input exceeds max_input of " + to_text(max_input) + " symbols")
                end
            end
            if length(data) > MG_MAX_WORK_INPUT_SYMBOLS then
                give back _mg_fail("input exceeds work budget of " + to_text(MG_MAX_WORK_INPUT_SYMBOLS) + " symbols")
            end
            set mg_i_bytes to _mg_bytes(data, "pixel indices")
        end
        set mg_i_bytes_len to length(mg_i_bytes)
        set mg_i_index to 0
        while mg_i_index < mg_i_bytes_len
            if mg_i_bytes[mg_i_index] >= mg_i_clear then
                give back _mg_fail("pixel index " + to_text(mg_i_bytes[mg_i_index]) + " does not fit the " + to_text(mg_i_clear) + "-symbol literal alphabet")
            end
            set mg_i_index to mg_i_index + 1
        end
        give back mg_i_bytes
    end
    to _mg_codes(data, max_input)
        if not is_list(data) then
            give back _mg_fail("LZW codes must be a list of whole numbers")
        end
        set mg_c_data to data
        if max_input is not nothing then
            set mg_c_max to _mg_to_whole(max_input, "max_input")
            if mg_c_max < 0 then
                give back _mg_fail("max_input must not be negative")
            end
            set max_input to mg_c_max
        end
        if max_input is not nothing then
            if length(mg_c_data) > max_input then
                give back _mg_fail("input exceeds max_input of " + to_text(max_input) + " codes")
            end
        end
        if length(mg_c_data) > MG_MAX_WORK_INPUT_CODES then
            give back _mg_fail("input exceeds work budget of " + to_text(MG_MAX_WORK_INPUT_CODES) + " codes")
        end
        set mg_c_out to []
        set mg_c_data_len to length(mg_c_data)
        set mg_c_index to 0
        while mg_c_index < mg_c_data_len
            set mg_c_raw to mg_c_data[mg_c_index]
            if type_of(mg_c_raw) is "decimal" then
                set mg_c_dec_ok to yes
                set mg_c_dec_num to nothing
                try
                    set mg_c_dec_num to decimal.to_number(mg_c_raw)
                catch mg_c_dec_problem
                    set mg_c_dec_ok to no
                end
                if mg_c_dec_ok then
                    if not is_number(mg_c_dec_num) then
                        set mg_c_dec_ok to no
                    else if mg_c_dec_num is not mg_c_dec_num then
                        set mg_c_dec_ok to no
                    else if mg_c_dec_num - mg_c_dec_num is not 0 then
                        set mg_c_dec_ok to no
                    else if mg_c_dec_num is not math.floor(mg_c_dec_num) then
                        set mg_c_dec_ok to no
                    end
                end
                if mg_c_dec_ok then
                    try
                        if decimal.from_number(mg_c_dec_num) is not mg_c_raw then
                            set mg_c_dec_ok to no
                        end
                    catch mg_c_dec_problem
                        set mg_c_dec_ok to no
                    end
                end
                if mg_c_dec_ok is no then
                    give back _mg_fail("code at index " + to_text(mg_c_index) + " must be a whole number")
                end
                set mg_c_value to mg_c_dec_num + 0
            else
                if not is_number(mg_c_raw) then
                    give back _mg_fail("code at index " + to_text(mg_c_index) + " must be a number")
                end
                if mg_c_raw - mg_c_raw is not 0 then
                    give back _mg_fail("code at index " + to_text(mg_c_index) + " must be a finite number")
                end
                if mg_c_raw % 1 is not 0 then
                    give back _mg_fail("code at index " + to_text(mg_c_index) + " must be a whole number")
                end
                set mg_c_value to mg_c_raw
            end
            set mg_c_value to mg_c_value + 0
            if mg_c_value < 0 or mg_c_value > MG_MAX_CODE then
                give back _mg_fail("code at index " + to_text(mg_c_index) + " must be from 0 to 4095")
            end
            append("mg_c_out", mg_c_value)
            set mg_c_index to mg_c_index + 1
        end
        give back mg_c_out
    end
    to _mg_write_code(out, buffer, nbits, code, width, max_output)
        if not is_list(out) then
            give back _mg_fail("code writer output must be a list")
        end
        if length(out) > MG_MAX_WORK_OUTPUT then
            give back _mg_fail("code writer output exceeds work ceiling of " + to_text(MG_MAX_WORK_OUTPUT) + " bytes")
        end
        set mg_wc_buffer to _mg_to_whole(buffer, "bit buffer")
        if mg_wc_buffer < 0 then
            give back _mg_fail("bit buffer must not be negative")
        end
        if mg_wc_buffer > MG_MAX_SAFE_INTEGER then
            give back _mg_fail("bit buffer exceeds safe integer ceiling")
        end
        set mg_wc_nbits to _mg_to_whole(nbits, "bit count")
        if mg_wc_nbits < 0 or mg_wc_nbits > 7 then
            give back _mg_fail("bit count must be from 0 to 7")
        end
        set mg_wc_code to _mg_to_whole(code, "code")
        if mg_wc_code < 0 or mg_wc_code > MG_MAX_CODE then
            give back _mg_fail("code must be from 0 to 4095")
        end
        set mg_wc_width to _mg_require_width(width, "code width")
        set mg_wc_limit to _mg_pow2(mg_wc_width)
        if mg_wc_code >= mg_wc_limit then
            give back _mg_fail("code must be less than " + to_text(mg_wc_limit) + " for width " + to_text(mg_wc_width))
        end
        set mg_wc_max to nothing
        if max_output is not nothing then
            set mg_wc_max to _mg_to_whole(max_output, "max_output")
            if mg_wc_max < 0 then
                give back _mg_fail("max_output must not be negative")
            end
            if mg_wc_max > MG_MAX_SAFE_INTEGER then
                give back _mg_fail("max_output exceeds safe integer ceiling")
            end
            if length(out) > mg_wc_max then
                give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_wc_max) + " bytes")
            end
        end
        set mg_wc_out to []
        set mg_wc_copy_index to 0
        while mg_wc_copy_index < length(out)
            append("mg_wc_out", out[mg_wc_copy_index])
            set mg_wc_copy_index to mg_wc_copy_index + 1
        end
        set mg_wc_pending to []
        set mg_wc_shifted to mg_wc_code * _mg_pow2(mg_wc_nbits)
        if mg_wc_shifted > MG_MAX_SAFE_INTEGER - mg_wc_buffer then
            give back _mg_fail("bit buffer accumulation exceeds safe integer ceiling")
        end
        set mg_wc_buffer to mg_wc_buffer + mg_wc_shifted
        set mg_wc_nbits to mg_wc_nbits + mg_wc_width
        while mg_wc_nbits >= 8
            if length(out) + length(mg_wc_pending) >= MG_MAX_WORK_OUTPUT then
                give back _mg_fail("code writer output exceeds work ceiling of " + to_text(MG_MAX_WORK_OUTPUT) + " bytes")
            end
            if mg_wc_max is not nothing then
                if length(out) + length(mg_wc_pending) >= mg_wc_max then
                    give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_wc_max) + " bytes")
                end
            end
            append("mg_wc_pending", mg_wc_buffer % 256)
            set mg_wc_buffer to math.floor(mg_wc_buffer / 256)
            set mg_wc_nbits to mg_wc_nbits - 8
        end
        set mg_wc_pending_index to 0
        while mg_wc_pending_index < length(mg_wc_pending)
            append("mg_wc_out", mg_wc_pending[mg_wc_pending_index])
            set mg_wc_pending_index to mg_wc_pending_index + 1
        end
        give back {out: mg_wc_out, buffer: mg_wc_buffer, nbits: mg_wc_nbits}
    end
    to _mg_encode(indices, min_code_size, options)
        set mg_e_option_keys to ["max_input", "max_output"]
        _mg_validate_keys(options, mg_e_option_keys, "encode option")
        set mg_e_min to _mg_require_min(min_code_size, "minimum code size")
        set mg_e_clear to _mg_pow2(mg_e_min)
        set mg_e_end to mg_e_clear + 1
        set mg_e_max_input to _mg_limit(options, "max_input", MG_DEFAULT_MAX_INPUT, mg_e_option_keys)
        set mg_e_max_output to _mg_limit(options, "max_output", MG_DEFAULT_ENCODE_MAX_OUTPUT, mg_e_option_keys)
        set mg_e_data to _mg_indices(indices, mg_e_clear, mg_e_max_input)
        set mg_e_data_len to length(mg_e_data)
        set mg_e_width to mg_e_min + 1
        set mg_e_hi to mg_e_end
        set mg_e_overflow to _mg_pow2(mg_e_width)
        set mg_e_buckets to _mg_empty_encode_buckets()
        set mg_e_codes to []
        set mg_e_widths to []
        set mg_e_bits to 0
        append("mg_e_codes", mg_e_clear)
        append("mg_e_widths", mg_e_width)
        set mg_e_bits to mg_e_bits + mg_e_width
        if mg_e_max_output is not nothing then
            if math.floor((mg_e_bits + 7) / 8) > mg_e_max_output then
                give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
            end
        end
        if mg_e_data_len is 0 then
            append("mg_e_codes", mg_e_end)
            append("mg_e_widths", mg_e_width)
            set mg_e_bits to mg_e_bits + mg_e_width
            if mg_e_max_output is not nothing then
                if math.floor((mg_e_bits + 7) / 8) > mg_e_max_output then
                    give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                end
            end
        else
            set mg_e_code to mg_e_data[0]
            set mg_e_pos to 1
            while mg_e_pos < mg_e_data_len
                set mg_e_literal to mg_e_data[mg_e_pos]
                // Numeric pair key is collision-free because literals are
                // below the literal alphabet (<= 256) and remains internal;
                // reset_dictionary exposes the documented text transition keys.
                set mg_e_key to mg_e_code * 256 + mg_e_literal
                // Mix the prefix code and literal into shard selection with
                // odd/even coefficients so sequential and same-literal runs
                // spread across shards instead of concentrating in one growing
                // persistent bucket (quadratic copies). The per-bucket entry
                // cap still bounds adversarial collisions.
                set mg_e_bucket_index to (mg_e_code * 49 + mg_e_literal * 2) % MG_ENCODE_BUCKETS
                set mg_e_bucket to collections.get(mg_e_buckets, mg_e_bucket_index).value
                set mg_e_found to collections.get(mg_e_bucket, mg_e_key)
                if mg_e_found.value is not nothing then
                    set mg_e_code to mg_e_found.value
                    set mg_e_pos to mg_e_pos + 1
                else
                    append("mg_e_codes", mg_e_code)
                    append("mg_e_widths", mg_e_width)
                    set mg_e_bits to mg_e_bits + mg_e_width
                    if mg_e_max_output is not nothing then
                        if math.floor((mg_e_bits + 7) / 8) > mg_e_max_output then
                            give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                        end
                    end
                    set mg_e_code to mg_e_literal
                    set mg_e_hi to mg_e_hi + 1
                    if mg_e_hi >= mg_e_overflow and mg_e_width < MG_MAX_CODE_SIZE then
                        set mg_e_width to mg_e_width + 1
                        set mg_e_overflow to _mg_pow2(mg_e_width)
                    end
                    if mg_e_hi > MG_MAX_CODE or length(collections.field(mg_e_bucket, "entries")) >= MG_ENCODE_BUCKET_LIMIT then
                        // Either the 12-bit dictionary is full or this shard
                        // hit its bounded copy cap. Emit a valid clear code and
                        // restart both sides before the shard can grow further.
                        append("mg_e_codes", mg_e_clear)
                        append("mg_e_widths", mg_e_width)
                        set mg_e_bits to mg_e_bits + mg_e_width
                        if mg_e_max_output is not nothing then
                            if math.floor((mg_e_bits + 7) / 8) > mg_e_max_output then
                                give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                            end
                        end
                        set mg_e_width to mg_e_min + 1
                        set mg_e_hi to mg_e_end
                        set mg_e_overflow to _mg_pow2(mg_e_width)
                        set mg_e_buckets to _mg_empty_encode_buckets()
                        set mg_e_pos to mg_e_pos + 1
                    else
                        set mg_e_bucket to collections.put(mg_e_bucket, mg_e_key, mg_e_hi)
                        set mg_e_buckets to collections.put(mg_e_buckets, mg_e_bucket_index, mg_e_bucket)
                        set mg_e_pos to mg_e_pos + 1
                    end
                end
            end
            append("mg_e_codes", mg_e_code)
            append("mg_e_widths", mg_e_width)
            set mg_e_bits to mg_e_bits + mg_e_width
            if mg_e_max_output is not nothing then
                if math.floor((mg_e_bits + 7) / 8) > mg_e_max_output then
                    give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                end
            end
            set mg_e_hi to mg_e_hi + 1
            if mg_e_hi >= mg_e_overflow and mg_e_width < MG_MAX_CODE_SIZE then
                set mg_e_width to mg_e_width + 1
                set mg_e_overflow to _mg_pow2(mg_e_width)
            end
            if mg_e_hi > MG_MAX_CODE then
                append("mg_e_codes", mg_e_clear)
                append("mg_e_widths", mg_e_width)
                set mg_e_bits to mg_e_bits + mg_e_width
                if mg_e_max_output is not nothing then
                    if math.floor((mg_e_bits + 7) / 8) > mg_e_max_output then
                        give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                    end
                end
                set mg_e_width to mg_e_min + 1
                set mg_e_hi to mg_e_end
                set mg_e_overflow to _mg_pow2(mg_e_width)
            end
            append("mg_e_codes", mg_e_end)
            append("mg_e_widths", mg_e_width)
            set mg_e_bits to mg_e_bits + mg_e_width
            if mg_e_max_output is not nothing then
                if math.floor((mg_e_bits + 7) / 8) > mg_e_max_output then
                    give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                end
            end
        end
        // Pack collected codes in one inline pass so large frames do not pay
        // per-code helper-call/global-copy overhead inside the VM budget.
        set mg_e_out to []
        set mg_e_out_len to 0
        set mg_e_buffer to 0
        set mg_e_nbits to 0
        set mg_e_codes_len to length(mg_e_codes)
        set mg_e_bit_pows to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288]
        set mg_e_ci to 0
        while mg_e_ci < mg_e_codes_len
            set mg_e_cv to mg_e_codes[mg_e_ci]
            set mg_e_cw to mg_e_widths[mg_e_ci]
            set mg_e_buffer to mg_e_buffer + mg_e_cv * mg_e_bit_pows[mg_e_nbits]
            set mg_e_nbits to mg_e_nbits + mg_e_cw
            while mg_e_nbits >= 8
                append("mg_e_out", mg_e_buffer % 256)
                set mg_e_out_len to mg_e_out_len + 1
                if mg_e_max_output is not nothing then
                    if mg_e_out_len > mg_e_max_output then
                        give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                    end
                end
                set mg_e_buffer to math.floor(mg_e_buffer / 256)
                set mg_e_nbits to mg_e_nbits - 8
            end
            set mg_e_ci to mg_e_ci + 1
        end
        if mg_e_nbits > 0 then
            append("mg_e_out", mg_e_buffer % 256)
            set mg_e_out_len to mg_e_out_len + 1
            if mg_e_max_output is not nothing then
                if mg_e_out_len > mg_e_max_output then
                    give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                end
            end
        end
        give back mg_e_out
    end
    to lzw_encode(indices, min_code_size, options)
        set mg_le_min to _mg_min_or_default(min_code_size)
        set mg_le_out to _mg_encode(indices, mg_le_min, options)
        set mg_le_max_output to _mg_limit(options, "max_output", MG_DEFAULT_ENCODE_MAX_OUTPUT, ["max_input", "max_output"])
        if mg_le_max_output is not nothing then
            if length(mg_le_out) > mg_le_max_output then
                give back _mg_fail("encoded output exceeds max_output of " + to_text(mg_le_max_output) + " bytes")
            end
        end
        give back mg_le_out
    end
    to _mg_decode_stream(data, min_code_size, unpacked, options)
        if options is not nothing and not is_record(options) then
            give back _mg_fail("options must be a record or nothing")
        end
        set mg_ds_option_keys to ["unpacked", "codes", "min", "min_code_size", "max_input", "max_output", "max_codes", "strict"]
        _mg_validate_keys(options, mg_ds_option_keys, "decode option")
        set mg_ds_min to _mg_require_min(min_code_size, "minimum code size")
        if _mg_option_has(options, "min", mg_ds_option_keys) then
            set mg_ds_min_alias to _mg_require_min(_mg_required_field(options, "min", "decode option"), "minimum code size")
            if mg_ds_min_alias is not mg_ds_min then
                give back _mg_fail("min option must match minimum code size")
            end
        end
        if _mg_option_has(options, "min_code_size", mg_ds_option_keys) then
            set mg_ds_min_alias2 to _mg_require_min(_mg_required_field(options, "min_code_size", "decode option"), "minimum code size")
            if mg_ds_min_alias2 is not mg_ds_min then
                give back _mg_fail("min_code_size option must match minimum code size")
            end
        end
        if unpacked is not yes and unpacked is not no then
            give back _mg_fail("unpacked must be yes or no")
        end
        if _mg_option_has(options, "unpacked", mg_ds_option_keys) then
            set mg_ds_unpacked_opt to _mg_option_bool(options, "unpacked", unpacked, mg_ds_option_keys)
            if mg_ds_unpacked_opt is not unpacked then
                give back _mg_fail("unpacked option must match unpacked argument")
            end
        end
        if _mg_option_has(options, "codes", mg_ds_option_keys) then
            set mg_ds_codes_opt to _mg_required_field(options, "codes", "decode option")
            if mg_ds_codes_opt is not yes and mg_ds_codes_opt is not no then
                give back _mg_fail("codes option must be yes or no")
            end
            if mg_ds_codes_opt is not unpacked then
                give back _mg_fail("unpacked and codes options must match when given")
            end
        end
        if is_text(data) then
            if unpacked is yes then
                give back _mg_fail("LZW codes must be a list of whole numbers")
            end
        end
        // Parse and enforce every bound before touching individual elements:
        // an oversized list must fail fast instead of paying an unbounded
        // per-element validation scan first.
        set mg_ds_max_output to _mg_limit(options, "max_output", MG_DEFAULT_MAX_OUTPUT, mg_ds_option_keys)
        if unpacked is yes then
            set mg_ds_max_input to _mg_limit(options, "max_input", MG_DEFAULT_UNPACKED_MAX_INPUT, mg_ds_option_keys)
        else
            set mg_ds_max_input to _mg_limit(options, "max_input", MG_DEFAULT_DECODE_MAX_INPUT, mg_ds_option_keys)
        end
        if _mg_option_has(options, "max_codes", mg_ds_option_keys) then
            set mg_ds_max_codes to _mg_limit(options, "max_codes", nothing, mg_ds_option_keys)
            if mg_ds_max_codes > MG_MAX_CODES then
                give back _mg_fail("max_codes must be at most " + to_text(MG_MAX_CODES))
            end
        else
            // Derive a default code budget from both output and input
            // capacity: packed streams at min_code_size 2 can carry nearly
            // three codes per byte (3-bit codes), so raising max_input or
            // sending a clear-heavy stream must not be rejected by a budget
            // derived only from max_output. Control-code headroom remains on
            // the output side because dictionary resets and EOI add codes
            // without emitting symbols.
            set mg_ds_input_codes to nothing
            if mg_ds_max_input is not nothing then
                if unpacked is yes then
                    set mg_ds_input_codes to mg_ds_max_input
                else
                    set mg_ds_input_codes to math.floor(mg_ds_max_input * 8 / (mg_ds_min + 1))
                end
            end
            set mg_ds_output_codes to nothing
            if mg_ds_max_output is not nothing then
                set mg_ds_output_codes to mg_ds_max_output + MG_MAX_CODE + 1
            end
            if mg_ds_input_codes is nothing and mg_ds_output_codes is nothing then
                set mg_ds_max_codes to nothing
            else if mg_ds_input_codes is nothing then
                set mg_ds_max_codes to mg_ds_output_codes
            else if mg_ds_output_codes is nothing then
                set mg_ds_max_codes to mg_ds_input_codes
            else if mg_ds_input_codes > mg_ds_output_codes then
                set mg_ds_max_codes to mg_ds_input_codes
            else
                set mg_ds_max_codes to mg_ds_output_codes
            end
            if mg_ds_max_codes is not nothing and mg_ds_max_codes > MG_DERIVED_MAX_CODES then
                set mg_ds_max_codes to MG_DERIVED_MAX_CODES
            end
        end
        set mg_ds_strict to _mg_option_bool(options, "strict", yes, mg_ds_option_keys)
        set mg_ds_input_label to "bytes"
        if unpacked is yes then
            set mg_ds_input_label to "codes"
        end
        // Convert/validate the input exactly once. Text conversion returns
        // already-normalized bytes; lists are normalized here in a single
        // pass with the max_input length check preceding element validation.
        if is_text(data) then
            set mg_ds_data to _mg_text_bytes(data, mg_ds_max_input, "bytes")
        else
            if not is_list(data) then
                if unpacked is yes then
                    give back _mg_fail("LZW codes must be a list of whole numbers")
                end
                give back _mg_fail("compressed data must be a list of byte values")
            end
            if mg_ds_max_input is not nothing then
                if length(data) > mg_ds_max_input then
                    give back _mg_fail("input exceeds max_input of " + to_text(mg_ds_max_input) + " " + mg_ds_input_label)
                end
            end
            set mg_ds_work_input to MG_MAX_WORK_INPUT_BYTES
            if unpacked is yes then
                set mg_ds_work_input to MG_MAX_WORK_INPUT_CODES
            end
            if length(data) > mg_ds_work_input then
                give back _mg_fail("input exceeds work budget of " + to_text(mg_ds_work_input) + " " + mg_ds_input_label)
            end
            set mg_ds_data_in_len to length(data)
            set mg_ds_check_noun to "byte"
            if unpacked is yes then
                set mg_ds_check_noun to "code"
            end
            set mg_ds_check_needs_copy to no
            set mg_ds_check_has_decimal to no
            set mg_ds_check_index to 0
            while mg_ds_check_index < mg_ds_data_in_len
                set mg_ds_check_raw to data[mg_ds_check_index]
                if type_of(mg_ds_check_raw) is "decimal" then
                    set mg_ds_dec_ok to yes
                    set mg_ds_dec_num to nothing
                    try
                        set mg_ds_dec_num to decimal.to_number(mg_ds_check_raw)
                    catch mg_ds_dec_problem
                        set mg_ds_dec_ok to no
                    end
                    if mg_ds_dec_ok then
                        if not is_number(mg_ds_dec_num) then
                            set mg_ds_dec_ok to no
                        else if mg_ds_dec_num is not mg_ds_dec_num then
                            set mg_ds_dec_ok to no
                        else if mg_ds_dec_num - mg_ds_dec_num is not 0 then
                            set mg_ds_dec_ok to no
                        else if mg_ds_dec_num is not math.floor(mg_ds_dec_num) then
                            set mg_ds_dec_ok to no
                        end
                    end
                    if mg_ds_dec_ok then
                        try
                            if decimal.from_number(mg_ds_dec_num) is not mg_ds_check_raw then
                                set mg_ds_dec_ok to no
                            end
                        catch mg_ds_dec_problem
                            set mg_ds_dec_ok to no
                        end
                    end
                    if mg_ds_dec_ok is no then
                        give back _mg_fail(mg_ds_check_noun + " at index " + to_text(mg_ds_check_index) + " must be a whole number")
                    end
                    set mg_ds_check_value to mg_ds_dec_num + 0
                    set mg_ds_check_needs_copy to yes
                    set mg_ds_check_has_decimal to yes
                else
                    if not is_number(mg_ds_check_raw) then
                        give back _mg_fail(mg_ds_check_noun + " at index " + to_text(mg_ds_check_index) + " must be a number")
                    end
                    if mg_ds_check_raw - mg_ds_check_raw is not 0 then
                        give back _mg_fail(mg_ds_check_noun + " at index " + to_text(mg_ds_check_index) + " must be a finite number")
                    end
                    if mg_ds_check_raw % 1 is not 0 then
                        give back _mg_fail(mg_ds_check_noun + " at index " + to_text(mg_ds_check_index) + " must be a whole number")
                    end
                    set mg_ds_check_value to mg_ds_check_raw
                end
                set mg_ds_check_value to mg_ds_check_value + 0
                if mg_ds_check_value is 0 then
                    // Signed zero must not survive on the no-copy fast path.
                    set mg_ds_check_needs_copy to yes
                end
                if unpacked is yes then
                    if mg_ds_check_value < 0 or mg_ds_check_value > MG_MAX_CODE then
                        give back _mg_fail("code at index " + to_text(mg_ds_check_index) + " must be from 0 to 4095")
                    end
                else
                    if mg_ds_check_value < 0 or mg_ds_check_value > 255 then
                        give back _mg_fail("byte at index " + to_text(mg_ds_check_index) + " must be from 0 to 255")
                    end
                end
                set mg_ds_check_index to mg_ds_check_index + 1
            end
            if mg_ds_check_needs_copy is no then
                set mg_ds_data to data
            else if mg_ds_check_has_decimal is no then
                set mg_ds_data to map(data, _mg_plus_zero)
            else
                set mg_ds_data to []
                set mg_ds_check_index to 0
                while mg_ds_check_index < mg_ds_data_in_len
                    set mg_ds_check_raw to data[mg_ds_check_index]
                    if type_of(mg_ds_check_raw) is "decimal" then
                        append("mg_ds_data", decimal.to_number(mg_ds_check_raw) + 0)
                    else
                        append("mg_ds_data", mg_ds_check_raw + 0)
                    end
                    set mg_ds_check_index to mg_ds_check_index + 1
                end
            end
        end
        set mg_ds_data_len to length(mg_ds_data)
        set mg_ds_clear to _mg_pow2(mg_ds_min)
        set mg_ds_end to mg_ds_clear + 1
        set mg_ds_reset_width to mg_ds_min + 1
        set mg_ds_reset_width_power to _mg_pow2(mg_ds_reset_width)
        set mg_ds_width to mg_ds_reset_width
        set mg_ds_width_power to mg_ds_reset_width_power
        set mg_ds_hi to mg_ds_end
        set mg_ds_overflow to mg_ds_width_power
        set mg_ds_table to []
        set mg_ds_table_len to 0
        set mg_ds_last to nothing
        set mg_ds_out to []
        set mg_ds_out_len to 0
        set mg_ds_pos to 0
        set mg_ds_buffer to 0
        set mg_ds_nbits to 0
        set mg_ds_bit_pows to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288]
        set mg_ds_initial to no
        set mg_ds_codes_read to 0
        while yes
            // Inclusive bound: exactly max_codes codes are allowed. Once
            // codes_read equals max_codes, reading one more code fails before
            // consuming it (so clear+EOI is valid at max_codes=2).
            if mg_ds_max_codes is not nothing then
                if mg_ds_codes_read >= mg_ds_max_codes then
                    give back _mg_fail("code count exceeds max_codes of " + to_text(mg_ds_max_codes))
                end
            end
            if mg_ds_codes_read >= MG_MAX_WORK_CODES then
                give back _mg_fail("code count exceeds work budget of " + to_text(MG_MAX_WORK_CODES))
            end
            set mg_ds_codes_read to mg_ds_codes_read + 1
            if unpacked is yes then
                if mg_ds_pos >= mg_ds_data_len then
                    give back _mg_fail("code stream ends before the end-of-information code")
                end
                set mg_ds_code to mg_ds_data[mg_ds_pos]
                set mg_ds_pos to mg_ds_pos + 1
                if mg_ds_code >= mg_ds_width_power then
                    give back _mg_fail("code " + to_text(mg_ds_code) + " is wider than the current " + to_text(mg_ds_width) + "-bit width")
                end
            else
                // Data elements were validated up front; keep the bit reader
                // inline here so packed streams stay inside the VM step budget.
                while mg_ds_nbits < mg_ds_width
                    if mg_ds_pos >= mg_ds_data_len then
                        give back _mg_fail("compressed data ends before the end-of-information code")
                    end
                    set mg_ds_buffer to mg_ds_buffer + mg_ds_data[mg_ds_pos] * mg_ds_bit_pows[mg_ds_nbits]
                    set mg_ds_pos to mg_ds_pos + 1
                    set mg_ds_nbits to mg_ds_nbits + 8
                end
                // Packed code extraction masks to the current width, so a
                // packed code can never be wider than mg_ds_width.
                set mg_ds_code to mg_ds_buffer % mg_ds_width_power
                set mg_ds_buffer to math.floor(mg_ds_buffer / mg_ds_width_power)
                set mg_ds_nbits to mg_ds_nbits - mg_ds_width
            end
            if mg_ds_initial is no then
                // GIF89a requires an initial clear code. Strict mode enforces
                // that contract; non-strict mode tolerates decoders that start
                // directly with a literal code as real-world GIF pipelines do.
                if mg_ds_strict is yes and mg_ds_code - mg_ds_clear is not 0 then
                    give back _mg_fail("data appears before the initial clear code")
                end
                set mg_ds_initial to yes
            end
            if mg_ds_code - mg_ds_clear is 0 then
                // Reset to the precomputed initial width so clear-code floods
                // avoid recomputing powers on every clear.
                set mg_ds_width to mg_ds_reset_width
                set mg_ds_width_power to mg_ds_reset_width_power
                set mg_ds_hi to mg_ds_end
                set mg_ds_overflow to mg_ds_reset_width_power
                set mg_ds_table to []
                set mg_ds_table_len to 0
                set mg_ds_last to nothing
            else if mg_ds_code - mg_ds_end is 0 then
                if mg_ds_strict is yes then
                    if unpacked is yes then
                        if mg_ds_pos < mg_ds_data_len then
                            give back _mg_fail("trailing codes after the end-of-information code")
                        end
                    else
                        // GIF89a Appendix F ignores all remaining bits in the
                        // final byte after EOI, so only extra bytes are invalid.
                        if mg_ds_pos < mg_ds_data_len then
                            give back _mg_fail("trailing bytes after the end-of-information code")
                        end
                    end
                end
                give back mg_ds_out
            else
                // A compliant encoder emits a clear code as soon as the
                // 4096-entry dictionary fills. Strict decoding enforces that
                // contract so a stream without a reset cannot silently keep
                // emitting data codes against a frozen dictionary.
                if mg_ds_strict is yes and mg_ds_hi > MG_MAX_CODE then
                    give back _mg_fail("dictionary is full and requires a clear code")
                end
                set mg_ds_entry to nothing
                set mg_ds_new_entry to nothing
                set mg_ds_suffix to 0
                if mg_ds_code < mg_ds_clear then
                    set mg_ds_suffix to mg_ds_code
                    set mg_ds_entry to nothing
                    set mg_ds_entry_size to 1
                else
                    if mg_ds_code > mg_ds_hi then
                        give back _mg_fail("code " + to_text(mg_ds_code) + " exceeds the next available code " + to_text(mg_ds_hi))
                    end
                    if mg_ds_code - mg_ds_hi is 0 then
                        if mg_ds_last is nothing then
                            give back _mg_fail("code " + to_text(mg_ds_code) + " cannot extend an empty prefix")
                        end
                        if mg_ds_last < mg_ds_clear then
                            set mg_ds_prev to [mg_ds_last]
                        else
                            set mg_ds_prev_index to mg_ds_last - (mg_ds_clear + 2)
                            if mg_ds_prev_index < 0 or mg_ds_prev_index >= mg_ds_table_len then
                                give back _mg_fail("code " + to_text(mg_ds_last) + " is not in the dictionary")
                            end
                            set mg_ds_prev to mg_ds_table[mg_ds_prev_index]
                        end
                        set mg_ds_entry to push(mg_ds_prev, mg_ds_prev[0])
                        set mg_ds_new_entry to mg_ds_entry
                    else
                        set mg_ds_lookup_index to mg_ds_code - (mg_ds_clear + 2)
                        if mg_ds_lookup_index < 0 or mg_ds_lookup_index >= mg_ds_table_len then
                            give back _mg_fail("code " + to_text(mg_ds_code) + " is not in the dictionary")
                        end
                        set mg_ds_entry to mg_ds_table[mg_ds_lookup_index]
                    end
                    set mg_ds_suffix to mg_ds_entry[0]
                    set mg_ds_entry_size to length(mg_ds_entry)
                end
                if mg_ds_max_output is not nothing then
                    if mg_ds_out_len + mg_ds_entry_size > mg_ds_max_output then
                        give back _mg_fail("decoded output exceeds max_output of " + to_text(mg_ds_max_output) + " symbols")
                    end
                end
                if mg_ds_out_len + mg_ds_entry_size > MG_MAX_WORK_OUTPUT then
                    give back _mg_fail("decoded output exceeds work budget of " + to_text(MG_MAX_WORK_OUTPUT) + " symbols")
                end
                if mg_ds_last is not nothing and mg_ds_hi <= MG_MAX_CODE then
                    if mg_ds_last < mg_ds_clear then
                        set mg_ds_prev to [mg_ds_last]
                    else
                        set mg_ds_prev_index to mg_ds_last - (mg_ds_clear + 2)
                        if mg_ds_prev_index < 0 or mg_ds_prev_index >= mg_ds_table_len then
                            give back _mg_fail("code " + to_text(mg_ds_last) + " is not in the dictionary")
                        end
                        set mg_ds_prev to mg_ds_table[mg_ds_prev_index]
                    end
                    if mg_ds_new_entry is nothing then
                        set mg_ds_new_entry to push(mg_ds_prev, mg_ds_suffix)
                    end
                    if mg_ds_table_len is not mg_ds_hi - (mg_ds_clear + 2) then
                        give back _mg_fail("dictionary state is inconsistent")
                    end
                    append("mg_ds_table", mg_ds_new_entry)
                    set mg_ds_table_len to mg_ds_table_len + 1
                end
                if mg_ds_entry_size is 1 then
                    append("mg_ds_out", mg_ds_suffix)
                else
                    set mg_ds_entry_index to 0
                    while mg_ds_entry_index < mg_ds_entry_size
                        append("mg_ds_out", mg_ds_entry[mg_ds_entry_index])
                        set mg_ds_entry_index to mg_ds_entry_index + 1
                    end
                end
                set mg_ds_out_len to mg_ds_out_len + mg_ds_entry_size
                set mg_ds_last to mg_ds_code
                set mg_ds_hi to mg_ds_hi + 1
                if mg_ds_hi >= mg_ds_overflow and mg_ds_width < MG_MAX_CODE_SIZE then
                    set mg_ds_width to mg_ds_width + 1
                    set mg_ds_width_power to mg_ds_width_power * 2
                    set mg_ds_overflow to mg_ds_width_power
                end
                if mg_ds_hi > MG_MAX_CODE + 1 then
                    set mg_ds_hi to MG_MAX_CODE + 1
                end
            end
        end
        give back mg_ds_out
    end
    to lzw_decode_codes(codes, min_code_size, options)
        if options is not nothing and not is_record(options) then
            give back _mg_fail("options must be a record or nothing")
        end
        set mg_ldc_option_keys to ["unpacked", "codes", "min", "min_code_size", "max_input", "max_output", "max_codes", "strict"]
        set mg_ldc_alias_flag to _mg_option_alias_bool(options, "unpacked", "codes", yes, mg_ldc_option_keys)
        if mg_ldc_alias_flag is no then
            give back _mg_fail("unpacked and codes options must be yes when given to lzw_decode_codes")
        end
        set mg_ldc_min to _mg_min_or_default(min_code_size)
        give back _mg_decode_stream(codes, mg_ldc_min, yes, options)
    end
    to lzw_decode(data, min_code_size, options)
        if options is not nothing and not is_record(options) then
            give back _mg_fail("options must be a record or nothing")
        end
        set mg_ld_arg to data
        set mg_ld_min_arg to min_code_size
        set mg_ld_opts to options
        set mg_ld_force_unpacked to no
        if is_record(data) then
            if options is not nothing then
                give back _mg_fail("decode record cannot be combined with an options argument")
            end
            if min_code_size is not nothing then
                give back _mg_fail("decode record cannot be combined with a minimum code size argument")
            end
            set mg_ld_record to data
            set mg_ld_record_keys to _mg_record_keys(mg_ld_record, ["codes", "data", "bytes", "min", "min_code_size", "unpacked", "max_input", "max_output", "max_codes", "strict"], "decode record")
            set mg_ld_min_found to no
            set mg_ld_record_min to nothing
            if "min_code_size" is in mg_ld_record_keys then
                set mg_ld_record_min to _mg_require_min(_mg_required_field(mg_ld_record, "min_code_size", "decode record"), "minimum code size")
                set mg_ld_min_found to yes
            end
            if "min" is in mg_ld_record_keys then
                set mg_ld_min_alias to _mg_require_min(_mg_required_field(mg_ld_record, "min", "decode record"), "minimum code size")
                if mg_ld_min_found is yes and mg_ld_min_alias is not mg_ld_record_min then
                    give back _mg_fail("min and min_code_size must match when both are given")
                end
                set mg_ld_record_min to mg_ld_min_alias
                set mg_ld_min_found to yes
            end
            if mg_ld_min_found is yes then
                set mg_ld_min_arg to mg_ld_record_min
            end
            set mg_ld_input_count to 0
            if "codes" is in mg_ld_record_keys then
                set mg_ld_input_count to mg_ld_input_count + 1
            end
            if "data" is in mg_ld_record_keys then
                set mg_ld_input_count to mg_ld_input_count + 1
            end
            if "bytes" is in mg_ld_record_keys then
                set mg_ld_input_count to mg_ld_input_count + 1
            end
            if mg_ld_input_count > 1 then
                give back _mg_fail("decode record must contain only one of codes, data, or bytes")
            end
            if mg_ld_input_count is 0 then
                give back _mg_fail("decode record must contain one of codes, data, or bytes")
            end
            if mg_ld_min_found is no then
                give back _mg_fail("decode record requires min or min_code_size")
            end
            if "codes" is in mg_ld_record_keys then
                set mg_ld_arg to _mg_required_field(mg_ld_record, "codes", "decode record")
                set mg_ld_force_unpacked to yes
            else if "data" is in mg_ld_record_keys then
                set mg_ld_arg to _mg_required_field(mg_ld_record, "data", "decode record")
            else if "bytes" is in mg_ld_record_keys then
                set mg_ld_arg to _mg_required_field(mg_ld_record, "bytes", "decode record")
            end
            set mg_ld_record_option_keys to ["codes", "data", "bytes", "min", "min_code_size", "unpacked", "max_input", "max_output", "max_codes", "strict"]
            set mg_ld_unpacked to _mg_option_bool(mg_ld_record, "unpacked", no, mg_ld_record_option_keys)
            if mg_ld_force_unpacked is yes and _mg_option_has(mg_ld_record, "unpacked", mg_ld_record_option_keys) and mg_ld_unpacked is no then
                give back _mg_fail("codes input cannot be combined with unpacked: no")
            end
            if mg_ld_force_unpacked is no and mg_ld_unpacked is yes then
                give back _mg_fail("data or bytes input cannot be combined with unpacked: yes")
            end
            // Strip input source keys before passing options into the internal
            // stream decoder so record inputs cannot be silently overridden or
            // retyped through option aliases.
            set mg_ld_opt_names to []
            set mg_ld_opt_values to []
            set mg_ld_record_key_index to 0
            while mg_ld_record_key_index < length(mg_ld_record_keys)
                set mg_ld_record_key to mg_ld_record_keys[mg_ld_record_key_index]
                if mg_ld_record_key is not "codes" and mg_ld_record_key is not "data" and mg_ld_record_key is not "bytes" then
                    append("mg_ld_opt_names", mg_ld_record_key)
                    append("mg_ld_opt_values", _mg_required_field(mg_ld_record, mg_ld_record_key, "decode record"))
                end
                set mg_ld_record_key_index to mg_ld_record_key_index + 1
            end
            set mg_ld_opts to collections.namedtuple(mg_ld_opt_names, mg_ld_opt_values)
        else
            set mg_ld_opts to options
            set mg_ld_unpacked to _mg_option_alias_bool(options, "unpacked", "codes", no, ["unpacked", "codes", "min", "min_code_size", "max_input", "max_output", "max_codes", "strict"])
        end
        set mg_ld_min to _mg_min_or_default(mg_ld_min_arg)
        if mg_ld_force_unpacked is yes then
            set mg_ld_unpacked to yes
        end
        if mg_ld_unpacked is yes then
            give back _mg_decode_stream(mg_ld_arg, mg_ld_min, yes, mg_ld_opts)
        end
        give back _mg_decode_stream(mg_ld_arg, mg_ld_min, no, mg_ld_opts)
    end
    // The six documented public functions are the supported API. The
    // underscore-prefixed helpers are internal implementation details (used
    // by direct hardening tests); _mg_decode_stream validates every argument
    // and every element itself.
    export validate_min_code_size, code_width, reset_dictionary, lzw_encode, lzw_decode, lzw_decode_codes
end
