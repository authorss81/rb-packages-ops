// Tests for the ai_activations package.
test "relu returns positive inputs unchanged"
    import ai_activations to A
    expect A.relu(3) to be 3
    expect A.relu(0.25) to be 0.25
    expect A.relu(1000000) to be 1000000
end
test "relu clamps negative inputs and zero to zero"
    import ai_activations to A
    expect A.relu(-3) to be 0
    expect A.relu(-0.0001) to be 0
    expect A.relu(0) to be 0
end
test "relu applies elementwise to a vector"
    import ai_activations to A
    expect A.relu([-2, 0, 4]) to be [0, 0, 4]
    expect A.relu([1.5, -1.5]) to be [1.5, 0]
end
test "relu does not modify its input vector"
    import ai_activations to A
    set values to [-2, 0, 4]
    set activated to A.relu(values)
    expect values to be [-2, 0, 4]
    expect activated to be [0, 0, 4]
end
test "relu rejects non-numeric and empty inputs"
    import ai_activations to A
    set text_caught to no
    set empty_caught to no
    set mixed_caught to no
    set nothing_caught to no
    try
        A.relu("three")
    catch problem
        set text_caught to yes
    end
    try
        A.relu([])
    catch problem
        set empty_caught to yes
    end
    try
        A.relu([1, "2"])
    catch problem
        set mixed_caught to yes
    end
    try
        A.relu(nothing)
    catch problem
        set nothing_caught to yes
    end
    expect text_caught to be yes
    expect empty_caught to be yes
    expect mixed_caught to be yes
    expect nothing_caught to be yes
end
test "leaky_relu uses the default 0.01 slope"
    import ai_activations to A
    expect A.leaky_relu(2) to be 2
    expect A.leaky_relu(0) to be 0
    expect math.abs(A.leaky_relu(-2) - -0.02) < 0.000000000001 to be yes
    expect math.abs(A.leaky_relu(-100) - -1) < 0.000000000001 to be yes
end
test "leaky_relu accepts a custom slope"
    import ai_activations to A
    expect A.leaky_relu(4, 0.2) to be 4
    expect math.abs(A.leaky_relu(-4, 0.2) - -0.8) < 0.000000000001 to be yes
    expect math.abs(A.leaky_relu(-1, 0.5) - -0.5) < 0.000000000001 to be yes
end
test "leaky_relu applies elementwise to a vector"
    import ai_activations to A
    set activated to A.leaky_relu([-2, 3], 0.1)
    expect length(activated) to be 2
    expect math.abs(activated[0] - -0.2) < 0.000000000001 to be yes
    expect activated[1] to be 3
end
test "leaky_relu with a zero slope matches relu"
    import ai_activations to A
    expect A.leaky_relu(-5, 0) to be 0
    expect A.leaky_relu([-5, 5], 0) to be [0, 5]
end
test "leaky_relu rejects invalid slopes and inputs"
    import ai_activations to A
    set text_caught to no
    set negative_caught to no
    set input_caught to no
    set empty_caught to no
    try
        A.leaky_relu(-2, "slope")
    catch problem
        set text_caught to yes
    end
    try
        A.leaky_relu(-2, -0.5)
    catch problem
        set negative_caught to yes
    end
    try
        A.leaky_relu("two")
    catch problem
        set input_caught to yes
    end
    try
        A.leaky_relu([])
    catch problem
        set empty_caught to yes
    end
    expect text_caught to be yes
    expect negative_caught to be yes
    expect input_caught to be yes
    expect empty_caught to be yes
end
test "leaky_relu rejects finite inputs whose scaled result would overflow"
    import math to M
    import ai_activations to A
    set big to M.pow(10, 308)
    set scalar_caught to no
    set vector_caught to no
    set helper_caught to no
    try
        A.leaky_relu(- big, big)
    catch problem
        set scalar_caught to yes
    end
    try
        A.leaky_relu([- big, -1], big)
    catch problem
        set vector_caught to yes
    end
    try
        A._aa_activate_scalar(- big, "leaky_relu", big)
    catch problem
        set helper_caught to yes
    end
    expect scalar_caught to be yes
    expect vector_caught to be yes
    expect helper_caught to be yes
    expect A._aa_leaky_scale(- big, big) to be nothing
    expect math.abs(A._aa_leaky_scale(-2, 0.1) - -0.2) < 0.000000000001 to be yes
    expect A._aa_leaky_scale(-1, big) to be - big
    expect A._aa_leaky_scale(0, big) to be 0
    expect A.leaky_relu(big, big) to be big
    expect A.leaky_relu(- big, 0) to be 0
    set accepted to A.leaky_relu([-2, 3], 0.1)
    expect length(accepted) to be 2
    expect math.abs(accepted[0] - -0.2) < 0.000000000001 to be yes
    expect accepted[1] to be 3
end
test "sigmoid maps zero to one half"
    import ai_activations to A
    expect A.sigmoid(0) to be 0.5
end
test "sigmoid stays bounded for very large finite inputs"
    import ai_activations to A
    expect A.sigmoid(1000) to be 1
    expect A.sigmoid(-1000) to be 0
    expect A.sigmoid(100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000) to be 1
    expect A.sigmoid(-100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000) to be 0
end
test "sigmoid is symmetric around zero"
    import ai_activations to A
    expect math.abs(A.sigmoid(2) + A.sigmoid(-2) - 1) < 0.000000000001 to be yes
    expect math.abs(A.sigmoid(7.5) + A.sigmoid(-7.5) - 1) < 0.000000000001 to be yes
end
test "sigmoid returns known values"
    import ai_activations to A
    expect math.abs(A.sigmoid(1) - 0.7310585786300049) < 0.000000000001 to be yes
    expect math.abs(A.sigmoid(-1) - 0.2689414213699951) < 0.000000000001 to be yes
end
test "sigmoid applies elementwise to a vector"
    import ai_activations to A
    set activated to A.sigmoid([0, 0])
    expect activated to be [0.5, 0.5]
    set mixed to A.sigmoid([1000, -1000])
    expect mixed to be [1, 0]
end
test "sigmoid rejects non-numeric and empty inputs"
    import ai_activations to A
    set text_caught to no
    set empty_caught to no
    set mixed_caught to no
    try
        A.sigmoid("zero")
    catch problem
        set text_caught to yes
    end
    try
        A.sigmoid([])
    catch problem
        set empty_caught to yes
    end
    try
        A.sigmoid([0, nothing])
    catch problem
        set mixed_caught to yes
    end
    expect text_caught to be yes
    expect empty_caught to be yes
    expect mixed_caught to be yes
end
test "tanh maps zero to zero and preserves sign"
    import ai_activations to A
    expect A.tanh(0) to be 0
    expect A.tanh(1) > 0 to be yes
    expect A.tanh(-1) < 0 to be yes
end
test "tanh approaches one and minus one for large inputs"
    import ai_activations to A
    expect A.tanh(1000) to be 1
    expect A.tanh(-1000) to be -1
    expect A.tanh(100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000) to be 1
    expect A.tanh(-100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000) to be -1
end
test "tanh is an odd function"
    import ai_activations to A
    expect math.abs(A.tanh(1.5) + A.tanh(-1.5)) < 0.000000000001 to be yes
    expect math.abs(A.tanh(0.25) + A.tanh(-0.25)) < 0.000000000001 to be yes
end
test "tanh returns known values"
    import ai_activations to A
    expect math.abs(A.tanh(1) - 0.7615941559557649) < 0.000000000001 to be yes
    expect math.abs(A.tanh(-1) + 0.7615941559557649) < 0.000000000001 to be yes
end
test "tanh applies elementwise to a vector"
    import ai_activations to A
    set activated to A.tanh([0, 1000, -1000])
    expect activated to be [0, 1, -1]
end
test "tanh rejects non-numeric and empty inputs"
    import ai_activations to A
    set text_caught to no
    set empty_caught to no
    set mixed_caught to no
    try
        A.tanh("zero")
    catch problem
        set text_caught to yes
    end
    try
        A.tanh([])
    catch problem
        set empty_caught to yes
    end
    try
        A.tanh([0, [1]])
    catch problem
        set mixed_caught to yes
    end
    expect text_caught to be yes
    expect empty_caught to be yes
    expect mixed_caught to be yes
end
test "softmax of equal scores is uniform"
    import ai_activations to A
    set result to A.softmax([2, 2, 2, 2])
    expect length(result) to be 4
    set index to 0
    while index < length(result)
        expect math.abs(result[index] - 0.25) < 0.000000000001 to be yes
        set index to index + 1
    end
end
test "softmax returns a distribution that sums to one"
    import ai_activations to A
    set result to A.softmax([1, 2, 3])
    set total to 0
    for each item in result
        set total to total + item
    end
    expect math.abs(total - 1) < 0.000000000001 to be yes
end
test "softmax preserves the ranking of its inputs"
    import ai_activations to A
    set result to A.softmax([1, 3, 2])
    expect result[1] > result[2] to be yes
    expect result[2] > result[0] to be yes
end
test "softmax of a single score is one"
    import ai_activations to A
    expect A.softmax([5]) to be [1]
    expect A.softmax([-5]) to be [1]
end
test "softmax returns known values"
    import ai_activations to A
    set result to A.softmax([1, 2, 3])
    expect math.abs(result[0] - 0.09003057317038046) < 0.000000000001 to be yes
    expect math.abs(result[1] - 0.24472847105479764) < 0.000000000001 to be yes
    expect math.abs(result[2] - 0.6652409557748219) < 0.000000000001 to be yes
end
test "softmax is stable for large scores"
    import ai_activations to A
    set small to A.softmax([0, 1, 2])
    set large to A.softmax([1000, 1001, 1002])
    expect math.abs(large[0] - small[0]) < 0.000000000001 to be yes
    expect math.abs(large[1] - small[1]) < 0.000000000001 to be yes
    expect math.abs(large[2] - small[2]) < 0.000000000001 to be yes
end
test "softmax is stable across extreme magnitudes"
    import ai_activations to A
    expect A.softmax([-100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000, 100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000]) to be [0, 1]
    expect A.softmax([100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000, 100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000]) to be [0.5, 0.5]
end
test "softmax does not modify its input"
    import ai_activations to A
    set scores to [1, 2, 3]
    set result to A.softmax(scores)
    expect scores to be [1, 2, 3]
    expect length(result) to be 3
    expect math.abs(result[0] - 0.09003057317038046) < 0.000000000001 to be yes
    expect math.abs(result[1] - 0.24472847105479764) < 0.000000000001 to be yes
    expect math.abs(result[2] - 0.6652409557748219) < 0.000000000001 to be yes
end
test "softmax rejects empty, non-list, and non-numeric inputs"
    import ai_activations to A
    set empty_caught to no
    set text_caught to no
    set number_caught to no
    set mixed_caught to no
    try
        A.softmax([])
    catch problem
        set empty_caught to yes
    end
    try
        A.softmax("scores")
    catch problem
        set text_caught to yes
    end
    try
        A.softmax(3)
    catch problem
        set number_caught to yes
    end
    try
        A.softmax([1, "2"])
    catch problem
        set mixed_caught to yes
    end
    expect empty_caught to be yes
    expect text_caught to be yes
    expect number_caught to be yes
    expect mixed_caught to be yes
end
test "argmax returns the index of the maximum value"
    import ai_activations to A
    expect A.argmax([1, 3, 2]) to be 1
    expect A.argmax([10, 20, 30, 40]) to be 3
    expect A.argmax([0.5, 0.25, 0.75]) to be 2
end
test "argmax breaks ties with the lowest index"
    import ai_activations to A
    expect A.argmax([3, 3, 1]) to be 0
    expect A.argmax([1, 3, 3, 2]) to be 1
    expect A.argmax([2, 2, 2]) to be 0
end
test "argmax handles negative and single-element inputs"
    import ai_activations to A
    expect A.argmax([-5, -2, -9]) to be 1
    expect A.argmax([-100, -200]) to be 0
    expect A.argmax([7]) to be 0
end
test "argmax rejects empty, non-list, and non-numeric inputs"
    import ai_activations to A
    set empty_caught to no
    set text_caught to no
    set number_caught to no
    set mixed_caught to no
    try
        A.argmax([])
    catch problem
        set empty_caught to yes
    end
    try
        A.argmax("scores")
    catch problem
        set text_caught to yes
    end
    try
        A.argmax(3)
    catch problem
        set number_caught to yes
    end
    try
        A.argmax([1, yes])
    catch problem
        set mixed_caught to yes
    end
    expect empty_caught to be yes
    expect text_caught to be yes
    expect number_caught to be yes
    expect mixed_caught to be yes
end
test "a failed call leaves the module usable"
    import ai_activations to A
    set caught to no
    try
        A.softmax([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect A.relu(-1) to be 0
    expect A.sigmoid(0) to be 0.5
    expect A.argmax([1, 5, 3]) to be 1
    expect A.softmax([0, 0]) to be [0.5, 0.5]
end
test "scalar activations reject nested lists, records, booleans and nothing"
    import ai_activations to A
    set nested_caught to no
    set record_caught to no
    set boolean_caught to no
    set nothing_caught to no
    set leaky_record_caught to no
    try
        A.relu([[1]])
    catch problem
        set nested_caught to yes
    end
    try
        A.sigmoid({value: 1})
    catch problem
        set record_caught to yes
    end
    try
        A.tanh(yes)
    catch problem
        set boolean_caught to yes
    end
    try
        A.relu(nothing)
    catch problem
        set nothing_caught to yes
    end
    try
        A.leaky_relu({value: -1})
    catch problem
        set leaky_record_caught to yes
    end
    expect nested_caught to be yes
    expect record_caught to be yes
    expect boolean_caught to be yes
    expect nothing_caught to be yes
    expect leaky_record_caught to be yes
end
test "leaky_relu treats nothing as the default slope"
    import ai_activations to A
    expect A.leaky_relu(3, nothing) to be 3
    expect math.abs(A.leaky_relu(-2, nothing) - -0.02) < 0.000000000001 to be yes
    expect A.leaky_relu([-2, 3], nothing) to be [-0.02, 3]
end
test "leaky_relu rejects non-numeric and boolean slopes"
    import ai_activations to A
    set text_caught to no
    set boolean_caught to no
    set list_caught to no
    try
        A.leaky_relu(-2, "slope")
    catch problem
        set text_caught to yes
    end
    try
        A.leaky_relu(-2, yes)
    catch problem
        set boolean_caught to yes
    end
    try
        A.leaky_relu(-2, [0.1])
    catch problem
        set list_caught to yes
    end
    expect text_caught to be yes
    expect boolean_caught to be yes
    expect list_caught to be yes
end
test "sigmoid, tanh, leaky_relu and argmax leave input lists untouched"
    import ai_activations to A
    set original to [1, -1, 0]
    set sigmoid_out to A.sigmoid(original)
    set tanh_out to A.tanh(original)
    set leaky_out to A.leaky_relu(original, 0.2)
    set best to A.argmax(original)
    expect original to be [1, -1, 0]
    expect length(sigmoid_out) to be 3
    expect length(tanh_out) to be 3
    expect length(leaky_out) to be 3
    expect math.abs(sigmoid_out[0] - 0.7310585786300049) < 0.000000000001 to be yes
    expect math.abs(sigmoid_out[1] - 0.2689414213699951) < 0.000000000001 to be yes
    expect sigmoid_out[2] to be 0.5
    expect math.abs(tanh_out[0] - 0.7615941559557649) < 0.000000000001 to be yes
    expect math.abs(tanh_out[1] + 0.7615941559557649) < 0.000000000001 to be yes
    expect tanh_out[2] to be 0
    expect leaky_out[0] to be 1
    expect math.abs(leaky_out[1] - -0.2) < 0.000000000001 to be yes
    expect leaky_out[2] to be 0
    expect best to be 0
end
test "softmax rejects records, nested lists and booleans"
    import ai_activations to A
    set record_caught to no
    set nested_caught to no
    set boolean_caught to no
    try
        A.softmax({scores: [1, 2]})
    catch problem
        set record_caught to yes
    end
    try
        A.softmax([[1, 2], [3, 4]])
    catch problem
        set nested_caught to yes
    end
    try
        A.softmax([1, yes])
    catch problem
        set boolean_caught to yes
    end
    expect record_caught to be yes
    expect nested_caught to be yes
    expect boolean_caught to be yes
end
test "softmax underflows distant scores to zero without losing the maximum"
    import ai_activations to A
    expect A.softmax([1000, -1000, -1000]) to be [1, 0, 0]
    expect A.softmax([-1000, -2000, -3000]) to be [1, 0, 0]
    set baseline to A.softmax([0, -1, -2])
    set shifted to A.softmax([-1000, -1001, -1002])
    expect math.abs(shifted[0] - baseline[0]) < 0.000000001 to be yes
    expect math.abs(shifted[1] - baseline[1]) < 0.000000001 to be yes
    expect math.abs(shifted[2] - baseline[2]) < 0.000000001 to be yes
end
test "softmax stays uniform for equal negative and positive scores"
    import ai_activations to A
    expect A.softmax([-7, -7, -7]) to be [0.3333333333333333, 0.3333333333333333, 0.3333333333333333]
    set positive to A.softmax([7, 7])
    expect positive to be [0.5, 0.5]
end
test "argmax handles repeated extrema and leaves the input untouched"
    import ai_activations to A
    set values to [3, 3, 3, 1]
    expect A.argmax(values) to be 0
    expect values to be [3, 3, 3, 1]
    expect A.argmax([1, 3, 3, 3]) to be 1
    expect A.argmax([-1, -1, -1]) to be 0
end
test "argmax rejects records, nested lists and booleans"
    import ai_activations to A
    set record_caught to no
    set nested_caught to no
    set boolean_caught to no
    try
        A.argmax({scores: [1, 2]})
    catch problem
        set record_caught to yes
    end
    try
        A.argmax([[1], [2]])
    catch problem
        set nested_caught to yes
    end
    try
        A.argmax([1, yes])
    catch problem
        set boolean_caught to yes
    end
    expect record_caught to be yes
    expect nested_caught to be yes
    expect boolean_caught to be yes
end
test "activation functions handle a large vector with correct values"
    import ai_activations to A
    set count to 4096
    set values to []
    set index to 0
    while index < count
        append("values", index % 11 - 5)
        set index to index + 1
    end
    set relu_out to A.relu(values)
    set sigmoid_out to A.sigmoid(values)
    set tanh_out to A.tanh(values)
    set leaky_out to A.leaky_relu(values, 0.05)
    set probabilities to A.softmax(values)
    set best to A.argmax(values)
    expect length(relu_out) to be count
    expect length(sigmoid_out) to be count
    expect length(tanh_out) to be count
    expect length(leaky_out) to be count
    expect length(probabilities) to be count
    expect relu_out[0] to be 0
    expect relu_out[6] to be 1
    expect relu_out[4095] to be 0
    expect math.abs(leaky_out[0] - -0.25) < 0.000000000001 to be yes
    expect leaky_out[6] to be 1
    expect math.abs(leaky_out[4095] - -0.1) < 0.000000000001 to be yes
    expect math.abs(sigmoid_out[6] - 0.7310585786300049) < 0.000000000001 to be yes
    expect math.abs(tanh_out[6] - 0.7615941559557649) < 0.000000000001 to be yes
    expect best to be 10
    expect length(values) to be count
    set total to 0
    for each probability in probabilities
        set total to total + probability
    end
    expect math.abs(total - 1) < 0.000000001 to be yes
end
test "activation functions accept exactly the 131072-entry cap"
    import ai_activations to A
    set values to []
    set index to 0
    while index < 131072
        append("values", 1)
        set index to index + 1
    end
    set relu_out to A.relu(values)
    set leaky_out to A.leaky_relu(values, 0.05)
    set sigmoid_out to A.sigmoid(values)
    set tanh_out to A.tanh(values)
    set softmax_out to A.softmax(values)
    set best to A.argmax(values)
    expect length(values) to be 131072
    expect length(relu_out) to be 131072
    expect length(leaky_out) to be 131072
    expect length(sigmoid_out) to be 131072
    expect length(tanh_out) to be 131072
    expect length(softmax_out) to be 131072
    expect relu_out[0] to be 1
    expect relu_out[131071] to be 1
    expect leaky_out[131071] to be 1
    expect math.abs(sigmoid_out[0] - 0.7310585786300049) < 0.000000000001 to be yes
    expect math.abs(tanh_out[0] - 0.7615941559557649) < 0.000000000001 to be yes
    expect math.abs(softmax_out[0] - 0.00000762939453125) < 0.000000000001 to be yes
    expect best to be 0
    set total to 0
    for each probability in softmax_out
        set total to total + probability
    end
    expect math.abs(total - 1) < 0.000000001 to be yes
end
test "activation functions reject 131073 entries just above the cap"
    import ai_activations to A
    set values to []
    set index to 0
    while index < 131073
        append("values", 1)
        set index to index + 1
    end
    set relu_caught to no
    set leaky_caught to no
    set sigmoid_caught to no
    set tanh_caught to no
    set softmax_caught to no
    set argmax_caught to no
    try
        A.relu(values)
    catch problem
        set relu_caught to yes
    end
    try
        A.leaky_relu(values)
    catch problem
        set leaky_caught to yes
    end
    try
        A.sigmoid(values)
    catch problem
        set sigmoid_caught to yes
    end
    try
        A.tanh(values)
    catch problem
        set tanh_caught to yes
    end
    try
        A.softmax(values)
    catch problem
        set softmax_caught to yes
    end
    try
        A.argmax(values)
    catch problem
        set argmax_caught to yes
    end
    expect relu_caught to be yes
    expect leaky_caught to be yes
    expect sigmoid_caught to be yes
    expect tanh_caught to be yes
    expect softmax_caught to be yes
    expect argmax_caught to be yes
    expect length(values) to be 131073
    set accepted to take(values, 131072)
    expect length(accepted) to be 131072
    expect length(A.relu(accepted)) to be 131072
    expect length(A.leaky_relu(accepted)) to be 131072
    expect length(A.sigmoid(accepted)) to be 131072
    expect length(A.tanh(accepted)) to be 131072
    expect length(A.softmax(accepted)) to be 131072
    expect A.argmax(accepted) to be 0
    set vector_cap_caught to no
    try
        A._aa_vector(values, "input")
    catch problem
        set vector_cap_caught to yes
    end
    expect vector_cap_caught to be yes
    set vector_copy to A._aa_vector(accepted, "input")
    expect length(vector_copy) to be 131072
    expect vector_copy[0] to be 1
    expect vector_copy[131071] to be 1
end
test "internal vector helper copies valid lists and rejects malformed inputs"
    import ai_activations to A
    set source to [1, -2, 3.5]
    set copy to A._aa_vector(source, "input")
    expect copy to be [1, -2, 3.5]
    append("source", 99)
    expect copy to be [1, -2, 3.5]
    expect length(source) to be 4
    set invalid_caught to no
    set scalar_caught to no
    set empty_caught to no
    try
        A._aa_vector([1, nothing, 3], "input")
    catch problem
        set invalid_caught to yes
    end
    try
        A._aa_vector(5, "input")
    catch problem
        set scalar_caught to yes
    end
    try
        A._aa_vector([], "input")
    catch problem
        set empty_caught to yes
    end
    expect invalid_caught to be yes
    expect scalar_caught to be yes
    expect empty_caught to be yes
end
test "tanh preserves tiny magnitudes and signs instead of collapsing to zero"
    import ai_activations to A
    expect A.tanh(0.00000001) > 0 to be yes
    expect A.tanh(-0.00000001) < 0 to be yes
    expect A.tanh(0.000000000001) > 0 to be yes
    expect A.tanh(-0.000000000001) < 0 to be yes
    expect A.tanh(0.00000000000001) > 0 to be yes
    expect A.tanh(-0.00000000000001) < 0 to be yes
    expect A.tanh(0.00000000000000001) > 0 to be yes
    expect A.tanh(-0.00000000000000001) < 0 to be yes
    expect A.tanh(-0.000000000000000017) < 0 to be yes
    expect math.abs(A.tanh(0.000000000001) - 0.000000000001) < 0.000000000000000000000001 to be yes
    expect math.abs(A.tanh(0.00000000000000001) - 0.00000000000000001) < 0.000000000000000000000000000000001 to be yes
    expect math.abs(A.tanh(-0.000000000000000017) + 0.000000000000000017) < 0.000000000000000000000000000000001 to be yes
    set tiny_vec to A.tanh([0.00000000000001, -0.00000000000001, 0])
    expect tiny_vec[0] > 0 to be yes
    expect tiny_vec[1] < 0 to be yes
    expect tiny_vec[2] to be 0
end
test "tanh stays accurate across the small-argument series boundary"
    import ai_activations to A
    expect math.abs(A.tanh(0.0001) - 0.0001) < 0.000000000001 to be yes
    expect math.abs(A.tanh(-0.0001) + 0.0001) < 0.000000000001 to be yes
    expect math.abs(A.tanh(0.001) - 0.001) < 0.000000001 to be yes
    expect A.tanh(0.0001000001) > A.tanh(0.0001) to be yes
    expect A.tanh(-0.001) < 0 to be yes
end
test "sigmoid and softmax stay accurate for tiny arguments"
    import ai_activations to A
    expect math.abs(A.sigmoid(0.00000001) - 0.5000000025) < 0.000000000001 to be yes
    expect math.abs(A.sigmoid(-0.00000001) - 0.4999999975) < 0.000000000001 to be yes
    set result to A.softmax([0.000000001, -0.000000001])
    expect math.abs(result[0] - 0.5000000005) < 0.000000000001 to be yes
    expect math.abs(result[1] - 0.4999999995) < 0.000000000001 to be yes
end
test "internal activation dispatch rejects an unknown mode"
    import ai_activations to A
    set caught to no
    try
        A._aa_activate_scalar(5, "bogus", 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "internal activation dispatch validates directly supplied arguments"
    import ai_activations to A
    set text_caught to no
    set list_caught to no
    set alpha_text_caught to no
    set alpha_negative_caught to no
    try
        A._aa_activate_scalar("two", "relu", 0)
    catch problem
        set text_caught to yes
    end
    try
        A._aa_activate_scalar([-2], "relu", 0)
    catch problem
        set list_caught to yes
    end
    try
        A._aa_activate_scalar(-2, "leaky_relu", "slope")
    catch problem
        set alpha_text_caught to yes
    end
    try
        A._aa_activate_scalar(-2, "leaky_relu", -0.5)
    catch problem
        set alpha_negative_caught to yes
    end
    expect text_caught to be yes
    expect list_caught to be yes
    expect alpha_text_caught to be yes
    expect alpha_negative_caught to be yes
    expect A._aa_activate_scalar(-2, "leaky_relu", nothing) to be A.leaky_relu(-2)
end
