// ai_activations — pure Redblue neural network activation functions.
//
// relu, leaky_relu, sigmoid, and tanh accept either a single finite number or
// a non-empty list of finite numbers (elementwise). softmax and argmax require
// a non-empty list of finite numbers and reject scalars. Inputs are never
// modified. Invalid input fails through Redblue's normal runtime assertion path
// so callers can recover with try/catch.
//
// Numerical stability:
//   sigmoid and tanh avoid exp overflow by only exponentiating non-positive
//   arguments. tanh evaluates double-double rational Pade approximants on
//   |x| <= 0.5 (error below 2e-19, far below half an ULP), halving larger
//   arguments into that range and applying the exact duplication identity
//   tanh(2y)=2t/(1+t^2) in double-double arithmetic, then saturating to 1 at
//   |x| >= 20. No part of tanh depends on host math.exp accuracy or
//   monotonicity, so its <= 2 ULP accuracy and non-decreasing behavior across
//   adjacent doubles and the 0.5 seam are host-independent. Large finite
//   inputs never overflow. Signed zero inputs are preserved for tanh, relu,
//   and leaky_relu (zero is returned unchanged instead of normalized to +0).
//   softmax subtracts the maximum score before exponentiating, skips only
//   terms whose correctly rounded exponential is guaranteed to be zero
//   (differences below -746), and accumulates the denominator with Neumaier
//   compensated summation so long vectors do not drift unnecessarily.
//
// Hardening:
//   Inputs are checked for finiteness (NaN and infinity are rejected even if a
//   future runtime starts producing them from arithmetic). Lists are capped at
//   AA_MAX_VECTOR_LENGTH entries, and tanh has a lower work-bounded cap
//   (AA_MAX_TANH_VECTOR_LENGTH) because its double-double polynomial path costs far
//   more VM steps per element, so a single call stays inside the VM step
//   budget. Result lists are built with in-place append rather than
//   copy-on-push so large inputs stay linear. leaky_relu rejects finite inputs
//   whose scaled result would leave the finite double range instead of letting
//   the multiplication abort with a native overflow error. Diagnostic messages
//   echo at most a bounded prefix of caller-supplied labels, modes, and reasons,
//   with control and bidi characters escaped, so error paths cannot allocate
//   unbounded strings or inject terminal controls. Sanitization walks Unicode
//   scalar values one codepoint at a time, rejects code-unit splitting by
//   verifying the rebuilt prefix, and escapes C0/C1 controls, bidi and
//   deprecated format controls (U+206A-U+206F), astral tag controls
//   (U+E0001, U+E0020-U+E007F), line/paragraph separators, and all Unicode
//   Cc/Cf characters. Each slice is additionally checked to encode as exactly
//   one canonical UTF-8 scalar and round-trip unchanged, so lone surrogates or
//   invalid code units on UTF-16/byte-indexing hosts fail closed. All
//   reachable underscore helpers validate their own
//   arguments and result finiteness when called directly. The finiteness
//   predicate classifies only numbers, so records and other non-numbers are
//   rejected as invalid input rather than treated as numeric fixtures.
//
// Ported conventions:
//   PyTorch activation semantics     BSD-3-Clause  https://pytorch.org
//   SciPy special.softmax            BSD-3-Clause  https://scipy.org
//   NumPy argmax tie handling        BSD-3-Clause  https://numpy.org
module ai_activations
    constant AA_MAX_VECTOR_LENGTH to 131072
    constant AA_MAX_TANH_VECTOR_LENGTH to 16384
    constant AA_MAX_ERROR_REASON_LENGTH to 128
    constant AA_MAX_SANITIZE_LENGTH to 128
    constant AA_SOFTMAX_FLOOR to 746
    constant AA_TANH_RATIONAL_LIMIT to 0.5
    constant AA_TANH_SATURATION_LIMIT to 20
    constant AA_TANH_P4_COEFFS to [-1.7619065238112858e-08, 1.11000111000111e-05, 0.0031135531135531138, 0.13095238095238096, 1.0]
    constant AA_TANH_Q4_COEFFS to [0.0002553002553002553, 0.024542124542124542, 0.4642857142857143, 1.0]
    constant AA_TANH_P3_COEFFS to [7.4000074000073997e-06, 0.0027972027972027972, 0.12820512820512819, 1.0]
    constant AA_TANH_Q3_COEFFS to [0.00020720020720020721, 0.023310023310023312, 0.46153846153846156, 1.0]
    constant AA_CONTROL_CHARS to "\u0000\u0001\u0002\u0003\u0004\u0005\u0006\u0007\u0008\u0009\u000a\u000b\u000c\u000d\u000e\u000f\u0010\u0011\u0012\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u001a\u001b\u001c\u001d\u001e\u001f\u007f\u0080\u0081\u0082\u0083\u0084\u0085\u0086\u0087\u0088\u0089\u008a\u008b\u008c\u008d\u008e\u008f\u0090\u0091\u0092\u0093\u0094\u0095\u0096\u0097\u0098\u0099\u009a\u009b\u009c\u009d\u009e\u009f\u00ad\u034f\u0600\u0601\u0602\u0603\u0604\u0605\u061c\u06dd\u070f\u08e2\u180b\u180c\u180d\u180e\u200b\u200c\u200d\u200e\u200f\u2028\u2029\u202a\u202b\u202c\u202d\u202e\u2060\u2061\u2062\u2063\u2064\u2065\u2066\u2067\u2068\u2069\u206a\u206b\u206c\u206d\u206e\u206f\u3164\uffa0\ufff9\ufffa\ufffb\ufffc\ufffd\ufeff"
    // Unicode general categories Cc and Cf include every C0/C1 control, all
    // bidi/deprecated format controls, and the astral tag block U+E0001 and
    // U+E0020-U+E007F without embedding invisible astral codepoints in source.
    constant AA_UNICODE_CONTROL_PATTERN to "\\p" + "{" + "Cc" + "}" + "|" + "\\p" + "{" + "Cf" + "}"
    constant AA_MAX_FINITE to 179769313486231570000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
    to _aa_is_finite_flags(self_equal, difference_is_zero)
        if self_equal is not yes and self_equal is not no then
            give back no
        end
        if difference_is_zero is not yes and difference_is_zero is not no then
            give back no
        end
        if not self_equal then
            give back no
        end
        if not difference_is_zero then
            give back no
        end
        give back yes
    end
    to _aa_is_finite_number(value)
        if is_number(value) then
            try
                give back _aa_is_finite_flags(value is value, value - value is 0)
            catch problem
                give back no
            end
        end
        give back no
    end
    to _aa_is_scalar_text(character)
        // Reject code-unit splits on UTF-16 or byte-indexing hosts: a single
        // sliced unit must encode as exactly one canonical UTF-8 scalar and
        // round-trip unchanged. Lone surrogates, invalid byte units, overlong
        // forms, and out-of-range code points all fail closed here.
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        set aa_sc_bytes to nothing
        try
            set aa_sc_bytes to bytes.from_text(character)
        catch problem
            give back no
        end
        if not is_list(aa_sc_bytes) then
            give back no
        end
        set aa_sc_len to length(aa_sc_bytes)
        if aa_sc_len < 1 or aa_sc_len > 4 then
            give back no
        end
        set aa_sc_index to 0
        try
            while aa_sc_index < aa_sc_len
                set aa_sc_byte to aa_sc_bytes[aa_sc_index]
                if not is_number(aa_sc_byte) then
                    give back no
                end
                if aa_sc_byte < 0 or aa_sc_byte > 255 then
                    give back no
                end
                if aa_sc_byte is not math.floor(aa_sc_byte) then
                    give back no
                end
                set aa_sc_index to aa_sc_index + 1
            end
        catch problem
            give back no
        end
        set aa_sc_b0 to aa_sc_bytes[0]
        set aa_sc_cp to 0
        if aa_sc_len is 1 then
            if aa_sc_b0 > 127 then
                give back no
            end
            set aa_sc_cp to aa_sc_b0
        else if aa_sc_len is 2 then
            if aa_sc_b0 < 194 or aa_sc_b0 > 223 then
                give back no
            end
            if aa_sc_bytes[1] < 128 or aa_sc_bytes[1] > 191 then
                give back no
            end
            set aa_sc_cp to (aa_sc_b0 - 192) * 64 + (aa_sc_bytes[1] - 128)
        else if aa_sc_len is 3 then
            if aa_sc_b0 < 224 or aa_sc_b0 > 239 then
                give back no
            end
            if aa_sc_bytes[1] < 128 or aa_sc_bytes[1] > 191 then
                give back no
            end
            if aa_sc_bytes[2] < 128 or aa_sc_bytes[2] > 191 then
                give back no
            end
            if aa_sc_b0 is 224 and aa_sc_bytes[1] < 160 then
                give back no
            end
            if aa_sc_b0 is 237 and aa_sc_bytes[1] > 159 then
                give back no
            end
            set aa_sc_cp to (aa_sc_b0 - 224) * 4096 + (aa_sc_bytes[1] - 128) * 64 + (aa_sc_bytes[2] - 128)
        else
            if aa_sc_b0 < 240 or aa_sc_b0 > 244 then
                give back no
            end
            if aa_sc_bytes[1] < 128 or aa_sc_bytes[1] > 191 then
                give back no
            end
            if aa_sc_bytes[2] < 128 or aa_sc_bytes[2] > 191 then
                give back no
            end
            if aa_sc_bytes[3] < 128 or aa_sc_bytes[3] > 191 then
                give back no
            end
            if aa_sc_b0 is 240 and aa_sc_bytes[1] < 144 then
                give back no
            end
            if aa_sc_b0 is 244 and aa_sc_bytes[1] > 143 then
                give back no
            end
            set aa_sc_cp to (aa_sc_b0 - 240) * 262144 + (aa_sc_bytes[1] - 128) * 4096 + (aa_sc_bytes[2] - 128) * 64 + (aa_sc_bytes[3] - 128)
        end
        // Explicit scalar-range guard: even if a host's bytes.text silently
        // replaces malformed units, lone surrogates and out-of-range code
        // points must never be accepted as a single canonical scalar.
        if aa_sc_cp < 0 or aa_sc_cp > 1114111 then
            give back no
        end
        if aa_sc_cp >= 55296 and aa_sc_cp <= 57343 then
            give back no
        end
        set aa_sc_roundtrip to nothing
        try
            set aa_sc_roundtrip to bytes.text(aa_sc_bytes)
        catch problem
            give back no
        end
        if not is_text(aa_sc_roundtrip) then
            give back no
        end
        if aa_sc_roundtrip is not character then
            give back no
        end
        give back yes
    end
    to _aa_sanitize_fallback(count)
        set aa_sf_len to 0
        if is_number(count) then
            if count > 0 then
                set aa_sf_len to count
                if aa_sf_len > AA_MAX_SANITIZE_LENGTH then
                    set aa_sf_len to AA_MAX_SANITIZE_LENGTH
                end
            end
        end
        set aa_sf_out to ""
        set aa_sf_index to 0
        while aa_sf_index < aa_sf_len
            set aa_sf_out to aa_sf_out + "?"
            set aa_sf_index to aa_sf_index + 1
        end
        give back aa_sf_out
    end
    to _aa_sanitize_text(value)
        if not is_text(value) then
            give back ""
        end
        set aa_san_len to length(value)
        if aa_san_len > AA_MAX_SANITIZE_LENGTH then
            set aa_san_len to AA_MAX_SANITIZE_LENGTH
        end
        if aa_san_len is 0 then
            give back ""
        end
        set aa_san_prefix to ""
        set aa_san_out to ""
        set aa_san_rebuilt to ""
        set aa_san_index to 0
        try
            set aa_san_prefix to text.slice(value, 0, aa_san_len)
            while aa_san_index < aa_san_len
                set aa_san_char to text.slice(value, aa_san_index, 1)
                if length(aa_san_char) is not 1 then
                    give back _aa_sanitize_fallback(aa_san_len)
                end
                if not _aa_is_scalar_text(aa_san_char) then
                    give back _aa_sanitize_fallback(aa_san_len)
                end
                set aa_san_rebuilt to aa_san_rebuilt + aa_san_char
                if regex_is_match(aa_san_char, AA_UNICODE_CONTROL_PATTERN) or text.index_of(AA_CONTROL_CHARS, aa_san_char) is not nothing then
                    set aa_san_out to aa_san_out + "?"
                else
                    set aa_san_out to aa_san_out + aa_san_char
                end
                set aa_san_index to aa_san_index + 1
            end
        catch problem
            give back _aa_sanitize_fallback(aa_san_len)
        end
        // On a UTF-16-indexing host, slicing one unit at a time would split
        // astral scalars; fail closed rather than echoing corrupted or evadable
        // text. On scalar-indexing hosts the rebuilt prefix always matches.
        if aa_san_rebuilt is not aa_san_prefix then
            give back _aa_sanitize_fallback(aa_san_len)
        end
        give back aa_san_out
    end
    to _aa_fail(reason)
        if not is_text(reason) then
            assert(no, "ai_activations: invalid error reason")
        end
        if length(reason) > AA_MAX_ERROR_REASON_LENGTH then
            assert(no, "ai_activations: invalid input")
        end
        assert(no, "ai_activations: " + _aa_sanitize_text(reason))
    end
    to _aa_is_number_vector(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        if length(value) > AA_MAX_VECTOR_LENGTH then
            give back no
        end
        for each aa_inv_item in value
            if not _aa_is_finite_number(aa_inv_item) then
                give back no
            end
        end
        give back yes
    end
    to _aa_bounded_label(label)
        if not is_text(label) then
            give back "label"
        end
        if length(label) > 64 then
            give back "input"
        end
        give back _aa_sanitize_text(label)
    end
    to _aa_checked_vector(value, label)
        if not is_text(label) then
            give back _aa_fail("label must be text")
        end
        set aa_cv_label to _aa_bounded_label(label)
        if is_list(value) then
            if length(value) > AA_MAX_VECTOR_LENGTH then
                give back _aa_fail(aa_cv_label + " must contain at most " + to_text(AA_MAX_VECTOR_LENGTH) + " finite numbers")
            end
        end
        if not _aa_is_number_vector(value) then
            give back _aa_fail(aa_cv_label + " must be a non-empty list of finite numbers")
        end
        give back yes
    end
    to _aa_number(value, label)
        if not is_text(label) then
            give back _aa_fail("label must be text")
        end
        if not _aa_is_finite_number(value) then
            give back _aa_fail(_aa_bounded_label(label) + " must be a finite number")
        end
        give back value
    end
    to _aa_leaky_scale(value, alpha)
        if not _aa_is_finite_number(value) then
            give back _aa_fail("input must be a finite number")
        end
        if not _aa_is_finite_number(alpha) then
            give back _aa_fail("alpha must be a finite number")
        end
        if alpha < 0 then
            give back _aa_fail("alpha must not be negative")
        end
        if alpha > 1 then
            try
                if math.abs(value) > AA_MAX_FINITE / alpha then
                    give back nothing
                end
            catch problem
                give back nothing
            end
        end
        set aa_ls_product to 0
        try
            set aa_ls_product to alpha * value
        catch problem
            give back nothing
        end
        if not _aa_is_finite_number(aa_ls_product) then
            give back nothing
        end
        if aa_ls_product is 0 then
            give back 0
        end
        give back aa_ls_product
    end
    to _aa_tanh_taylor_pair(x)
        // Double-double [4/3] and [3/3] Pade approximants for tanh on
        // |x| <= 0.5 (the [3/3] variant is used for |x| <= 0.25). Their
        // approximation error is below 2e-19 across the interval, far below
        // half an ULP, and evaluation uses only IEEE basic arithmetic.
        if not _aa_is_finite_number(x) then
            give back _aa_fail("tanh taylor input must be a finite number")
        end
        set aa_tt_abs to math.abs(x)
        if aa_tt_abs > AA_TANH_RATIONAL_LIMIT then
            give back _aa_fail("tanh taylor input magnitude must not exceed " + to_text(AA_TANH_RATIONAL_LIMIT))
        end
        set aa_tt_zhi to x * x
        set aa_tt_sc to 134217729 * x
        set aa_tt_xh to aa_tt_sc - (aa_tt_sc - x)
        set aa_tt_xl to x - aa_tt_xh
        set aa_tt_zlo to (aa_tt_xh * aa_tt_xh - aa_tt_zhi) + 2 * aa_tt_xh * aa_tt_xl + aa_tt_xl * aa_tt_xl
        set aa_tt_pcoeffs to AA_TANH_P4_COEFFS
        set aa_tt_qcoeffs to AA_TANH_Q4_COEFFS
        if aa_tt_abs <= 0.25 then
            set aa_tt_pcoeffs to AA_TANH_P3_COEFFS
            set aa_tt_qcoeffs to AA_TANH_Q3_COEFFS
        end
        // Numerator polynomial P(z), z = x^2, in double-double Horner form.
        set aa_tt_hi to aa_tt_pcoeffs[0]
        set aa_tt_lo to 0
        set aa_tt_index to 1
        while aa_tt_index < length(aa_tt_pcoeffs)
            set aa_tt_prod to aa_tt_hi * aa_tt_zhi
            set aa_tt_c1 to 134217729 * aa_tt_hi
            set aa_tt_h1 to aa_tt_c1 - (aa_tt_c1 - aa_tt_hi)
            set aa_tt_l1 to aa_tt_hi - aa_tt_h1
            set aa_tt_c2 to 134217729 * aa_tt_zhi
            set aa_tt_h2 to aa_tt_c2 - (aa_tt_c2 - aa_tt_zhi)
            set aa_tt_l2 to aa_tt_zhi - aa_tt_h2
            set aa_tt_prod_err to (aa_tt_h1 * aa_tt_h2 - aa_tt_prod) + aa_tt_h1 * aa_tt_l2 + aa_tt_l1 * aa_tt_h2 + aa_tt_l1 * aa_tt_l2
            set aa_tt_tail to aa_tt_prod_err + aa_tt_hi * aa_tt_zlo + aa_tt_lo * aa_tt_zhi + aa_tt_lo * aa_tt_zlo
            set aa_tt_sum_hi to aa_tt_prod + aa_tt_tail
            set aa_tt_sum_b to aa_tt_sum_hi - aa_tt_prod
            set aa_tt_sum_lo to (aa_tt_prod - (aa_tt_sum_hi - aa_tt_sum_b)) + (aa_tt_tail - aa_tt_sum_b)
            set aa_tt_coeff to aa_tt_pcoeffs[aa_tt_index]
            set aa_tt_add_hi to aa_tt_sum_hi + aa_tt_coeff
            set aa_tt_add_b to aa_tt_add_hi - aa_tt_sum_hi
            set aa_tt_add_lo to ((aa_tt_sum_hi - (aa_tt_add_hi - aa_tt_add_b)) + (aa_tt_coeff - aa_tt_add_b)) + aa_tt_sum_lo
            set aa_tt_hi to aa_tt_add_hi + aa_tt_add_lo
            set aa_tt_ren_b to aa_tt_hi - aa_tt_add_hi
            set aa_tt_lo to (aa_tt_add_hi - (aa_tt_hi - aa_tt_ren_b)) + (aa_tt_add_lo - aa_tt_ren_b)
            set aa_tt_index to aa_tt_index + 1
        end
        // Denomimator polynomial Q(z) in double-double Horner form.
        set aa_tt_dh to aa_tt_qcoeffs[0]
        set aa_tt_dl to 0
        set aa_tt_index to 1
        while aa_tt_index < length(aa_tt_qcoeffs)
            set aa_tt_prod to aa_tt_dh * aa_tt_zhi
            set aa_tt_c1 to 134217729 * aa_tt_dh
            set aa_tt_h1 to aa_tt_c1 - (aa_tt_c1 - aa_tt_dh)
            set aa_tt_l1 to aa_tt_dh - aa_tt_h1
            set aa_tt_c2 to 134217729 * aa_tt_zhi
            set aa_tt_h2 to aa_tt_c2 - (aa_tt_c2 - aa_tt_zhi)
            set aa_tt_l2 to aa_tt_zhi - aa_tt_h2
            set aa_tt_prod_err to (aa_tt_h1 * aa_tt_h2 - aa_tt_prod) + aa_tt_h1 * aa_tt_l2 + aa_tt_l1 * aa_tt_h2 + aa_tt_l1 * aa_tt_l2
            set aa_tt_tail to aa_tt_prod_err + aa_tt_dh * aa_tt_zlo + aa_tt_dl * aa_tt_zhi + aa_tt_dl * aa_tt_zlo
            set aa_tt_sum_hi to aa_tt_prod + aa_tt_tail
            set aa_tt_sum_b to aa_tt_sum_hi - aa_tt_prod
            set aa_tt_sum_lo to (aa_tt_prod - (aa_tt_sum_hi - aa_tt_sum_b)) + (aa_tt_tail - aa_tt_sum_b)
            set aa_tt_coeff to aa_tt_qcoeffs[aa_tt_index]
            set aa_tt_add_hi to aa_tt_sum_hi + aa_tt_coeff
            set aa_tt_add_b to aa_tt_add_hi - aa_tt_sum_hi
            set aa_tt_add_lo to ((aa_tt_sum_hi - (aa_tt_add_hi - aa_tt_add_b)) + (aa_tt_coeff - aa_tt_add_b)) + aa_tt_sum_lo
            set aa_tt_dh to aa_tt_add_hi + aa_tt_add_lo
            set aa_tt_ren_b to aa_tt_dh - aa_tt_add_hi
            set aa_tt_dl to (aa_tt_add_hi - (aa_tt_dh - aa_tt_ren_b)) + (aa_tt_add_lo - aa_tt_ren_b)
            set aa_tt_index to aa_tt_index + 1
        end
        // numerator = x * P(z) in double-double
        set aa_tt_out_prod to aa_tt_hi * x
        set aa_tt_c3 to 134217729 * aa_tt_hi
        set aa_tt_oh to aa_tt_c3 - (aa_tt_c3 - aa_tt_hi)
        set aa_tt_ol to aa_tt_hi - aa_tt_oh
        set aa_tt_c4 to 134217729 * x
        set aa_tt_xh2 to aa_tt_c4 - (aa_tt_c4 - x)
        set aa_tt_xl2 to x - aa_tt_xh2
        set aa_tt_out_err to (aa_tt_oh * aa_tt_xh2 - aa_tt_out_prod) + aa_tt_oh * aa_tt_xl2 + aa_tt_ol * aa_tt_xh2 + aa_tt_ol * aa_tt_xl2
        set aa_tt_out_tail to aa_tt_out_err + aa_tt_lo * x
        set aa_tt_nh to aa_tt_out_prod + aa_tt_out_tail
        set aa_tt_nb to aa_tt_nh - aa_tt_out_prod
        set aa_tt_nl to (aa_tt_out_prod - (aa_tt_nh - aa_tt_nb)) + (aa_tt_out_tail - aa_tt_nb)
        // quotient = numerator / denominator in double-double
        set aa_tt_q to aa_tt_nh / aa_tt_dh
        set aa_tt_qp to aa_tt_q * aa_tt_dh
        set aa_tt_c5 to 134217729 * aa_tt_q
        set aa_tt_qh to aa_tt_c5 - (aa_tt_c5 - aa_tt_q)
        set aa_tt_ql to aa_tt_q - aa_tt_qh
        set aa_tt_c6 to 134217729 * aa_tt_dh
        set aa_tt_dhh to aa_tt_c6 - (aa_tt_c6 - aa_tt_dh)
        set aa_tt_dhl to aa_tt_dh - aa_tt_dhh
        set aa_tt_qpe to (aa_tt_qh * aa_tt_dhh - aa_tt_qp) + aa_tt_qh * aa_tt_dhl + aa_tt_ql * aa_tt_dhh + aa_tt_ql * aa_tt_dhl
        set aa_tt_qlo to aa_tt_q * aa_tt_dl
        set aa_tt_uh to aa_tt_nh - aa_tt_qp
        set aa_tt_ub to aa_tt_uh - aa_tt_nh
        set aa_tt_ul to (aa_tt_nh - (aa_tt_uh - aa_tt_ub)) + (- aa_tt_qp - aa_tt_ub)
        set aa_tt_residual to aa_tt_uh + (aa_tt_ul + aa_tt_nl - aa_tt_qpe - aa_tt_qlo)
        set aa_tt_final_hi to aa_tt_q + aa_tt_residual / aa_tt_dh
        set aa_tt_final_b to aa_tt_final_hi - aa_tt_q
        set aa_tt_final_lo to (aa_tt_q - (aa_tt_final_hi - aa_tt_final_b)) + (aa_tt_residual / aa_tt_dh - aa_tt_final_b)
        if not _aa_is_finite_number(aa_tt_final_hi) then
            give back _aa_fail("tanh taylor result is not finite")
        end
        if not _aa_is_finite_number(aa_tt_final_lo) then
            give back _aa_fail("tanh taylor result is not finite")
        end
        give back [aa_tt_final_hi, aa_tt_final_lo]
    end
    to _aa_tanh_taylor(x)
        if not _aa_is_finite_number(x) then
            give back _aa_fail("tanh taylor input must be a finite number")
        end
        if math.abs(x) >= AA_TANH_RATIONAL_LIMIT then
            give back _aa_fail("tanh taylor input magnitude must be below " + to_text(AA_TANH_RATIONAL_LIMIT))
        end
        set aa_tt_pair to _aa_tanh_taylor_pair(x)
        give back aa_tt_pair[0]
    end
    to _aa_tanh_exp_rational(x)
        if not _aa_is_finite_number(x) then
            give back _aa_fail("tanh rational input must be a finite number")
        end
        if x < 0 then
            give back _aa_fail("tanh rational input must not be negative")
        end
        // Tiny positive inputs use the double-double Pade path directly so no
        // cancellation or host-libm dependency is introduced.
        if x > 0 and x < AA_TANH_RATIONAL_LIMIT then
            set aa_ter_small to _aa_tanh_taylor_pair(x)
            give back aa_ter_small[0]
        end
        if x >= AA_TANH_SATURATION_LIMIT then
            give back 1
        end
        // For |x| > 0.5, repeatedly halve into the polynomial range, then
        // apply the exact duplication identity tanh(2y)=2t/(1+t^2) in
        // double-double arithmetic. This removes all dependence on host libm
        // exp accuracy or monotonicity.
        set aa_ter_scaled to x
        set aa_ter_doublings to 0
        while aa_ter_scaled > AA_TANH_RATIONAL_LIMIT
            set aa_ter_scaled to aa_ter_scaled / 2
            set aa_ter_doublings to aa_ter_doublings + 1
        end
        set aa_ter_pair to _aa_tanh_taylor_pair(aa_ter_scaled)
        set aa_ter_th to aa_ter_pair[0]
        set aa_ter_tl to aa_ter_pair[1]
        set aa_ter_step to 0
        while aa_ter_step < aa_ter_doublings
            // t2 = t*t in double-double
            set aa_ter_prod to aa_ter_th * aa_ter_th
            set aa_ter_c1 to 134217729 * aa_ter_th
            set aa_ter_thh to aa_ter_c1 - (aa_ter_c1 - aa_ter_th)
            set aa_ter_thl to aa_ter_th - aa_ter_thh
            set aa_ter_sq_err to (aa_ter_thh * aa_ter_thh - aa_ter_prod) + 2 * aa_ter_thh * aa_ter_thl + aa_ter_thl * aa_ter_thl
            set aa_ter_sq_tail to aa_ter_sq_err + 2 * aa_ter_th * aa_ter_tl + aa_ter_tl * aa_ter_tl
            set aa_ter_zhi to aa_ter_prod + aa_ter_sq_tail
            set aa_ter_zb to aa_ter_zhi - aa_ter_prod
            set aa_ter_zlo to (aa_ter_prod - (aa_ter_zhi - aa_ter_zb)) + (aa_ter_sq_tail - aa_ter_zb)
            // denominator = 1 + t2 in double-double
            set aa_ter_dh to 1 + aa_ter_zhi
            set aa_ter_db to aa_ter_dh - 1
            set aa_ter_dl to (1 - (aa_ter_dh - aa_ter_db)) + (aa_ter_zhi - aa_ter_db) + aa_ter_zlo
            // numerator = 2 * t in double-double
            set aa_ter_nh to 2 * aa_ter_th
            set aa_ter_nl to 2 * aa_ter_tl
            // quotient = numerator / denominator in double-double
            set aa_ter_q to aa_ter_nh / aa_ter_dh
            set aa_ter_qp to aa_ter_q * aa_ter_dh
            set aa_ter_c2 to 134217729 * aa_ter_q
            set aa_ter_qh to aa_ter_c2 - (aa_ter_c2 - aa_ter_q)
            set aa_ter_ql to aa_ter_q - aa_ter_qh
            set aa_ter_c3 to 134217729 * aa_ter_dh
            set aa_ter_dhh to aa_ter_c3 - (aa_ter_c3 - aa_ter_dh)
            set aa_ter_dhl to aa_ter_dh - aa_ter_dhh
            set aa_ter_qpe to (aa_ter_qh * aa_ter_dhh - aa_ter_qp) + aa_ter_qh * aa_ter_dhl + aa_ter_ql * aa_ter_dhh + aa_ter_ql * aa_ter_dhl
            set aa_ter_qlo to aa_ter_q * aa_ter_dl
            set aa_ter_uh to aa_ter_nh - aa_ter_qp
            set aa_ter_ub to aa_ter_uh - aa_ter_nh
            set aa_ter_ul to (aa_ter_nh - (aa_ter_uh - aa_ter_ub)) + (- aa_ter_qp - aa_ter_ub)
            set aa_ter_residual to aa_ter_uh + (aa_ter_ul + aa_ter_nl - aa_ter_qpe - aa_ter_qlo)
            set aa_ter_new to aa_ter_q + aa_ter_residual / aa_ter_dh
            // retain the low part of the renormalized sum for the next step
            set aa_ter_nb to aa_ter_new - aa_ter_q
            set aa_ter_newlo to (aa_ter_q - (aa_ter_new - aa_ter_nb)) + (aa_ter_residual / aa_ter_dh - aa_ter_nb)
            set aa_ter_th to aa_ter_new
            set aa_ter_tl to aa_ter_newlo
            set aa_ter_step to aa_ter_step + 1
        end
        if not _aa_is_finite_number(aa_ter_th) then
            give back _aa_fail("tanh rational result is not finite")
        end
        give back aa_ter_th
    end
    to _aa_activate_scalar(value, mode, alpha)
        if not _aa_is_finite_number(value) then
            give back _aa_fail("input must be a finite number")
        end
        if not is_text(mode) then
            give back _aa_fail("activation mode must be text")
        end
        if mode is "relu" then
            if value > 0 then
                give back value
            end
            if value < 0 then
                give back 0
            end
            give back value
        end
        if mode is "leaky_relu" then
            set aa_as_alpha to alpha
            if aa_as_alpha is nothing then
                set aa_as_alpha to 0.01
            else
                if not _aa_is_finite_number(aa_as_alpha) then
                    give back _aa_fail("alpha must be a finite number")
                end
                if aa_as_alpha < 0 then
                    give back _aa_fail("alpha must not be negative")
                end
            end
            if value > 0 then
                give back value
            end
            if value is 0 then
                give back value
            end
            set aa_as_product to _aa_leaky_scale(value, aa_as_alpha)
            if aa_as_product is nothing then
                give back _aa_fail("leaky_relu result is outside the finite number range")
            end
            give back aa_as_product
        end
        if mode is "sigmoid" then
            if value >= 0 then
                set aa_as_z to math.exp(- value)
                if not _aa_is_finite_number(aa_as_z) then
                    give back _aa_fail("sigmoid result is not finite")
                end
                give back 1 / (1 + aa_as_z)
            end
            set aa_as_z to math.exp(value)
            if not _aa_is_finite_number(aa_as_z) then
                give back _aa_fail("sigmoid result is not finite")
            end
            give back aa_as_z / (1 + aa_as_z)
        end
        if mode is "tanh" then
            if value is 0 then
                give back value
            end
            set aa_t_abs to math.abs(value)
            set aa_t_mag to 0
            if aa_t_abs < AA_TANH_RATIONAL_LIMIT then
                set aa_t_mag to _aa_tanh_taylor(aa_t_abs)
            else
                set aa_t_mag to _aa_tanh_exp_rational(aa_t_abs)
            end
            if not _aa_is_finite_number(aa_t_mag) then
                give back _aa_fail("tanh result is not finite")
            end
            if value > 0 then
                give back aa_t_mag
            end
            give back - aa_t_mag
        end
        if length(mode) > 64 then
            give back _aa_fail("unknown activation mode")
        end
        give back _aa_fail("unknown activation mode: " + _aa_sanitize_text(mode))
    end
    to _aa_activate(value, mode, alpha)
        if is_list(value) then
            if mode is "tanh" and length(value) > AA_MAX_TANH_VECTOR_LENGTH then
                give back _aa_fail("input must contain at most " + to_text(AA_MAX_TANH_VECTOR_LENGTH) + " finite numbers for tanh")
            end
            set aa_act_ok to _aa_checked_vector(value, "input")
            if aa_act_ok is not yes then
                give back aa_act_ok
            end
            set aa_act_out to []
            for each aa_act_item in value
                append("aa_act_out", _aa_activate_scalar(aa_act_item, mode, alpha))
            end
            give back aa_act_out
        end
        set aa_act_scalar to _aa_number(value, "input")
        give back _aa_activate_scalar(aa_act_scalar, mode, alpha)
    end
    to relu(value)
        give back _aa_activate(value, "relu", 0)
    end
    to leaky_relu(value, alpha)
        set aa_lr_alpha to 0.01
        if alpha is not nothing then
            if not _aa_is_finite_number(alpha) then
                give back _aa_fail("alpha must be a finite number")
            end
            if alpha < 0 then
                give back _aa_fail("alpha must not be negative")
            end
            set aa_lr_alpha to alpha
        end
        give back _aa_activate(value, "leaky_relu", aa_lr_alpha)
    end
    to sigmoid(value)
        give back _aa_activate(value, "sigmoid", 0)
    end
    to tanh(value)
        give back _aa_activate(value, "tanh", 0)
    end
    to softmax(value)
        set aa_sm_ok to _aa_checked_vector(value, "input")
        if aa_sm_ok is not yes then
            give back aa_sm_ok
        end
        set aa_sm_vec to value
        set aa_sm_max to aa_sm_vec[0]
        for each aa_sm_item in aa_sm_vec
            if aa_sm_item > aa_sm_max then
                set aa_sm_max to aa_sm_item
            end
        end
        set aa_sm_exps to []
        set aa_sm_total to 0
        set aa_sm_comp to 0
        for each aa_sm_item in aa_sm_vec
            set aa_sm_exp to 0
            if aa_sm_item >= aa_sm_max - AA_SOFTMAX_FLOOR then
                set aa_sm_exp to math.exp(aa_sm_item - aa_sm_max)
                if not _aa_is_finite_number(aa_sm_exp) then
                    give back _aa_fail("softmax exponent is not finite")
                end
            end
            append("aa_sm_exps", aa_sm_exp)
            // Neumaier compensated summation keeps the positive exponential
            // sum accurate when small terms are interleaved with large ones.
            set aa_sm_next to aa_sm_total + aa_sm_exp
            if math.abs(aa_sm_total) >= math.abs(aa_sm_exp) then
                set aa_sm_comp to aa_sm_comp + ((aa_sm_total - aa_sm_next) + aa_sm_exp)
            else
                set aa_sm_comp to aa_sm_comp + ((aa_sm_exp - aa_sm_next) + aa_sm_total)
            end
            set aa_sm_total to aa_sm_next
        end
        set aa_sm_total to aa_sm_total + aa_sm_comp
        if not _aa_is_finite_number(aa_sm_total) then
            give back _aa_fail("softmax denominator is not finite")
        end
        if aa_sm_total <= 0 then
            give back _aa_fail("softmax denominator must be positive")
        end
        set aa_sm_out to []
        for each aa_sm_exp in aa_sm_exps
            append("aa_sm_out", aa_sm_exp / aa_sm_total)
        end
        give back aa_sm_out
    end
    to argmax(value)
        set aa_am_ok to _aa_checked_vector(value, "input")
        if aa_am_ok is not yes then
            give back aa_am_ok
        end
        set aa_am_vec to value
        set aa_am_best to 0
        set aa_am_index to 1
        while aa_am_index < length(aa_am_vec)
            if aa_am_vec[aa_am_index] > aa_am_vec[aa_am_best] then
                set aa_am_best to aa_am_index
            end
            set aa_am_index to aa_am_index + 1
        end
        give back aa_am_best
    end
    export relu, leaky_relu, sigmoid, tanh, softmax, argmax
end
