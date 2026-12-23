// math_vec2 — pure Redblue 2D vector math.
//
// A vector is a record with numeric x and y fields. Every public function
// also accepts a two-element list [x, y] so callers can use either form.
// The functions that return a vector always answer a record.

module math_vec2
    to _mv2_fail()
        // Redblue has no raise statement; indexing an empty list is the
        // language's own failure path, catchable with try/catch.
        set mv2_impossible to [][0]
        give back mv2_impossible
    end

    to _mv2_number(value)
        if not is_number(value) then
            give back _mv2_fail()
        end
        give back value
    end

    to _mv2_is_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 2 then
            give back no
        end
        if not is_number(value[0]) then
            give back no
        end
        if not is_number(value[1]) then
            give back no
        end
        give back yes
    end

    to _mv2_is_record(value)
        if not is_record(value) then
            give back no
        end
        if not is_number(value.x) then
            give back no
        end
        if not is_number(value.y) then
            give back no
        end
        give back yes
    end

    to _mv2_vector(value)
        if _mv2_is_record(value) then
            give back {x: value.x, y: value.y}
        end
        if _mv2_is_list(value) then
            give back {x: value[0], y: value[1]}
        end
        give back _mv2_fail()
    end

    to new(x, y)
        set mv2_x to _mv2_number(x)
        set mv2_y to _mv2_number(y)
        give back {x: mv2_x, y: mv2_y}
    end

    to vec2_add(first, second)
        set mv2_a to _mv2_vector(first)
        set mv2_b to _mv2_vector(second)
        give back {x: mv2_a.x + mv2_b.x, y: mv2_a.y + mv2_b.y}
    end

    to vec2_sub(first, second)
        set mv2_a to _mv2_vector(first)
        set mv2_b to _mv2_vector(second)
        give back {x: mv2_a.x - mv2_b.x, y: mv2_a.y - mv2_b.y}
    end

    to vec2_dot(first, second)
        set mv2_a to _mv2_vector(first)
        set mv2_b to _mv2_vector(second)
        give back mv2_a.x * mv2_b.x + mv2_a.y * mv2_b.y
    end

    to vec2_length(vector)
        set mv2_a to _mv2_vector(vector)
        give back math.sqrt(mv2_a.x * mv2_a.x + mv2_a.y * mv2_a.y)
    end

    to vec2_normalize(vector)
        set mv2_a to _mv2_vector(vector)
        set mv2_length to math.sqrt(mv2_a.x * mv2_a.x + mv2_a.y * mv2_a.y)
        if mv2_length is 0 then
            give back _mv2_fail()
        end
        give back {x: mv2_a.x / mv2_length, y: mv2_a.y / mv2_length}
    end

    export all
end
