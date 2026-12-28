// stats_descriptive — pure Redblue descriptive statistics.
//
// Every public function accepts a flat list of finite numbers and works on a
// defensive copy, so the caller's list is never reordered or modified. Empty
// inputs and non-numeric members fail through Redblue's normal try/catch path.
//
// variance, stddev, and their population_*/sample_* aliases use the two-pass
// formula: subtract the expanded arithmetic mean from each observation, scale
// the deviations, square them, then average. stddev roots the scaled ratio
// before rescaling, so it remains finite and subnormal-correct even when the
// variance itself would overflow or underflow; variance still raises when its
// squared result is genuinely unrepresentable. The default variance and stddev
// are population statistics. median and quantile use the linear-interpolation
// definitions used by NumPy and R type 7, while min_max answers a {min, max}
// record.
//
// Sums use an exact expansion (Shewchuk partials, the algorithm behind Python's
// math.fsum) combined with power-of-two scaling and magnitude partitioning, so
// order and cancellation do not silently lose low-order bits and a tiny term
// survives next to huge opposite terms. Mean divides the expanded sum by the
// count, scaling by a power of two only when the raw sum would overflow. The
// power-of-two scale keeps normalization exact, so finite inputs with finite
// results neither overflow nor underflow merely because an intermediate value
// would.
module stats_descriptive
    constant SD_GUARD to math.pow(10, 308)
    constant SD_SPLIT to math.pow(2, 0 - 600)
    constant SD_TINY to math.pow(2, 0 - 900)
    constant SD_MAX_POW2 to math.pow(2, 1023)
    to _sd_fail(message)
        assert(no, "stats_descriptive: " + message)
        give back nothing
    end
    to _sd_canonical_zero(value)
        if value is 0 then
            give back 0
        end
        give back value
    end
    to _sd_is_finite_flags(is_num, self_equal, difference_zero)
        if is_num is not yes then
            give back no
        end
        if self_equal is not yes then
            give back no
        end
        if difference_zero is not yes then
            give back no
        end
        give back yes
    end
    to _sd_is_finite(value)
        if not is_number(value) then
            give back no
        end
        give back _sd_is_finite_flags(yes, value is value, value - value is 0)
    end
    to _sd_values(values, label)
        if not is_list(values) then
            give back _sd_fail(label + " must receive a list of numbers")
        end
        set sd_vals to []
        for each sd_item in values
            if not _sd_is_finite(sd_item) then
                give back _sd_fail(label + " requires every value to be a number")
            end
            set sd_vals to push(sd_vals, sd_item)
        end
        give back sd_vals
    end
    to _sd_non_empty(values, label)
        set sd_vals to _sd_values(values, label)
        if length(sd_vals) is 0 then
            give back _sd_fail(label + " requires at least one value")
        end
        give back sd_vals
    end
    to _sd_max_abs(values)
        set sd_max to 0
        for each sd_item in values
            set sd_magnitude to math.abs(sd_item)
            if sd_magnitude > sd_max then
                set sd_max to sd_magnitude
            end
        end
        give back sd_max
    end
    to _sd_pow2_scale(value)
        if not _sd_is_finite(value) then
            give back _sd_fail("power-of-two scale requires a finite number")
        end
        if value <= 0 then
            give back _sd_fail("power-of-two scale requires a positive number")
        end
        if value > SD_MAX_POW2 then
            give back SD_MAX_POW2
        end
        set sdp2_unit to 1
        if value > 1 then
            while sdp2_unit < value
                set sdp2_unit to sdp2_unit * 2
            end
            give back sdp2_unit
        end
        while sdp2_unit > value
            set sdp2_unit to sdp2_unit / 2
        end
        if sdp2_unit < value then
            set sdp2_unit to sdp2_unit * 2
        end
        give back sdp2_unit
    end
    to _sd_fsum_insert(partials, value)
        set sd_out to []
        set sd_left to value
        for each sd_part in partials
            if math.abs(sd_left) < math.abs(sd_part) then
                set sd_swap to sd_left
                set sd_left to sd_part
                set sd_part to sd_swap
            end
            set sd_high to sd_left + sd_part
            set sd_low to sd_part - (sd_high - sd_left)
            if sd_low is not 0 then
                set sd_out to push(sd_out, sd_low)
            end
            set sd_left to sd_high
        end
        give back push(sd_out, sd_left)
    end
    to _sd_fsum_partials(values)
        set sd_partials to []
        for each sd_item in values
            set sd_partials to _sd_fsum_insert(sd_partials, sd_item)
        end
        give back sd_partials
    end
    to _sd_fsum_finalize(sd_partials)
        set sd_total to 0
        if length(sd_partials) > 0 then
            set sdf_index to length(sd_partials) - 1
            set sd_total to sd_partials[sdf_index]
            set sdf_index to sdf_index - 1
            // Sum exact partials from the top, stopping once a nonzero
            // roundoff appears. This mirrors Python's math.fsum finalizer.
            set sdf_lo to 0
            set sdf_stopped to no
            while sdf_index >= 0 and not sdf_stopped
                set sdf_x to sd_total
                set sdf_y to sd_partials[sdf_index]
                set sd_total to sdf_x + sdf_y
                set sdf_yr to sd_total - sdf_x
                set sdf_lo to sdf_y - sdf_yr
                set sdf_index to sdf_index - 1
                if sdf_lo is not 0 then
                    set sdf_stopped to yes
                end
            end
            // Half-even correction across the remaining partials: when the
            // dropped tail has the same sign as the first nonzero roundoff,
            // doubling the roundoff lets the hardware decide the tie.
            if sdf_index >= 0 and ((sdf_lo < 0 and sd_partials[sdf_index] < 0) or (sdf_lo > 0 and sd_partials[sdf_index] > 0)) then
                set sdf_double_lo to sdf_lo * 2
                set sdf_candidate to sd_total + sdf_double_lo
                set sdf_candidate_err to sdf_candidate - sd_total
                if sdf_double_lo is sdf_candidate_err then
                    set sd_total to sdf_candidate
                end
            end
        end
        give back sd_total
    end
    to _sd_fsum_normalized(values)
        for each sd_item in values
            if not _sd_is_finite(sd_item) then
                give back _sd_fail("sum_values requires every value to be a number")
            end
        end
        give back _sd_fsum_finalize(_sd_fsum_partials(values))
    end
    to _sd_partition_by_scale(values, scale)
        set sd_threshold to scale * SD_SPLIT
        set sd_high to []
        set sd_low to []
        for each sd_item in values
            if math.abs(sd_item) >= sd_threshold then
                set sd_high to push(sd_high, sd_item)
            else
                set sd_low to push(sd_low, sd_item)
            end
        end
        give back {high: sd_high, low: sd_low}
    end
    to _sd_normalized_values(parts, scale)
        set sd_normalized to []
        for each sd_item in parts.high
            set sd_normalized to push(sd_normalized, sd_item / scale)
        end
        give back sd_normalized
    end
    to _sd_normalized_high(parts, scale)
        give back _sd_fsum_normalized(_sd_normalized_values(parts, scale))
    end
    to _sd_append_scaled_partials(partials, chunk, scale)
        set sd_merged to partials
        for each sd_partial in chunk
            set sd_merged to _sd_fsum_insert(sd_merged, sd_partial * scale)
        end
        give back sd_merged
    end
    to _sd_sum_partials(values)
        set sds_remaining to values
        set sds_partials to []
        while length(sds_remaining) > 0
            set sds_max to _sd_max_abs(sds_remaining)
            if sds_max is 0 then
                give back sds_partials
            end
            if sds_max <= SD_GUARD / length(sds_remaining) then
                for each sds_item in sds_remaining
                    set sds_partials to _sd_fsum_insert(sds_partials, sds_item)
                end
                give back sds_partials
            end
            set sds_scale to _sd_pow2_scale(sds_max)
            set sds_parts to _sd_partition_by_scale(sds_remaining, sds_scale)
            set sds_high_partials to _sd_fsum_partials(_sd_normalized_values(sds_parts, sds_scale))
            set sds_partials to _sd_append_scaled_partials(sds_partials, sds_high_partials, sds_scale)
            set sds_remaining to sds_parts.low
        end
        give back sds_partials
    end
    to _sd_sum_of(values)
        for each sd_item in values
            if not _sd_is_finite(sd_item) then
                give back _sd_fail("sum_values requires every value to be a number")
            end
        end
        give back _sd_canonical_zero(_sd_fsum_finalize(_sd_sum_partials(values)))
    end
    to _sd_mean_overflow(values, size, maximum)
        // The exact sum may exceed the double range even though the mean is
        // representable. Merge the high expansion before dividing when the
        // sum itself is still finite; otherwise keep the normalized path.
        set sdm_scale to _sd_pow2_scale(maximum)
        set sdm_parts to _sd_partition_by_scale(values, sdm_scale)
        set sdm_high to _sd_normalized_high(sdm_parts, sdm_scale) / size * sdm_scale
        if length(sdm_parts.low) is 0 then
            give back sdm_high
        end
        give back sdm_high + _sd_sum_of(sdm_parts.low) / size
    end
    to _sd_mean_of(values)
        give back _sd_canonical_zero(_sd_mean_of_raw(values))
    end
    to _sd_mean_of_raw(values)
        set sdm_size to length(values)
        set sdm_max to _sd_max_abs(values)
        if sdm_max is 0 then
            give back 0
        end
        if sdm_max > SD_GUARD / sdm_size then
            set sdm_sum_finite to no
            set sdm_sum to 0
            try
                set sdm_sum to _sd_fsum_finalize(_sd_sum_partials(values))
                set sdm_sum_finite to yes
            catch problem
                set sdm_sum_finite to no
            end
            if sdm_sum_finite then
                give back sdm_sum / sdm_size
            end
            give back _sd_mean_overflow(values, sdm_size, sdm_max)
        end
        give back _sd_sum_of(values) / sdm_size
    end
    to _sd_squared_deviations(values, center)
        set sd_max_dev to 0
        for each sd_item in values
            set sd_deviation to math.abs(sd_item - center)
            if sd_deviation > sd_max_dev then
                set sd_max_dev to sd_deviation
            end
        end
        if sd_max_dev is 0 then
            give back {scale: 0, total: 0}
        end
        set sd_squares to []
        for each sd_item in values
            set sd_scaled_deviation to (sd_item - center) / sd_max_dev
            set sd_squares to push(sd_squares, sd_scaled_deviation * sd_scaled_deviation)
        end
        give back {scale: sd_max_dev, total: _sd_fsum_normalized(sd_squares)}
    end
    to _sd_shift_parts(values)
        set sd_origin to values[0]
        set sd_shifted to []
        for each sd_item in values
            set sd_shifted to push(sd_shifted, sd_item - sd_origin)
        end
        set sd_center to _sd_mean_of(sd_shifted)
        give back _sd_squared_deviations(sd_shifted, sd_center)
    end
    to _sd_scaled_parts(values, scale)
        set sd_normalized to []
        for each sd_item in values
            set sd_normalized to push(sd_normalized, sd_item / scale)
        end
        give back _sd_shift_parts(sd_normalized)
    end
    to _sd_shift_is_safe(values, scale)
        if scale < SD_TINY then
            give back no
        end
        set sd_low to values[0]
        set sd_high to values[0]
        for each sd_item in values
            if sd_item < sd_low then
                set sd_low to sd_item
            end
            if sd_item > sd_high then
                set sd_high to sd_item
            end
        end
        if sd_low >= 0 or sd_high <= 0 then
            give back yes
        end
        if sd_high > SD_GUARD + sd_low then
            give back no
        end
        give back yes
    end
    to _sd_stddev_of(values, denominator)
        if length(values) is 0 then
            give back 0
        end
        set sdu_scale to _sd_max_abs(values)
        if sdu_scale is 0 then
            give back 0
        end
        if _sd_shift_is_safe(values, sdu_scale) then
            set sdu_parts to _sd_shift_parts(values)
            if sdu_parts.scale is 0 then
                give back 0
            end
            give back math.sqrt(sdu_parts.total / denominator) * sdu_parts.scale
        end
        set sdu_unit to _sd_pow2_scale(sdu_scale)
        set sdu_parts to _sd_scaled_parts(values, sdu_unit)
        if sdu_parts.scale is 0 then
            give back 0
        end
        give back math.sqrt(sdu_parts.total / denominator) * sdu_parts.scale * sdu_unit
    end
    to _sd_variance_of(values, denominator)
        if length(values) is 0 then
            give back 0
        end
        set sdv_scale to _sd_max_abs(values)
        if sdv_scale is 0 then
            give back 0
        end
        if _sd_shift_is_safe(values, sdv_scale) then
            set sdv_parts to _sd_shift_parts(values)
            if sdv_parts.scale is 0 then
                give back 0
            end
            give back sdv_parts.total / denominator * sdv_parts.scale * sdv_parts.scale
        end
        set sdv_unit to _sd_pow2_scale(sdv_scale)
        set sdv_parts to _sd_scaled_parts(values, sdv_unit)
        if sdv_parts.scale is 0 then
            give back 0
        end
        give back sdv_parts.total / denominator * sdv_parts.scale * sdv_parts.scale * sdv_unit * sdv_unit
    end
    to _sd_sorted(values, label)
        set sd_vals to _sd_non_empty(values, label)
        give back sort(sd_vals)
    end
    to _sd_probability(value, label)
        if not _sd_is_finite(value) then
            give back _sd_fail(label + " must be a number between 0 and 1")
        end
        if value < 0 or value > 1 then
            give back _sd_fail(label + " must be between 0 and 1")
        end
        give back _sd_canonical_zero(value)
    end
    to sum_values(values)
        set sd_vals to _sd_values(values, "sum_values")
        give back _sd_sum_of(sd_vals)
    end
    to mean(values)
        set sd_vals to _sd_non_empty(values, "mean")
        give back _sd_mean_of(sd_vals)
    end
    to population_variance(values)
        set sd_vals to _sd_non_empty(values, "population_variance")
        give back _sd_variance_of(sd_vals, length(sd_vals))
    end
    to variance(values)
        give back population_variance(values)
    end
    to sample_variance(values)
        set sd_vals to _sd_non_empty(values, "sample_variance")
        if length(sd_vals) < 2 then
            give back _sd_fail("sample_variance requires at least two values")
        end
        give back _sd_variance_of(sd_vals, length(sd_vals) - 1)
    end
    to population_stddev(values)
        set sd_vals to _sd_non_empty(values, "population_stddev")
        give back _sd_stddev_of(sd_vals, length(sd_vals))
    end
    to stddev(values)
        give back population_stddev(values)
    end
    to sample_stddev(values)
        set sd_vals to _sd_non_empty(values, "sample_stddev")
        if length(sd_vals) < 2 then
            give back _sd_fail("sample_stddev requires at least two values")
        end
        give back _sd_stddev_of(sd_vals, length(sd_vals) - 1)
    end
    to _sd_split_binary(value)
        set sdsb_factor to 134217729 * value
        set sdsb_big to sdsb_factor - value
        set sdsb_high to sdsb_factor - sdsb_big
        set sdsb_low to value - sdsb_high
        give back {high: sdsb_high, low: sdsb_low}
    end
    to _sd_two_product(left, right)
        set sdtp_product to left * right
        set sdtp_left to _sd_split_binary(left)
        set sdtp_right to _sd_split_binary(right)
        set sdtp_error to ((sdtp_left.high * sdtp_right.high - sdtp_product) + sdtp_left.high * sdtp_right.low + sdtp_left.low * sdtp_right.high) + sdtp_left.low * sdtp_right.low
        give back {product: sdtp_product, error: sdtp_error}
    end
    to _sd_interpolation_part(value, weight)
        if value is 0 or weight is 0 then
            give back {active: no, product: 0, error: 0, value_scale: 1, weight_scale: 1, combined: 0}
        end
        set sdip_value_scale to _sd_pow2_scale(math.abs(value))
        set sdip_weight_scale to _sd_pow2_scale(math.abs(weight))
        set sdip_value_significand to value / sdip_value_scale
        set sdip_weight_significand to weight / sdip_weight_scale
        set sdip_pair to _sd_two_product(sdip_value_significand, sdip_weight_significand)
        give back {active: yes, product: sdip_pair.product, error: sdip_pair.error, value_scale: sdip_value_scale, weight_scale: sdip_weight_scale, combined: sdip_value_scale * sdip_weight_scale}
    end
    to _sd_pow2_exponent(value)
        if not _sd_is_finite(value) then
            give back _sd_fail("power-of-two exponent requires a finite number")
        end
        if value <= 0 then
            give back _sd_fail("power-of-two exponent requires a positive number")
        end
        set sdpe_exponent to 0
        set sdpe_current to value
        while sdpe_current >= 2
            set sdpe_current to sdpe_current / 2
            set sdpe_exponent to sdpe_exponent + 1
        end
        while sdpe_current < 1
            set sdpe_current to sdpe_current * 2
            set sdpe_exponent to sdpe_exponent - 1
        end
        give back sdpe_exponent
    end
    to _sd_scaled_ratio(first_scale, second_scale, target_scale)
        set sdsr_difference to _sd_pow2_exponent(first_scale) + _sd_pow2_exponent(second_scale) - _sd_pow2_exponent(target_scale)
        if sdsr_difference < 0 - 1074 then
            give back 0
        end
        if sdsr_difference > 1023 then
            give back _sd_fail("interpolation scale ratio exceeds finite range")
        end
        set sdsr_ratio to 1
        while sdsr_difference > 0
            set sdsr_ratio to sdsr_ratio * 2
            set sdsr_difference to sdsr_difference - 1
        end
        while sdsr_difference < 0
            set sdsr_ratio to sdsr_ratio / 2
            set sdsr_difference to sdsr_difference + 1
        end
        give back sdsr_ratio
    end
    to _sd_interpolate(low, high, fraction)
        if fraction <= 0 then
            give back _sd_canonical_zero(low)
        end
        if fraction >= 1 then
            give back _sd_canonical_zero(high)
        end
        if low == high then
            give back _sd_canonical_zero(low)
        end
        // Exact expansion of low - low*fraction + high*fraction. Never form
        // (1 - fraction), which can round to 1 and drop the low-side share.
        set sd_parts to [_sd_interpolation_part(low, 1), _sd_interpolation_part(0 - low, fraction), _sd_interpolation_part(high, fraction)]
        set sd_scale to 0
        for each sd_part in sd_parts
            if sd_part.active and sd_part.combined > sd_scale then
                set sd_scale to sd_part.combined
            end
        end
        set sd_fallback_scale to 0
        if sd_scale is 0 then
            for each sd_part in sd_parts
                if sd_part.active and sd_part.value_scale > sd_fallback_scale then
                    set sd_fallback_scale to sd_part.value_scale
                end
            end
            set sd_scale to sd_fallback_scale
        end
        if sd_scale is 0 then
            give back 0
        end
        set sd_terms to []
        for each sd_part in sd_parts
            if sd_part.active then
                set sd_ratio to 0
                if sd_part.combined > 0 then
                    set sd_ratio to sd_part.combined / sd_scale
                else if sd_fallback_scale > 0 then
                    set sd_ratio to (sd_part.value_scale / sd_scale) * sd_part.weight_scale
                else
                    set sd_ratio to _sd_scaled_ratio(sd_part.value_scale, sd_part.weight_scale, sd_scale)
                end
                if sd_ratio > 0 then
                    set sd_terms to push(sd_terms, sd_part.product * sd_ratio)
                    set sd_terms to push(sd_terms, sd_part.error * sd_ratio)
                end
            end
        end
        if length(sd_terms) is 0 then
            give back 0
        end
        give back _sd_canonical_zero(_sd_sum_of(sd_terms) * sd_scale)
    end
    to _sd_median_of(values)
        set sd_vals to _sd_sorted(values, "median")
        set sd_size to length(sd_vals)
        set sd_middle to math.floor(sd_size / 2)
        if sd_size % 2 is 1 then
            give back _sd_canonical_zero(sd_vals[sd_middle])
        end
        set sd_low to sd_vals[sd_middle - 1]
        set sd_high to sd_vals[sd_middle]
        give back _sd_interpolate(sd_low, sd_high, 0.5)
    end
    to median(values)
        give back _sd_median_of(values)
    end
    to _sd_min_max_of(values, label)
        set sd_vals to _sd_non_empty(values, label)
        set sd_low to sd_vals[0]
        set sd_high to sd_vals[0]
        for each sd_item in sd_vals
            if sd_item < sd_low then
                set sd_low to sd_item
            end
            if sd_item > sd_high then
                set sd_high to sd_item
            end
        end
        give back {min: _sd_canonical_zero(sd_low), max: _sd_canonical_zero(sd_high)}
    end
    to min_max(values)
        give back _sd_min_max_of(values, "min_max")
    end
    to minimum(values)
        give back _sd_min_max_of(values, "minimum").min
    end
    to maximum(values)
        give back _sd_min_max_of(values, "maximum").max
    end
    to value_range(values)
        set sd_bounds to _sd_min_max_of(values, "value_range")
        give back _sd_canonical_zero(sd_bounds.max - sd_bounds.min)
    end
    to _sd_quantile_sorted(sd_ordered, sd_p)
        set sd_size to length(sd_ordered)
        if sd_size is 1 then
            give back _sd_canonical_zero(sd_ordered[0])
        end
        set sd_position to sd_p * (sd_size - 1)
        set sd_lower to math.floor(sd_position)
        set sd_upper to sd_lower
        if sd_upper < sd_position then
            set sd_upper to sd_upper + 1
        end
        if sd_lower is sd_upper then
            give back _sd_canonical_zero(sd_ordered[sd_lower])
        end
        set sd_fraction to sd_position - sd_lower
        set sd_low to sd_ordered[sd_lower]
        set sd_high to sd_ordered[sd_upper]
        give back _sd_interpolate(sd_low, sd_high, sd_fraction)
    end
    to quantile(values, probability)
        set sd_vals to _sd_non_empty(values, "quantile")
        set sd_p to _sd_probability(probability, "quantile probability")
        give back _sd_quantile_sorted(sort(sd_vals), sd_p)
    end
    to percentile(values, percent)
        if not _sd_is_finite(percent) then
            give back _sd_fail("percentile requires a numeric percent between 0 and 100")
        end
        if percent < 0 or percent > 100 then
            give back _sd_fail("percentile must be between 0 and 100")
        end
        give back quantile(values, percent / 100)
    end
    to quantiles(values, probabilities)
        if not is_list(probabilities) then
            give back _sd_fail("quantiles requires a list of probabilities")
        end
        if length(probabilities) is 0 then
            set sd_vals to _sd_values(values, "quantiles")
            give back []
        end
        set sd_vals to _sd_non_empty(values, "quantiles")
        set sd_ordered to sort(sd_vals)
        set sd_out to []
        for each sd_probability_value in probabilities
            set sd_p to _sd_probability(sd_probability_value, "quantile probability")
            set sd_out to push(sd_out, _sd_quantile_sorted(sd_ordered, sd_p))
        end
        give back sd_out
    end
    to summary(values)
        set sd_vals to _sd_non_empty(values, "summary")
        set sd_bounds to min_max(sd_vals)
        set sd_avg to _sd_mean_of(sd_vals)
        set sd_var to nothing
        try
            set sd_var to _sd_variance_of(sd_vals, length(sd_vals))
        catch problem
            set sd_var to nothing
        end
        set sd_std to _sd_stddev_of(sd_vals, length(sd_vals))
        set sd_range to nothing
        try
            set sd_range to sd_bounds.max - sd_bounds.min
        catch problem
            set sd_range to nothing
        end
        give back {count: length(sd_vals), sum: sum_values(sd_vals), mean: sd_avg, variance: sd_var, stddev: sd_std, median: _sd_median_of(sd_vals), min: sd_bounds.min, max: sd_bounds.max, range: sd_range}
    end
    export sum_values, mean, population_variance, variance, sample_variance, population_stddev, stddev, sample_stddev, median, min_max, minimum, maximum, value_range, quantile, percentile, quantiles, summary
end
