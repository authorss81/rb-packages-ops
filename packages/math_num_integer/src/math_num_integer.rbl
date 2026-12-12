// math_num_integer — pure Redblue integer number theory.
//
// The public surface is gcd, lcm, extended_gcd, and mod_inverse. gcd and lcm
// follow the semantics of the Rust num-integer crate (MIT OR Apache-2.0).
// extended_gcd returns a record with gcd, x, and y fields such that
// x * first + y * second == gcd. mod_inverse returns the canonical inverse in
// the range 0 <= inverse < modulus. Inputs must be whole numbers in the
// IEEE-754 safe integer range; invalid inputs fail through Redblue's normal
// try/catch mechanism. Bezout coefficient products use decimal arithmetic so
// the intermediate values stay exact even when a raw product is larger than
// the safe integer range.
module math_num_integer
    constant MNI_SAFE_MAX to 9007199254740991
    set _mni_dec_zero to decimal.from_text("0")
    set _mni_dec_one to decimal.from_text("1")
    set _mni_dec_safe_max to decimal.from_text("9007199254740991")
    to _mni_fail(reason)
        assert(no, "math_num_integer: " + reason)
        give back nothing
    end
    to _mni_is_finite(value)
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
    to _mni_normalize_zero(value)
        if value is 0 then
            give back 0
        end
        give back value
    end
    to _mni_require_whole(value, label)
        if not is_number(value) then
            _mni_fail(label + " must be a number")
        end
        if not _mni_is_finite(value) then
            _mni_fail(label + " must be a finite number")
        end
        if value is not math.floor(value) then
            _mni_fail(label + " must be a whole number")
        end
        if value > MNI_SAFE_MAX or value < 0 - MNI_SAFE_MAX then
            _mni_fail(label + " must be within the safe integer range")
        end
        give back _mni_normalize_zero(value)
    end
    to _mni_abs(value)
        if value < 0 then
            give back _mni_normalize_zero(0 - value)
        end
        give back _mni_normalize_zero(value)
    end
    to _mni_sign(value)
        if value < 0 then
            give back 0 - 1
        end
        give back 1
    end
    to _mni_decimal_to_number(value, label)
        if value > _mni_dec_safe_max or value < _mni_dec_zero - _mni_dec_safe_max then
            _mni_fail(label + " exceeds the safe integer range")
        end
        set mni_dtn_number to decimal.to_number(value)
        if not _mni_is_finite(mni_dtn_number) then
            _mni_fail(label + " must be a finite number")
        end
        if mni_dtn_number is not math.floor(mni_dtn_number) then
            _mni_fail(label + " must be a whole number")
        end
        give back _mni_normalize_zero(mni_dtn_number)
    end
    to _mni_gcd_positive(first, second)
        set mni_gp_a to _mni_abs(first)
        set mni_gp_b to _mni_abs(second)
        while mni_gp_b is not 0
            set mni_gp_remainder to mni_gp_a % mni_gp_b
            set mni_gp_a to mni_gp_b
            set mni_gp_b to mni_gp_remainder
        end
        give back mni_gp_a
    end
    to gcd(first, second)
        set mni_gcd_first to _mni_require_whole(first, "first")
        set mni_gcd_second to _mni_require_whole(second, "second")
        give back _mni_gcd_positive(mni_gcd_first, mni_gcd_second)
    end
    to lcm(first, second)
        set mni_lcm_first to _mni_require_whole(first, "first")
        set mni_lcm_second to _mni_require_whole(second, "second")
        if mni_lcm_first is 0 or mni_lcm_second is 0 then
            give back 0
        end
        set mni_lcm_a to _mni_abs(mni_lcm_first)
        set mni_lcm_b to _mni_abs(mni_lcm_second)
        set mni_lcm_divisor to _mni_gcd_positive(mni_lcm_a, mni_lcm_b)
        set mni_lcm_reduced to math.floor(mni_lcm_a / mni_lcm_divisor)
        set mni_lcm_reduced to _mni_require_whole(mni_lcm_reduced, "lcm intermediate")
        set mni_lcm_value to decimal.from_number(mni_lcm_reduced) * decimal.from_number(mni_lcm_b)
        give back _mni_decimal_to_number(mni_lcm_value, "lcm")
    end
    to extended_gcd(first, second)
        set mni_eg_first to _mni_require_whole(first, "first")
        set mni_eg_second to _mni_require_whole(second, "second")
        set mni_eg_a to _mni_abs(mni_eg_first)
        set mni_eg_b to _mni_abs(mni_eg_second)
        set mni_eg_old_r to mni_eg_a
        set mni_eg_r to mni_eg_b
        set mni_eg_old_s to _mni_dec_one
        set mni_eg_s to _mni_dec_zero
        set mni_eg_old_t to _mni_dec_zero
        set mni_eg_t to _mni_dec_one
        while mni_eg_r is not 0
            set mni_eg_q to math.floor(mni_eg_old_r / mni_eg_r)
            set mni_eg_next_r to mni_eg_old_r - mni_eg_q * mni_eg_r
            set mni_eg_q_dec to decimal.from_number(mni_eg_q)
            set mni_eg_next_s to mni_eg_old_s - mni_eg_q_dec * mni_eg_s
            set mni_eg_next_t to mni_eg_old_t - mni_eg_q_dec * mni_eg_t
            set mni_eg_old_r to mni_eg_r
            set mni_eg_r to mni_eg_next_r
            set mni_eg_old_s to mni_eg_s
            set mni_eg_s to mni_eg_next_s
            set mni_eg_old_t to mni_eg_t
            set mni_eg_t to mni_eg_next_t
        end
        set mni_eg_x to mni_eg_old_s
        set mni_eg_y to mni_eg_old_t
        if mni_eg_first < 0 then
            set mni_eg_x to _mni_dec_zero - mni_eg_x
        end
        if mni_eg_second < 0 then
            set mni_eg_y to _mni_dec_zero - mni_eg_y
        end
        give back {gcd: mni_eg_old_r, x: _mni_decimal_to_number(mni_eg_x, "x coefficient"), y: _mni_decimal_to_number(mni_eg_y, "y coefficient")}
    end
    to mod_inverse(value, modulus)
        set mni_mi_value to _mni_require_whole(value, "value")
        set mni_mi_modulus to _mni_require_whole(modulus, "modulus")
        if mni_mi_modulus is 0 then
            _mni_fail("modulus must not be zero")
        end
        set mni_mi_m to _mni_abs(mni_mi_modulus)
        if mni_mi_m is 1 then
            give back 0
        end
        set mni_mi_result to extended_gcd(mni_mi_value, mni_mi_m)
        if mni_mi_result.gcd is not 1 then
            _mni_fail("value is not invertible modulo the modulus")
        end
        set mni_mi_inverse to mni_mi_result.x % mni_mi_m
        if mni_mi_inverse < 0 then
            set mni_mi_inverse to mni_mi_inverse + mni_mi_m
        end
        give back _mni_normalize_zero(mni_mi_inverse)
    end
    to gcd_lcm(first, second)
        set mni_gl_first to _mni_require_whole(first, "first")
        set mni_gl_second to _mni_require_whole(second, "second")
        set mni_gl_gcd to _mni_gcd_positive(mni_gl_first, mni_gl_second)
        if mni_gl_first is 0 or mni_gl_second is 0 then
            give back {gcd: mni_gl_gcd, lcm: 0}
        end
        set mni_gl_a to _mni_abs(mni_gl_first)
        set mni_gl_b to _mni_abs(mni_gl_second)
        set mni_gl_reduced to math.floor(mni_gl_a / mni_gl_gcd)
        set mni_gl_reduced to _mni_require_whole(mni_gl_reduced, "lcm intermediate")
        set mni_gl_lcm_value to decimal.from_number(mni_gl_reduced) * decimal.from_number(mni_gl_b)
        give back {gcd: mni_gl_gcd, lcm: _mni_decimal_to_number(mni_gl_lcm_value, "lcm")}
    end
    to is_coprime(first, second)
        if gcd(first, second) is 1 then
            give back yes
        end
        give back no
    end
    export all
end
