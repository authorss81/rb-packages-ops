module math_fft
    to _fft_pi()
        give back 3.141592653589793
    end
    to _fft_fail(message)
        // Explicit failure contract: never depend on assert() for validation.
        // to_number on a non-numeric text raises a catchable Runtime failure
        // whose message carries the package prefix and the caller's reason.
        set fft_fail_detail to message
        if not is_text(fft_fail_detail) then
            set fft_fail_detail to "transform failed with an invalid runtime failure"
        end
        set fft_fail_text to "math_fft: " + fft_fail_detail
        set fft_fail_ignored to to_number(fft_fail_text)
        // Structurally non-returning fallback even if a host weakens
        // to_number's failure behavior; no assert is involved.
        set fft_fail_divisor to 0
        give back 1 / fft_fail_divisor
    end
    to _fft_max_length()
        give back 4096
    end
    to _fft_max_direct_work()
        // Real-work budget for the O(n^2) direct DFT path: n=1000 costs
        // exactly 8_000_000 units and n=1009 (the first rejected prime above
        // the boundary) exceeds it. Power-of-two lengths use radix-2 instead.
        give back 8000000
    end
    to _fft_direct_work_cost(size)
        // Each (k, j) pair performs several complex allocations and an
        // expensive trigonometric twiddle evaluation; charge the real cost
        // rather than a single unit per pair.
        give back size * size * 8
    end
    to _fft_check_length(size, label)
        if not _fft_is_nonneg_integer(size) then
            _fft_fail(label + " length must be a non-negative integer")
        end
        if size > _fft_max_length() then
            _fft_fail(label + " length " + to_text(size) + " exceeds maximum supported length " + to_text(_fft_max_length()))
        end
        give back yes
    end
    to _fft_check_direct_work(size)
        if not _fft_is_nonneg_integer(size) then
            _fft_fail("direct transform length must be a non-negative integer")
        end
        if _fft_direct_work_cost(size) > _fft_max_direct_work() then
            _fft_fail("direct transform work budget exceeded for length " + to_text(size) + " with real work cost " + to_text(_fft_direct_work_cost(size)) + " (maximum work " + to_text(_fft_max_direct_work()) + ")")
        end
        give back yes
    end
    to _fft_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        // Redblue `is` is numeric value equality (pinned by tests): NaN and
        // infinities both yield a non-zero (or NaN) self-difference, while
        // every finite value, including signed zero, subtracts to 0.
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
        if not is_text(label) then
            give back _fft_fail("complex value label must be text")
        end
        if not _fft_is_complex(value) then
            give back _fft_fail(label + " must be a finite number, [real, imag] pair, or {real, imag} record")
        end
        if _fft_is_finite_number(value) then
            give back {real: value, imag: 0}
        end
        if _fft_is_complex_record(value) then
            give back {real: value.real, imag: value.imag}
        end
        give back {real: value[0], imag: value[1]}
    end
    to _fft_complex(value)
        give back _fft_complex_at(value, "value")
    end
    to _fft_complex_list(value)
        if not is_list(value) then
            give back _fft_fail("signal must be a list")
        end
        _fft_check_length(length(value), "signal")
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
    to _fft_normalize_scalar(value)
        // Redblue's "is" comparison is numeric value equality; fold -0.0 to
        // the canonical zero so output equality is deterministic.
        if is_number(value) then
            if value is 0 then
                give back 0
            end
        end
        give back value
    end
    to _fft_normalize_bin(value)
        give back {real: _fft_normalize_scalar(value.real), imag: _fft_normalize_scalar(value.imag)}
    end
    to _fft_conjugate(value)
        give back {real: _fft_normalize_scalar(value.real), imag: _fft_normalize_scalar(0 - value.imag)}
    end
    to _fft_ensure_finite_bins(values, label)
        if not is_list(values) then
            _fft_fail(label + " result must be a list")
        end
        set fft_fb_out to []
        set fft_fb_index to 0
        for each fft_fb_bin in values
            if not is_record(fft_fb_bin) then
                _fft_fail(label + " result bin is malformed")
            end
            if not _fft_is_finite_number(fft_fb_bin.real) then
                _fft_fail(label + " produced a non-finite real part at bin " + to_text(fft_fb_index) + "; input magnitude exceeds the supported finite range")
            end
            if not _fft_is_finite_number(fft_fb_bin.imag) then
                _fft_fail(label + " produced a non-finite imaginary part at bin " + to_text(fft_fb_index) + "; input magnitude exceeds the supported finite range")
            end
            set fft_fb_out to push(fft_fb_out, _fft_normalize_bin(fft_fb_bin))
            set fft_fb_index to fft_fb_index + 1
        end
        give back fft_fb_out
    end
    to _fft_deep_clone(value)
        // Iterative deep copy of arbitrary values for fft_shift output.
        // Redblue module variables are shared, so an explicit work stack is
        // used instead of recursion. Numbers normalize signed zero.
        set fft_dc_work to collections.deque([["visit", value]])
        set fft_dc_results to collections.deque([])
        while length(fft_dc_work) > 0
            set fft_dc_popped to collections.pop_right(fft_dc_work)
            set fft_dc_work to fft_dc_popped.deque
            set fft_dc_task to fft_dc_popped.value
            set fft_dc_kind to fft_dc_task[0]
            if fft_dc_kind is "visit" then
                set fft_dc_item to fft_dc_task[1]
                if is_list(fft_dc_item) then
                    set fft_dc_work to collections.push_right(fft_dc_work, ["build_list", length(fft_dc_item)])
                    set fft_dc_index to length(fft_dc_item) - 1
                    while fft_dc_index >= 0
                        set fft_dc_work to collections.push_right(fft_dc_work, ["visit", fft_dc_item[fft_dc_index]])
                        set fft_dc_index to fft_dc_index - 1
                    end
                else if is_record(fft_dc_item) then
                    set fft_dc_names to keys(fft_dc_item)
                    set fft_dc_work to collections.push_right(fft_dc_work, ["build_record", fft_dc_names])
                    set fft_dc_index to length(fft_dc_names) - 1
                    while fft_dc_index >= 0
                        set fft_dc_work to collections.push_right(fft_dc_work, ["visit", collections.field(fft_dc_item, fft_dc_names[fft_dc_index])])
                        set fft_dc_index to fft_dc_index - 1
                    end
                else
                    set fft_dc_results to collections.push_right(fft_dc_results, _fft_normalize_scalar(fft_dc_item))
                end
            else if fft_dc_kind is "build_list" then
                set fft_dc_count to fft_dc_task[1]
                set fft_dc_values to []
                set fft_dc_index to 0
                while fft_dc_index < fft_dc_count
                    set fft_dc_result_popped to collections.pop_right(fft_dc_results)
                    set fft_dc_results to fft_dc_result_popped.deque
                    set fft_dc_values to push(fft_dc_values, fft_dc_result_popped.value)
                    set fft_dc_index to fft_dc_index + 1
                end
                set fft_dc_results to collections.push_right(fft_dc_results, reverse(fft_dc_values))
            else if fft_dc_kind is "build_record" then
                set fft_dc_names to fft_dc_task[1]
                set fft_dc_values to []
                set fft_dc_index to 0
                while fft_dc_index < length(fft_dc_names)
                    set fft_dc_result_popped to collections.pop_right(fft_dc_results)
                    set fft_dc_results to fft_dc_result_popped.deque
                    set fft_dc_values to push(fft_dc_values, fft_dc_result_popped.value)
                    set fft_dc_index to fft_dc_index + 1
                end
                set fft_dc_results to collections.push_right(fft_dc_results, collections.namedtuple(fft_dc_names, reverse(fft_dc_values)))
            end
        end
        set fft_dc_final to collections.pop_right(fft_dc_results)
        give back fft_dc_final.value
    end
    to _fft_hypot(real, imag)
        if not _fft_is_finite_number(real) then
            give back _fft_fail("hypot real part must be a finite number")
        end
        if not _fft_is_finite_number(imag) then
            give back _fft_fail("hypot imaginary part must be a finite number")
        end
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
        set fft_h_q to math.sqrt(fft_h_r * fft_h_r + fft_h_i * fft_h_i)
        set fft_h_limit to 1.7976931348623157e308
        if fft_h_q > 0 and fft_h_scale > fft_h_limit / fft_h_q then
            _fft_fail("hypot result is non-finite; input magnitude exceeds the supported finite range")
        end
        set fft_h_result to fft_h_scale * fft_h_q
        if not _fft_is_finite_number(fft_h_result) then
            _fft_fail("hypot result is non-finite; input magnitude exceeds the supported finite range")
        end
        give back _fft_normalize_scalar(fft_h_result)
    end
    to _fft_is_nonneg_integer(value)
        if not _fft_is_finite_number(value) then
            give back no
        end
        if value < 0 then
            give back no
        end
        // Compare the fractional remainder numerically instead of relying on
        // `is` between an integer and a float such as 4 vs 4.0.
        if value - math.floor(value) > 0 then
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
        if fft_p2_remaining < 2 then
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
        if value > _fft_max_length() then
            give back _fft_fail("log2 value exceeds maximum supported length")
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
        if bits > 12 then
            give back _fft_fail("bit reverse width exceeds maximum supported bit width 12")
        end
        if index >= 4096 then
            give back _fft_fail("bit reverse index exceeds maximum supported length 4096")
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
    to _fft_radix2_checked(values)
        // Internal path: values is already a normalized complex list whose
        // length has been validated as a supported power of two.
        set fft_r2_n to length(values)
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
    to _fft_radix2(values)
        if not is_list(values) then
            _fft_fail("radix2 input must be a list")
        end
        set fft_r2_n to length(values)
        _fft_check_length(fft_r2_n, "radix2 input")
        if not _fft_is_power_of_two(fft_r2_n) then
            _fft_fail("radix2 length must be a power of two")
        end
        set fft_r2_values to _fft_complex_list(values)
        set fft_r2_result to []
        try
            set fft_r2_result to _fft_radix2_checked(fft_r2_values)
        catch error of Runtime failure
            _fft_fail("radix2 transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
        end
        give back _fft_ensure_finite_bins(fft_r2_result, "radix2 transform")
    end
    to _fft_direct_checked(values)
        // Internal path: values is already a normalized complex list whose
        // length and direct work budget have been validated.
        set fft_d_n to length(values)
        set fft_d_result to []
        set fft_d_k to 0
        while fft_d_k < fft_d_n
            set fft_d_sum to {real: 0, imag: 0}
            set fft_d_phase_index to 0
            set fft_d_j to 0
            while fft_d_j < fft_d_n
                set fft_d_angle to (0 - 2) * _fft_pi() * fft_d_phase_index / fft_d_n
                set fft_d_twiddle to {real: math.cos(fft_d_angle), imag: math.sin(fft_d_angle)}
                set fft_d_sum to _fft_add(fft_d_sum, _fft_mul(values[fft_d_j], fft_d_twiddle))
                set fft_d_phase_index to fft_d_phase_index + fft_d_k
                if fft_d_phase_index >= fft_d_n then
                    set fft_d_phase_index to fft_d_phase_index - fft_d_n
                end
                set fft_d_j to fft_d_j + 1
            end
            set fft_d_result to push(fft_d_result, fft_d_sum)
            set fft_d_k to fft_d_k + 1
        end
        give back fft_d_result
    end
    to _fft_direct(values)
        if not is_list(values) then
            _fft_fail("direct input must be a list")
        end
        set fft_d_n to length(values)
        if fft_d_n < 1 then
            _fft_fail("direct input must not be empty")
        end
        _fft_check_length(fft_d_n, "direct input")
        _fft_check_direct_work(fft_d_n)
        set fft_d_values to _fft_complex_list(values)
        set fft_d_result to []
        try
            set fft_d_result to _fft_direct_checked(fft_d_values)
        catch error of Runtime failure
            _fft_fail("direct transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
        end
        give back _fft_ensure_finite_bins(fft_d_result, "direct transform")
    end
    to _fft_conjugated_checked(values)
        set fft_cg_out to []
        for each fft_cg_item in values
            set fft_cg_out to push(fft_cg_out, _fft_conjugate(fft_cg_item))
        end
        give back fft_cg_out
    end
    to _fft_conjugated(values)
        if not is_list(values) then
            _fft_fail("conjugated input must be a list")
        end
        _fft_check_length(length(values), "conjugated input")
        set fft_cg_values to _fft_complex_list(values)
        give back _fft_conjugated_checked(fft_cg_values)
    end
    to fft(signal)
        // Validate once; internal checked paths never revalidate or recopy.
        set fft_values to _fft_complex_list(signal)
        set fft_n to length(fft_values)
        if fft_n is 0 then
            give back []
        end
        set fft_is_radix to _fft_is_power_of_two(fft_n)
        if not fft_is_radix then
            // Budget validation stays outside the arithmetic try block so
            // its release/validation error is never relabeled as overflow.
            _fft_check_direct_work(fft_n)
        end
        set fft_result to []
        try
            if fft_is_radix then
                set fft_result to _fft_radix2_checked(fft_values)
            else
                set fft_result to _fft_direct_checked(fft_values)
            end
        catch error of Runtime failure
            _fft_fail("transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
        end
        give back _fft_ensure_finite_bins(fft_result, "fft")
    end
    to ifft(spectrum)
        // Validate once; normalize, reuse checked radix/direct paths, and
        // normalize signed zero on every output bin.
        set fft_if_values to _fft_complex_list(spectrum)
        set fft_if_n to length(fft_if_values)
        if fft_if_n is 0 then
            give back []
        end
        set fft_if_is_radix to _fft_is_power_of_two(fft_if_n)
        if not fft_if_is_radix then
            _fft_check_direct_work(fft_if_n)
        end
        set fft_if_out to []
        try
            set fft_if_transformed to []
            set fft_if_conjugated to _fft_conjugated_checked(fft_if_values)
            if fft_if_is_radix then
                set fft_if_transformed to _fft_radix2_checked(fft_if_conjugated)
            else
                set fft_if_transformed to _fft_direct_checked(fft_if_conjugated)
            end
            set fft_if_scale to 1 / fft_if_n
            for each fft_if_item in fft_if_transformed
                set fft_if_out to push(fft_if_out, _fft_scale(_fft_conjugate(fft_if_item), fft_if_scale))
            end
        catch error of Runtime failure
            _fft_fail("inverse transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
        end
        give back _fft_ensure_finite_bins(fft_if_out, "inverse transform")
    end
    to fft_shift(spectrum)
        if not is_list(spectrum) then
            _fft_fail("spectrum must be a list")
        end
        set fft_s_n to length(spectrum)
        _fft_check_length(fft_s_n, "spectrum")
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
            set fft_s_out to push(fft_s_out, _fft_deep_clone(spectrum[fft_s_source]))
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
    export fft, ifft, fft_shift, magnitude_spectrum
end
