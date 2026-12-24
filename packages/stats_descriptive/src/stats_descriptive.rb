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
    to _sd_is_finite(value)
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
    to _sd_fsum_normalized(values)
        set sd_partials to []
        for each sd_item in values
            set sd_partials to _sd_fsum_insert(sd_partials, sd_item)
        end
        set sd_total to 0
        for each sd_part in sd_partials
            set sd_total to sd_total + sd_part
        end
        give back sd_total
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
    to _sd_normalized_high(parts, scale)
        set sd_normalized to []
        for each sd_item in parts.high
            set sd_normalized to push(sd_normalized, sd_item / scale)
        end
        give back _sd_fsum_normalized(sd_normalized)
    end
    to _sd_sum_of(values)
        set sds_remaining to values
        set sds_total to 0
        while length(sds_remaining) > 0
            set sds_max to _sd_max_abs(sds_remaining)
            if sds_max is 0 then
                give back sds_total
            end
            if sds_max <= SD_GUARD / length(sds_remaining) then
                give back sds_total + _sd_fsum_normalized(sds_remaining)
            end
            set sds_scale to _sd_pow2_scale(sds_max)
            set sds_parts to _sd_partition_by_scale(sds_remaining, sds_scale)
            set sds_high to _sd_normalized_high(sds_parts, sds_scale) * sds_scale
            set sds_total to sds_total + sds_high
            set sds_remaining to sds_parts.low
        end
        give back sds_total
    end
    to _sd_mean_of(values)
        set sdm_size to length(values)
        set sdm_max to _sd_max_abs(values)
        if sdm_max is 0 then
            give back 0
        end
        if sdm_max > SD_GUARD / sdm_size then
            set sdm_scale to _sd_pow2_scale(sdm_max)
            set sdm_parts to _sd_partition_by_scale(values, sdm_scale)
            set sdm_high to _sd_normalized_high(sdm_parts, sdm_scale) / sdm_size * sdm_scale
            if length(sdm_parts.low) is 0 then
                give back sdm_high
            end
            give back sdm_high + _sd_sum_of(sdm_parts.low) / sdm_size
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
        set sd_center to _sd_mean_of(sd_normalized)
        give back _sd_squared_deviations(sd_normalized, sd_center)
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
        give back value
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
    to _sd_interpolate(low, high, fraction)
        set sd_scale to math.abs(low)
        if math.abs(high) > sd_scale then
            set sd_scale to math.abs(high)
        end
        if sd_scale is 0 then
            give back 0
        end
        set sd_low_part to low / sd_scale * (1 - fraction)
        set sd_high_part to high / sd_scale * fraction
        give back (sd_low_part + sd_high_part) * sd_scale
    end
    to _sd_median_of(values)
        set sd_vals to _sd_sorted(values, "median")
        set sd_size to length(sd_vals)
        set sd_middle to math.floor(sd_size / 2)
        if sd_size % 2 is 1 then
            give back sd_vals[sd_middle]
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
        give back {min: sd_low, max: sd_high}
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
        give back sd_bounds.max - sd_bounds.min
    end
    to _sd_quantile_sorted(sd_ordered, sd_p)
        set sd_size to length(sd_ordered)
        if sd_size is 1 then
            give back sd_ordered[0]
        end
        set sd_position to sd_p * (sd_size - 1)
        set sd_lower to math.floor(sd_position)
        set sd_upper to sd_lower
        if sd_upper < sd_position then
            set sd_upper to sd_upper + 1
        end
        if sd_lower is sd_upper then
            give back sd_ordered[sd_lower]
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
    export all
end
