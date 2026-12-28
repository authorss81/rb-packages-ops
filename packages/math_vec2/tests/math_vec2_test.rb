test "new builds a vector record from two numbers"
    import math_vec2 to V
    set v to V.new(1, 2)
    expect is_record(v) to be yes
    expect v.x to be 1
    expect v.y to be 2
end

test "new accepts negative, zero, and fractional components"
    import math_vec2 to V
    set v to V.new(-1.5, 0)
    expect v.x to be -1.5
    expect v.y to be 0
end

test "add sums matching components"
    import math_vec2 to V
    set sum to V.vec2_add(V.new(1, 2), V.new(3, 4))
    expect sum.x to be 4
    expect sum.y to be 6
end

test "add is commutative"
    import math_vec2 to V
    set a to V.new(2, -3)
    set b to V.new(-7, 11)
    set first to V.vec2_add(a, b)
    set second to V.vec2_add(b, a)
    expect first.x to be second.x
    expect first.y to be second.y
end

test "add with the zero vector leaves a vector unchanged"
    import math_vec2 to V
    set sum to V.vec2_add(V.new(5, -8), V.new(0, 0))
    expect sum.x to be 5
    expect sum.y to be -8
end

test "add handles fractions"
    import math_vec2 to V
    set sum to V.vec2_add(V.new(0.5, 1.25), V.new(0.25, -1.25))
    expect sum.x to be 0.75
    expect sum.y to be 0
end

test "add accepts two-element list vectors"
    import math_vec2 to V
    set sum to V.vec2_add([1, 2], [3, 4])
    expect sum.x to be 4
    expect sum.y to be 6
    set mixed to V.vec2_add([1, 2], V.new(3, 4))
    expect mixed.x to be 4
    expect mixed.y to be 6
end

test "sub subtracts matching components"
    import math_vec2 to V
    set difference to V.vec2_sub(V.new(5, 7), V.new(2, 3))
    expect difference.x to be 3
    expect difference.y to be 4
end

test "sub is not commutative"
    import math_vec2 to V
    set forward to V.vec2_sub(V.new(5, 7), V.new(2, 3))
    set backward to V.vec2_sub(V.new(2, 3), V.new(5, 7))
    expect forward.x to be 3
    expect forward.y to be 4
    expect backward.x to be -3
    expect backward.y to be -4
end

test "subtracting a vector from itself gives the zero vector"
    import math_vec2 to V
    set difference to V.vec2_sub(V.new(-4, 9), V.new(-4, 9))
    expect difference.x to be 0
    expect difference.y to be 0
end

test "sub accepts two-element list vectors"
    import math_vec2 to V
    set difference to V.vec2_sub([5, 7], [2, 3])
    expect difference.x to be 3
    expect difference.y to be 4
end

test "dot multiplies matching components and adds them"
    import math_vec2 to V
    expect V.vec2_dot(V.new(1, 2), V.new(3, 4)) to be 11
end

test "dot of orthogonal unit vectors is zero"
    import math_vec2 to V
    expect V.vec2_dot(V.new(1, 0), V.new(0, 1)) to be 0
end

test "dot is commutative"
    import math_vec2 to V
    set a to V.new(2, -3)
    set b to V.new(-7, 11)
    expect V.vec2_dot(a, b) to be V.vec2_dot(b, a)
end

test "dot handles negative values"
    import math_vec2 to V
    expect V.vec2_dot(V.new(1, -2), V.new(-4, 5)) to be -14
end

test "dot of a vector with itself equals its squared length"
    import math_vec2 to V
    set v to V.new(3, 4)
    expect V.vec2_dot(v, v) to be V.vec2_length(v) * V.vec2_length(v)
end

test "dot accepts two-element list vectors"
    import math_vec2 to V
    expect V.vec2_dot([1, 2], [3, 4]) to be 11
    expect V.vec2_dot([1, 0], V.new(0, 1)) to be 0
end

test "length of a 3-4-5 right triangle is five"
    import math_vec2 to V
    expect V.vec2_length(V.new(3, 4)) to be 5
end

test "length of a unit vector is one"
    import math_vec2 to V
    expect V.vec2_length(V.new(1, 0)) to be 1
    expect V.vec2_length(V.new(0, 1)) to be 1
end

test "length of the zero vector is zero"
    import math_vec2 to V
    expect V.vec2_length(V.new(0, 0)) to be 0
end

test "length squares negative components"
    import math_vec2 to V
    expect V.vec2_length(V.new(-3, -4)) to be 5
end

test "length of a square-root vector is approximately correct"
    import math_vec2 to V
    expect math.abs(V.vec2_length(V.new(1, 1)) - math.sqrt(2)) < 0.000000001 to be yes
end

test "length accepts two-element list vectors"
    import math_vec2 to V
    expect V.vec2_length([3, 4]) to be 5
end

test "normalize scales a vector to unit length"
    import math_vec2 to V
    set n to V.vec2_normalize(V.new(3, 4))
    expect math.abs(n.x - 0.6) < 0.000000001 to be yes
    expect math.abs(n.y - 0.8) < 0.000000001 to be yes
    expect math.abs(V.vec2_length(n) - 1) < 0.000000001 to be yes
end

test "normalize leaves a unit vector unchanged"
    import math_vec2 to V
    set n to V.vec2_normalize(V.new(0, 1))
    expect n.x to be 0
    expect n.y to be 1
end

test "normalize keeps the direction of negative vectors"
    import math_vec2 to V
    set n to V.vec2_normalize(V.new(-3, 0))
    expect n.x to be -1
    expect n.y to be 0
end

test "normalize handles a square-root vector"
    import math_vec2 to V
    set n to V.vec2_normalize(V.new(1, 1))
    expect math.abs(n.x - 0.7071067811865475) < 0.000000001 to be yes
    expect math.abs(n.y - 0.7071067811865475) < 0.000000001 to be yes
end

test "normalize accepts two-element list vectors"
    import math_vec2 to V
    set n to V.vec2_normalize([0, 5])
    expect n.x to be 0
    expect n.y to be 1
end

test "normalize rejects the zero vector"
    import math_vec2 to V
    set caught to no
    try
        set n to V.vec2_normalize(V.new(0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number x component"
    import math_vec2 to V
    set caught to no
    try
        set v to V.new("1", 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number y component"
    import math_vec2 to V
    set caught to no
    try
        set v to V.new(1, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "add rejects a non-vector argument"
    import math_vec2 to V
    set caught to no
    try
        V.vec2_add(5, V.new(1, 2))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "sub rejects a record with a non-number component"
    import math_vec2 to V
    set caught to no
    try
        V.vec2_sub({x: 1, y: "2"}, V.new(1, 2))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot rejects a list with the wrong length"
    import math_vec2 to V
    set caught to no
    try
        V.vec2_dot([1, 2, 3], V.new(1, 2))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot rejects a list with a non-number element"
    import math_vec2 to V
    set caught to no
    try
        V.vec2_dot([1, "2"], V.new(1, 2))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "length rejects a record missing the y field"
    import math_vec2 to V
    set caught to no
    try
        V.vec2_length({x: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "length rejects a non-vector value"
    import math_vec2 to V
    set caught to no
    try
        V.vec2_length("vector")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize rejects a record with a non-number component"
    import math_vec2 to V
    set caught to no
    try
        V.vec2_normalize({x: 3, y: "4"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize rejects a list with the wrong length"
    import math_vec2 to V
    set caught to no
    try
        V.vec2_normalize([3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
