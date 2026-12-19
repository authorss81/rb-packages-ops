// math_linear_regression — pure Redblue ordinary least squares.
//
// The public API fits y = slope * x + intercept from separate x/y lists, a
// list of points, or a record of x/y lists. Models expose slope/intercept and
// the m/b aliases, prediction works on scalars, point records, and lists, and
// r_squared implements 1 - SS_res / SS_tot.
//
// Hardening:
//   * Every coordinate and model coefficient is checked for finiteness, so a
//     non-finite value can never silently poison a fit or prediction.
//   * The fit uses an origin shift plus component scaling before squaring, so
//     large offsets and large magnitudes do not overflow the variance sums.
//   * r_squared is scale invariant and accumulates normalized residuals and
//     deviations, keeping huge and tiny datasets in range.
//   * Malformed shapes, mismatched lengths, too few points, constant x, and
//     invalid models fail through Redblue's normal assert/try/catch path.
//
// Ported conventions:
//   simple-statistics linearRegression / rSquared   ISC
//     https://github.com/simple-statistics/simple-statistics
//   numpy.polyfit least-squares semantics           BSD-3-Clause
//     https://github.com/numpy/numpy
// This is an original pure Redblue implementation with no FFI or C shim.
module math_linear_regression
    constant LR_EPSILON to 0.000000000001

    to _lr_fail(message)
        assert(no, "math_linear_regression: " + message)
        give back nothing
    end

    to _lr_is_finite(value)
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

    to _lr_has(record, field)
        if not is_record(record) then
            give back no
        end
        if contains(keys(record), field) then
            give back yes
        end
        give back no
    end

    to _lr_require_number(value, label)
        if not _lr_is_finite(value) then
            give back _lr_fail(label + " must be a finite number")
        end
        give back value
    end

    to _lr_require_result(value, label)
        if not _lr_is_finite(value) then
            give back _lr_fail(label + " is not finite")
        end
        give back value
    end

    to _lr_number_list(values, label)
        if not is_list(values) then
            give back _lr_fail(label + " must be a list")
        end
        set lr_nl_out to []
        for each lr_nl_item in values
            set lr_nl_out to push(lr_nl_out, _lr_require_number(lr_nl_item, label + " item"))
        end
        give back lr_nl_out
    end

    to _lr_is_point(value)
        if is_list(value) then
            if length(value) is not 2 then
                give back no
            end
            if not _lr_is_finite(value[0]) then
                give back no
            end
            if not _lr_is_finite(value[1]) then
                give back no
            end
            give back yes
        end
        if is_record(value) then
            if not _lr_has(value, "x") then
                give back no
            end
            if not _lr_has(value, "y") then
                give back no
            end
            if not _lr_is_finite(value.x) then
                give back no
            end
            if not _lr_is_finite(value.y) then
                give back no
            end
            give back yes
        end
        give back no
    end

    to _lr_point(value)
        if is_list(value) then
            if length(value) is not 2 then
                give back _lr_fail("a point list must have exactly x and y")
            end
            give back {x: _lr_require_number(value[0], "point x"), y: _lr_require_number(value[1], "point y")}
        end
        if is_record(value) then
            if _lr_has(value, "x") and _lr_has(value, "y") then
                give back {x: _lr_require_number(value.x, "point x"), y: _lr_require_number(value.y, "point y")}
            end
        end
        give back _lr_fail("each point must be [x, y] or a record with numeric x and y")
    end

    to _lr_has_points(values)
        if not is_list(values) then
            give back no
        end
        if length(values) is 0 then
            give back no
        end
        for each lr_hp_item in values
            if not _lr_is_point(lr_hp_item) then
                give back no
            end
        end
        give back yes
    end

    to _lr_unpack(xs, ys)
        set lr_up_first to xs
        set lr_up_second to ys
        if ys is nothing and is_record(xs) then
            if _lr_has(xs, "xs") and _lr_has(xs, "ys") then
                set lr_up_first to xs.xs
                set lr_up_second to xs.ys
            else
                if _lr_has(xs, "x") and _lr_has(xs, "y") and is_list(xs.x) and is_list(xs.y) then
                    set lr_up_first to xs.x
                    set lr_up_second to xs.y
                else
                    if _lr_has(xs, "points") then
                        set lr_up_first to xs.points
                        set lr_up_second to nothing
                    else
                        give back _lr_fail("expected lists of x and y values or a list of points")
                    end
                end
            end
        end
        if lr_up_second is nothing then
            if not is_list(lr_up_first) then
                give back _lr_fail("expected a list of points or two lists of values")
            end
            if length(lr_up_first) < 2 then
                give back _lr_fail("at least two points are required")
            end
            set lr_up_x to []
            set lr_up_y to []
            for each lr_up_item in lr_up_first
                set lr_up_point to _lr_point(lr_up_item)
                set lr_up_x to push(lr_up_x, lr_up_point.x)
                set lr_up_y to push(lr_up_y, lr_up_point.y)
            end
            give back {xs: lr_up_x, ys: lr_up_y}
        end
        if not is_list(lr_up_first) then
            give back _lr_fail("x values must be a list")
        end
        if not is_list(lr_up_second) then
            give back _lr_fail("y values must be a list")
        end
        if length(lr_up_first) is not length(lr_up_second) then
            give back _lr_fail("x and y values must have the same length")
        end
        if length(lr_up_first) < 2 then
            give back _lr_fail("at least two points are required")
        end
        give back {xs: _lr_number_list(lr_up_first, "x values"), ys: _lr_number_list(lr_up_second, "y values")}
    end

    to _lr_is_model(value)
        if is_record(value) then
            if _lr_has(value, "slope") and _lr_has(value, "intercept") then
                give back yes
            end
            if _lr_has(value, "m") and _lr_has(value, "b") then
                give back yes
            end
            give back no
        end
        if is_list(value) then
            if length(value) is not 2 then
                give back no
            end
            if not _lr_is_finite(value[0]) then
                give back no
            end
            if not _lr_is_finite(value[1]) then
                give back no
            end
            give back yes
        end
        give back no
    end

    to _lr_model(value)
        if is_record(value) then
            if _lr_has(value, "slope") and _lr_has(value, "intercept") then
                give back {slope: _lr_require_number(value.slope, "slope"), intercept: _lr_require_number(value.intercept, "intercept")}
            end
            if _lr_has(value, "m") and _lr_has(value, "b") then
                give back {slope: _lr_require_number(value.m, "slope"), intercept: _lr_require_number(value.b, "intercept")}
            end
            give back _lr_fail("a model needs slope and intercept fields")
        end
        if is_list(value) then
            if length(value) is 2 then
                give back {slope: _lr_require_number(value[0], "slope"), intercept: _lr_require_number(value[1], "intercept")}
            end
            give back _lr_fail("a model list must have exactly slope and intercept")
        end
        give back _lr_fail("expected a fitted model")
    end

    to _lr_apply_x(slope, intercept, x_value)
        set lr_ax_x to _lr_require_number(x_value, "x value")
        give back _lr_require_result(slope * lr_ax_x + intercept, "prediction")
    end

    to _lr_apply(slope, intercept, value)
        if is_list(value) then
            set lr_ap_out to []
            for each lr_ap_item in value
                if _lr_is_finite(lr_ap_item) then
                    set lr_ap_out to push(lr_ap_out, _lr_require_result(slope * lr_ap_item + intercept, "prediction"))
                else
                    set lr_ap_point to _lr_point(lr_ap_item)
                    set lr_ap_out to push(lr_ap_out, _lr_apply_x(slope, intercept, lr_ap_point.x))
                end
            end
            give back lr_ap_out
        end
        if is_record(value) then
            if _lr_has(value, "x") then
                give back _lr_apply_x(slope, intercept, value.x)
            end
        end
        give back _lr_apply_x(slope, intercept, value)
    end

    to _lr_r2(actual, predicted)
        if not is_list(actual) then
            give back _lr_fail("actual values must be a list")
        end
        if not is_list(predicted) then
            give back _lr_fail("predicted values must be a list")
        end
        if length(actual) is not length(predicted) then
            give back _lr_fail("actual and predicted values must have the same length")
        end
        if length(actual) < 2 then
            give back _lr_fail("at least two values are required")
        end
        set lr_r2_n to length(actual)
        set lr_r2_origin to _lr_require_number(actual[0], "actual value")
        set lr_r2_scale to 0
        set lr_r2_index to 0
        while lr_r2_index < lr_r2_n
            set lr_r2_actual to _lr_require_number(actual[lr_r2_index], "actual value")
            set lr_r2_predicted to _lr_require_number(predicted[lr_r2_index], "predicted value")
            set lr_r2_deviation to lr_r2_actual - lr_r2_origin
            set lr_r2_residual to lr_r2_actual - lr_r2_predicted
            if math.abs(lr_r2_deviation) > lr_r2_scale then
                set lr_r2_scale to math.abs(lr_r2_deviation)
            end
            if math.abs(lr_r2_residual) > lr_r2_scale then
                set lr_r2_scale to math.abs(lr_r2_residual)
            end
            set lr_r2_index to lr_r2_index + 1
        end
        if not _lr_is_finite(lr_r2_scale) then
            give back _lr_fail("r_squared values are too far apart")
        end
        if lr_r2_scale is 0 then
            give back 1
        end
        set lr_r2_sum_deviation to 0
        set lr_r2_index to 0
        while lr_r2_index < lr_r2_n
            set lr_r2_actual to _lr_require_number(actual[lr_r2_index], "actual value")
            set lr_r2_sum_deviation to lr_r2_sum_deviation + (lr_r2_actual - lr_r2_origin) / lr_r2_scale
            set lr_r2_index to lr_r2_index + 1
        end
        set lr_r2_mean to _lr_require_result(lr_r2_sum_deviation / lr_r2_n, "r_squared mean")
        set lr_r2_ss_res to 0
        set lr_r2_ss_tot to 0
        set lr_r2_index to 0
        while lr_r2_index < lr_r2_n
            set lr_r2_actual to _lr_require_number(actual[lr_r2_index], "actual value")
            set lr_r2_predicted to _lr_require_number(predicted[lr_r2_index], "predicted value")
            set lr_r2_residual to (lr_r2_actual - lr_r2_predicted) / lr_r2_scale
            set lr_r2_deviation to (lr_r2_actual - lr_r2_origin) / lr_r2_scale - lr_r2_mean
            set lr_r2_ss_res to lr_r2_ss_res + lr_r2_residual * lr_r2_residual
            set lr_r2_ss_tot to lr_r2_ss_tot + lr_r2_deviation * lr_r2_deviation
            set lr_r2_index to lr_r2_index + 1
        end
        if lr_r2_ss_tot is 0 then
            if lr_r2_ss_res is 0 then
                give back 1
            end
            give back 0
        end
        set lr_r2_value to _lr_require_result(1 - lr_r2_ss_res / lr_r2_ss_tot, "r_squared")
        if math.abs(lr_r2_value - 1) < LR_EPSILON then
            give back 1
        end
        if math.abs(lr_r2_value) < LR_EPSILON then
            give back 0
        end
        give back lr_r2_value
    end

    to _lr_fit_data(xs, ys)
        if not is_list(xs) then
            give back _lr_fail("x values must be a list")
        end
        if not is_list(ys) then
            give back _lr_fail("y values must be a list")
        end
        if length(xs) is not length(ys) then
            give back _lr_fail("x and y values must have the same length")
        end
        set lr_fd_n to length(xs)
        if lr_fd_n < 2 then
            give back _lr_fail("at least two points are required")
        end
        set lr_fd_index to 0
        while lr_fd_index < lr_fd_n
            _lr_require_number(xs[lr_fd_index], "x value")
            _lr_require_number(ys[lr_fd_index], "y value")
            set lr_fd_index to lr_fd_index + 1
        end
        set lr_fd_x0 to xs[0]
        set lr_fd_y0 to ys[0]
        set lr_fd_max_dx to 0
        set lr_fd_max_dy to 0
        set lr_fd_index to 0
        while lr_fd_index < lr_fd_n
            set lr_fd_dx to xs[lr_fd_index] - lr_fd_x0
            set lr_fd_dy to ys[lr_fd_index] - lr_fd_y0
            if math.abs(lr_fd_dx) > lr_fd_max_dx then
                set lr_fd_max_dx to math.abs(lr_fd_dx)
            end
            if math.abs(lr_fd_dy) > lr_fd_max_dy then
                set lr_fd_max_dy to math.abs(lr_fd_dy)
            end
            set lr_fd_index to lr_fd_index + 1
        end
        if not _lr_is_finite(lr_fd_max_dx) then
            give back _lr_fail("x values are too far apart to fit")
        end
        if not _lr_is_finite(lr_fd_max_dy) then
            give back _lr_fail("y values are too far apart to fit")
        end
        if lr_fd_max_dx is 0 then
            give back _lr_fail("cannot fit a line when all x values are equal")
        end
        set lr_fd_sum_u to 0
        set lr_fd_sum_v to 0
        set lr_fd_index to 0
        while lr_fd_index < lr_fd_n
            set lr_fd_u to (xs[lr_fd_index] - lr_fd_x0) / lr_fd_max_dx
            set lr_fd_v to 0
            if lr_fd_max_dy is not 0 then
                set lr_fd_v to (ys[lr_fd_index] - lr_fd_y0) / lr_fd_max_dy
            end
            set lr_fd_sum_u to lr_fd_sum_u + lr_fd_u
            set lr_fd_sum_v to lr_fd_sum_v + lr_fd_v
            set lr_fd_index to lr_fd_index + 1
        end
        set lr_fd_mean_u to lr_fd_sum_u / lr_fd_n
        set lr_fd_mean_v to lr_fd_sum_v / lr_fd_n
        set lr_fd_variance to 0
        set lr_fd_covariance to 0
        set lr_fd_index to 0
        while lr_fd_index < lr_fd_n
            set lr_fd_u to (xs[lr_fd_index] - lr_fd_x0) / lr_fd_max_dx - lr_fd_mean_u
            set lr_fd_v to 0
            if lr_fd_max_dy is not 0 then
                set lr_fd_v to (ys[lr_fd_index] - lr_fd_y0) / lr_fd_max_dy - lr_fd_mean_v
            end
            set lr_fd_variance to lr_fd_variance + lr_fd_u * lr_fd_u
            set lr_fd_covariance to lr_fd_covariance + lr_fd_u * lr_fd_v
            set lr_fd_index to lr_fd_index + 1
        end
        if not _lr_is_finite(lr_fd_variance) then
            give back _lr_fail("x spread is too large to fit")
        end
        if not _lr_is_finite(lr_fd_covariance) then
            give back _lr_fail("y spread is too large to fit")
        end
        if lr_fd_variance <= 0 then
            give back _lr_fail("cannot fit a line when all x values are equal")
        end
        set lr_fd_slope to 0
        if lr_fd_max_dy is not 0 then
            set lr_fd_slope to (lr_fd_covariance / lr_fd_variance) * lr_fd_max_dy / lr_fd_max_dx
        end
        set lr_fd_mean_x to _lr_require_result(lr_fd_x0 + lr_fd_max_dx * lr_fd_mean_u, "mean x")
        set lr_fd_mean_y to _lr_require_result(lr_fd_y0 + lr_fd_max_dy * lr_fd_mean_v, "mean y")
        set lr_fd_intercept to lr_fd_mean_y - lr_fd_slope * lr_fd_mean_x
        set lr_fd_slope to _lr_require_result(lr_fd_slope, "slope")
        set lr_fd_intercept to _lr_require_result(lr_fd_intercept, "intercept")
        set lr_fd_predicted to []
        set lr_fd_index to 0
        while lr_fd_index < lr_fd_n
            set lr_fd_prediction to lr_fd_slope * xs[lr_fd_index] + lr_fd_intercept
            set lr_fd_predicted to push(lr_fd_predicted, _lr_require_result(lr_fd_prediction, "prediction"))
            set lr_fd_index to lr_fd_index + 1
        end
        set lr_fd_r2 to _lr_r2(ys, lr_fd_predicted)
        if lr_fd_r2 > 1 then
            set lr_fd_r2 to 1
        end
        if lr_fd_r2 < 0 then
            set lr_fd_r2 to 0
        end
        give back {slope: lr_fd_slope, intercept: lr_fd_intercept, m: lr_fd_slope, b: lr_fd_intercept, n: lr_fd_n, mean_x: lr_fd_mean_x, mean_y: lr_fd_mean_y, x_mean: lr_fd_mean_x, y_mean: lr_fd_mean_y, r_squared: lr_fd_r2, r2: lr_fd_r2, xs: xs, ys: ys, predicted: lr_fd_predicted}
    end

    to fit_linear(xs, ys, extra, beyond)
        if extra is not nothing or beyond is not nothing then
            give back _lr_fail("fit_linear takes at most two arguments")
        end
        set lr_fit_data to _lr_unpack(xs, ys)
        give back _lr_fit_data(lr_fit_data.xs, lr_fit_data.ys)
    end

    to slope_intercept(xs, ys, extra, beyond)
        if extra is not nothing or beyond is not nothing then
            give back _lr_fail("slope_intercept takes at most two arguments")
        end
        set lr_si_data to _lr_unpack(xs, ys)
        give back _lr_fit_data(lr_si_data.xs, lr_si_data.ys)
    end

    to predict(model, x, extra, beyond)
        if beyond is not nothing then
            give back _lr_fail("predict takes at most three arguments")
        end
        if is_number(model) then
            if extra is nothing then
                give back _lr_fail("predict(slope, intercept, x) needs an x value")
            end
            set lr_pr_slope to _lr_require_number(model, "slope")
            set lr_pr_intercept to _lr_require_number(x, "intercept")
            give back _lr_apply(lr_pr_slope, lr_pr_intercept, extra)
        end
        if extra is not nothing then
            give back _lr_fail("predict with a model takes only one x value")
        end
        set lr_pr_model to _lr_model(model)
        give back _lr_apply(lr_pr_model.slope, lr_pr_model.intercept, x)
    end

    to r_squared(first, second, third, beyond)
        if beyond is not nothing then
            give back _lr_fail("r_squared takes at most three arguments")
        end
        if third is not nothing then
            if is_record(first) and _lr_is_model(first) then
                set lr_rs_model to _lr_model(first)
                if _lr_has(first, "r_squared") and _lr_has(first, "xs") and _lr_has(first, "ys") then
                    if second is first.xs and third is first.ys then
                        give back _lr_require_number(first.r_squared, "r_squared")
                    end
                end
                set lr_rs_data to _lr_unpack(second, third)
                set lr_rs_predicted to _lr_apply(lr_rs_model.slope, lr_rs_model.intercept, lr_rs_data.xs)
                give back _lr_r2(lr_rs_data.ys, lr_rs_predicted)
            end
            give back _lr_fail("r_squared with three arguments needs a fitted model, x values, and y values")
        end
        if second is nothing then
            if _lr_is_model(first) then
                set lr_rs_model to _lr_model(first)
                if is_record(first) then
                    if _lr_has(first, "r_squared") then
                        give back _lr_require_number(first.r_squared, "r_squared")
                    end
                    if _lr_has(first, "ys") and _lr_has(first, "predicted") then
                        give back _lr_r2(first.ys, first.predicted)
                    end
                    if _lr_has(first, "xs") and _lr_has(first, "ys") then
                        set lr_rs_data to _lr_unpack(first.xs, first.ys)
                        set lr_rs_predicted to _lr_apply(lr_rs_model.slope, lr_rs_model.intercept, lr_rs_data.xs)
                        give back _lr_r2(lr_rs_data.ys, lr_rs_predicted)
                    end
                end
            end
            give back _lr_fail("r_squared needs actual and predicted values or a fitted model")
        end
        if is_record(first) and _lr_is_model(first) then
            set lr_rs_model to _lr_model(first)
            if _lr_has(first, "r_squared") and _lr_has(first, "ys") then
                if second is first.ys then
                    give back _lr_require_number(first.r_squared, "r_squared")
                end
            end
            if is_list(second) and _lr_has_points(second) then
                set lr_rs_data to _lr_unpack(second, nothing)
                set lr_rs_predicted to _lr_apply(lr_rs_model.slope, lr_rs_model.intercept, lr_rs_data.xs)
                give back _lr_r2(lr_rs_data.ys, lr_rs_predicted)
            end
            if _lr_has(first, "predicted") and is_list(second) then
                give back _lr_r2(second, first.predicted)
            end
            if _lr_has(first, "ys") and is_list(second) then
                set lr_rs_predicted to _lr_apply(lr_rs_model.slope, lr_rs_model.intercept, second)
                give back _lr_r2(first.ys, lr_rs_predicted)
            end
            give back _lr_fail("r_squared could not use the supplied model")
        end
        give back _lr_r2(first, second)
    end

    to slope(model, extra, beyond)
        if extra is not nothing or beyond is not nothing then
            give back _lr_fail("slope takes only one model argument")
        end
        set lr_s_model to _lr_model(model)
        give back lr_s_model.slope
    end

    to intercept(model, extra, beyond)
        if extra is not nothing or beyond is not nothing then
            give back _lr_fail("intercept takes only one model argument")
        end
        set lr_i_model to _lr_model(model)
        give back lr_i_model.intercept
    end

    export all
end
