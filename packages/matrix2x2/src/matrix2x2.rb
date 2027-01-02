module matrix2x2
    to is_matrix(mx_value)
        if not is_record(mx_value) then
            give back no
        end
        set mx_fields to keys(mx_value)
        for each mx_field in ["a", "b", "c", "d"]
            if not contains(mx_fields, mx_field) then
                give back no
            end
        end
        if not is_number(mx_value.a) then
            give back no
        end
        if not is_number(mx_value.b) then
            give back no
        end
        if not is_number(mx_value.c) then
            give back no
        end
        if not is_number(mx_value.d) then
            give back no
        end
        give back yes
    end
    to require_matrix(mx_value)
        if not is_matrix(mx_value) then
            assert(no, yes)
        end
        give back mx_value
    end
    to require_number(mx_value)
        if not is_number(mx_value) then
            assert(no, yes)
        end
        give back mx_value
    end
    to new(mx_a, mx_b, mx_c, mx_d)
        set mx_na to require_number(mx_a)
        set mx_nb to require_number(mx_b)
        set mx_nc to require_number(mx_c)
        set mx_nd to require_number(mx_d)
        give back {a: mx_na, b: mx_nb, c: mx_nc, d: mx_nd}
    end
    to identity()
        give back new(1, 0, 0, 1)
    end
    to determinant(mx_matrix)
        set mx_m to require_matrix(mx_matrix)
        give back mx_m.a * mx_m.d - mx_m.b * mx_m.c
    end
    to transpose(mx_matrix)
        set mx_m to require_matrix(mx_matrix)
        give back {a: mx_m.a, b: mx_m.c, c: mx_m.b, d: mx_m.d}
    end
    to multiply(mx_left, mx_right)
        set mx_m to require_matrix(mx_left)
        set mx_n to require_matrix(mx_right)
        give back {a: mx_m.a * mx_n.a + mx_m.b * mx_n.c, b: mx_m.a * mx_n.b + mx_m.b * mx_n.d, c: mx_m.c * mx_n.a + mx_m.d * mx_n.c, d: mx_m.c * mx_n.b + mx_m.d * mx_n.d}
    end
    to inverse(mx_matrix)
        set mx_m to require_matrix(mx_matrix)
        set mx_det to determinant(mx_m)
        if mx_det is 0 then
            assert(no, yes)
        end
        give back {a: mx_m.d / mx_det, b: (0 - mx_m.b) / mx_det, c: (0 - mx_m.c) / mx_det, d: mx_m.a / mx_det}
    end
    to apply(mx_matrix, mx_x, mx_y)
        set mx_m to require_matrix(mx_matrix)
        set mx_px to require_number(mx_x)
        set mx_py to require_number(mx_y)
        give back {x: mx_m.a * mx_px + mx_m.b * mx_py, y: mx_m.c * mx_px + mx_m.d * mx_py}
    end
    to same(mx_left, mx_right)
        if not is_matrix(mx_left) then
            give back no
        end
        if not is_matrix(mx_right) then
            give back no
        end
        if mx_left.a is not mx_right.a then
            give back no
        end
        if mx_left.b is not mx_right.b then
            give back no
        end
        if mx_left.c is not mx_right.c then
            give back no
        end
        if mx_left.d is not mx_right.d then
            give back no
        end
        give back yes
    end
    export all
end
