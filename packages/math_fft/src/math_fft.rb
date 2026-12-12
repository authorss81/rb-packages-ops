module math_fft
    to _fft_pi()
        give back 3.141592653589793
    end
    to _fft_fail(message)
        assert(no, "math_fft: " + message)
        give back nothing
    end
    to _fft_is_finite_number(value)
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
    to _fft_has(record, field)
        if not is_record(record) then
            give back no
        end
        if contains(keys(record), field) then
            give back yes
        end
        give back no
    end
    to _fft_is_number_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 2 then
            give back no
        end
        if not _fft_is_finite_number(value[0]) then
            give back no
        end
        if not _fft_is_finite_number(value[1]) then
            give back no
        end
        give back yes
    end
    to _fft_is_complex_record(value)
        if not is_record(value) then
            give back no
        end
        if not _fft_has(value, "real") then
            give back no
        end
        if not _fft_has(value, "imag") then
            give back no
        end
        if not _fft_is_finite_number(value.real) then
            give back no
        end
        if not _fft_is_finite_number(value.imag) then
            give back no
        end
        give back yes
    end
    to _fft_is_complex(value)
        if _fft_is_finite_number(value) then
            give back yes
        end
        if _fft_is_complex_record(value) then
            give back yes
        end
        if _fft_is_number_list(value) then
            give back yes
        end
        give back no
    end
    to _fft_complex_at(value, label)
        if _fft_is_finite_number(value) then
            give back {real: value, imag: 0}
        end
        if _fft_is_complex_record(value) then
            give back {real: value.real, imag: value.imag}
        end
        if _fft_is_number_list(value) then
            give back {real: value[0], imag: value[1]}
        end
        give back _fft_fail(label + " must be a finite number, [real, imag] pair, or {real, imag} record")
    end
    to _fft_complex(value)
        give back _fft_complex_at(value, "value")
    end
    to _fft_complex_list(value)
        if not is_list(value) then
            give back _fft_fail("signal must be a list")
        end
        set fft_cl_out to []
        set fft_cl_index to 0
        for each fft_cl_item in value
            set fft_cl_out to push(fft_cl_out, _fft_complex_at(fft_cl_item, "signal[" + to_text(fft_cl_index) + "]"))
            set fft_cl_index to fft_cl_index + 1
        end
        give back fft_cl_out
    end
    to _fft_add(first, second)
        give back {real: first.real + second.real, imag: first.imag + second.imag}
    end
    to _fft_sub(first, second)
        give back {real: first.real - second.real, imag: first.imag - second.imag}
    end
    to _fft_mul(first, second)
        give back {real: first.real * second.real - first.imag * second.imag, imag: first.real * second.imag + first.imag * second.real}
    end
    to _fft_scale(value, factor)
        give back {real: value.real * factor, imag: value.imag * factor}
    end
    to _fft_conjugate(value)
        give back {real: value.real, imag: 0 - value.imag}
    end
    to _fft_hypot(real, imag)
        set fft_h_a to math.abs(real)
        set fft_h_b to math.abs(imag)
        set fft_h_scale to fft_h_a
        if fft_h_b > fft_h_scale then
            set fft_h_scale to fft_h_b
        end
        if fft_h_scale is 0 then
            give back 0
        end
        set fft_h_r to fft_h_a / fft_h_scale
        set fft_h_i to fft_h_b / fft_h_scale
        give back fft_h_scale * math.sqrt(fft_h_r * fft_h_r + fft_h_i * fft_h_i)
    end
    to _fft_is_nonneg_integer(value)
        if not _fft_is_finite_number(value) then
            give back no
        end
        if value < 0 then
            give back no
        end
        if math.floor(value) is not value then
            give back no
        end
        give back yes
    end
    to _fft_is_power_of_two(value)
        if not _fft_is_nonneg_integer(value) then
            give back no
        end
        if value < 1 then
            give back no
        end
        set fft_p2_remaining to value
        while fft_p2_remaining % 2 is 0
            set fft_p2_remaining to math.floor(fft_p2_remaining / 2)
        end
        if fft_p2_remaining is 1 then
            give back yes
        end
        give back no
    end
    to _fft_log2(value)
        if not _fft_is_nonneg_integer(value) then
            give back _fft_fail("log2 value must be a non-negative integer")
        end
        if value < 1 then
            give back _fft_fail("log2 value must be at least 1")
        end
        set fft_lg_remaining to value
        set fft_lg_bits to 0
        while fft_lg_remaining > 1
            set fft_lg_remaining to math.floor(fft_lg_remaining / 2)
            set fft_lg_bits to fft_lg_bits + 1
        end
        give back fft_lg_bits
    end
    to _fft_bit_reverse(index, bits)
        if not _fft_is_nonneg_integer(index) then
            give back _fft_fail("bit reverse index must be a non-negative integer")
        end
        if not _fft_is_nonneg_integer(bits) then
            give back _fft_fail("bit reverse width must be a non-negative integer")
        end
        set fft_br_source to index
        set fft_br_result to 0
        set fft_br_position to 0
        while fft_br_position < bits
            set fft_br_result to fft_br_result * 2 + fft_br_source % 2
            set fft_br_source to math.floor(fft_br_source / 2)
            set fft_br_position to fft_br_position + 1
        end
        give back fft_br_result
    end
    to _fft_radix2(values)
        if not is_list(values) then
            give back _fft_fail("radix2 input must be a list")
        end
        set fft_r2_n to length(values)
        if not _fft_is_power_of_two(fft_r2_n) then
            give back _fft_fail("radix2 length must be a power of two")
        end
        set fft_r2_bits to _fft_log2(fft_r2_n)
        set fft_r2_work to []
        set fft_r2_index to 0
        while fft_r2_index < fft_r2_n
            set fft_r2_source to _fft_bit_reverse(fft_r2_index, fft_r2_bits)
            set fft_r2_work to push(fft_r2_work, values[fft_r2_source])
            set fft_r2_index to fft_r2_index + 1
        end
        set fft_r2_size to 2
        while fft_r2_size <= fft_r2_n
            set fft_r2_half to math.floor(fft_r2_size / 2)
            set fft_r2_angle_step to (0 - 2) * _fft_pi() / fft_r2_size
            set fft_r2_twiddles to []
            set fft_r2_k to 0
            while fft_r2_k < fft_r2_half
                set fft_r2_angle to fft_r2_angle_step * fft_r2_k
                set fft_r2_twiddles to push(fft_r2_twiddles, {real: math.cos(fft_r2_angle), imag: math.sin(fft_r2_angle)})
                set fft_r2_k to fft_r2_k + 1
            end
            set fft_r2_next to []
            set fft_r2_start to 0
            while fft_r2_start < fft_r2_n
                set fft_r2_k to 0
                while fft_r2_k < fft_r2_half
                    set fft_r2_t to _fft_mul(fft_r2_twiddles[fft_r2_k], fft_r2_work[fft_r2_start + fft_r2_k + fft_r2_half])
                    set fft_r2_next to push(fft_r2_next, _fft_add(fft_r2_work[fft_r2_start + fft_r2_k], fft_r2_t))
                    set fft_r2_k to fft_r2_k + 1
                end
                set fft_r2_k to 0
                while fft_r2_k < fft_r2_half
                    set fft_r2_t to _fft_mul(fft_r2_twiddles[fft_r2_k], fft_r2_work[fft_r2_start + fft_r2_k + fft_r2_half])
                    set fft_r2_next to push(fft_r2_next, _fft_sub(fft_r2_work[fft_r2_start + fft_r2_k], fft_r2_t))
                    set fft_r2_k to fft_r2_k + 1
                end
                set fft_r2_start to fft_r2_start + fft_r2_size
            end
            set fft_r2_work to fft_r2_next
            set fft_r2_size to fft_r2_size * 2
        end
        give back fft_r2_work
    end
    to _fft_direct(values)
        if not is_list(values) then
            give back _fft_fail("direct input must be a list")
        end
        set fft_d_n to length(values)
        if fft_d_n < 1 then
            give back _fft_fail("direct input must not be empty")
        end
        set fft_d_result to []
        set fft_d_k to 0
        while fft_d_k < fft_d_n
            set fft_d_sum to {real: 0, imag: 0}
            set fft_d_j to 0
            while fft_d_j < fft_d_n
                set fft_d_angle to (0 - 2) * _fft_pi() * fft_d_k * fft_d_j / fft_d_n
                set fft_d_twiddle to {real: math.cos(fft_d_angle), imag: math.sin(fft_d_angle)}
                set fft_d_sum to _fft_add(fft_d_sum, _fft_mul(values[fft_d_j], fft_d_twiddle))
                set fft_d_j to fft_d_j + 1
            end
            set fft_d_result to push(fft_d_result, fft_d_sum)
            set fft_d_k to fft_d_k + 1
        end
        give back fft_d_result
    end
    to _fft_conjugated(values)
        if not is_list(values) then
            give back _fft_fail("conjugated input must be a list")
        end
        set fft_cg_out to []
        for each fft_cg_item in values
            set fft_cg_out to push(fft_cg_out, _fft_conjugate(fft_cg_item))
        end
        give back fft_cg_out
    end
    to fft(signal)
        set fft_values to _fft_complex_list(signal)
        set fft_n to length(fft_values)
        if fft_n is 0 then
            give back []
        end
        if _fft_is_power_of_two(fft_n) then
            give back _fft_radix2(fft_values)
        end
        give back _fft_direct(fft_values)
    end
    to ifft(spectrum)
        set fft_if_values to _fft_complex_list(spectrum)
        set fft_if_n to length(fft_if_values)
        if fft_if_n is 0 then
            give back []
        end
        set fft_if_transformed to fft(_fft_conjugated(fft_if_values))
        set fft_if_scale to 1 / fft_if_n
        set fft_if_out to []
        for each fft_if_item in fft_if_transformed
            set fft_if_out to push(fft_if_out, _fft_scale(_fft_conjugate(fft_if_item), fft_if_scale))
        end
        give back fft_if_out
    end
    to fft_shift(spectrum)
        if not is_list(spectrum) then
            give back _fft_fail("spectrum must be a list")
        end
        set fft_s_n to length(spectrum)
        if fft_s_n is 0 then
            give back []
        end
        set fft_s_shift to math.floor(fft_s_n / 2)
        set fft_s_out to []
        set fft_s_index to 0
        while fft_s_index < fft_s_n
            set fft_s_source to fft_s_index - fft_s_shift
            while fft_s_source < 0
                set fft_s_source to fft_s_source + fft_s_n
            end
            set fft_s_source to fft_s_source % fft_s_n
            set fft_s_out to push(fft_s_out, spectrum[fft_s_source])
            set fft_s_index to fft_s_index + 1
        end
        give back fft_s_out
    end
    to magnitude_spectrum(signal)
        set fft_ms_values to fft(signal)
        set fft_ms_out to []
        for each fft_ms_item in fft_ms_values
            set fft_ms_out to push(fft_ms_out, _fft_hypot(fft_ms_item.real, fft_ms_item.imag))
        end
        give back fft_ms_out
    end
    export all
end
