// Slice 3 malformed replacement-value and sign-guard tests.
//
// _mr_list_set and _mr_signed_add_limbs are directly reachable exported
// helpers, so they must reject malformed replacement limbs and malformed sign
// arguments instead of returning corrupt records. Valid calls keep the
// existing canonical helper behavior.
test "_mr_list_set rejects malformed replacement limb values"
    import math_rational to R
    set bad_values to [0 - 1, 0 - 67108864, 67108864, 67108863.5, 1.5, "1", nothing, yes, no, [1], {}, 9007199254740992]
    set failures to 0
    for each value in bad_values
        set caught to no
        try
            R._mr_list_set([0], 0, value)
        catch problem
            set caught to yes
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    set caught to no
    try
        R._mr_list_set([0], 0, 0 / 0)
    catch problem
        set caught to yes
    end
    if caught is not yes then
        set failures to failures + 1
    end
    set caught to no
    try
        R._mr_list_set([0], 0, 1 / 0)
    catch problem
        set caught to yes
    end
    if caught is not yes then
        set failures to failures + 1
    end
    set caught to no
    try
        R._mr_list_set([0], 0, 0 - 1 / 0)
    catch problem
        set caught to yes
    end
    if caught is not yes then
        set failures to failures + 1
    end
    expect failures to be 0
    expect R._mr_list_set([0], 0, 0) to be [0]
    expect R._mr_list_set([0], 0, 1) to be [1]
    expect R._mr_list_set([5, 0], 1, 67108863) to be [5, 67108863]
    expect R._mr_list_set([5, 0, 7], 1, 3) to be [5, 3, 7]
end
test "_mr_list_set still rejects malformed container and index inputs"
    import math_rational to R
    set bad_indexes to [nothing, yes, no, "0", {}, [], 0 - 1, 1.5, 2, 9007199254740992]
    set failures to 0
    for each index in bad_indexes
        set caught to no
        try
            R._mr_list_set([0, 1], index, 1)
        catch problem
            set caught to yes
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    for each values in [nothing, yes, "0", 0, {}, []]
        set caught to no
        try
            R._mr_list_set(values, 0, 1)
        catch problem
            set caught to yes
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    expect failures to be 0
end
test "_mr_signed_add_limbs rejects malformed signs in both positions"
    import math_rational to R
    set bad_signs to [0, 2, 0 - 2, 1.5, "1", nothing, yes, no, [1], {}, 9007199254740992]
    set failures to 0
    for each sign in bad_signs
        set caught to no
        try
            R._mr_signed_add_limbs([1], sign, [2], 1)
        catch problem
            set caught to yes
        end
        if caught is not yes then
            set failures to failures + 1
        end
        set caught to no
        try
            R._mr_signed_add_limbs([1], 1, [2], sign)
        catch problem
            set caught to yes
        end
        if caught is not yes then
            set failures to failures + 1
        end
        set caught to no
        try
            R._mr_signed_add_limbs([2], sign, [2], sign)
        catch problem
            set caught to yes
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    set caught to no
    try
        R._mr_signed_add_limbs([1], 0 / 0, [2], 1)
    catch problem
        set caught to yes
    end
    if caught is not yes then
        set failures to failures + 1
    end
    set caught to no
    try
        R._mr_signed_add_limbs([1], 1, [2], 1 / 0)
    catch problem
        set caught to yes
    end
    if caught is not yes then
        set failures to failures + 1
    end
    expect failures to be 0
end
test "_mr_signed_add_limbs keeps canonical results for valid signs"
    import math_rational to R
    set same to R._mr_signed_add_limbs([3], 1, [4], 1)
    expect same.limbs to be [7]
    expect same.sign to be 1
    set cancel to R._mr_signed_add_limbs([3], 1, [3], 0 - 1)
    expect cancel.limbs to be [0]
    expect cancel.sign to be 1
    set positive to R._mr_signed_add_limbs([5], 1, [2], 0 - 1)
    expect positive.limbs to be [3]
    expect positive.sign to be 1
    set negative to R._mr_signed_add_limbs([5], 0 - 1, [2], 1)
    expect negative.limbs to be [3]
    expect negative.sign to be 0 - 1
    set both_negative to R._mr_signed_add_limbs([5], 0 - 1, [2], 0 - 1)
    expect both_negative.limbs to be [7]
    expect both_negative.sign to be 0 - 1
end
test "checked divide helper rejects malformed dividends"
    import math_rational to R
    set bad_dividends to [nothing, yes, "1", 0, {}, [], [nothing], [-1], [1.5], [67108864]]
    set failures to 0
    for each dividend in bad_dividends
        set caught to no
        try
            R._mr_udigits_divmod_by_number(dividend, 3)
        catch problem
            set caught to yes
        end
        if caught is not yes then
            set failures to failures + 1
        end
    end
    expect failures to be 0
    set parts to R._mr_udigits_divmod_by_number([10], 3)
    expect parts.quotient to be [3]
    expect parts.remainder to be 1
end
