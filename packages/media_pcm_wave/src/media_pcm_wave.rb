module media_pcm_wave
    // Underscore-prefixed declarations are internal implementation details,
    // not part of the public API contract. Only the symbols in the export
    // statement at the bottom of this module are supported for callers.
    // Redblue's export statement is declarative rather than an access-control
    // boundary, so underscore helpers remain import-reachable; every helper
    // is therefore self-validating and fails closed on malformed direct calls.
    constant MPW_TWO_PI to 6.283185307179586
    constant MPW_MAX_FINITE to 1.7976931348623157e308
    constant MPW_MIN_SAMPLE_RATE to 0.000000001
    constant MPW_MAX_SAMPLE_RATE to 10000000
    constant MPW_MAX_SAMPLES to 1000000
    constant MPW_MAX_FREQUENCY to 1000000000
    constant MPW_MAX_PHASE_MAGNITUDE to 1000000000000
    constant MPW_MAX_AMPLITUDE to 1000000
    constant MPW_MAX_SAMPLE_MAGNITUDE to 1e150
    constant MPW_MAX_PHASE_INCREMENT to 0.9999999999999999
    constant MPW_MAX_TRACKS to 256
    constant MPW_MAX_MIX_SAMPLES to 1000000
    constant MPW_MAX_MIX_WORK to 2000000
    constant MPW_NEXT_BELOW_ONE to 0.9999999999999999
    constant MPW_DIRECT_PHASE_LIMIT to 10000
    constant MPW_TWO_PI_0 to 6.283203125
    constant MPW_TWO_PI_1 to -0.000017817820413523076
    constant MPW_TWO_PI_2 to 1.3128014171494002e-21
    constant MPW_TWO_PI_3 to 2.727596917176732e-38
    constant MPW_TWO_PI_4 to -1.1572117790234288e-54

    to _mpw_abort(message)
        // Assertion-independent deterministic VM trap. Missing record-field
        // lookup is a catchable Runtime failure whose diagnostic embeds the
        // complete package-prefixed message as the missing field name. A
        // runtime-variable division by zero is the final unconditional trap
        // if a host ever returns from the lookup; no normal return is
        // reachable, so validators cannot continue past a failed check even
        // when assertions are stripped.
        set mpw_ab_field to collections.field({}, message)
        set mpw_ab_divisor to 0
        give back 1 / mpw_ab_divisor
    end

    to _mpw_fail(reason)
        set mpw_f_reason to "invalid argument"
        if is_text(reason) then
            set mpw_f_reason to reason
        end
        set mpw_f_message to "media_pcm_wave: " + mpw_f_reason
        // Route every validation failure through the assertion-free VM trap
        // so no host assertion configuration can let a validator continue.
        give back _mpw_abort(mpw_f_message)
    end

    to _mpw_fail_closed()
        // Pure assertion-free fail-closed primitive shared by direct probes.
        give back _mpw_abort("media_pcm_wave: fail-closed")
    end

    to _mpw_is_finite_probe(self_equal, difference_zero)
        // Classification seam mirroring the NaN (self-inequality) and Infinity
        // (non-zero self-difference) branches for tests on hosts that cannot
        // construct non-finite floats at the language boundary. Kept separate
        // from the hot predicate so per-sample validation pays no call cost.
        if self_equal is not yes then
            give back no
        end
        if difference_zero is not yes then
            give back no
        end
        give back yes
    end

    to _mpw_is_finite(value)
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

    to _mpw_exact_remainder(value, divisor)
        // Exact IEEE-754 remainder for finite value >= 0 and divisor > 0.
        // This does not depend on the host `mod` operator, whose quotient
        // rounding is unspecified when value / divisor exceeds 2^53.
        // Binary long division emits quotient bits from largest to smallest:
        // the scaling loop doubles the divisor only while the doubled value
        // is <= the remainder, so on exit `scaled <= remainder < 2*scaled`
        // (the half-max finite guard makes the doubling comparison itself
        // overflow-free). Each subtraction therefore satisfies Sterbenz's
        // lemma (`scaled <= remainder <= 2*scaled`) and is exact, while the
        // descending scaled powers of two are exact reversals of the exact
        // doublings down through `scaled == divisor`. No division by two or
        // rounding quotient is ever used to decide a bit, so ratios far
        // above 2^53 keep the exact remainder. Malformed direct calls fail
        // closed instead of looping forever.
        if not _mpw_is_finite(value) then
            _mpw_fail("exact remainder value must be a finite number")
        end
        if value < 0 then
            _mpw_fail("exact remainder value must be non-negative")
        end
        if not _mpw_is_finite(divisor) then
            _mpw_fail("exact remainder divisor must be a finite number")
        end
        if divisor <= 0 then
            _mpw_fail("exact remainder divisor must be positive")
        end
        set mpw_er_remainder to value
        if mpw_er_remainder < divisor then
            give back mpw_er_remainder
        end
        set mpw_er_scaled to divisor
        // A finite double spans at most ~2100 binary exponents (subnormal
        // minimum 5e-324 through max finite 1.8e308). Bound both loops well
        // above that so hostile inputs can never hang or spin forever.
        set mpw_er_guard to 0
        while mpw_er_scaled <= MPW_MAX_FINITE / 2
            set mpw_er_next to mpw_er_scaled + mpw_er_scaled
            if mpw_er_next > mpw_er_remainder then
                break
            end
            if mpw_er_guard >= 4096 then
                _mpw_fail("exact remainder scaling exceeded iteration bound")
            end
            set mpw_er_guard to mpw_er_guard + 1
            set mpw_er_scaled to mpw_er_next
        end
        if not _mpw_is_finite(mpw_er_scaled) or mpw_er_scaled > mpw_er_remainder then
            _mpw_fail("exact remainder scaling invariant violated")
        end
        set mpw_er_guard to 0
        while mpw_er_remainder >= divisor
            if mpw_er_guard >= 4096 then
                _mpw_fail("exact remainder reduction exceeded iteration bound")
            end
            set mpw_er_guard to mpw_er_guard + 1
            if mpw_er_remainder >= mpw_er_scaled then
                set mpw_er_remainder to mpw_er_remainder - mpw_er_scaled
            end
            set mpw_er_scaled to mpw_er_scaled / 2
        end
        give back mpw_er_remainder
    end

    to _mpw_label(label)
        if not is_text(label) then
            _mpw_fail("label must be text")
        end
        give back label
    end

    to _mpw_normalize_zero(value)
        if not _mpw_is_finite(value) then
            _mpw_fail("value must be a finite number")
        end
        if value is 0 then
            give back 0
        end
        give back value
    end

    to _mpw_number(value, label)
        set mpw_n_label to _mpw_label(label)
        if not _mpw_is_finite(value) then
            _mpw_fail(mpw_n_label + " must be a finite number")
        end
        give back _mpw_normalize_zero(value)
    end

    to _mpw_non_negative(value, label)
        set mpw_nn_number to _mpw_number(value, label)
        if mpw_nn_number < 0 then
            _mpw_fail(label + " must be non-negative")
        end
        give back mpw_nn_number
    end

    to _mpw_positive(value, label)
        set mpw_p_number to _mpw_number(value, label)
        if mpw_p_number <= 0 then
            _mpw_fail(label + " must be positive")
        end
        give back mpw_p_number
    end

    to _mpw_frequency(value)
        set mpw_fr_frequency to _mpw_non_negative(value, "frequency")
        if mpw_fr_frequency > MPW_MAX_FREQUENCY then
            _mpw_fail("frequency must be at most " + to_text(MPW_MAX_FREQUENCY))
        end
        give back mpw_fr_frequency
    end

    to _mpw_sample_rate(value)
        set mpw_sr_rate to _mpw_positive(value, "sample_rate")
        if mpw_sr_rate < MPW_MIN_SAMPLE_RATE then
            _mpw_fail("sample_rate must be at least " + to_text(MPW_MIN_SAMPLE_RATE))
        end
        if mpw_sr_rate > MPW_MAX_SAMPLE_RATE then
            _mpw_fail("sample_rate must be at most " + to_text(MPW_MAX_SAMPLE_RATE))
        end
        give back mpw_sr_rate
    end

    to _mpw_duration(value)
        give back _mpw_non_negative(value, "duration")
    end

    to _mpw_amplitude(value, label)
        set mpw_a_label to _mpw_label(label)
        set mpw_a_amount to 1
        if value is not nothing then
            set mpw_a_amount to _mpw_non_negative(value, mpw_a_label)
            if mpw_a_amount > MPW_MAX_AMPLITUDE then
                _mpw_fail(mpw_a_label + " must be at most " + to_text(MPW_MAX_AMPLITUDE))
            end
        end
        give back mpw_a_amount
    end

    to _mpw_phase(value, label)
        set mpw_ph_label to _mpw_label(label)
        set mpw_ph_amount to 0
        if value is not nothing then
            set mpw_ph_amount to _mpw_number(value, mpw_ph_label)
            if math.abs(mpw_ph_amount) > MPW_MAX_PHASE_MAGNITUDE then
                _mpw_fail(mpw_ph_label + " must have magnitude at most " + to_text(MPW_MAX_PHASE_MAGNITUDE))
            end
        end
        give back mpw_ph_amount
    end

    to _mpw_sample_count(sample_rate, duration)
        set mpw_sc_rate to _mpw_sample_rate(sample_rate)
        set mpw_sc_duration to _mpw_duration(duration)
        if mpw_sc_duration is 0 then
            give back 0
        end
        if mpw_sc_duration > (MPW_MAX_SAMPLES + 1) / mpw_sc_rate then
            _mpw_fail("sample count must be at most " + to_text(MPW_MAX_SAMPLES) + " samples")
        end
        set mpw_sc_count to math.round(mpw_sc_rate * mpw_sc_duration)
        if mpw_sc_count > MPW_MAX_SAMPLES then
            _mpw_fail("sample count must be at most " + to_text(MPW_MAX_SAMPLES) + " samples")
        end
        if mpw_sc_count < 0 then
            give back 0
        end
        give back mpw_sc_count
    end

    to _mpw_check_cycle_precision(frequency, sample_rate, count, phase)
        set mpw_cp_frequency to _mpw_frequency(frequency)
        set mpw_cp_rate to _mpw_sample_rate(sample_rate)
        set mpw_cp_count to _mpw_non_negative(count, "count")
        if mpw_cp_count > MPW_MAX_SAMPLES then
            _mpw_fail("count must be at most " + to_text(MPW_MAX_SAMPLES))
        end
        if mpw_cp_count is not math.floor(mpw_cp_count) then
            _mpw_fail("count must be a whole number of samples")
        end
        // Always validate the phase argument, including for direct helper
        // callers, so unvalidated NaN/out-of-range values can never enter.
        _mpw_phase(phase, "phase")
        // Discrete-time aliasing is intentional and documented: frequency is
        // folded modulo sample_rate, so exact multiples of sample_rate yield
        // a zero increment (constant/DC output) rather than an error.
        // The remainder is computed by exact binary long division so the
        // fractional cycle survives even when frequency / sample_rate is far
        // above 2^53 and the host `mod` operator would be undefined.
        set mpw_cp_remainder to _mpw_exact_remainder(mpw_cp_frequency, mpw_cp_rate)
        set mpw_cp_increment to mpw_cp_remainder / mpw_cp_rate
        if not _mpw_is_finite(mpw_cp_increment) then
            _mpw_fail("phase increment must be finite")
        end
        if mpw_cp_increment < 0 or mpw_cp_increment > MPW_MAX_PHASE_INCREMENT then
            _mpw_fail("phase increment must be between 0 and " + to_text(MPW_MAX_PHASE_INCREMENT))
        end
        give back mpw_cp_increment
    end

    to _mpw_validate_samples(value, label)
        set mpw_vs_label to _mpw_label(label)
        if not is_list(value) then
            _mpw_fail(mpw_vs_label + " must be a list")
        end
        if length(value) > MPW_MAX_SAMPLES then
            _mpw_fail(mpw_vs_label + " must contain at most " + to_text(MPW_MAX_SAMPLES) + " samples")
        end
        for each mpw_vs_item in value
            if not _mpw_is_finite(mpw_vs_item) then
                _mpw_fail(mpw_vs_label + " must contain only finite numbers")
            end
            if math.abs(mpw_vs_item) > MPW_MAX_SAMPLE_MAGNITUDE then
                _mpw_fail(mpw_vs_label + " must contain samples with magnitude at most " + to_text(MPW_MAX_SAMPLE_MAGNITUDE))
            end
        end
        give back value
    end

    to _mpw_samples(value, label)
        set mpw_s_validated to _mpw_validate_samples(value, label)
        // Return a defensive shallow copy so callers cannot alias the
        // validated input list through internal helpers. Building the copy
        // with chain keeps near-cap validation linear in the VM instead of
        // paying per-element append overhead.
        give back chain([], mpw_s_validated)
    end

    to _mpw_track_list(tracks)
        if not is_list(tracks) then
            _mpw_fail("tracks must be a list of sample lists")
        end
        if length(tracks) > MPW_MAX_TRACKS then
            _mpw_fail("tracks must contain at most " + to_text(MPW_MAX_TRACKS) + " tracks")
        end
        set mpw_tl_total to 0
        set mpw_tl_max to 0
        set mpw_tl_active to 0
        for each mpw_tl_hint in tracks
            if is_list(mpw_tl_hint) then
                set mpw_tl_length to length(mpw_tl_hint)
                set mpw_tl_total to mpw_tl_total + mpw_tl_length
                if mpw_tl_length > 0 then
                    set mpw_tl_active to mpw_tl_active + 1
                    if mpw_tl_length > mpw_tl_max then
                        set mpw_tl_max to mpw_tl_length
                    end
                end
                if mpw_tl_total > MPW_MAX_MIX_SAMPLES then
                    _mpw_fail("mixed tracks must contain at most " + to_text(MPW_MAX_MIX_SAMPLES) + " samples")
                end
            end
        end
        // Empty tracks are dropped by mix_tracks before the mixing loop, so
        // they must not be charged against the work budget either.
        if mpw_tl_max * mpw_tl_active > MPW_MAX_MIX_WORK then
            _mpw_fail("mix work must be at most " + to_text(MPW_MAX_MIX_WORK) + " sample operations")
        end
        set mpw_tl_copy to []
        for each mpw_tl_track in tracks
            append("mpw_tl_copy", _mpw_samples(mpw_tl_track, "each track"))
        end
        // Return a defensive copy of the outer list and each validated track
        // so exported mix_tracks never holds an alias to caller-owned lists.
        give back mpw_tl_copy
    end

    to _mpw_wrap01(value)
        set mpw_w_value to _mpw_number(value, "value")
        if math.abs(mpw_w_value) > MPW_MAX_PHASE_MAGNITUDE then
            _mpw_fail("value must have magnitude at most " + to_text(MPW_MAX_PHASE_MAGNITUDE))
        end
        set mpw_w_lower to math.floor(mpw_w_value)
        set mpw_w_wrapped to mpw_w_value - mpw_w_lower
        if mpw_w_wrapped < 0 then
            set mpw_w_wrapped to mpw_w_wrapped + 1
        end
        if mpw_w_value < 0 then
            if mpw_w_wrapped >= 1 then
                give back MPW_NEXT_BELOW_ONE
            end
            if mpw_w_wrapped is 0 and mpw_w_value is not mpw_w_lower then
                give back MPW_NEXT_BELOW_ONE
            end
        end
        if mpw_w_wrapped >= 1 then
            set mpw_w_wrapped to 0
        end
        give back _mpw_normalize_zero(mpw_w_wrapped)
    end

    to _mpw_turns(value)
        set mpw_t_number to _mpw_number(value, "turns")
        if math.abs(mpw_t_number) > MPW_MAX_PHASE_MAGNITUDE then
            _mpw_fail("turns must have magnitude at most " + to_text(MPW_MAX_PHASE_MAGNITUDE))
        end
        give back mpw_t_number
    end

    to _mpw_compensated_remainder(phase, turns)
        set mpw_cr_phase to _mpw_phase(phase, "phase")
        set mpw_cr_turns to _mpw_turns(turns)
        set mpw_cr_remainder to mpw_cr_phase - mpw_cr_turns * MPW_TWO_PI_0
        set mpw_cr_remainder to mpw_cr_remainder - mpw_cr_turns * MPW_TWO_PI_1
        set mpw_cr_remainder to mpw_cr_remainder - mpw_cr_turns * MPW_TWO_PI_2
        set mpw_cr_remainder to mpw_cr_remainder - mpw_cr_turns * MPW_TWO_PI_3
        set mpw_cr_remainder to mpw_cr_remainder - mpw_cr_turns * MPW_TWO_PI_4
        if not _mpw_is_finite(mpw_cr_remainder) then
            _mpw_fail("compensated remainder must be finite")
        end
        give back mpw_cr_remainder
    end

    to _mpw_reduce_phase(phase)
        set mpw_rp_phase to _mpw_phase(phase, "phase")
        set mpw_rp_turns to math.round(mpw_rp_phase / MPW_TWO_PI)
        // Exact double multiples of the canonical 2*pi constant reduce to
        // exactly zero at every magnitude. Other phases near a cycle boundary
        // are refined through the compensated residual so quotient rounding
        // can never shift the cycle by an ULP and flip a strict duty or sign
        // comparison.
        if mpw_rp_phase is mpw_rp_turns * MPW_TWO_PI then
            give back 0
        end
        if math.abs(mpw_rp_phase) <= MPW_DIRECT_PHASE_LIMIT then
            set mpw_rp_cycle to _mpw_wrap01(mpw_rp_phase / MPW_TWO_PI)
            if mpw_rp_cycle is 0 or mpw_rp_cycle < 1e-12 or mpw_rp_cycle > 1 - 1e-12 then
                set mpw_rp_residual to _mpw_compensated_remainder(mpw_rp_phase, mpw_rp_turns)
                if mpw_rp_residual is not 0 then
                    set mpw_rp_cycle to _mpw_wrap01(mpw_rp_residual / MPW_TWO_PI)
                    if mpw_rp_cycle is 0 and mpw_rp_residual < 0 then
                        give back MPW_NEXT_BELOW_ONE
                    end
                end
            end
            give back mpw_rp_cycle
        end
        set mpw_rp_remainder to _mpw_compensated_remainder(mpw_rp_phase, mpw_rp_turns)
        set mpw_rp_quotient to mpw_rp_remainder / MPW_TWO_PI
        set mpw_rp_cycle to _mpw_wrap01(mpw_rp_quotient)
        if mpw_rp_cycle is 0 and mpw_rp_remainder < 0 then
            give back MPW_NEXT_BELOW_ONE
        end
        give back mpw_rp_cycle
    end

    to sine_wave(frequency, sample_rate, duration, amplitude, phase)
        set mpw_sn_frequency to _mpw_frequency(frequency)
        set mpw_sn_rate to _mpw_sample_rate(sample_rate)
        set mpw_sn_duration to _mpw_duration(duration)
        set mpw_sn_amplitude to _mpw_amplitude(amplitude, "amplitude")
        set mpw_sn_phase to _mpw_phase(phase, "phase")
        set mpw_sn_count to _mpw_sample_count(mpw_sn_rate, mpw_sn_duration)
        set mpw_sn_increment to _mpw_check_cycle_precision(mpw_sn_frequency, mpw_sn_rate, mpw_sn_count, mpw_sn_phase)
        set mpw_sn_cycle to _mpw_reduce_phase(mpw_sn_phase)
        set mpw_sn_step to _mpw_wrap01(mpw_sn_increment)
        set mpw_sn_out to []
        set mpw_sn_comp to 0
        set mpw_sn_index to 0
        while mpw_sn_index < mpw_sn_count
            append("mpw_sn_out", _mpw_normalize_zero(mpw_sn_amplitude * math.sin(MPW_TWO_PI * mpw_sn_cycle)))
            set mpw_sn_y to mpw_sn_step - mpw_sn_comp
            set mpw_sn_sum to mpw_sn_cycle + mpw_sn_y
            set mpw_sn_comp to (mpw_sn_sum - mpw_sn_cycle) - mpw_sn_y
            if mpw_sn_sum >= 1 then
                set mpw_sn_sum to mpw_sn_sum - 1
            end
            if mpw_sn_sum < 0 then
                set mpw_sn_sum to _mpw_wrap01(mpw_sn_sum)
            end
            set mpw_sn_cycle to _mpw_normalize_zero(mpw_sn_sum)
            set mpw_sn_index to mpw_sn_index + 1
        end
        give back mpw_sn_out
    end

    to square_wave(frequency, sample_rate, duration, amplitude, duty_cycle, phase)
        set mpw_sq_frequency to _mpw_frequency(frequency)
        set mpw_sq_rate to _mpw_sample_rate(sample_rate)
        set mpw_sq_duration to _mpw_duration(duration)
        set mpw_sq_amplitude to _mpw_amplitude(amplitude, "amplitude")
        set mpw_sq_duty to 0.5
        if duty_cycle is not nothing then
            set mpw_sq_duty to _mpw_number(duty_cycle, "duty_cycle")
        end
        if mpw_sq_duty < 0 or mpw_sq_duty > 1 then
            _mpw_fail("duty_cycle must be between 0 and 1")
        end
        set mpw_sq_phase to _mpw_phase(phase, "phase")
        set mpw_sq_count to _mpw_sample_count(mpw_sq_rate, mpw_sq_duration)
        set mpw_sq_increment to _mpw_check_cycle_precision(mpw_sq_frequency, mpw_sq_rate, mpw_sq_count, mpw_sq_phase)
        set mpw_sq_cycle to _mpw_reduce_phase(mpw_sq_phase)
        set mpw_sq_step to _mpw_wrap01(mpw_sq_increment)
        set mpw_sq_out to []
        set mpw_sq_comp to 0
        set mpw_sq_index to 0
        while mpw_sq_index < mpw_sq_count
            if mpw_sq_cycle < mpw_sq_duty then
                append("mpw_sq_out", _mpw_normalize_zero(mpw_sq_amplitude))
            else
                append("mpw_sq_out", _mpw_normalize_zero(0 - mpw_sq_amplitude))
            end
            set mpw_sq_y to mpw_sq_step - mpw_sq_comp
            set mpw_sq_sum to mpw_sq_cycle + mpw_sq_y
            set mpw_sq_comp to (mpw_sq_sum - mpw_sq_cycle) - mpw_sq_y
            if mpw_sq_sum >= 1 then
                set mpw_sq_sum to mpw_sq_sum - 1
            end
            if mpw_sq_sum < 0 then
                set mpw_sq_sum to _mpw_wrap01(mpw_sq_sum)
            end
            set mpw_sq_cycle to _mpw_normalize_zero(mpw_sq_sum)
            set mpw_sq_index to mpw_sq_index + 1
        end
        give back mpw_sq_out
    end

    to triangle_wave(frequency, sample_rate, duration, amplitude, phase)
        set mpw_tw_frequency to _mpw_frequency(frequency)
        set mpw_tw_rate to _mpw_sample_rate(sample_rate)
        set mpw_tw_duration to _mpw_duration(duration)
        set mpw_tw_amplitude to _mpw_amplitude(amplitude, "amplitude")
        set mpw_tw_phase to _mpw_phase(phase, "phase")
        set mpw_tw_count to _mpw_sample_count(mpw_tw_rate, mpw_tw_duration)
        set mpw_tw_increment to _mpw_check_cycle_precision(mpw_tw_frequency, mpw_tw_rate, mpw_tw_count, mpw_tw_phase)
        set mpw_tw_cycle to _mpw_reduce_phase(mpw_tw_phase)
        set mpw_tw_step to _mpw_wrap01(mpw_tw_increment)
        set mpw_tw_out to []
        set mpw_tw_comp to 0
        set mpw_tw_index to 0
        while mpw_tw_index < mpw_tw_count
            set mpw_tw_value to 0
            if mpw_tw_cycle < 0.25 then
                set mpw_tw_value to 4 * mpw_tw_cycle
            else if mpw_tw_cycle < 0.75 then
                set mpw_tw_value to 2 - 4 * mpw_tw_cycle
            else
                set mpw_tw_value to 4 * mpw_tw_cycle - 4
            end
            append("mpw_tw_out", _mpw_normalize_zero(mpw_tw_amplitude * mpw_tw_value))
            set mpw_tw_y to mpw_tw_step - mpw_tw_comp
            set mpw_tw_sum to mpw_tw_cycle + mpw_tw_y
            set mpw_tw_comp to (mpw_tw_sum - mpw_tw_cycle) - mpw_tw_y
            if mpw_tw_sum >= 1 then
                set mpw_tw_sum to mpw_tw_sum - 1
            end
            if mpw_tw_sum < 0 then
                set mpw_tw_sum to _mpw_wrap01(mpw_tw_sum)
            end
            set mpw_tw_cycle to _mpw_normalize_zero(mpw_tw_sum)
            set mpw_tw_index to mpw_tw_index + 1
        end
        give back mpw_tw_out
    end

    to _mpw_sample_number(value, label)
        set mpw_svn_label to _mpw_label(label)
        set mpw_svn_value to _mpw_number(value, mpw_svn_label)
        if math.abs(mpw_svn_value) > MPW_MAX_SAMPLE_MAGNITUDE then
            _mpw_fail(mpw_svn_label + " must have magnitude at most " + to_text(MPW_MAX_SAMPLE_MAGNITUDE))
        end
        give back mpw_svn_value
    end

    to clamp_sample(value, minimum, maximum)
        set mpw_cs_value to _mpw_number(value, "value")
        set mpw_cs_minimum to 0 - 1
        set mpw_cs_maximum to 1
        if minimum is not nothing then
            set mpw_cs_minimum to _mpw_sample_number(minimum, "minimum")
        end
        if maximum is not nothing then
            set mpw_cs_maximum to _mpw_sample_number(maximum, "maximum")
        end
        if mpw_cs_minimum > mpw_cs_maximum then
            _mpw_fail("minimum must not exceed maximum")
        end
        if mpw_cs_value < mpw_cs_minimum then
            give back _mpw_normalize_zero(mpw_cs_minimum)
        end
        if mpw_cs_value > mpw_cs_maximum then
            give back _mpw_normalize_zero(mpw_cs_maximum)
        end
        give back _mpw_normalize_zero(mpw_cs_value)
    end

    to mix_tracks(tracks, limit)
        // Validate scalar arguments before touching (and copying) tracks so a
        // bad limit fails fast without scanning up to the sample cap.
        set mpw_mx_limit to 1
        if limit is not nothing then
            set mpw_mx_limit to _mpw_positive(limit, "limit")
            if mpw_mx_limit > MPW_MAX_SAMPLE_MAGNITUDE then
                _mpw_fail("limit must be at most " + to_text(MPW_MAX_SAMPLE_MAGNITUDE))
            end
        end
        set mpw_mx_validated to _mpw_track_list(tracks)
        // Empty validated tracks contribute nothing; removing them keeps the
        // common single-track case on a direct linear path.
        set mpw_mx_tracks to []
        for each mpw_mx_candidate in mpw_mx_validated
            if length(mpw_mx_candidate) > 0 then
                append("mpw_mx_tracks", mpw_mx_candidate)
            end
        end
        set mpw_mx_length to 0
        for each mpw_mx_track in mpw_mx_tracks
            if length(mpw_mx_track) > mpw_mx_length then
                set mpw_mx_length to length(mpw_mx_track)
            end
        end
        if length(mpw_mx_tracks) is 1 then
            set mpw_mx_only to mpw_mx_tracks[0]
            set mpw_mx_out to []
            for each mpw_mx_sample in mpw_mx_only
                set mpw_mx_total to mpw_mx_sample
                if mpw_mx_total < 0 - mpw_mx_limit then
                    set mpw_mx_total to 0 - mpw_mx_limit
                end
                if mpw_mx_total > mpw_mx_limit then
                    set mpw_mx_total to mpw_mx_limit
                end
                if mpw_mx_total is 0 then
                    append("mpw_mx_out", 0)
                else
                    append("mpw_mx_out", _mpw_normalize_zero(mpw_mx_total))
                end
            end
            give back mpw_mx_out
        end
        set mpw_mx_lengths to []
        for each mpw_mx_track in mpw_mx_tracks
            append("mpw_mx_lengths", length(mpw_mx_track))
        end
        set mpw_mx_out to []
        set mpw_mx_index to 0
        while mpw_mx_index < mpw_mx_length
            set mpw_mx_total to 0
            set mpw_mx_comp to 0
            set mpw_mx_track_index to 0
            while mpw_mx_track_index < length(mpw_mx_tracks)
                if mpw_mx_index < mpw_mx_lengths[mpw_mx_track_index] then
                    set mpw_mx_sample to mpw_mx_tracks[mpw_mx_track_index][mpw_mx_index]
                    if mpw_mx_sample is not 0 then
                        if mpw_mx_total is 0 then
                            set mpw_mx_total to mpw_mx_sample
                        else
                            set mpw_mx_next to mpw_mx_total + mpw_mx_sample
                            if math.abs(mpw_mx_total) >= math.abs(mpw_mx_sample) then
                                set mpw_mx_comp to mpw_mx_comp + ((mpw_mx_total - mpw_mx_next) + mpw_mx_sample)
                            else
                                set mpw_mx_comp to mpw_mx_comp + ((mpw_mx_sample - mpw_mx_next) + mpw_mx_total)
                            end
                            set mpw_mx_total to mpw_mx_next
                        end
                    end
                end
                set mpw_mx_track_index to mpw_mx_track_index + 1
            end
            set mpw_mx_total to mpw_mx_total + mpw_mx_comp
            if mpw_mx_total < 0 - mpw_mx_limit then
                set mpw_mx_total to 0 - mpw_mx_limit
            end
            if mpw_mx_total > mpw_mx_limit then
                set mpw_mx_total to mpw_mx_limit
            end
            if mpw_mx_total is 0 then
                append("mpw_mx_out", 0)
            else
                append("mpw_mx_out", _mpw_normalize_zero(mpw_mx_total))
            end
            set mpw_mx_index to mpw_mx_index + 1
        end
        give back mpw_mx_out
    end

    to rms_level(samples)
        // Analysis only reads the samples, so validate in place instead of
        // building the defensive copy used by callers that retain input.
        set mpw_rl_samples to _mpw_validate_samples(samples, "samples")
        if length(mpw_rl_samples) is 0 then
            give back 0
        end
        set mpw_rl_scale to 0
        for each mpw_rl_sample in mpw_rl_samples
            set mpw_rl_magnitude to math.abs(mpw_rl_sample)
            if mpw_rl_magnitude > mpw_rl_scale then
                set mpw_rl_scale to mpw_rl_magnitude
            end
        end
        if mpw_rl_scale is 0 then
            give back 0
        end
        set mpw_rl_sum to 0
        set mpw_rl_comp to 0
        for each mpw_rl_sample in mpw_rl_samples
            if mpw_rl_sample is not 0 then
                set mpw_rl_ratio to mpw_rl_sample / mpw_rl_scale
                set mpw_rl_square to mpw_rl_ratio * mpw_rl_ratio
                set mpw_rl_next to mpw_rl_sum + mpw_rl_square
                if mpw_rl_sum >= mpw_rl_square then
                    set mpw_rl_comp to mpw_rl_comp + ((mpw_rl_sum - mpw_rl_next) + mpw_rl_square)
                else
                    set mpw_rl_comp to mpw_rl_comp + ((mpw_rl_square - mpw_rl_next) + mpw_rl_sum)
                end
                set mpw_rl_sum to mpw_rl_next
            end
        end
        set mpw_rl_sum to mpw_rl_sum + mpw_rl_comp
        give back _mpw_normalize_zero(math.sqrt(mpw_rl_sum / length(mpw_rl_samples)) * mpw_rl_scale)
    end

    export sine_wave, square_wave, triangle_wave, clamp_sample, mix_tracks, rms_level
end
