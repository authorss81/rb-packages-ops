test "fit_linear finds a perfect positive line"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3], [2, 4, 6])
    expect model.slope to be 2
    expect model.intercept to be 0
    expect model.n to be 3
end
test "fit_linear exposes slope and intercept aliases"
    import math_linear_regression to L
    set model to L.fit_linear([0, 1, 2, 3], [1, 3, 5, 7])
    expect model.m to be model.slope
    expect model.b to be model.intercept
    expect model.slope to be 2
    expect model.intercept to be 1
end
test "fit_linear finds a perfect negative line"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3, 4], [9, 7, 5, 3])
    expect model.slope to be -2
    expect model.intercept to be 11
end
test "fit_linear computes a fractional slope and intercept"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3, 4, 5], [2, 4, 5, 4, 5])
    expect math.abs(model.slope - 0.6) < 0.000000001 to be yes
    expect math.abs(model.intercept - 2.2) < 0.000000001 to be yes
    expect math.abs(model.r_squared - 0.6) < 0.000000001 to be yes
    expect math.abs(model.r2 - model.r_squared) < 0.000000001 to be yes
end
test "fit_linear accepts a list of point lists"
    import math_linear_regression to L
    set model to L.fit_linear([[1, 2], [2, 4], [3, 6]])
    expect model.slope to be 2
    expect model.intercept to be 0
end
test "fit_linear accepts a list of point records"
    import math_linear_regression to L
    set model to L.fit_linear([{x: 1, y: 3}, {x: 2, y: 5}, {x: 3, y: 7}])
    expect model.slope to be 2
    expect model.intercept to be 1
end
test "fit_linear accepts a record of x and y lists"
    import math_linear_regression to L
    set model to L.fit_linear({xs: [1, 2, 3], ys: [4, 6, 8]})
    expect model.slope to be 2
    expect model.intercept to be 2
    set short to L.fit_linear({x: [0, 1], y: [5, 6]})
    expect short.slope to be 1
    expect short.intercept to be 5
end
test "fit_linear works with exactly two points"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2], [3, 5])
    expect model.slope to be 2
    expect model.intercept to be 1
    expect model.r_squared to be 1
end
test "fit_linear handles large x values without losing the line"
    import math_linear_regression to L
    set model to L.fit_linear([1000000000, 1000000001, 1000000002], [2000000001, 2000000003, 2000000005])
    expect math.abs(model.slope - 2) < 0.000000001 to be yes
    expect math.abs(model.intercept - 1) < 0.000000001 to be yes
end
test "slope_intercept returns the fitted coefficients"
    import math_linear_regression to L
    set model to L.slope_intercept([1, 2, 3], [2, 4, 6])
    expect model.slope to be 2
    expect model.intercept to be 0
end
test "slope_intercept accepts a list of points"
    import math_linear_regression to L
    set model to L.slope_intercept([{x: 0, y: 4}, {x: 2, y: 8}, {x: 4, y: 12}])
    expect model.slope to be 2
    expect model.intercept to be 4
end
test "predict evaluates the fitted line at a scalar"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3], [2, 4, 6])
    expect L.predict(model, 4) to be 8
    expect L.predict(model, 0) to be 0
    expect L.predict(model, -1) to be -2
end
test "predict evaluates a list of x values"
    import math_linear_regression to L
    set model to L.fit_linear([0, 1, 2], [1, 3, 5])
    expect L.predict(model, [0, 1, 2, 3]) to be [1, 3, 5, 7]
end
test "predict accepts point records in the input list"
    import math_linear_regression to L
    set model to L.fit_linear([0, 1, 2], [1, 3, 5])
    expect L.predict(model, [{x: 3, y: 0}, {x: 4, y: 0}]) to be [7, 9]
end
test "predict accepts a slope and intercept triple"
    import math_linear_regression to L
    expect L.predict(2, 1, 5) to be 11
    expect L.predict(2, 1, [1, 2, 3]) to be [3, 5, 7]
end
test "predict accepts a slope intercept pair"
    import math_linear_regression to L
    expect L.predict([2, 1], 5) to be 11
    expect L.predict({m: 3, b: -1}, 2) to be 5
end
test "r_squared is one for a perfect fit"
    import math_linear_regression to L
    expect L.r_squared([2, 4, 6], [2, 4, 6]) to be 1
    expect L.r_squared([-1, 0, 1], [-1, 0, 1]) to be 1
end
test "r_squared matches the coefficient of determination for a known case"
    import math_linear_regression to L
    set value to L.r_squared([3, -0.5, 2, 7], [2.5, 0, 2, 8])
    expect math.abs(value - 0.9486081370449679) < 0.000000001 to be yes
end
test "r_squared can be computed from a fitted model"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3, 4, 5], [2, 4, 5, 4, 5])
    expect math.abs(L.r_squared(model) - 0.6) < 0.000000001 to be yes
    expect math.abs(L.r_squared(model, [2, 4, 5, 4, 5]) - 0.6) < 0.000000001 to be yes
end
test "r_squared accepts a model with x and y values"
    import math_linear_regression to L
    set model to L.fit_linear([0, 1, 2, 3], [1, 3, 5, 7])
    expect L.r_squared(model, [0, 1, 2, 3], [1, 3, 5, 7]) to be 1
end
test "r_squared handles constant actual values"
    import math_linear_regression to L
    expect L.r_squared([4, 4, 4], [4, 4, 4]) to be 1
    expect L.r_squared([5, 5, 5], [4, 5, 6]) to be 0
end
test "a constant y value gives a flat line"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3], [4, 4, 4])
    expect model.slope to be 0
    expect model.intercept to be 4
    expect model.r_squared to be 1
end
test "fit_linear rejects a single point"
    import math_linear_regression to L
    set caught to no
    try
        L.fit_linear([1], [2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "fit_linear rejects empty input"
    import math_linear_regression to L
    set caught to no
    try
        L.fit_linear([], [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "fit_linear rejects unmatched list lengths"
    import math_linear_regression to L
    set caught to no
    try
        L.fit_linear([1, 2, 3], [4, 5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "fit_linear rejects a zero variance x sequence"
    import math_linear_regression to L
    set caught to no
    try
        L.fit_linear([2, 2, 2], [1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "fit_linear rejects non-numeric values"
    import math_linear_regression to L
    set caught to no
    try
        L.fit_linear([1, "two", 3], [2, 4, 6])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "fit_linear rejects a non-list argument"
    import math_linear_regression to L
    set caught to no
    try
        L.fit_linear(42, [2, 4, 6])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "fit_linear rejects malformed points"
    import math_linear_regression to L
    set caught to no
    try
        L.fit_linear([[1, 2, 3], [2, 4, 6]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "fit_linear rejects points with a non-numeric coordinate"
    import math_linear_regression to L
    set caught to no
    try
        L.fit_linear([[1, 2], [2, "four"]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "predict rejects an invalid model"
    import math_linear_regression to L
    set caught to no
    try
        L.predict({slope: 1}, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "predict rejects a non-numeric x value"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3], [2, 4, 6])
    set caught to no
    try
        L.predict(model, "four")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "predict requires an x value for the slope intercept form"
    import math_linear_regression to L
    set caught to no
    try
        L.predict(2, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "r_squared rejects unmatched list lengths"
    import math_linear_regression to L
    set caught to no
    try
        L.r_squared([1, 2, 3], [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "r_squared rejects too few values"
    import math_linear_regression to L
    set caught to no
    try
        L.r_squared([1], [1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "r_squared rejects non-numeric values"
    import math_linear_regression to L
    set caught to no
    try
        L.r_squared([1, 2, 3], [1, "two", 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "r_squared rejects a malformed model"
    import math_linear_regression to L
    set caught to no
    try
        L.r_squared({slope: 1}, [1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "r_squared rejects missing arguments"
    import math_linear_regression to L
    set caught to no
    try
        L.r_squared([1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "slope and intercept helpers read a model"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3], [2, 4, 6])
    expect L.slope(model) to be 2
    expect L.intercept(model) to be 0
end
test "the required functions work together"
    import math_linear_regression to L
    set model to L.fit_linear([1, 2, 3, 4, 5], [2, 4, 5, 4, 5])
    set coefficients to L.slope_intercept([1, 2, 3, 4, 5], [2, 4, 5, 4, 5])
    set prediction to L.predict(model, 6)
    set score to L.r_squared(model)
    expect math.abs(coefficients.slope - model.slope) < 0.000000001 to be yes
    expect math.abs(coefficients.intercept - model.intercept) < 0.000000001 to be yes
    expect math.abs(prediction - 5.8) < 0.000000001 to be yes
    expect math.abs(score - 0.6) < 0.000000001 to be yes
end
