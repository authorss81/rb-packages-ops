test "new stores coefficients in row-major order"
    import matrix2x2 to M
    set m to M.new(1, 2, 3, 4)
    expect m.a to be 1
    expect m.b to be 2
    expect m.c to be 3
    expect m.d to be 4
end
test "new accepts zero, negative, and fractional coefficients"
    import matrix2x2 to M
    set m to M.new(0, 0 - 1.5, 2.25, 0)
    expect m.a to be 0
    expect m.b to be 0 - 1.5
    expect m.c to be 2.25
    expect m.d to be 0
end
test "identity is the multiplicative identity"
    import matrix2x2 to M
    set m to M.new(1, 2, 3, 4)
    expect M.same(M.multiply(m, M.identity()), m) to be yes
    expect M.same(M.multiply(M.identity(), m), m) to be yes
end
test "multiply composes two known matrices"
    import matrix2x2 to M
    set product to M.multiply(M.new(1, 2, 3, 4), M.new(5, 6, 7, 8))
    expect product.a to be 19
    expect product.b to be 22
    expect product.c to be 43
    expect product.d to be 50
end
test "multiply is not commutative"
    import matrix2x2 to M
    set left to M.new(1, 1, 0, 1)
    set right to M.new(1, 0, 1, 1)
    set forward to M.multiply(left, right)
    set backward to M.multiply(right, left)
    expect forward.a to be 2
    expect forward.b to be 1
    expect forward.c to be 1
    expect forward.d to be 1
    expect backward.a to be 1
    expect backward.b to be 1
    expect backward.c to be 1
    expect backward.d to be 2
    expect M.same(forward, backward) to be no
end
test "multiply by the zero matrix collapses every entry"
    import matrix2x2 to M
    set product to M.multiply(M.new(7, 8, 9, 10), M.new(0, 0, 0, 0))
    expect M.same(product, M.new(0, 0, 0, 0)) to be yes
end
test "determinant of the identity is one"
    import matrix2x2 to M
    expect M.determinant(M.identity()) to be 1
end
test "determinant of a known matrix is ad minus bc"
    import matrix2x2 to M
    expect M.determinant(M.new(1, 2, 3, 4)) to be 0 - 2
end
test "determinant of a singular matrix is zero"
    import matrix2x2 to M
    expect M.determinant(M.new(2, 4, 1, 2)) to be 0
    expect M.determinant(M.new(0, 0, 0, 0)) to be 0
end
test "determinant handles fractional coefficients"
    import matrix2x2 to M
    expect M.determinant(M.new(0.5, 0 - 1.5, 2.25, 4)) to be 5.375
end
test "determinant is preserved by transpose"
    import matrix2x2 to M
    set m to M.new(3, 5, 7, 11)
    expect M.determinant(M.transpose(m)) to be M.determinant(m)
end
test "determinant of a product equals the product of determinants"
    import matrix2x2 to M
    set left to M.new(1, 2, 3, 4)
    set right to M.new(2, 0, 1, 3)
    expect M.determinant(M.multiply(left, right)) to be M.determinant(left) * M.determinant(right)
end
test "transpose swaps the off-diagonal entries"
    import matrix2x2 to M
    set transposed to M.transpose(M.new(1, 2, 3, 4))
    expect transposed.a to be 1
    expect transposed.b to be 3
    expect transposed.c to be 2
    expect transposed.d to be 4
end
test "transpose twice restores the original matrix"
    import matrix2x2 to M
    set m to M.new(1.5, 0 - 2, 7, 11)
    expect M.same(M.transpose(M.transpose(m)), m) to be yes
end
test "inverse of the identity is the identity"
    import matrix2x2 to M
    expect M.same(M.inverse(M.identity()), M.identity()) to be yes
end
test "inverse of a known matrix has the expected coefficients"
    import matrix2x2 to M
    set inv to M.inverse(M.new(1, 2, 3, 4))
    expect inv.a to be 0 - 2
    expect inv.b to be 1
    expect inv.c to be 1.5
    expect inv.d to be 0 - 0.5
end
test "inverse of a diagonal matrix inverts each diagonal entry"
    import matrix2x2 to M
    set inv to M.inverse(M.new(2, 0, 0, 4))
    expect inv.a to be 0.5
    expect inv.b to be 0
    expect inv.c to be 0
    expect inv.d to be 0.25
end
test "a matrix multiplied by its inverse is the identity"
    import matrix2x2 to M
    set m to M.new(2, 1, 1, 1)
    expect M.same(M.multiply(m, M.inverse(m)), M.identity()) to be yes
end
test "the inverse multiplied by the matrix is the identity"
    import matrix2x2 to M
    set m to M.new(2, 1, 1, 1)
    expect M.same(M.multiply(M.inverse(m), m), M.identity()) to be yes
end
test "inverse of a reflection is itself"
    import matrix2x2 to M
    set m to M.new(0, 1, 1, 0)
    expect M.same(M.inverse(m), m) to be yes
end
test "apply transforms a point with a rotation matrix"
    import matrix2x2 to M
    set rotation to M.new(0, 0 - 1, 1, 0)
    set point to M.apply(rotation, 1, 0)
    expect point.x to be 0
    expect point.y to be 1
end
test "apply transforms a point with a scaling matrix"
    import matrix2x2 to M
    set point to M.apply(M.new(2, 0, 0, 3), 4, 5)
    expect point.x to be 8
    expect point.y to be 15
end
test "apply with the identity leaves a point unchanged"
    import matrix2x2 to M
    set point to M.apply(M.identity(), 6, 0 - 7)
    expect point.x to be 6
    expect point.y to be 0 - 7
end
test "same distinguishes matrices with different entries"
    import matrix2x2 to M
    expect M.same(M.new(1, 2, 3, 4), M.new(1, 2, 3, 5)) to be no
    expect M.same(M.new(1, 2, 3, 4), M.new(1, 2, 3, 4)) to be yes
    expect M.same(M.new(1, 2, 3, 4), [1, 2, 3, 4]) to be no
end
test "new rejects a non-number coefficient"
    import matrix2x2 to M
    set caught to no
    try
        set m to M.new(1, "2", 3, 4)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "new rejects a missing coefficient"
    import matrix2x2 to M
    set caught to no
    try
        set m to M.new(1, 2, 3, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "determinant rejects a non-record value"
    import matrix2x2 to M
    set caught to no
    try
        M.determinant([1, 2, 3, 4])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "determinant rejects a record with missing fields"
    import matrix2x2 to M
    set caught to no
    try
        M.determinant({a: 1, b: 2, c: 3})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "determinant rejects a record with a non-number field"
    import matrix2x2 to M
    set caught to no
    try
        M.determinant({a: 1, b: "2", c: 3, d: 4})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "transpose rejects a non-record value"
    import matrix2x2 to M
    set caught to no
    try
        M.transpose("matrix")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "multiply rejects an invalid right operand"
    import matrix2x2 to M
    set caught to no
    try
        M.multiply(M.identity(), [1, 2, 3, 4])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "multiply rejects a matrix missing a field"
    import matrix2x2 to M
    set caught to no
    try
        M.multiply({a: 1, b: 2, c: 3}, M.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "inverse rejects a singular matrix"
    import matrix2x2 to M
    set caught to no
    try
        M.inverse(M.new(1, 1, 1, 1))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "inverse rejects the zero matrix"
    import matrix2x2 to M
    set caught to no
    try
        M.inverse(M.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "inverse rejects a record with a non-number field"
    import matrix2x2 to M
    set caught to no
    try
        M.inverse({a: 1, b: 2, c: 3, d: "4"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "apply rejects non-number coordinates"
    import matrix2x2 to M
    set caught to no
    try
        set point to M.apply(M.identity(), "1", 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
