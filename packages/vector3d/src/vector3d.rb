// vector3d — pure Redblue 3D spatial vector math.
//
// Vectors are records with numeric x, y and z fields. The public functions
// also accept a three-element list [x, y, z] so callers can use either form.
// new, cross and normalize always answer a record.

module vector3d
    to _v3d_fail()
        // Redblue has no raise statement; indexing an empty list is the
        // language's own failure path, catchable with try/catch.
        set v3d_impossible to [][0]
        give back v3d_impossible
    end

    to _v3d_number(value)
        if not is_number(value) then
            give back _v3d_fail()
        end
        give back value
    end

    to _v3d_is_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 3 then
            give back no
        end
        if not is_number(value[0]) then
            give back no
        end
        if not is_number(value[1]) then
            give back no
        end
        if not is_number(value[2]) then
            give back no
        end
        give back yes
    end

    to _v3d_is_record(value)
        if not is_record(value) then
            give back no
        end
        if not is_number(value.x) then
            give back no
        end
        if not is_number(value.y) then
            give back no
        end
        if not is_number(value.z) then
            give back no
        end
        give back yes
    end

    to _v3d_vector(value)
        if _v3d_is_record(value) then
            give back {x: value.x, y: value.y, z: value.z}
        end
        if _v3d_is_list(value) then
            give back {x: value[0], y: value[1], z: value[2]}
        end
        give back _v3d_fail()
    end

    to new(x, y, z)
        set v3d_x to _v3d_number(x)
        set v3d_y to _v3d_number(y)
        set v3d_z to _v3d_number(z)
        give back {x: v3d_x, y: v3d_y, z: v3d_z}
    end

    to dot(first, second)
        set v3d_a to _v3d_vector(first)
        set v3d_b to _v3d_vector(second)
        give back v3d_a.x * v3d_b.x + v3d_a.y * v3d_b.y + v3d_a.z * v3d_b.z
    end

    to cross(first, second)
        set v3d_a to _v3d_vector(first)
        set v3d_b to _v3d_vector(second)
        give back {
            x: v3d_a.y * v3d_b.z - v3d_a.z * v3d_b.y,
            y: v3d_a.z * v3d_b.x - v3d_a.x * v3d_b.z,
            z: v3d_a.x * v3d_b.y - v3d_a.y * v3d_b.x
        }
    end

    to magnitude(vector)
        set v3d_a to _v3d_vector(vector)
        give back math.sqrt(v3d_a.x * v3d_a.x + v3d_a.y * v3d_a.y + v3d_a.z * v3d_a.z)
    end

    to normalize(vector)
        set v3d_a to _v3d_vector(vector)
        set v3d_length to math.sqrt(v3d_a.x * v3d_a.x + v3d_a.y * v3d_a.y + v3d_a.z * v3d_a.z)
        if v3d_length is 0 then
            give back _v3d_fail()
        end
        give back {
            x: v3d_a.x / v3d_length,
            y: v3d_a.y / v3d_length,
            z: v3d_a.z / v3d_length
        }
    end

    export all
end
