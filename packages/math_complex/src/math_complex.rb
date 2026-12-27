// math_complex — pure Redblue complex number arithmetic and polar helpers.
//
// A complex number is a record with numeric real and imag fields. Every
// public function also accepts a two-element list [real, imag] so callers
// can use either form. Functions that return a complex number always answer
// a record.
//
// Inverse trigonometry is not part of the Redblue math module, so the
// argument helper computes atan with argument reduction and a Maclaurin
// series built only from arithmetic and math.sqrt. The result is accurate
// to well within the tolerance used by the tests.
module math_complex
    to _mc_pi()
        give back 3.141592653589793
    end
    to _mc_fail()
        // Redblue has no raise statement; indexing an empty list is the
        // language's own failure path, catchable with try/catch.
        set mc_impossible to [][0]
        give back mc_impossible
    end
    to _mc_number(value)
        if not is_number(value) then
            give back _mc_fail()
        end
        give back value
    end
    to _mc_is_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 2 then
            give back no
        end
        if not is_number(value[0]) then
            give back no
        end
        if not is_number(value[1]) then
            give back no
        end
        give back yes
    end
    to _mc_is_record(value)
        if not is_record(value) then
            give back no
        end
        if not is_number(value.real) then
            give back no
        end
        if not is_number(value.imag) then
            give back no
        end
        give back yes
    end
    to _mc_complex(value)
        if _mc_is_record(value) then
            give back {real: value.real, imag: value.imag}
        end
        if _mc_is_list(value) then
            give back {real: value[0], imag: value[1]}
        end
        give back _mc_fail()
    end
    to _mc_atan(value)
        set mc_x to value
        set mc_sign to 1
        if mc_x < 0 then
            set mc_sign to 0 - 1
            set mc_x to 0 - mc_x
        end
        set mc_halvings to 0
        while mc_halvings < 6
            set mc_x to mc_x / (1 + math.sqrt(1 + mc_x * mc_x))
            set mc_halvings to mc_halvings + 1
        end
        set mc_term to mc_x
        set mc_sum to mc_x
        set mc_x2 to mc_x * mc_x
        set mc_n to 1
        while mc_n < 14
            set mc_term to (0 - mc_term) * mc_x2
            set mc_sum to mc_sum + mc_term / (2 * mc_n + 1)
            set mc_n to mc_n + 1
        end
        set mc_result to mc_sum
        set mc_k to 0
        while mc_k < mc_halvings
            set mc_result to mc_result * 2
            set mc_k to mc_k + 1
        end
        if mc_sign < 0 then
            set mc_result to 0 - mc_result
        end
        give back mc_result
    end
    to _mc_atan2(y, x)
        if x > 0 then
            give back _mc_atan(y / x)
        end
        if x < 0 then
            if y >= 0 then
                give back _mc_atan(y / x) + _mc_pi()
            end
            give back _mc_atan(y / x) - _mc_pi()
        end
        if y > 0 then
            give back _mc_pi() / 2
        end
        if y < 0 then
            give back (0 - _mc_pi()) / 2
        end
        give back 0
    end
    to new(real, imag)
        set mc_real to _mc_number(real)
        set mc_imag to _mc_number(imag)
        give back {real: mc_real, imag: mc_imag}
    end
    to complex_add(first, second)
        set mc_a to _mc_complex(first)
        set mc_b to _mc_complex(second)
        give back {real: mc_a.real + mc_b.real, imag: mc_a.imag + mc_b.imag}
    end
    to complex_sub(first, second)
        set mc_a to _mc_complex(first)
        set mc_b to _mc_complex(second)
        give back {real: mc_a.real - mc_b.real, imag: mc_a.imag - mc_b.imag}
    end
    to complex_mul(first, second)
        set mc_a to _mc_complex(first)
        set mc_b to _mc_complex(second)
        give back {real: mc_a.real * mc_b.real - mc_a.imag * mc_b.imag, imag: mc_a.real * mc_b.imag + mc_a.imag * mc_b.real}
    end
    to complex_div(first, second)
        set mc_a to _mc_complex(first)
        set mc_b to _mc_complex(second)
        set mc_denom to mc_b.real * mc_b.real + mc_b.imag * mc_b.imag
        if mc_denom is 0 then
            give back _mc_fail()
        end
        give back {real: (mc_a.real * mc_b.real + mc_a.imag * mc_b.imag) / mc_denom, imag: (mc_a.imag * mc_b.real - mc_a.real * mc_b.imag) / mc_denom}
    end
    to complex_abs(value)
        set mc_a to _mc_complex(value)
        give back math.sqrt(mc_a.real * mc_a.real + mc_a.imag * mc_a.imag)
    end
    to complex_abs_squared(value)
        set mc_a to _mc_complex(value)
        give back mc_a.real * mc_a.real + mc_a.imag * mc_a.imag
    end
    to complex_arg(value)
        set mc_a to _mc_complex(value)
        give back _mc_atan2(mc_a.imag, mc_a.real)
    end
    to complex_conjugate(value)
        set mc_a to _mc_complex(value)
        give back {real: mc_a.real, imag: 0 - mc_a.imag}
    end
    to complex_scale(value, factor)
        set mc_a to _mc_complex(value)
        set mc_factor to _mc_number(factor)
        give back {real: mc_a.real * mc_factor, imag: mc_a.imag * mc_factor}
    end
    to complex_polar(value)
        set mc_a to _mc_complex(value)
        set mc_r to math.sqrt(mc_a.real * mc_a.real + mc_a.imag * mc_a.imag)
        give back {r: mc_r, theta: _mc_atan2(mc_a.imag, mc_a.real)}
    end
    to complex_from_polar(radius, angle)
        set mc_r to _mc_number(radius)
        set mc_theta to _mc_number(angle)
        give back {real: mc_r * math.cos(mc_theta), imag: mc_r * math.sin(mc_theta)}
    end
    export all
end
