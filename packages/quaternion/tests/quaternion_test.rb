test "new builds a quaternion record from four numbers"
    import quaternion to Q
    set q to Q.new(1, 2, 3, 4)
    expect is_record(q) to be yes
    expect q.w to be 1
    expect q.x to be 2
    expect q.y to be 3
    expect q.z to be 4
end

test "new accepts negative and fractional parts"
    import quaternion to Q
    set q to Q.new(-1.5, 0, 2.25, -0.5)
    expect q.w to be -1.5
    expect q.x to be 0
    expect q.y to be 2.25
    expect q.z to be -0.5
end

test "new honors the imaginary unit ordering w x y z"
    import quaternion to Q
    set q to Q.new(0, 1, 0, 0)
    expect q.w to be 0
    expect q.x to be 1
    expect q.y to be 0
    expect q.z to be 0
end

test "identity is the multiplicative unit"
    import quaternion to Q
    set q to Q.identity()
    expect q.w to be 1
    expect q.x to be 0
    expect q.y to be 0
    expect q.z to be 0
end

test "conjugate flips the signs of the vector parts"
    import quaternion to Q
    set c to Q.conjugate(Q.new(1, 2, -3, 4))
    expect c.w to be 1
    expect c.x to be -2
    expect c.y to be 3
    expect c.z to be -4
end

test "conjugate leaves a purely real quaternion unchanged"
    import quaternion to Q
    expect Q.same(Q.conjugate(Q.new(7, 0, 0, 0)), Q.new(7, 0, 0, 0)) to be yes
end

test "conjugate is its own inverse"
    import quaternion to Q
    set q to Q.new(-2, 5, -7, 11)
    expect Q.same(Q.conjugate(Q.conjugate(q)), q) to be yes
end

test "conjugate accepts a four-element list"
    import quaternion to Q
    set c to Q.conjugate([1, 2, 3, 4])
    expect c.w to be 1
    expect c.x to be -2
    expect c.y to be -3
    expect c.z to be -4
end

test "multiply by identity on the right leaves a quaternion unchanged"
    import quaternion to Q
    set q to Q.new(3, -4, 5, -6)
    expect Q.same(Q.multiply(q, Q.identity()), q) to be yes
end

test "multiply by identity on the left leaves a quaternion unchanged"
    import quaternion to Q
    set q to Q.new(3, -4, 5, -6)
    expect Q.same(Q.multiply(Q.identity(), q), q) to be yes
end

test "multiply of the imaginary unit i with j gives k"
    import quaternion to Q
    set product to Q.multiply(Q.new(0, 1, 0, 0), Q.new(0, 0, 1, 0))
    expect product.w to be 0
    expect product.x to be 0
    expect product.y to be 0
    expect product.z to be 1
end

test "multiply of j with i gives negative k"
    import quaternion to Q
    set product to Q.multiply(Q.new(0, 0, 1, 0), Q.new(0, 1, 0, 0))
    expect product.w to be 0
    expect product.x to be 0
    expect product.y to be 0
    expect product.z to be -1
end

test "multiply of i with itself gives minus one"
    import quaternion to Q
    set product to Q.multiply(Q.new(0, 1, 0, 0), Q.new(0, 1, 0, 0))
    expect product.w to be -1
    expect product.x to be 0
    expect product.y to be 0
    expect product.z to be 0
end

test "multiply of j with j and k with k also gives minus one"
    import quaternion to Q
    set jj to Q.multiply(Q.new(0, 0, 1, 0), Q.new(0, 0, 1, 0))
    set kk to Q.multiply(Q.new(0, 0, 0, 1), Q.new(0, 0, 0, 1))
    expect jj.w to be -1
    expect jj.x to be 0
    expect jj.y to be 0
    expect jj.z to be 0
    expect kk.w to be -1
    expect kk.x to be 0
    expect kk.y to be 0
    expect kk.z to be 0
end

test "multiply follows the Hamilton product for general quaternions"
    import quaternion to Q
    set product to Q.multiply(Q.new(1, 2, 3, 4), Q.new(5, 6, 7, 8))
    expect product.w to be -60
    expect product.x to be 12
    expect product.y to be 30
    expect product.z to be 24
end

test "multiply is associative for integer quaternions"
    import quaternion to Q
    set a to Q.new(1, 2, 3, 4)
    set b to Q.new(-2, 5, 0, 7)
    set c to Q.new(3, -1, 2, 1)
    set left to Q.multiply(Q.multiply(a, b), c)
    set right to Q.multiply(a, Q.multiply(b, c))
    expect Q.same(left, right) to be yes
end

test "multiply distributes over add"
    import quaternion to Q
    set a to Q.new(1, -2, 3, 4)
    set b to Q.new(5, 6, -7, 8)
    set c to Q.new(-9, 10, 11, 12)
    set left to Q.multiply(a, Q.add(b, c))
    set right to Q.add(Q.multiply(a, b), Q.multiply(a, c))
    expect Q.same(left, right) to be yes
end

test "multiply accepts four-element list quaternions"
    import quaternion to Q
    set product to Q.multiply([1, 2, 3, 4], [5, 6, 7, 8])
    expect product.w to be -60
    expect product.x to be 12
    expect product.y to be 30
    expect product.z to be 24
    set mixed to Q.multiply([1, 2, 3, 4], Q.new(5, 6, 7, 8))
    expect mixed.w to be -60
end

test "norm of a 3-4 quaternion is five"
    import quaternion to Q
    expect Q.norm(Q.new(0, 3, 4, 0)) to be 5
end

test "norm includes the real part"
    import quaternion to Q
    expect Q.norm(Q.new(1, 2, 2, 4)) to be 5
end

test "norm of a unit quaternion is one"
    import quaternion to Q
    expect Q.norm(Q.identity()) to be 1
    expect Q.norm(Q.new(0, 0, 0, -1)) to be 1
end

test "norm of zero is zero"
    import quaternion to Q
    expect Q.norm(Q.new(0, 0, 0, 0)) to be 0
end

test "norm squares negative parts"
    import quaternion to Q
    expect Q.norm(Q.new(-1, -2, -2, -4)) to be 5
end

test "norm_squared returns the squared magnitude without a square root"
    import quaternion to Q
    expect Q.norm_squared(Q.new(1, 2, 2, 4)) to be 25
    expect Q.norm_squared(Q.new(0, 0, 0, 0)) to be 0
end

test "normalize scales a quaternion to unit length"
    import quaternion to Q
    set n to Q.normalize(Q.new(1, 2, 2, 4))
    expect math.abs(Q.norm(n) - 1) < 0.000000001 to be yes
    expect math.abs(n.w - 0.2) < 0.000000001 to be yes
    expect math.abs(n.x - 0.4) < 0.000000001 to be yes
    expect math.abs(n.y - 0.4) < 0.000000001 to be yes
    expect math.abs(n.z - 0.8) < 0.000000001 to be yes
end

test "normalize leaves a unit quaternion unchanged"
    import quaternion to Q
    set q to Q.new(0, 1, 0, 0)
    expect Q.same(Q.normalize(q), q) to be yes
end

test "normalize keeps the direction of negative quaternions"
    import quaternion to Q
    set n to Q.normalize(Q.new(-3, 0, 0, 0))
    expect n.w to be -1
    expect n.x to be 0
    expect n.y to be 0
    expect n.z to be 0
end

test "normalize accepts a four-element list"
    import quaternion to Q
    set n to Q.normalize([0, 0, 0, 5])
    expect n.w to be 0
    expect n.x to be 0
    expect n.y to be 0
    expect n.z to be 1
end

test "normalize rejects the zero quaternion"
    import quaternion to Q
    set caught to no
    try
        set n to Q.normalize(Q.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "norm is multiplicative"
    import quaternion to Q
    set a to Q.new(1, 2, 3, 4)
    set b to Q.new(5, 6, 7, 8)
    set expected to Q.norm(a) * Q.norm(b)
    expect math.abs(Q.norm(Q.multiply(a, b)) - expected) < 0.000000001 to be yes
end

test "a quaternion times its conjugate has squared norm as the real part"
    import quaternion to Q
    set q to Q.new(1, 2, 3, 4)
    set product to Q.multiply(q, Q.conjugate(q))
    expect product.w to be 30
    expect math.abs(product.x) < 0.000000001 to be yes
    expect math.abs(product.y) < 0.000000001 to be yes
    expect math.abs(product.z) < 0.000000001 to be yes
end

test "multiply by the inverse gives identity"
    import quaternion to Q
    set q to Q.new(1, 2, 3, 4)
    expect Q.close(Q.multiply(q, Q.inverse(q)), Q.identity(), 0.000000001) to be yes
    expect Q.close(Q.multiply(Q.inverse(q), q), Q.identity(), 0.000000001) to be yes
end

test "inverse of the identity is the identity"
    import quaternion to Q
    expect Q.same(Q.inverse(Q.identity()), Q.identity()) to be yes
end

test "inverse rejects the zero quaternion"
    import quaternion to Q
    set caught to no
    try
        set result to Q.inverse(Q.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "add sums matching parts"
    import quaternion to Q
    set sum to Q.add(Q.new(1, 2, 3, 4), Q.new(5, 6, 7, 8))
    expect sum.w to be 6
    expect sum.x to be 8
    expect sum.y to be 10
    expect sum.z to be 12
end

test "subtract reverses add"
    import quaternion to Q
    set a to Q.new(1, 2, 3, 4)
    set b to Q.new(5, 6, 7, 8)
    expect Q.same(Q.subtract(Q.add(a, b), b), a) to be yes
end

test "scale multiplies every part by a real factor"
    import quaternion to Q
    set scaled to Q.scale(Q.new(1, -2, 3, -4), 2.5)
    expect scaled.w to be 2.5
    expect scaled.x to be -5
    expect scaled.y to be 7.5
    expect scaled.z to be -10
end

test "dot of orthogonal imaginary units is zero"
    import quaternion to Q
    expect Q.dot(Q.new(0, 1, 0, 0), Q.new(0, 0, 1, 0)) to be 0
    expect Q.dot(Q.new(0, 0, 1, 0), Q.new(0, 0, 0, 1)) to be 0
    expect Q.dot(Q.new(0, 1, 0, 0), Q.new(0, 0, 0, 1)) to be 0
end

test "dot includes the real part"
    import quaternion to Q
    expect Q.dot(Q.new(1, 2, 3, 4), Q.new(5, 6, 7, 8)) to be 70
end

test "from_axis_angle builds a unit quaternion"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    expect math.abs(Q.norm(q) - 1) < 0.000000001 to be yes
    expect math.abs(q.w - 0.7071067811865476) < 0.000000001 to be yes
    expect math.abs(q.z - 0.7071067811865476) < 0.000000001 to be yes
end

test "from_axis_angle normalizes the axis"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 5], 1.5707963267948966)
    expect math.abs(Q.norm(q) - 1) < 0.000000001 to be yes
    expect math.abs(q.z - 0.7071067811865476) < 0.000000001 to be yes
end

test "from_axis_angle with zero angle is the identity"
    import quaternion to Q
    set q to Q.from_axis_angle([1, 0, 0], 0)
    expect Q.close(q, Q.identity(), 0.000000001) to be yes
end

test "from_axis_angle rejects a zero axis"
    import quaternion to Q
    set caught to no
    try
        set q to Q.from_axis_angle([0, 0, 0], 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "from_axis_angle rejects a non-number angle"
    import quaternion to Q
    set caught to no
    try
        set q to Q.from_axis_angle([0, 0, 1], nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rotate by the identity leaves a vector unchanged"
    import quaternion to Q
    set result to Q.rotate([1, 2, 3], Q.identity())
    expect result.x to be 1
    expect result.y to be 2
    expect result.z to be 3
end

test "rotate 90 degrees about z maps x to y"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    set result to Q.rotate([1, 0, 0], q)
    expect math.abs(result.x) < 0.000000001 to be yes
    expect math.abs(result.y - 1) < 0.000000001 to be yes
    expect math.abs(result.z) < 0.000000001 to be yes
end

test "rotate 90 degrees about z maps y to negative x"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    set rotated to Q.rotate([0, 1, 0], q)
    expect math.abs(rotated.x + 1) < 0.000000001 to be yes
    expect math.abs(rotated.y) < 0.000000001 to be yes
    expect math.abs(rotated.z) < 0.000000001 to be yes
end

test "rotate 180 degrees about z flips x and y"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 3.141592653589793)
    set result to Q.rotate([1, 2, 0], q)
    expect math.abs(result.x + 1) < 0.000000001 to be yes
    expect math.abs(result.y + 2) < 0.000000001 to be yes
    expect math.abs(result.z) < 0.000000001 to be yes
end

test "rotate 90 degrees about x maps y to z"
    import quaternion to Q
    set q to Q.from_axis_angle([1, 0, 0], 1.5707963267948966)
    set result to Q.rotate([0, 1, 0], q)
    expect math.abs(result.x) < 0.000000001 to be yes
    expect math.abs(result.y) < 0.000000001 to be yes
    expect math.abs(result.z - 1) < 0.000000001 to be yes
end

test "rotate preserves vector length"
    import quaternion to Q
    set q to Q.from_axis_angle([1, 2, 3], 0.7)
    set result to Q.rotate([4, -5, 6], q)
    set original to math.sqrt(4 * 4 + 5 * 5 + 6 * 6)
    set rotated to math.sqrt(result.x * result.x + result.y * result.y + result.z * result.z)
    expect math.abs(rotated - original) < 0.000000001 to be yes
end

test "rotate accepts a vector record"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    set result to Q.rotate({x: 1, y: 0, z: 0}, q)
    expect math.abs(result.x) < 0.000000001 to be yes
    expect math.abs(result.y - 1) < 0.000000001 to be yes
end

test "rotate rejects a zero rotation"
    import quaternion to Q
    set caught to no
    try
        set result to Q.rotate([1, 0, 0], Q.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rotate rejects a non-vector argument"
    import quaternion to Q
    set caught to no
    try
        set result to Q.rotate("vector", Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "same distinguishes different quaternions"
    import quaternion to Q
    expect Q.same(Q.new(1, 2, 3, 4), Q.new(1, 2, 3, 4)) to be yes
    expect Q.same(Q.new(1, 2, 3, 4), Q.new(1, 2, 3, 5)) to be no
end

test "close accepts values within tolerance and rejects values outside it"
    import quaternion to Q
    expect Q.close(Q.new(1, 2, 3, 4), Q.new(1.0000000005, 2, 3, 4), 0.000000001) to be yes
    expect Q.close(Q.new(1, 2, 3, 4), Q.new(1.1, 2, 3, 4), 0.000000001) to be no
end

test "close rejects a negative tolerance"
    import quaternion to Q
    set caught to no
    try
        set result to Q.close(Q.new(1, 0, 0, 0), Q.new(1, 0, 0, 0), -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number real part"
    import quaternion to Q
    set caught to no
    try
        set q to Q.new("1", 2, 3, 4)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number x part"
    import quaternion to Q
    set caught to no
    try
        set q to Q.new(1, nothing, 3, 4)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number y part"
    import quaternion to Q
    set caught to no
    try
        set q to Q.new(1, 2, yes, 4)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number z part"
    import quaternion to Q
    set caught to no
    try
        set q to Q.new(1, 2, 3, "4")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "multiply rejects a non-quaternion argument"
    import quaternion to Q
    set caught to no
    try
        set product to Q.multiply(5, Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "multiply rejects a list with the wrong length"
    import quaternion to Q
    set caught to no
    try
        set product to Q.multiply([1, 2, 3], Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "multiply rejects a record with a non-number part"
    import quaternion to Q
    set caught to no
    try
        set product to Q.multiply({w: 1, x: 2, y: 3, z: "4"}, Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "multiply rejects a record missing a part"
    import quaternion to Q
    set caught to no
    try
        set product to Q.multiply({w: 1, x: 2, y: 3}, Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "norm rejects a non-quaternion argument"
    import quaternion to Q
    set caught to no
    try
        set result to Q.norm("quaternion")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "conjugate rejects a list with a non-number element"
    import quaternion to Q
    set caught to no
    try
        set result to Q.conjugate([1, 2, 3, "4"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "a failed call leaves the module usable"
    import quaternion to Q
    set caught to no
    try
        set result to Q.normalize(Q.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect Q.norm(Q.new(0, 3, 4, 0)) to be 5
    expect Q.same(Q.multiply(Q.new(0, 1, 0, 0), Q.new(0, 0, 1, 0)), Q.new(0, 0, 0, 1)) to be yes
end

test "same accepts four-element list quaternions"
    import quaternion to Q
    expect Q.same([1, 2, 3, 4], [1, 2, 3, 4]) to be yes
    expect Q.same([1, 2, 3, 4], Q.new(1, 2, 3, 4)) to be yes
    expect Q.same(Q.new(1, 2, 3, 4), [1, 2, 3, 4]) to be yes
    expect Q.same([1, 2, 3, 4], [1, 2, 3, 5]) to be no
end

test "same rejects non-quaternion and malformed values"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3], {w: 1, x: 2, y: 3}, {w: 1, x: 2, y: 3, z: "4"}]
    set all_rejected to yes
    for each value in invalid
        set left_rejected to no
        try
            set result to Q.same(value, Q.identity())
        catch problem
            set left_rejected to yes
        end
        set right_rejected to no
        try
            set result to Q.same(Q.identity(), value)
        catch problem
            set right_rejected to yes
        end
        if left_rejected is no or right_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "norm handles tiny and huge component magnitudes"
    import quaternion to Q
    expect Q.norm(Q.new(1e-200, 0, 0, 0)) to be 1e-200
    expect Q.norm(Q.new(1e200, 0, 0, 0)) to be 1e200
    expect Q.norm(Q.new(1e-200, 1e-200, 0, 0)) > 0 to be yes
    expect Q.norm(Q.new(1e200, 1e200, 0, 0)) > 0 to be yes
end

test "normalize handles tiny and huge quaternions"
    import quaternion to Q
    expect Q.same(Q.normalize(Q.new(1e-200, 0, 0, 0)), Q.identity()) to be yes
    expect Q.same(Q.normalize(Q.new(1e200, 0, 0, 0)), Q.identity()) to be yes
    expect Q.same(Q.normalize(Q.new(0, 1e-200, 0, 0)), Q.new(0, 1, 0, 0)) to be yes
    expect Q.same(Q.normalize(Q.new(0, 0, 1e200, 0)), Q.new(0, 0, 1, 0)) to be yes
end

test "inverse handles tiny and huge quaternions"
    import quaternion to Q
    expect Q.inverse(Q.new(1e-200, 0, 0, 0)).w to be 1e200
    expect Q.inverse(Q.new(1e200, 0, 0, 0)).w to be 1e-200
    expect Q.inverse(Q.new(0, 1e-200, 0, 0)).x to be -1e200
    expect Q.inverse(Q.new(0, 0, 0, 1e200)).z to be -1e-200
end

test "from_axis_angle accepts tiny and huge axis components"
    import quaternion to Q
    set tiny to Q.from_axis_angle([1e-200, 0, 0], 1)
    set huge to Q.from_axis_angle([1e200, 0, 0], 1)
    expect math.abs(Q.norm(tiny) - 1) < 0.000000001 to be yes
    expect math.abs(Q.norm(huge) - 1) < 0.000000001 to be yes
    expect math.abs(tiny.x - 0.479425538604203) < 0.000000001 to be yes
    expect math.abs(huge.x - 0.479425538604203) < 0.000000001 to be yes
end

test "add rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.add(value, Q.identity())
        catch problem
            set rejected to yes
        end
        set reverse_rejected to no
        try
            set result to Q.add(Q.identity(), value)
        catch problem
            set reverse_rejected to yes
        end
        if rejected is no or reverse_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "subtract rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.subtract(value, Q.identity())
        catch problem
            set rejected to yes
        end
        set reverse_rejected to no
        try
            set result to Q.subtract(Q.identity(), value)
        catch problem
            set reverse_rejected to yes
        end
        if rejected is no or reverse_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "dot rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.dot(value, Q.identity())
        catch problem
            set rejected to yes
        end
        set reverse_rejected to no
        try
            set result to Q.dot(Q.identity(), value)
        catch problem
            set reverse_rejected to yes
        end
        if rejected is no or reverse_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "scale rejects a non-number factor"
    import quaternion to Q
    set invalid to ["x", [2], nothing]
    set all_rejected to yes
    for each factor in invalid
        set rejected to no
        try
            set result to Q.scale(Q.new(1, 2, 3, 4), factor)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "norm_squared rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.norm_squared(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "normalize rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.normalize(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "inverse rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.inverse(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "from_axis_angle rejects wrong-length and malformed axes"
    import quaternion to Q
    set invalid to [[0, 1], [0, 1, 2, 3], {x: 0, y: 0}, {x: 0, y: 0, z: "1"}, "axis"]
    set all_rejected to yes
    for each axis in invalid
        set rejected to no
        try
            set q to Q.from_axis_angle(axis, 1)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "rotate rejects wrong-length vectors and malformed rotations"
    import quaternion to Q
    set bad_vectors to [[1, 2], [1, 2, 3, 4], {x: 1, y: 2}, "vector"]
    set all_vectors_rejected to yes
    for each vector in bad_vectors
        set rejected to no
        try
            set result to Q.rotate(vector, Q.identity())
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_vectors_rejected to no
        end
    end
    expect all_vectors_rejected to be yes
    set bad_rotations to [5, "x", [1, 2, 3], {w: 1, x: 2, y: 3}]
    set all_rotations_rejected to yes
    for each rotation in bad_rotations
        set rejected to no
        try
            set result to Q.rotate([1, 2, 3], rotation)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rotations_rejected to no
        end
    end
    expect all_rotations_rejected to be yes
end

test "close accepts list quaternions and rejects non-number tolerances"
    import quaternion to Q
    expect Q.close([1, 2, 3, 4], [1, 2, 3, 4], 0.000000001) to be yes
    expect Q.close([1, 2, 3, 4], Q.new(1, 2, 3, 4), 0.000000001) to be yes
    expect Q.close(Q.new(1, 2, 3, 4), [1, 2, 3, 5], 0.000000001) to be no
    set invalid to ["1", nothing, [1]]
    set all_rejected to yes
    for each tolerance in invalid
        set rejected to no
        try
            set result to Q.close(Q.new(1, 2, 3, 4), Q.new(1, 2, 3, 4), tolerance)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "multiply follows the cyclic imaginary unit rules"
    import quaternion to Q
    set qi to Q.new(0, 1, 0, 0)
    set qj to Q.new(0, 0, 1, 0)
    set qk to Q.new(0, 0, 0, 1)
    expect Q.same(Q.multiply(qj, qk), qi) to be yes
    expect Q.same(Q.multiply(qk, qi), qj) to be yes
    expect Q.same(Q.multiply(qj, qi), Q.scale(qk, -1)) to be yes
    expect Q.same(Q.multiply(qk, qj), Q.scale(qi, -1)) to be yes
    expect Q.same(Q.multiply(qi, qk), Q.scale(qj, -1)) to be yes
end

test "multiply is not commutative in general"
    import quaternion to Q
    set qa to Q.new(1, 2, 3, 4)
    set qb to Q.new(5, -6, 7, -8)
    expect Q.same(Q.multiply(qa, qb), Q.multiply(qb, qa)) to be no
end

test "conjugate of a product reverses the factors"
    import quaternion to Q
    set qa to Q.new(1, 2, -3, 4)
    set qb to Q.new(-5, 6, 7, -8)
    set left to Q.conjugate(Q.multiply(qa, qb))
    set right to Q.multiply(Q.conjugate(qb), Q.conjugate(qa))
    expect Q.close(left, right, 0.000000001) to be yes
end

test "dot of a quaternion with itself equals norm squared"
    import quaternion to Q
    set values to [[1, 2, 3, 4], [-1, 0.5, -2.25, 7], [0, 0, 0, 0], [1e150, 0, 0, 0]]
    for each value in values
        expect Q.dot(value, value) to be Q.norm_squared(value)
    end
end

test "norm_squared is multiplicative for moderate quaternions"
    import quaternion to Q
    set qa to Q.new(1, 2, 3, 4)
    set qb to Q.new(5, 6, 7, 8)
    set left to Q.norm_squared(Q.multiply(qa, qb))
    set right to Q.norm_squared(qa) * Q.norm_squared(qb)
    expect math.abs(left - right) < 0.000001 to be yes
end

test "norm is dominated by the largest mixed component"
    import quaternion to Q
    expect Q.norm(Q.new(1e200, 1, 1, 1)) to be 1e200
    expect Q.norm(Q.new(1e-200, 1e-200, 0, 0)) > 1e-200 to be yes
    expect Q.norm(Q.new(0, 0, -1e200, 1e-200)) to be 1e200
end

test "normalize of a scaled quaternion keeps the same direction"
    import quaternion to Q
    set q to Q.new(1, -2, 3, -4)
    set base to Q.normalize(q)
    set positive to Q.normalize(Q.scale(q, 7.5))
    set negative to Q.normalize(Q.scale(q, -2.5))
    expect Q.close(positive, base, 0.000000001) to be yes
    expect Q.close(negative, Q.scale(base, -1), 0.000000001) to be yes
end

test "normalize is idempotent"
    import quaternion to Q
    set n to Q.normalize(Q.new(-3, 4, 12, -84))
    expect Q.close(Q.normalize(n), n, 0.000000001) to be yes
end

test "normalize handles mixed extreme components"
    import quaternion to Q
    set n to Q.normalize(Q.new(1e200, 1e-200, -1e150, 0))
    expect math.abs(Q.norm(n) - 1) < 0.000000001 to be yes
    expect math.abs(n.w - 1) < 0.000000001 to be yes
end

test "inverse is an involution for moderate quaternions"
    import quaternion to Q
    set values to [[1, 2, 3, 4], [-3, 0, 0, 0], [0, 1, 0, 0], [0.5, -1.5, 2.5, -3.5]]
    for each value in values
        set inverted to Q.inverse(value)
        expect Q.close(Q.inverse(inverted), value, 0.000000001) to be yes
    end
end

test "inverse of a pure imaginary unit is its negative"
    import quaternion to Q
    expect Q.same(Q.inverse(Q.new(0, 1, 0, 0)), Q.new(0, -1, 0, 0)) to be yes
    expect Q.same(Q.inverse(Q.new(0, 0, 1, 0)), Q.new(0, 0, -1, 0)) to be yes
    expect Q.same(Q.inverse(Q.new(0, 0, 0, 1)), Q.new(0, 0, 0, -1)) to be yes
end

test "inverse of a nonzero real quaternion is its reciprocal"
    import quaternion to Q
    expect Q.close(Q.inverse(Q.new(4, 0, 0, 0)), Q.new(0.25, 0, 0, 0), 0.000000001) to be yes
    expect Q.close(Q.inverse(Q.new(-0.5, 0, 0, 0)), Q.new(-2, 0, 0, 0), 0.000000001) to be yes
end

test "from_axis_angle builds the expected quarter turns about each axis"
    import quaternion to Q
    set half to 0.7071067811865476
    set qx to Q.from_axis_angle([1, 0, 0], 1.5707963267948966)
    set qy to Q.from_axis_angle([0, 1, 0], 1.5707963267948966)
    set qz to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    expect Q.close(qx, Q.new(half, half, 0, 0), 0.000000001) to be yes
    expect Q.close(qy, Q.new(half, 0, half, 0), 0.000000001) to be yes
    expect Q.close(qz, Q.new(half, 0, 0, half), 0.000000001) to be yes
end

test "from_axis_angle negates the sine part for negative angles"
    import quaternion to Q
    set positive to Q.from_axis_angle([1, 2, 3], 0.9)
    set negative to Q.from_axis_angle([1, 2, 3], -0.9)
    expect math.abs(positive.w - negative.w) < 0.000000001 to be yes
    expect math.abs(positive.x + negative.x) < 0.000000001 to be yes
    expect math.abs(positive.y + negative.y) < 0.000000001 to be yes
    expect math.abs(positive.z + negative.z) < 0.000000001 to be yes
end

test "from_axis_angle adds a full turn as a negated quaternion"
    import quaternion to Q
    set base to Q.from_axis_angle([0, 0, 1], 0.6)
    set full to Q.from_axis_angle([0, 0, 1], 0.6 + 6.283185307179586)
    expect Q.close(full, Q.scale(base, -1), 0.000000001) to be yes
end

test "from_axis_angle accepts an axis record and rejects a zero record"
    import quaternion to Q
    set q to Q.from_axis_angle({x: 0, y: 0, z: 2}, 1.5707963267948966)
    expect math.abs(q.z - 0.7071067811865476) < 0.000000001 to be yes
    set caught to no
    try
        Q.from_axis_angle({x: 0, y: 0, z: 0}, 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rotate restores the vector after applying the inverse rotation"
    import quaternion to Q
    set q to Q.from_axis_angle([1, -2, 3], 0.7)
    set rotated to Q.rotate([4, -5, 6], q)
    set restored to Q.rotate(rotated, Q.inverse(q))
    expect math.abs(restored.x - 4) < 0.000000001 to be yes
    expect math.abs(restored.y + 5) < 0.000000001 to be yes
    expect math.abs(restored.z - 6) < 0.000000001 to be yes
end

test "rotate accepts list and record vectors interchangeably"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.234)
    set from_list to Q.rotate([1, 2, 3], q)
    set from_record to Q.rotate({x: 1, y: 2, z: 3}, q)
    expect math.abs(from_list.x - from_record.x) < 0.000000001 to be yes
    expect math.abs(from_list.y - from_record.y) < 0.000000001 to be yes
    expect math.abs(from_list.z - from_record.z) < 0.000000001 to be yes
end

test "rotate normalizes a non-unit rotation"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    set unit_rotation to Q.rotate([1, 0, 0], q)
    set scaled_rotation to Q.rotate([1, 0, 0], Q.scale(q, 9))
    expect math.abs(unit_rotation.x - scaled_rotation.x) < 0.000000001 to be yes
    expect math.abs(unit_rotation.y - scaled_rotation.y) < 0.000000001 to be yes
    expect math.abs(unit_rotation.z - scaled_rotation.z) < 0.000000001 to be yes
end

test "successive quarter turns about z compose"
    import quaternion to Q
    set eighth to Q.from_axis_angle([0, 0, 1], 0.7853981633974483)
    set twice to Q.rotate(Q.rotate([1, 0, 0], eighth), eighth)
    set once to Q.rotate([1, 0, 0], Q.from_axis_angle([0, 0, 1], 1.5707963267948966))
    expect math.abs(twice.x - once.x) < 0.000000001 to be yes
    expect math.abs(twice.y - once.y) < 0.000000001 to be yes
    expect math.abs(twice.z - once.z) < 0.000000001 to be yes
end

test "combined rotations match multiplying quaternions in order"
    import quaternion to Q
    set qa to Q.from_axis_angle([1, 0, 0], 0.3)
    set qb to Q.from_axis_angle([0, 1, 0], -0.7)
    set sequential to Q.rotate(Q.rotate([1, 2, 3], qa), qb)
    set combined to Q.rotate([1, 2, 3], Q.multiply(qb, qa))
    expect math.abs(sequential.x - combined.x) < 0.000000001 to be yes
    expect math.abs(sequential.y - combined.y) < 0.000000001 to be yes
    expect math.abs(sequential.z - combined.z) < 0.000000001 to be yes
end

test "a full turn leaves a vector unchanged"
    import quaternion to Q
    set q to Q.from_axis_angle([1, 2, -3], 6.283185307179586)
    set r to Q.rotate([7, -8, 9], q)
    expect math.abs(r.x - 7) < 0.000000001 to be yes
    expect math.abs(r.y + 8) < 0.000000001 to be yes
    expect math.abs(r.z - 9) < 0.000000001 to be yes
end

test "rotate of the zero vector gives the zero vector"
    import quaternion to Q
    set q to Q.from_axis_angle([1, 1, 1], 1.1)
    set r to Q.rotate([0, 0, 0], q)
    expect math.abs(r.x) < 0.000000001 to be yes
    expect math.abs(r.y) < 0.000000001 to be yes
    expect math.abs(r.z) < 0.000000001 to be yes
end

test "close compares extreme opposite values without overflowing"
    import quaternion to Q
    expect Q.close(Q.new(1e308, 0, 0, 0), Q.new(-1e308, 0, 0, 0), 1) to be no
    expect Q.close(Q.new(1e308, 0, 0, 0), Q.new(1e308, 0, 0, 0), 0) to be yes
    expect Q.close(Q.new(1e308, 0, 0, 0), Q.new(-1e308, 0, 0, 0), 1e308) to be no
    expect Q.close(Q.new(1e308, 0, 0, 0), Q.new(-1e307, 0, 0, 0), 1.2e308) to be yes
end

test "close is symmetric and exact at zero tolerance"
    import quaternion to Q
    set qa to Q.new(1.5, -2.5, 3.5, -4.5)
    set qb to Q.new(1.5000000005, -2.5, 3.5, -4.5)
    expect Q.close(qa, qb, 0.000000001) to be Q.close(qb, qa, 0.000000001)
    expect Q.close(qa, qb, 0) to be no
    expect Q.close(qa, qa, 0) to be yes
end

test "zero quaternion arithmetic is well behaved"
    import quaternion to Q
    set z to Q.new(0, 0, 0, 0)
    expect Q.same(Q.add(z, Q.identity()), Q.identity()) to be yes
    expect Q.same(Q.multiply(z, Q.identity()), z) to be yes
    expect Q.same(Q.conjugate(z), z) to be yes
    expect Q.norm(z) to be 0
    expect Q.norm_squared(z) to be 0
    set rejected to no
    try
        set result to Q.normalize(z)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end

test "scale by zero yields the zero quaternion"
    import quaternion to Q
    expect Q.same(Q.scale(Q.new(1, -2, 3, -4), 0), Q.new(0, 0, 0, 0)) to be yes
end

test "same treats integer and float representations as equal"
    import quaternion to Q
    expect Q.same(Q.new(1, 2, 3, 4), Q.new(1.0, 2.0, 3.0, 4.0)) to be yes
end

test "records with extra fields are accepted as quaternions"
    import quaternion to Q
    set sum to Q.add({w: 1, x: 2, y: 3, z: 4, label: "a"}, {w: 1, x: 1, y: 1, z: 1, label: "b"})
    expect sum.w to be 2
    expect sum.x to be 3
    expect sum.y to be 4
    expect sum.z to be 5
end

test "new rejects nested and container parts"
    import quaternion to Q
    set invalid to [[1], {x: 1}, "1", yes, no]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set q to Q.new(value, 2, 3, 4)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "entry points reject malformed list positions"
    import quaternion to Q
    set invalid to [[1, 2, 3, "4"], [1, 2, nothing, 4], [1, [2], 3, 4], [1, 2, 3, yes]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            Q.conjugate(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
        set rejected to no
        try
            Q.norm(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
        set rejected to no
        try
            Q.normalize(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
        set rejected to no
        try
            Q.inverse(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "from_axis_angle rejects non-number angle types"
    import quaternion to Q
    set invalid to [[1], {value: 1}, "1", yes, no, nothing]
    set all_rejected to yes
    for each angle in invalid
        set rejected to no
        try
            set q to Q.from_axis_angle([0, 0, 1], angle)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "rotate rejects vectors with malformed positions"
    import quaternion to Q
    set invalid to [[1, 2, "3"], [1, nothing, 3], [1, [2], 3], [1, 2, yes]]
    set all_rejected to yes
    for each vector in invalid
        set rejected to no
        try
            set result to Q.rotate(vector, Q.identity())
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "two hundred quaternion inverse round trips stay within tolerance"
    import quaternion to Q
    set all_ok to yes
    set index to 1
    while index <= 200
        set q to Q.new(index, index + 1, index + 2, index + 3)
        set inverted to Q.inverse(q)
        if not Q.close(Q.multiply(q, inverted), Q.identity(), 0.000000001) then
            set all_ok to no
        end
        if not Q.close(Q.multiply(inverted, q), Q.identity(), 0.000000001) then
            set all_ok to no
        end
        set index to index + 1
    end
    expect all_ok to be yes
end

test "one thousand unit multiplications keep a unit quaternion"
    import quaternion to Q
    set step to Q.from_axis_angle([1, 2, 3], 0.001)
    set current to Q.identity()
    set index to 0
    while index < 1000
        set current to Q.multiply(current, step)
        set index to index + 1
    end
    expect math.abs(Q.norm(current) - 1) < 0.000001 to be yes
    expect Q.close(Q.normalize(current), current, 0.000001) to be yes
end

test "rotate preserves length across a sweep of rotations and vectors"
    import quaternion to Q
    set all_ok to yes
    set index to 1
    while index <= 100
        set q to Q.from_axis_angle([index, index + 1, index + 2], index * 0.1)
        set v to [index, -2 * index, 0.5 * index]
        set r to Q.rotate(v, q)
        set before to math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
        set after to math.sqrt(r.x * r.x + r.y * r.y + r.z * r.z)
        if math.abs(before - after) > 0.000000001 then
            set all_ok to no
        end
        set index to index + 1
    end
    expect all_ok to be yes
end

test "from_axis_angle unit norm holds across an angle sweep"
    import quaternion to Q
    set all_ok to yes
    set index to 0
    while index < 100
        set q to Q.from_axis_angle([1, -2, 3], index * 0.1 - 5)
        if math.abs(Q.norm(q) - 1) > 0.000000001 then
            set all_ok to no
        end
        set index to index + 1
    end
    expect all_ok to be yes
end

test "norm and inverse handle values near the floating point ceiling"
    import quaternion to Q
    set diagonal to Q.new(1e308, 1e308, 0, 0)
    expect Q.norm(diagonal) > 1e308 to be yes
    expect Q.norm(diagonal) < 1.7e308 to be yes
    set inverted to Q.inverse(diagonal)
    expect math.abs(inverted.w - 5e-309) < 1e-315 to be yes
    expect math.abs(inverted.x + 5e-309) < 1e-315 to be yes
    expect Q.close(Q.multiply(diagonal, inverted), Q.identity(), 0.000000001) to be yes
end

test "dot cancels huge opposing components without overflowing"
    import quaternion to Q
    expect Q.dot(Q.new(1e200, 1e200, 0, 0), Q.new(1e200, -1e200, 0, 0)) to be 0
    expect Q.dot([1e308, 1e308, 0, 0], [1e308, -1e308, 0, 0]) to be 0
    expect Q.dot([1e154, 0, 0, 0], [1e154, 0, 0, 0]) > 0 to be yes
    expect Q.dot([1e154, 0, 0, 0], [1e154, 0, 0, 0]) < 1.7e308 to be yes
end

test "multiply returns representable results for large components"
    import quaternion to Q
    set unit_scale to 1e154
    set left to Q.new(0.5 * unit_scale, 0.5 * unit_scale, 0.5 * unit_scale, -0.5 * unit_scale)
    set right to Q.new(0.5 * unit_scale, 0.5 * unit_scale, 0.5 * unit_scale, 0.5 * unit_scale)
    set product to Q.multiply(left, right)
    set expected to unit_scale * unit_scale
    expect math.abs(product.w / expected) < 0.000000000001 to be yes
    expect math.abs(product.x / expected - 1) < 0.000000000001 to be yes
    expect math.abs(product.y / expected) < 0.000000000001 to be yes
    expect math.abs(product.z / expected) < 0.000000000001 to be yes
end

test "rotate handles vectors near the floating point ceiling"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 1, 1], 1.5707963267948966)
    set r to Q.rotate([1e308, -1e308, 1e308], q)
    expect math.abs(r.x / 1e308 - 1.4142135623730951) < 0.000000000001 to be yes
    expect math.abs(r.y / 1e308 - 0.7071067811865476) < 0.000000000001 to be yes
    expect math.abs(r.z / 1e308 + 0.7071067811865476) < 0.000000000001 to be yes
end

test "inverse handles multi-component subnormal inputs without intermediate overflow"
    import quaternion to Q
    set part to 1.4e-309
    set value to Q.new(part, part, part, part)
    set inverted to Q.inverse(value)
    set expected to 1 / (4 * part)
    expect math.abs(inverted.w / expected - 1) < 0.000000000001 to be yes
    expect math.abs(inverted.x / expected + 1) < 0.000000000001 to be yes
    expect math.abs(inverted.y / expected + 1) < 0.000000000001 to be yes
    expect math.abs(inverted.z / expected + 1) < 0.000000000001 to be yes
    expect Q.close(Q.multiply(value, inverted), Q.identity(), 0.000000001) to be yes
end

test "dot preserves a representable term after mixed-scale cancellation"
    import quaternion to Q
    expect Q.dot([1e308, 1, 1e308, 0], [1, 1, -1, 0]) to be 1
    expect Q.dot([1e308, 1, 1e308, 0], [1, 2, -1, 0]) to be 2
    expect Q.dot([1e308, 1e308, 0, 1], [1e308, -1e308, 0, 1]) to be 1
    expect Q.dot([1e308, 1e308, 0, 1], [1e308, -1e308, 0, 2]) to be 2
    expect Q.dot([1e308, 1e308, 0, 3], [1e308, -1e308, 0, 4]) to be 12
    expect Q.dot([9007199254740992, 1, 9007199254740992, 0], [1, 1, -1, 0]) to be 1
end

test "multiply preserves low-order terms beside huge cancellation"
    import quaternion to Q
    set first to Q.multiply([1e150, 1e150, -1e150, 1e-300], [-1e154, 1e-150, 1e100, 1e154])
    expect math.abs(first.w / (0 - 1e304) - 1) < 0.000000000001 to be yes
    expect math.abs(first.x / (0 - 2e304) - 1) < 0.000000000001 to be yes
    expect math.abs(first.y / 1e250 - 1) < 0.000000000001 to be yes
    expect math.abs(first.z / 1e304 - 1) < 0.000000000001 to be yes
    set second to Q.multiply([1e-100, 1e-100, 1, 1], [-1e154, 1e100, 1e154, 1e154])
    expect math.abs(second.w / (0 - 2e154) - 1) < 0.000000000001 to be yes
    expect math.abs(second.x / (0 - 1e54) - 1) < 0.000000000001 to be yes
    expect math.abs(second.y / (0 - 1e154) - 1) < 0.000000000001 to be yes
    expect math.abs(second.z / (0 - 1e154) - 1) < 0.000000000001 to be yes
end

test "multiply keeps representable partial sums finite"
    import quaternion to Q
    set product to Q.multiply([1e154, 1e154, 1e154, 1e154], [5e153, 5e153, 5e153, 1e154])
    expect math.abs(product.w / (0 - 1.5e308) - 1) < 0.000000000001 to be yes
    expect math.abs(product.x / 1.5e308 - 1) < 0.000000000001 to be yes
    expect math.abs(product.y / 5e307 - 1) < 0.000000000001 to be yes
    expect math.abs(product.z / 1.5e308 - 1) < 0.000000000001 to be yes
end

test "rotate keeps small components when huge terms cancel"
    import quaternion to Q
    set quarter to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    set turned to Q.rotate([1e308, 1, 1], quarter)
    expect math.abs(turned.x + 1) < 0.000000001 to be yes
    expect math.abs(turned.y / 1e308 - 1) < 0.000000000001 to be yes
    expect math.abs(turned.z - 1) < 0.000000001 to be yes
    set half to Q.from_axis_angle([0, 0, 1], 3.141592653589793)
    set reversed to Q.rotate([1e308, 1, 1], half)
    expect math.abs(reversed.x / (0 - 1e308) - 1) < 0.000000000001 to be yes
    expect math.abs(reversed.y + 1) < 0.000000001 to be yes
    expect math.abs(reversed.z - 1) < 0.000000001 to be yes
end

test "dot and norm_squared agree for mixed-magnitude values"
    import quaternion to Q
    set values to [[1e154, 1e150, -1e100, 1], [1e-150, 1, -1e-100, 1e-300], [1e154, 0, 0, 0]]
    for each value in values
        expect Q.dot(value, value) to be Q.norm_squared(value)
    end
end
