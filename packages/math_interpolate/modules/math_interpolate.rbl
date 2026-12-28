// math_interpolate — pure Redblue one-dimensional interpolation.
//
// Every data-taking function accepts:
//   * a list of [x, y] or {x, y} points;
//   * separate xs and ys lists;
//   * a record {xs: [...], ys: [...]}, {x: [...], y: [...]}, or {points: [...]}.
//
// With a scalar target the result is a number. With a list target the result is
// a list. When no target is supplied the function returns a reusable model
// record whose kind field names the interpolant; evaluate(model, x) dispatches
// on that field.
//
// Abscissae must be finite and strictly increasing. Duplicate or unsorted
// values, fewer than two knots, non-finite samples, and singular systems fail
// through the normal assert/try/catch path. Linear, polynomial, and barycentric
// interpolation extrapolate by evaluating their natural formula beyond the
// first or last interval. The natural cubic spline extends its first or last
// cubic segment. Knots are always reproduced exactly.
//
// Conventions follow SciPy Interpolate (BSD-3-Clause, https://scipy.org),
// NumPy polynomial helpers (BSD-3-Clause, https://numpy.org), and the standard
// Newton divided-difference and barycentric formulas. This is an original pure
// Redblue implementation with no FFI, native shim, or copied source code.
module math_interpolate
    to _mi_fail(message)
        assert(no, "math_interpolate: " + message)
        give back nothing
    end

    to _mi_is_finite(value)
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

    to _mi_has(record, field)
        if not is_record(record) then
            give back no
        end
        if contains(keys(record), field) then
            give back yes
        end
        give back no
    end

    to _mi_require_number(value, label)
        if not _mi_is_finite(value) then
            give back _mi_fail(label + " must be a finite number")
        end
        give back value
    end

    to _mi_require_result(value, label)
        if not _mi_is_finite(value) then
            give back _mi_fail(label + " is not finite; the interpolation system may be singular")
        end
        give back value
    end

    to _mi_is_point(value)
        if is_list(value) then
            if length(value) is not 2 then
                give back no
            end
            if not _mi_is_finite(value[0]) then
                give back no
            end
            if not _mi_is_finite(value[1]) then
                give back no
            end
            give back yes
        end
        if is_record(value) then
            if not _mi_has(value, "x") then
                give back no
            end
            if not _mi_has(value, "y") then
                give back no
            end
            if not _mi_is_finite(value.x) then
                give back no
            end
            if not _mi_is_finite(value.y) then
                give back no
            end
            give back yes
        end
        give back no
    end

    to _mi_point(value)
        if is_list(value) then
            if length(value) is not 2 then
                give back _mi_fail("each point list must have exactly x and y")
            end
            give back {x: _mi_require_number(value[0], "point x"), y: _mi_require_number(value[1], "point y")}
        end
        if is_record(value) then
            if _mi_has(value, "x") and _mi_has(value, "y") then
                give back {x: _mi_require_number(value.x, "point x"), y: _mi_require_number(value.y, "point y")}
            end
        end
        give back _mi_fail("each point must be [x, y] or a record with numeric x and y")
    end

    to _mi_list_set(values, index, value)
        set mi_ls_out to []
        set mi_ls_pos to 0
        while mi_ls_pos < length(values)
            if mi_ls_pos is index then
                set mi_ls_out to push(mi_ls_out, value)
            else
                set mi_ls_out to push(mi_ls_out, values[mi_ls_pos])
            end
            set mi_ls_pos to mi_ls_pos + 1
        end
        give back mi_ls_out
    end

    to _mi_build(xs, ys)
        if not is_list(xs) then
            give back _mi_fail("x values must be a list")
        end
        if not is_list(ys) then
            give back _mi_fail("y values must be a list")
        end
        if length(xs) is not length(ys) then
            give back _mi_fail("x and y values must have the same length")
        end
        if length(xs) < 2 then
            give back _mi_fail("insufficient data: at least two points are required")
        end
        set mi_b_x to []
        set mi_b_y to []
        set mi_b_index to 0
        while mi_b_index < length(xs)
            set mi_b_x to push(mi_b_x, _mi_require_number(xs[mi_b_index], "x value"))
            set mi_b_y to push(mi_b_y, _mi_require_number(ys[mi_b_index], "y value"))
            set mi_b_index to mi_b_index + 1
        end
        set mi_b_index to 1
        while mi_b_index < length(mi_b_x)
            set mi_b_prev to mi_b_x[mi_b_index - 1]
            set mi_b_cur to mi_b_x[mi_b_index]
            if mi_b_cur < mi_b_prev then
                give back _mi_fail("unsorted abscissae: x values must be strictly increasing")
            end
            if mi_b_cur is mi_b_prev then
                give back _mi_fail("duplicate abscissa: x values must be strictly increasing")
            end
            set mi_b_index to mi_b_index + 1
        end
        give back {xs: mi_b_x, ys: mi_b_y}
    end

    to _mi_result(xs, ys, target)
        set mi_r_data to _mi_build(xs, ys)
        give back {xs: mi_r_data.xs, ys: mi_r_data.ys, target: target, has_target: target is not nothing}
    end

    to _mi_result_points(points, target)
        if not is_list(points) then
            give back _mi_fail("points must be a list")
        end
        set mi_rp_x to []
        set mi_rp_y to []
        for each mi_rp_item in points
            set mi_rp_point to _mi_point(mi_rp_item)
            set mi_rp_x to push(mi_rp_x, mi_rp_point.x)
            set mi_rp_y to push(mi_rp_y, mi_rp_point.y)
        end
        give back _mi_result(mi_rp_x, mi_rp_y, target)
    end

    to _mi_prepare(first, second, third, fourth)
        if fourth is not nothing then
            give back _mi_fail("too many arguments")
        end
        if is_record(first) then
            if _mi_has(first, "xs") and _mi_has(first, "ys") then
                if third is not nothing then
                    give back _mi_fail("too many arguments")
                end
                give back _mi_result(first.xs, first.ys, second)
            end
            if _mi_has(first, "x") and _mi_has(first, "y") then
                if is_list(first.x) and is_list(first.y) then
                    if third is not nothing then
                        give back _mi_fail("too many arguments")
                    end
                    give back _mi_result(first.x, first.y, second)
                end
            end
            if _mi_has(first, "points") then
                if third is not nothing then
                    give back _mi_fail("too many arguments")
                end
                give back _mi_result_points(first.points, second)
            end
            give back _mi_fail("expected a list of points, separate x/y lists, or a record of x and y values")
        end
        if is_list(first) then
            if length(first) is 0 then
                if is_list(second) then
                    give back _mi_result(first, second, third)
                end
                give back _mi_result([], [], second)
            end
            if _mi_is_point(first[0]) then
                if third is not nothing then
                    give back _mi_fail("too many arguments")
                end
                give back _mi_result_points(first, second)
            end
            if is_list(second) then
                give back _mi_result(first, second, third)
            end
            give back _mi_result(first, second, third)
        end
        give back _mi_fail("expected a list of points, separate x/y lists, or a record of x and y values")
    end

    to _mi_exact_knot(xs, ys, x)
        set mi_ek_index to 0
        while mi_ek_index < length(xs)
            if x is xs[mi_ek_index] then
                give back {found: yes, value: ys[mi_ek_index]}
            end
            set mi_ek_index to mi_ek_index + 1
        end
        give back {found: no, value: 0}
    end

    to _mi_interval(xs, x)
        set mi_iv_n to length(xs)
        if x <= xs[0] then
            give back 0
        end
        if x >= xs[mi_iv_n - 1] then
            give back mi_iv_n - 2
        end
        set mi_iv_index to 0
        while mi_iv_index < mi_iv_n - 1
            if x > xs[mi_iv_index] and x < xs[mi_iv_index + 1] then
                give back mi_iv_index
            end
            set mi_iv_index to mi_iv_index + 1
        end
        give back mi_iv_n - 2
    end

    to _mi_linear_value(xs, ys, x)
        set mi_lv_knot to _mi_exact_knot(xs, ys, x)
        if mi_lv_knot.found then
            give back mi_lv_knot.value
        end
        set mi_lv_slot to _mi_interval(xs, x)
        set mi_lv_x0 to xs[mi_lv_slot]
        set mi_lv_x1 to xs[mi_lv_slot + 1]
        set mi_lv_span to mi_lv_x1 - mi_lv_x0
        if mi_lv_span is 0 then
            give back _mi_fail("singular system: duplicate abscissa in interval")
        end
        if not _mi_is_finite(mi_lv_span) then
            give back _mi_fail("singular system: non-finite abscissa interval")
        end
        set mi_lv_t to (x - mi_lv_x0) / mi_lv_span
        give back _mi_require_result(ys[mi_lv_slot] + mi_lv_t * (ys[mi_lv_slot + 1] - ys[mi_lv_slot]), "linear interpolation")
    end

    to _mi_divided_coefficients(xs, ys)
        set mi_dc_n to length(xs)
        set mi_dc_coeff to []
        for each mi_dc_y in ys
            set mi_dc_coeff to push(mi_dc_coeff, mi_dc_y)
        end
        set mi_dc_order to 1
        while mi_dc_order < mi_dc_n
            set mi_dc_index to mi_dc_n - 1
            while mi_dc_index >= mi_dc_order
                set mi_dc_den to xs[mi_dc_index] - xs[mi_dc_index - mi_dc_order]
                if mi_dc_den is 0 then
                    give back _mi_fail("singular system: duplicate abscissa in divided differences")
                end
                if not _mi_is_finite(mi_dc_den) then
                    give back _mi_fail("singular system: non-finite abscissa difference")
                end
                set mi_dc_next to (mi_dc_coeff[mi_dc_index] - mi_dc_coeff[mi_dc_index - 1]) / mi_dc_den
                set mi_dc_coeff to _mi_list_set(mi_dc_coeff, mi_dc_index, _mi_require_result(mi_dc_next, "divided difference"))
                set mi_dc_index to mi_dc_index - 1
            end
            set mi_dc_order to mi_dc_order + 1
        end
        give back mi_dc_coeff
    end

    to _mi_polynomial_value(xs, coefficients, x)
        set mi_pv_n to length(coefficients)
        set mi_pv_value to coefficients[mi_pv_n - 1]
        set mi_pv_index to mi_pv_n - 2
        while mi_pv_index >= 0
            set mi_pv_value to coefficients[mi_pv_index] + (x - xs[mi_pv_index]) * mi_pv_value
            set mi_pv_value to _mi_require_result(mi_pv_value, "polynomial interpolation")
            set mi_pv_index to mi_pv_index - 1
        end
        give back mi_pv_value
    end

    to _mi_barycentric_weights(xs)
        set mi_bw_n to length(xs)
        set mi_bw_raw to []
        set mi_bw_max to 0
        set mi_bw_i to 0
        while mi_bw_i < mi_bw_n
            set mi_bw_w to 1
            set mi_bw_j to 0
            while mi_bw_j < mi_bw_n
                if mi_bw_j is not mi_bw_i then
                    set mi_bw_diff to xs[mi_bw_i] - xs[mi_bw_j]
                    if mi_bw_diff is 0 then
                        give back _mi_fail("singular system: duplicate abscissa in barycentric weights")
                    end
                    set mi_bw_w to mi_bw_w / mi_bw_diff
                end
                set mi_bw_j to mi_bw_j + 1
            end
            set mi_bw_w to _mi_require_result(mi_bw_w, "barycentric weight")
            if math.abs(mi_bw_w) > mi_bw_max then
                set mi_bw_max to math.abs(mi_bw_w)
            end
            set mi_bw_raw to push(mi_bw_raw, mi_bw_w)
            set mi_bw_i to mi_bw_i + 1
        end
        if mi_bw_max is 0 then
            give back _mi_fail("singular system: all barycentric weights are zero")
        end
        set mi_bw_out to []
        for each mi_bw_item in mi_bw_raw
            set mi_bw_out to push(mi_bw_out, mi_bw_item / mi_bw_max)
        end
        give back mi_bw_out
    end

    to _mi_barycentric_value(xs, ys, weights, x)
        set mi_bv_knot to _mi_exact_knot(xs, ys, x)
        if mi_bv_knot.found then
            give back mi_bv_knot.value
        end
        set mi_bv_numerator to 0
        set mi_bv_denominator to 0
        set mi_bv_index to 0
        while mi_bv_index < length(xs)
            set mi_bv_diff to x - xs[mi_bv_index]
            if mi_bv_diff is 0 then
                give back ys[mi_bv_index]
            end
            set mi_bv_term to weights[mi_bv_index] / mi_bv_diff
            set mi_bv_numerator to _mi_require_result(mi_bv_numerator + mi_bv_term * ys[mi_bv_index], "barycentric numerator")
            set mi_bv_denominator to _mi_require_result(mi_bv_denominator + mi_bv_term, "barycentric denominator")
            set mi_bv_index to mi_bv_index + 1
        end
        if mi_bv_denominator is 0 then
            give back _mi_fail("singular system: barycentric denominator is zero")
        end
        give back _mi_require_result(mi_bv_numerator / mi_bv_denominator, "barycentric interpolation")
    end

    to _mi_spline_second(xs, ys)
        set mi_ss_n to length(xs)
        set mi_ss_m to []
        set mi_ss_zero to 0
        while mi_ss_zero < mi_ss_n
            set mi_ss_m to push(mi_ss_m, 0)
            set mi_ss_zero to mi_ss_zero + 1
        end
        if mi_ss_n < 3 then
            give back mi_ss_m
        end
        set mi_ss_h to []
        set mi_ss_index to 0
        while mi_ss_index < mi_ss_n - 1
            set mi_ss_h to push(mi_ss_h, _mi_require_result(xs[mi_ss_index + 1] - xs[mi_ss_index], "spline interval"))
            set mi_ss_index to mi_ss_index + 1
        end
        set mi_ss_lower to []
        set mi_ss_diag to []
        set mi_ss_upper to []
        set mi_ss_rhs to []
        set mi_ss_index to 0
        while mi_ss_index < mi_ss_n
            set mi_ss_lower to push(mi_ss_lower, 0)
            set mi_ss_diag to push(mi_ss_diag, 0)
            set mi_ss_upper to push(mi_ss_upper, 0)
            set mi_ss_rhs to push(mi_ss_rhs, 0)
            set mi_ss_index to mi_ss_index + 1
        end
        set mi_ss_diag to _mi_list_set(mi_ss_diag, 0, 1)
        set mi_ss_diag to _mi_list_set(mi_ss_diag, mi_ss_n - 1, 1)
        set mi_ss_index to 1
        while mi_ss_index < mi_ss_n - 1
            set mi_ss_left to mi_ss_h[mi_ss_index - 1]
            set mi_ss_right to mi_ss_h[mi_ss_index]
            set mi_ss_lower to _mi_list_set(mi_ss_lower, mi_ss_index, mi_ss_left)
            set mi_ss_diag to _mi_list_set(mi_ss_diag, mi_ss_index, 2 * (mi_ss_left + mi_ss_right))
            set mi_ss_upper to _mi_list_set(mi_ss_upper, mi_ss_index, mi_ss_right)
            set mi_ss_slope_right to (ys[mi_ss_index + 1] - ys[mi_ss_index]) / mi_ss_right
            set mi_ss_slope_left to (ys[mi_ss_index] - ys[mi_ss_index - 1]) / mi_ss_left
            set mi_ss_rhs to _mi_list_set(mi_ss_rhs, mi_ss_index, _mi_require_result(6 * (mi_ss_slope_right - mi_ss_slope_left), "spline right-hand side"))
            set mi_ss_index to mi_ss_index + 1
        end
        set mi_ss_index to 1
        while mi_ss_index < mi_ss_n
            set mi_ss_prev_diag to mi_ss_diag[mi_ss_index - 1]
            if mi_ss_prev_diag is 0 then
                give back _mi_fail("singular system: zero diagonal while solving cubic spline")
            end
            set mi_ss_factor to mi_ss_lower[mi_ss_index] / mi_ss_prev_diag
            set mi_ss_diag to _mi_list_set(mi_ss_diag, mi_ss_index, _mi_require_result(mi_ss_diag[mi_ss_index] - mi_ss_factor * mi_ss_upper[mi_ss_index - 1], "spline pivot"))
            set mi_ss_rhs to _mi_list_set(mi_ss_rhs, mi_ss_index, _mi_require_result(mi_ss_rhs[mi_ss_index] - mi_ss_factor * mi_ss_rhs[mi_ss_index - 1], "spline elimination"))
            set mi_ss_index to mi_ss_index + 1
        end
        set mi_ss_last to mi_ss_n - 1
        if mi_ss_diag[mi_ss_last] is 0 then
            give back _mi_fail("singular system: zero diagonal while back-substituting cubic spline")
        end
        set mi_ss_m to _mi_list_set(mi_ss_m, mi_ss_last, _mi_require_result(mi_ss_rhs[mi_ss_last] / mi_ss_diag[mi_ss_last], "spline second derivative"))
        set mi_ss_index to mi_ss_last - 1
        while mi_ss_index >= 0
            if mi_ss_diag[mi_ss_index] is 0 then
                give back _mi_fail("singular system: zero diagonal while back-substituting cubic spline")
            end
            set mi_ss_next to (mi_ss_rhs[mi_ss_index] - mi_ss_upper[mi_ss_index] * mi_ss_m[mi_ss_index + 1]) / mi_ss_diag[mi_ss_index]
            set mi_ss_m to _mi_list_set(mi_ss_m, mi_ss_index, _mi_require_result(mi_ss_next, "spline second derivative"))
            set mi_ss_index to mi_ss_index - 1
        end
        give back mi_ss_m
    end

    to _mi_spline_value(xs, ys, second, x)
        set mi_sv_knot to _mi_exact_knot(xs, ys, x)
        if mi_sv_knot.found then
            give back mi_sv_knot.value
        end
        set mi_sv_slot to _mi_interval(xs, x)
        set mi_sv_x0 to xs[mi_sv_slot]
        set mi_sv_x1 to xs[mi_sv_slot + 1]
        set mi_sv_h to mi_sv_x1 - mi_sv_x0
        if mi_sv_h is 0 then
            give back _mi_fail("singular system: duplicate abscissa in spline interval")
        end
        set mi_sv_a to (mi_sv_x1 - x) / mi_sv_h
        set mi_sv_b to (x - mi_sv_x0) / mi_sv_h
        set mi_sv_term to (mi_sv_a * mi_sv_a * mi_sv_a - mi_sv_a) * second[mi_sv_slot] + (mi_sv_b * mi_sv_b * mi_sv_b - mi_sv_b) * second[mi_sv_slot + 1]
        set mi_sv_value to mi_sv_a * ys[mi_sv_slot] + mi_sv_b * ys[mi_sv_slot + 1] + mi_sv_term * mi_sv_h * mi_sv_h / 6
        give back _mi_require_result(mi_sv_value, "cubic spline interpolation")
    end

    to linear_interpolate(first, second, third, fourth)
        set mi_li_data to _mi_prepare(first, second, third, fourth)
        if not mi_li_data.has_target then
            give back {kind: "linear_interpolate", xs: mi_li_data.xs, ys: mi_li_data.ys, n: length(mi_li_data.xs)}
        end
        set mi_li_xs to mi_li_data.xs
        set mi_li_ys to mi_li_data.ys
        if is_list(mi_li_data.target) then
            set mi_li_out to []
            for each mi_li_item in mi_li_data.target
                set mi_li_out to push(mi_li_out, _mi_linear_value(mi_li_xs, mi_li_ys, _mi_require_number(mi_li_item, "x value")))
            end
            give back mi_li_out
        end
        give back _mi_linear_value(mi_li_xs, mi_li_ys, _mi_require_number(mi_li_data.target, "x value"))
    end

    to divided_differences(first, second, third, fourth)
        set mi_dd_data to _mi_prepare(first, second, third, fourth)
        if mi_dd_data.has_target then
            give back _mi_fail("divided_differences takes only data, not an evaluation target")
        end
        give back _mi_divided_coefficients(mi_dd_data.xs, mi_dd_data.ys)
    end

    to _mi_polynomial_at(xs, ys, coefficients, x)
        set mi_pa_knot to _mi_exact_knot(xs, ys, x)
        if mi_pa_knot.found then
            give back mi_pa_knot.value
        end
        give back _mi_polynomial_value(xs, coefficients, x)
    end

    to polynomial_interpolate(first, second, third, fourth)
        set mi_pi_data to _mi_prepare(first, second, third, fourth)
        set mi_pi_coeff to _mi_divided_coefficients(mi_pi_data.xs, mi_pi_data.ys)
        if not mi_pi_data.has_target then
            give back {kind: "polynomial_interpolate", xs: mi_pi_data.xs, ys: mi_pi_data.ys, coefficients: mi_pi_coeff, n: length(mi_pi_data.xs)}
        end
        set mi_pi_xs to mi_pi_data.xs
        set mi_pi_ys to mi_pi_data.ys
        if is_list(mi_pi_data.target) then
            set mi_pi_out to []
            for each mi_pi_item in mi_pi_data.target
                set mi_pi_out to push(mi_pi_out, _mi_polynomial_at(mi_pi_xs, mi_pi_ys, mi_pi_coeff, _mi_require_number(mi_pi_item, "x value")))
            end
            give back mi_pi_out
        end
        give back _mi_polynomial_at(mi_pi_xs, mi_pi_ys, mi_pi_coeff, _mi_require_number(mi_pi_data.target, "x value"))
    end

    to barycentric_interpolate(first, second, third, fourth)
        set mi_bi_data to _mi_prepare(first, second, third, fourth)
        set mi_bi_weights to _mi_barycentric_weights(mi_bi_data.xs)
        if not mi_bi_data.has_target then
            give back {kind: "barycentric_interpolate", xs: mi_bi_data.xs, ys: mi_bi_data.ys, weights: mi_bi_weights, n: length(mi_bi_data.xs)}
        end
        set mi_bi_xs to mi_bi_data.xs
        set mi_bi_ys to mi_bi_data.ys
        if is_list(mi_bi_data.target) then
            set mi_bi_out to []
            for each mi_bi_item in mi_bi_data.target
                set mi_bi_out to push(mi_bi_out, _mi_barycentric_value(mi_bi_xs, mi_bi_ys, mi_bi_weights, _mi_require_number(mi_bi_item, "x value")))
            end
            give back mi_bi_out
        end
        give back _mi_barycentric_value(mi_bi_xs, mi_bi_ys, mi_bi_weights, _mi_require_number(mi_bi_data.target, "x value"))
    end

    to cubic_spline(first, second, third, fourth)
        set mi_cs_data to _mi_prepare(first, second, third, fourth)
        set mi_cs_second to _mi_spline_second(mi_cs_data.xs, mi_cs_data.ys)
        if not mi_cs_data.has_target then
            give back {kind: "cubic_spline", xs: mi_cs_data.xs, ys: mi_cs_data.ys, second_derivatives: mi_cs_second, n: length(mi_cs_data.xs)}
        end
        set mi_cs_xs to mi_cs_data.xs
        set mi_cs_ys to mi_cs_data.ys
        if is_list(mi_cs_data.target) then
            set mi_cs_out to []
            for each mi_cs_item in mi_cs_data.target
                set mi_cs_out to push(mi_cs_out, _mi_spline_value(mi_cs_xs, mi_cs_ys, mi_cs_second, _mi_require_number(mi_cs_item, "x value")))
            end
            give back mi_cs_out
        end
        give back _mi_spline_value(mi_cs_xs, mi_cs_ys, mi_cs_second, _mi_require_number(mi_cs_data.target, "x value"))
    end

    to evaluate(model, x, extra, beyond)
        if extra is not nothing or beyond is not nothing then
            give back _mi_fail("evaluate takes only a model and an x value or list")
        end
        if not is_record(model) then
            give back _mi_fail("evaluate expects a model returned by an interpolation function")
        end
        if not _mi_has(model, "kind") then
            give back _mi_fail("evaluate expects a model with a kind field")
        end
        if model.kind is "linear_interpolate" then
            give back linear_interpolate(model, x)
        end
        if model.kind is "polynomial_interpolate" then
            give back polynomial_interpolate(model, x)
        end
        if model.kind is "barycentric_interpolate" then
            give back barycentric_interpolate(model, x)
        end
        if model.kind is "cubic_spline" then
            give back cubic_spline(model, x)
        end
        give back _mi_fail("unknown interpolation model kind: " + to_text(model.kind))
    end

    export all
end
