test "new builds a vector record from three numbers"
    import vector3d to V
    set v to V.new(1, 2, 3)
    expect is_record(v) to be yes
    expect v.x to be 1
    expect v.y to be 2
    expect v.z to be 3
end

test "new accepts negative and fractional components"
    import vector3d to V
    set v to V.new(-1.5, 0, 2.25)
    expect v.x to be -1.5
    expect v.y to be 0
    expect v.z to be 2.25
end

test "dot multiplies matching components and adds them"
    import vector3d to V
    expect V.dot(V.new(1, 2, 3), V.new(4, 5, 6)) to be 32
end

test "dot of orthogonal unit vectors is zero"
    import vector3d to V
    expect V.dot(V.new(1, 0, 0), V.new(0, 1, 0)) to be 0
    expect V.dot(V.new(1, 0, 0), V.new(0, 0, 1)) to be 0
    expect V.dot(V.new(0, 1, 0), V.new(0, 0, 1)) to be 0
end

test "dot is commutative"
    import vector3d to V
    set a to V.new(2, -3, 5)
    set b to V.new(-7, 11, 13)
    expect V.dot(a, b) to be V.dot(b, a)
end

test "dot handles negative values"
    import vector3d to V
    expect V.dot(V.new(1, -2, 3), V.new(-4, 5, -6)) to be -32
end

test "dot accepts three-element list vectors"
    import vector3d to V
    expect V.dot([1, 2, 3], [4, 5, 6]) to be 32
    expect V.dot([1, 0, 0], V.new(0, 1, 0)) to be 0
end

test "cross of x and y is z"
    import vector3d to V
    set c to V.cross(V.new(1, 0, 0), V.new(0, 1, 0))
    expect c.x to be 0
    expect c.y to be 0
    expect c.z to be 1
end

test "cross of y and x is negative z"
    import vector3d to V
    set c to V.cross(V.new(0, 1, 0), V.new(1, 0, 0))
    expect c.x to be 0
    expect c.y to be 0
    expect c.z to be -1
end

test "cross matches the determinant formula"
    import vector3d to V
    set c to V.cross(V.new(2, 3, 4), V.new(5, 6, 7))
    expect c.x to be -3
    expect c.y to be 6
    expect c.z to be -3
end

test "cross is anti-commutative"
    import vector3d to V
    set a to V.new(2, -3, 5)
    set b to V.new(-7, 11, 13)
    set first to V.cross(a, b)
    set second to V.cross(b, a)
    expect first.x to be -second.x
    expect first.y to be -second.y
    expect first.z to be -second.z
end

test "cross of parallel vectors is the zero vector"
    import vector3d to V
    set c to V.cross(V.new(1, 2, 3), V.new(2, 4, 6))
    expect c.x to be 0
    expect c.y to be 0
    expect c.z to be 0
end

test "cross of a vector with itself is the zero vector"
    import vector3d to V
    set c to V.cross(V.new(-4, 7, 2), V.new(-4, 7, 2))
    expect c.x to be 0
    expect c.y to be 0
    expect c.z to be 0
end

test "cross accepts three-element list vectors"
    import vector3d to V
    set c to V.cross([1, 0, 0], [0, 1, 0])
    expect c.x to be 0
    expect c.y to be 0
    expect c.z to be 1
end

test "magnitude of a 3-4-5 right triangle is five"
    import vector3d to V
    expect V.magnitude(V.new(3, 4, 0)) to be 5
end

test "magnitude of unit vectors is one"
    import vector3d to V
    expect V.magnitude(V.new(1, 0, 0)) to be 1
    expect V.magnitude(V.new(0, 1, 0)) to be 1
    expect V.magnitude(V.new(0, 0, 1)) to be 1
end

test "magnitude of the zero vector is zero"
    import vector3d to V
    expect V.magnitude(V.new(0, 0, 0)) to be 0
end

test "magnitude squares negative components"
    import vector3d to V
    expect V.magnitude(V.new(-3, -4, 0)) to be 5
end

test "magnitude uses all three axes"
    import vector3d to V
    expect V.magnitude(V.new(2, 3, 6)) to be 7
end

test "magnitude of a square-root vector is approximately correct"
    import vector3d to V
    expect math.abs(V.magnitude(V.new(1, 1, 1)) - math.sqrt(3)) < 0.000000001 to be yes
end

test "magnitude accepts three-element list vectors"
    import vector3d to V
    expect V.magnitude([3, 4, 0]) to be 5
end

test "normalize scales a vector to unit length"
    import vector3d to V
    set n to V.normalize(V.new(3, 4, 0))
    expect math.abs(n.x - 0.6) < 0.000000001 to be yes
    expect math.abs(n.y - 0.8) < 0.000000001 to be yes
    expect n.z to be 0
    expect math.abs(V.magnitude(n) - 1) < 0.000000001 to be yes
end

test "normalize leaves a unit vector unchanged"
    import vector3d to V
    set n to V.normalize(V.new(0, 0, 1))
    expect n.x to be 0
    expect n.y to be 0
    expect n.z to be 1
end

test "normalize keeps the direction of negative vectors"
    import vector3d to V
    set n to V.normalize(V.new(-3, 0, 0))
    expect n.x to be -1
    expect n.y to be 0
    expect n.z to be 0
end

test "normalize handles a square-root vector"
    import vector3d to V
    set n to V.normalize(V.new(1, 1, 0))
    expect math.abs(n.x - 0.7071067811865475) < 0.000000001 to be yes
    expect math.abs(n.y - 0.7071067811865475) < 0.000000001 to be yes
    expect n.z to be 0
end

test "normalize accepts three-element list vectors"
    import vector3d to V
    set n to V.normalize([0, 5, 0])
    expect n.x to be 0
    expect n.y to be 1
    expect n.z to be 0
end

test "normalize rejects the zero vector"
    import vector3d to V
    set caught to no
    try
        set n to V.normalize(V.new(0, 0, 0))
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: cannot normalize the zero vector") to be yes
    end
    expect caught to be yes
end

test "new rejects a non-number x component"
    import vector3d to V
    set caught to no
    try
        set v to V.new("1", 2, 3)
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: new x must be a finite number") to be yes
    end
    expect caught to be yes
end

test "new rejects a non-number y component"
    import vector3d to V
    set caught to no
    try
        set v to V.new(1, nothing, 3)
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: new y must be a finite number") to be yes
    end
    expect caught to be yes
end

test "new rejects a non-number z component"
    import vector3d to V
    set caught to no
    try
        set v to V.new(1, 2, yes)
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: new z must be a finite number") to be yes
    end
    expect caught to be yes
end

test "dot rejects a non-vector argument"
    import vector3d to V
    set caught to no
    try
        V.dot(5, V.new(1, 2, 3))
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: dot first must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "dot rejects a record with a non-number component"
    import vector3d to V
    set caught to no
    try
        V.dot({x: 1, y: 2, z: "3"}, V.new(1, 2, 3))
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: dot first must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "dot rejects a list with the wrong length"
    import vector3d to V
    set caught to no
    try
        V.dot([1, 2], V.new(1, 2, 3))
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: dot first must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "cross rejects a non-vector argument"
    import vector3d to V
    set caught to no
    try
        V.cross(V.new(1, 2, 3), nothing)
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: cross second must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "cross rejects a list with a non-number element"
    import vector3d to V
    set caught to no
    try
        V.cross([1, 2, "3"], V.new(1, 2, 3))
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: cross first must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "magnitude rejects a non-vector argument"
    import vector3d to V
    set caught to no
    try
        V.magnitude("vector")
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: magnitude vector must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "magnitude rejects a record missing a component"
    import vector3d to V
    set caught to no
    try
        V.magnitude({x: 1, y: 2})
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: magnitude vector must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "normalize rejects a non-vector argument"
    import vector3d to V
    set caught to no
    try
        V.normalize(3)
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: normalize vector must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "normalize rejects a list with the wrong length"
    import vector3d to V
    set caught to no
    try
        V.normalize([1, 2, 3, 4])
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: normalize vector must be a vector with finite x, y and z components") to be yes
    end
    expect caught to be yes
end

test "a failed call leaves the module usable"
    import vector3d to V
    set caught to no
    try
        V.normalize(V.new(0, 0, 0))
    catch error of Runtime problem
        set caught to yes
        expect contains(problem.message, "vector3d: cannot normalize the zero vector") to be yes
    end
    expect caught to be yes
    expect V.dot(V.new(1, 0, 0), V.new(0, 1, 0)) to be 0
    expect V.magnitude(V.new(3, 4, 0)) to be 5
end
