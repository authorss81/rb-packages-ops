module quaternion
    to _q_fail()
        // Redblue has no raise statement; indexing an empty list is the
        // language's own failure path, catchable with try/catch and
        // independent of assertion configuration.
        set q_impossible to [][0]
        give back q_impossible
    end

    to _q_is_finite(value)
        if value is not value then
            give back no
        end
        if value > 1.7976931348623157e308 then
            give back no
        end
        if value < 0 - 1.7976931348623157e308 then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end

    to _q_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if not _q_is_finite(value) then
            give back no
        end
        give back yes
    end

    to _q_number(value)
        if not _q_finite_number(value) then
            give back _q_fail()
        end
        give back value
    end

    to _q_result(w, x, y, z)
        give back {
            w: _q_number(w),
            x: _q_number(x),
            y: _q_number(y),
            z: _q_number(z)
        }
    end

    to _q_is_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 4 then
            give back no
        end
        if not _q_finite_number(value[0]) then
            give back no
        end
        if not _q_finite_number(value[1]) then
            give back no
        end
        if not _q_finite_number(value[2]) then
            give back no
        end
        if not _q_finite_number(value[3]) then
            give back no
        end
        give back yes
    end

    to _q_is_record(value)
        if not is_record(value) then
            give back no
        end
        if not _q_finite_number(value.w) then
            give back no
        end
        if not _q_finite_number(value.x) then
            give back no
        end
        if not _q_finite_number(value.y) then
            give back no
        end
        if not _q_finite_number(value.z) then
            give back no
        end
        give back yes
    end

    to _q_quaternion(value)
        if _q_is_record(value) then
            give back {w: value.w, x: value.x, y: value.y, z: value.z}
        end
        if _q_is_list(value) then
            give back {w: value[0], x: value[1], y: value[2], z: value[3]}
        end
        give back _q_fail()
    end

    to _q_is_vector_record(value)
        if not is_record(value) then
            give back no
        end
        if not _q_finite_number(value.x) then
            give back no
        end
        if not _q_finite_number(value.y) then
            give back no
        end
        if not _q_finite_number(value.z) then
            give back no
        end
        give back yes
    end

    to _q_vector(value)
        if _q_is_vector_record(value) then
            give back {x: value.x, y: value.y, z: value.z}
        end
        if not is_list(value) then
            give back _q_fail()
        end
        if length(value) is not 3 then
            give back _q_fail()
        end
        if not _q_finite_number(value[0]) then
            give back _q_fail()
        end
        if not _q_finite_number(value[1]) then
            give back _q_fail()
        end
        if not _q_finite_number(value[2]) then
            give back _q_fail()
        end
        give back {x: value[0], y: value[1], z: value[2]}
    end

    to _q_max_abs(first, second, third, fourth)
        set q_max to math.abs(first)
        set q_candidate to math.abs(second)
        if q_candidate > q_max then
            set q_max to q_candidate
        end
        set q_candidate to math.abs(third)
        if q_candidate > q_max then
            set q_max to q_candidate
        end
        set q_candidate to math.abs(fourth)
        if q_candidate > q_max then
            set q_max to q_candidate
        end
        give back q_max
    end

    to _q_scaled(value)
        set q_a to _q_quaternion(value)
        set q_max to _q_max_abs(q_a.w, q_a.x, q_a.y, q_a.z)
        if q_max is 0 then
            give back {scale: 0, w: 0, x: 0, y: 0, z: 0}
        end
        give back {
            scale: q_max,
            w: q_a.w / q_max,
            x: q_a.x / q_max,
            y: q_a.y / q_max,
            z: q_a.z / q_max
        }
    end

    to _q_scaled_length(q_a)
        give back math.sqrt(q_a.w * q_a.w + q_a.x * q_a.x + q_a.y * q_a.y + q_a.z * q_a.z)
    end

    to _q_compensated_add(qca_state, qca_value)
        set qca_total to qca_state.sum
        set qca_next to qca_total + qca_value
        set qca_comp to qca_state.comp
        if math.abs(qca_total) >= math.abs(qca_value) then
            set qca_low to qca_total - qca_next
            set qca_correction to qca_low + qca_value
        else
            set qca_low to qca_value - qca_next
            set qca_correction to qca_low + qca_total
        end
        set qca_comp to qca_comp + qca_correction
        give back {sum: qca_next, comp: qca_comp}
    end

    to _q_decompose(qd_value)
        if qd_value is 0 then
            give back {mantissa: 0, exponent: 0}
        end
        set qd_magnitude to math.abs(qd_value)
        set qd_exponent to math.floor(math.log(qd_magnitude) / 0.6931471805599453)
        if qd_exponent > 1023 then
            set qd_exponent to 1023
        end
        if qd_exponent < 0 - 1074 then
            set qd_exponent to 0 - 1074
        end
        set qd_base to math.pow(2, qd_exponent)
        set qd_mantissa to qd_value / qd_base
        while math.abs(qd_mantissa) >= 2 and qd_exponent < 1023
            set qd_mantissa to qd_mantissa / 2
            set qd_exponent to qd_exponent + 1
        end
        while math.abs(qd_mantissa) < 1 and qd_exponent > 0 - 1074
            set qd_mantissa to qd_mantissa * 2
            set qd_exponent to qd_exponent - 1
        end
        give back {mantissa: qd_mantissa, exponent: qd_exponent}
    end

    to _q_product_term(qpt_factors, qpt_exponent_offset)
        set qpt_mantissa to 1
        set qpt_exponent to qpt_exponent_offset
        for each qpt_factor in qpt_factors
            if qpt_factor is 0 then
                give back {mantissa: 0, exponent: 0}
            end
            set qpt_part to _q_decompose(qpt_factor)
            set qpt_mantissa to qpt_mantissa * qpt_part.mantissa
            set qpt_exponent to qpt_exponent + qpt_part.exponent
        end
        give back {mantissa: qpt_mantissa, exponent: qpt_exponent}
    end

    to _q_terms_max_exponent(qte_terms)
        set qte_max to 0 - 1000000000
        for each qte_term in qte_terms
            if qte_term.mantissa is not 0 then
                if qte_term.exponent > qte_max then
                    set qte_max to qte_term.exponent
                end
            end
        end
        give back qte_max
    end

    to _q_scale_term(qsc_mantissa, qsc_exponent)
        if qsc_mantissa is 0 then
            give back 0
        end
        set qsc_part to _q_decompose(qsc_mantissa)
        set qsc_total_exponent to qsc_exponent + qsc_part.exponent
        set qsc_mantissa to qsc_part.mantissa
        if qsc_total_exponent < 0 - 1075 then
            give back 0
        end
        while qsc_total_exponent < 0 - 1074 and qsc_mantissa is not 0
            set qsc_mantissa to qsc_mantissa / 2
            set qsc_total_exponent to qsc_total_exponent + 1
        end
        if qsc_mantissa is 0 then
            give back 0
        end
        if qsc_total_exponent > 1023 then
            give back _q_fail()
        end
        set qsc_value to qsc_mantissa * math.pow(2, qsc_total_exponent)
        if not _q_is_finite(qsc_value) then
            give back _q_fail()
        end
        give back qsc_value
    end

    to _q_sum_terms(qs_terms)
        set qs_groups to [qs_terms]
        set qs_result to {sum: 0, comp: 0}
        while length(qs_groups) > 0
            set qs_group_count to length(qs_groups)
            set qs_group to qs_groups[qs_group_count - 1]
            set qs_remaining to []
            set qs_index to 0
            while qs_index < qs_group_count - 1
                set qs_remaining to push(qs_remaining, qs_groups[qs_index])
                set qs_index to qs_index + 1
            end
            set qs_groups to qs_remaining
            set qs_max_exponent to _q_terms_max_exponent(qs_group)
            if qs_max_exponent >= 0 - 1000000000 then
                set qs_threshold to qs_max_exponent - 600
                set qs_high to []
                set qs_low to []
                for each qs_term in qs_group
                    if qs_term.mantissa is not 0 then
                        if qs_term.exponent >= qs_threshold then
                            set qs_high to push(qs_high, qs_term)
                        else
                            set qs_low to push(qs_low, qs_term)
                        end
                    end
                end
                if length(qs_high) > 0 then
                    set qs_high_state to {sum: 0, comp: 0}
                    for each qs_high_term in qs_high
                        set qs_shift to qs_high_term.exponent - qs_max_exponent
                        set qs_scaled to qs_high_term.mantissa * math.pow(2, qs_shift)
                        set qs_high_state to _q_compensated_add(qs_high_state, qs_scaled)
                    end
                    set qs_high_value to _q_scale_term(qs_high_state.sum + qs_high_state.comp, qs_max_exponent)
                    set qs_result to _q_compensated_add(qs_result, qs_high_value)
                end
                if length(qs_low) > 0 then
                    set qs_groups to push(qs_groups, qs_low)
                end
            end
        end
        give back qs_result.sum + qs_result.comp
    end

    to _q_snap_rotation(qsn_value, qsn_scale)
        if not _q_is_finite(qsn_value) then
            give back _q_fail()
        end
        if not _q_is_finite(qsn_scale) then
            give back _q_fail()
        end
        if qsn_scale < 0 then
            give back _q_fail()
        end
        if math.abs(qsn_value) < 1e-15 * qsn_scale then
            give back 0
        end
        give back qsn_value
    end

    to _q_magnitude(value)
        set q_a to _q_scaled(value)
        if q_a.scale is 0 then
            give back 0
        end
        give back q_a.scale * _q_scaled_length(q_a)
    end

    to _q_scaled_vector(value)
        set q_v to _q_vector(value)
        set q_max to _q_max_abs(q_v.x, q_v.y, q_v.z, 0)
        if q_max is 0 then
            give back {scale: 0, x: 0, y: 0, z: 0}
        end
        give back {
            scale: q_max,
            x: q_v.x / q_max,
            y: q_v.y / q_max,
            z: q_v.z / q_max
        }
    end

    to new(w, x, y, z)
        set q_w to _q_number(w)
        set q_x to _q_number(x)
        set q_y to _q_number(y)
        set q_z to _q_number(z)
        give back {w: q_w, x: q_x, y: q_y, z: q_z}
    end

    to identity()
        give back {w: 1, x: 0, y: 0, z: 0}
    end

    to conjugate(value)
        set q_a to _q_quaternion(value)
        give back _q_result(q_a.w, 0 - q_a.x, 0 - q_a.y, 0 - q_a.z)
    end

    to add(first, second)
        set q_a to _q_quaternion(first)
        set q_b to _q_quaternion(second)
        set q_w to q_a.w + q_b.w
        set q_x to q_a.x + q_b.x
        set q_y to q_a.y + q_b.y
        set q_z to q_a.z + q_b.z
        give back _q_result(q_w, q_x, q_y, q_z)
    end

    to subtract(first, second)
        set q_a to _q_quaternion(first)
        set q_b to _q_quaternion(second)
        set q_w to q_a.w - q_b.w
        set q_x to q_a.x - q_b.x
        set q_y to q_a.y - q_b.y
        set q_z to q_a.z - q_b.z
        give back _q_result(q_w, q_x, q_y, q_z)
    end

    to multiply(first, second)
        set q_a to _q_quaternion(first)
        set q_b to _q_quaternion(second)
        set q_w_terms to []
        set q_w_terms to push(q_w_terms, _q_product_term([q_a.w, q_b.w], 0))
        set q_w_terms to push(q_w_terms, _q_product_term([0 - 1, q_a.x, q_b.x], 0))
        set q_w_terms to push(q_w_terms, _q_product_term([0 - 1, q_a.y, q_b.y], 0))
        set q_w_terms to push(q_w_terms, _q_product_term([0 - 1, q_a.z, q_b.z], 0))
        set q_x_terms to []
        set q_x_terms to push(q_x_terms, _q_product_term([q_a.w, q_b.x], 0))
        set q_x_terms to push(q_x_terms, _q_product_term([q_a.x, q_b.w], 0))
        set q_x_terms to push(q_x_terms, _q_product_term([q_a.y, q_b.z], 0))
        set q_x_terms to push(q_x_terms, _q_product_term([0 - 1, q_a.z, q_b.y], 0))
        set q_y_terms to []
        set q_y_terms to push(q_y_terms, _q_product_term([q_a.w, q_b.y], 0))
        set q_y_terms to push(q_y_terms, _q_product_term([0 - 1, q_a.x, q_b.z], 0))
        set q_y_terms to push(q_y_terms, _q_product_term([q_a.y, q_b.w], 0))
        set q_y_terms to push(q_y_terms, _q_product_term([q_a.z, q_b.x], 0))
        set q_z_terms to []
        set q_z_terms to push(q_z_terms, _q_product_term([q_a.w, q_b.z], 0))
        set q_z_terms to push(q_z_terms, _q_product_term([q_a.x, q_b.y], 0))
        set q_z_terms to push(q_z_terms, _q_product_term([0 - 1, q_a.y, q_b.x], 0))
        set q_z_terms to push(q_z_terms, _q_product_term([q_a.z, q_b.w], 0))
        set q_w to _q_sum_terms(q_w_terms)
        set q_x to _q_sum_terms(q_x_terms)
        set q_y to _q_sum_terms(q_y_terms)
        set q_z to _q_sum_terms(q_z_terms)
        give back _q_result(q_w, q_x, q_y, q_z)
    end

    to scale(value, factor)
        set q_a to _q_quaternion(value)
        set q_factor to _q_number(factor)
        set q_w to q_a.w * q_factor
        set q_x to q_a.x * q_factor
        set q_y to q_a.y * q_factor
        set q_z to q_a.z * q_factor
        give back _q_result(q_w, q_x, q_y, q_z)
    end

    to dot(first, second)
        set q_a to _q_quaternion(first)
        set q_b to _q_quaternion(second)
        set q_terms to []
        set q_terms to push(q_terms, _q_product_term([q_a.w, q_b.w], 0))
        set q_terms to push(q_terms, _q_product_term([q_a.x, q_b.x], 0))
        set q_terms to push(q_terms, _q_product_term([q_a.y, q_b.y], 0))
        set q_terms to push(q_terms, _q_product_term([q_a.z, q_b.z], 0))
        give back _q_number(_q_sum_terms(q_terms))
    end

    to norm_squared(value)
        set q_a to _q_quaternion(value)
        set q_terms to []
        set q_terms to push(q_terms, _q_product_term([q_a.w, q_a.w], 0))
        set q_terms to push(q_terms, _q_product_term([q_a.x, q_a.x], 0))
        set q_terms to push(q_terms, _q_product_term([q_a.y, q_a.y], 0))
        set q_terms to push(q_terms, _q_product_term([q_a.z, q_a.z], 0))
        give back _q_number(_q_sum_terms(q_terms))
    end

    to norm(value)
        give back _q_number(_q_magnitude(value))
    end

    to normalize(value)
        set q_a to _q_scaled(value)
        if q_a.scale is 0 then
            give back _q_fail()
        end
        set q_length to _q_scaled_length(q_a)
        set q_w to q_a.w / q_length
        set q_x to q_a.x / q_length
        set q_y to q_a.y / q_length
        set q_z to q_a.z / q_length
        give back _q_result(q_w, q_x, q_y, q_z)
    end

    to inverse(value)
        set q_a to _q_scaled(value)
        if q_a.scale is 0 then
            give back _q_fail()
        end
        set q_length to _q_scaled_length(q_a)
        set q_norm_squared to q_length * q_length
        set q_w to q_a.w / q_norm_squared / q_a.scale
        set q_x to (0 - q_a.x) / q_norm_squared / q_a.scale
        set q_y to (0 - q_a.y) / q_norm_squared / q_a.scale
        set q_z to (0 - q_a.z) / q_norm_squared / q_a.scale
        give back _q_result(q_w, q_x, q_y, q_z)
    end

    to from_axis_angle(axis, angle)
        set q_axis to _q_scaled_vector(axis)
        set q_angle to _q_number(angle)
        if q_axis.scale is 0 then
            give back _q_fail()
        end
        set q_length to math.sqrt(q_axis.x * q_axis.x + q_axis.y * q_axis.y + q_axis.z * q_axis.z)
        set q_half to q_angle / 2
        set q_sine to math.sin(q_half)
        set q_cosine to math.cos(q_half)
        set q_w to q_cosine
        set q_x to (q_axis.x / q_length) * q_sine
        set q_y to (q_axis.y / q_length) * q_sine
        set q_z to (q_axis.z / q_length) * q_sine
        give back _q_result(q_w, q_x, q_y, q_z)
    end

    to rotate(vector, rotation)
        set q_v to _q_vector(vector)
        set q_q to normalize(rotation)
        if q_q.w < 0 then
            set q_q to {w: 0 - q_q.w, x: 0 - q_q.x, y: 0 - q_q.y, z: 0 - q_q.z}
        end
        set q_vec_norm to math.sqrt(q_q.x * q_q.x + q_q.y * q_q.y + q_q.z * q_q.z)
        if q_q.w < 1e-15 * q_vec_norm then
            set q_q to {w: 0, x: q_q.x, y: q_q.y, z: q_q.z}
        end
        set q_r00_terms to []
        set q_r00_terms to push(q_r00_terms, _q_product_term([1], 0))
        set q_r00_terms to push(q_r00_terms, _q_product_term([0 - 1, q_q.y, q_q.y], 1))
        set q_r00_terms to push(q_r00_terms, _q_product_term([0 - 1, q_q.z, q_q.z], 1))
        set q_r01_terms to []
        set q_r01_terms to push(q_r01_terms, _q_product_term([q_q.x, q_q.y], 1))
        set q_r01_terms to push(q_r01_terms, _q_product_term([0 - 1, q_q.w, q_q.z], 1))
        set q_r02_terms to []
        set q_r02_terms to push(q_r02_terms, _q_product_term([q_q.x, q_q.z], 1))
        set q_r02_terms to push(q_r02_terms, _q_product_term([q_q.w, q_q.y], 1))
        set q_r10_terms to []
        set q_r10_terms to push(q_r10_terms, _q_product_term([q_q.x, q_q.y], 1))
        set q_r10_terms to push(q_r10_terms, _q_product_term([q_q.w, q_q.z], 1))
        set q_r11_terms to []
        set q_r11_terms to push(q_r11_terms, _q_product_term([1], 0))
        set q_r11_terms to push(q_r11_terms, _q_product_term([0 - 1, q_q.x, q_q.x], 1))
        set q_r11_terms to push(q_r11_terms, _q_product_term([0 - 1, q_q.z, q_q.z], 1))
        set q_r12_terms to []
        set q_r12_terms to push(q_r12_terms, _q_product_term([q_q.y, q_q.z], 1))
        set q_r12_terms to push(q_r12_terms, _q_product_term([0 - 1, q_q.w, q_q.x], 1))
        set q_r20_terms to []
        set q_r20_terms to push(q_r20_terms, _q_product_term([q_q.x, q_q.z], 1))
        set q_r20_terms to push(q_r20_terms, _q_product_term([0 - 1, q_q.w, q_q.y], 1))
        set q_r21_terms to []
        set q_r21_terms to push(q_r21_terms, _q_product_term([q_q.y, q_q.z], 1))
        set q_r21_terms to push(q_r21_terms, _q_product_term([q_q.w, q_q.x], 1))
        set q_r22_terms to []
        set q_r22_terms to push(q_r22_terms, _q_product_term([1], 0))
        set q_r22_terms to push(q_r22_terms, _q_product_term([0 - 1, q_q.x, q_q.x], 1))
        set q_r22_terms to push(q_r22_terms, _q_product_term([0 - 1, q_q.y, q_q.y], 1))
        set q_p to _q_sum_terms(q_r00_terms)
        set q_r00 to _q_snap_rotation(q_p, 1 + 2 * (q_q.y * q_q.y + q_q.z * q_q.z))
        set q_p to _q_sum_terms(q_r01_terms)
        set q_r01 to _q_snap_rotation(q_p, 2 * (math.abs(q_q.x * q_q.y) + math.abs(q_q.w * q_q.z)))
        set q_p to _q_sum_terms(q_r02_terms)
        set q_r02 to _q_snap_rotation(q_p, 2 * (math.abs(q_q.x * q_q.z) + math.abs(q_q.w * q_q.y)))
        set q_p to _q_sum_terms(q_r10_terms)
        set q_r10 to _q_snap_rotation(q_p, 2 * (math.abs(q_q.x * q_q.y) + math.abs(q_q.w * q_q.z)))
        set q_p to _q_sum_terms(q_r11_terms)
        set q_r11 to _q_snap_rotation(q_p, 1 + 2 * (q_q.x * q_q.x + q_q.z * q_q.z))
        set q_p to _q_sum_terms(q_r12_terms)
        set q_r12 to _q_snap_rotation(q_p, 2 * (math.abs(q_q.y * q_q.z) + math.abs(q_q.w * q_q.x)))
        set q_p to _q_sum_terms(q_r20_terms)
        set q_r20 to _q_snap_rotation(q_p, 2 * (math.abs(q_q.x * q_q.z) + math.abs(q_q.w * q_q.y)))
        set q_p to _q_sum_terms(q_r21_terms)
        set q_r21 to _q_snap_rotation(q_p, 2 * (math.abs(q_q.y * q_q.z) + math.abs(q_q.w * q_q.x)))
        set q_p to _q_sum_terms(q_r22_terms)
        set q_r22 to _q_snap_rotation(q_p, 1 + 2 * (q_q.x * q_q.x + q_q.y * q_q.y))
        give back {
            x: _q_number(_q_sum_terms([
                _q_product_term([q_r00, q_v.x], 0),
                _q_product_term([q_r01, q_v.y], 0),
                _q_product_term([q_r02, q_v.z], 0)
            ])),
            y: _q_number(_q_sum_terms([
                _q_product_term([q_r10, q_v.x], 0),
                _q_product_term([q_r11, q_v.y], 0),
                _q_product_term([q_r12, q_v.z], 0)
            ])),
            z: _q_number(_q_sum_terms([
                _q_product_term([q_r20, q_v.x], 0),
                _q_product_term([q_r21, q_v.y], 0),
                _q_product_term([q_r22, q_v.z], 0)
            ]))
        }
    end

    to same(left, right)
        set q_a to _q_quaternion(left)
        set q_b to _q_quaternion(right)
        if q_a.w is not q_b.w then
            give back no
        end
        if q_a.x is not q_b.x then
            give back no
        end
        if q_a.y is not q_b.y then
            give back no
        end
        if q_a.z is not q_b.z then
            give back no
        end
        give back yes
    end

    to _q_within(first, second, tolerance)
        if first >= 0 and second < 0 then
            if math.abs(first) > tolerance - math.abs(second) then
                give back no
            end
            give back yes
        end
        if first < 0 and second >= 0 then
            if math.abs(second) > tolerance - math.abs(first) then
                give back no
            end
            give back yes
        end
        if math.abs(first - second) > tolerance then
            give back no
        end
        give back yes
    end

    to close(left, right, tolerance)
        set q_a to _q_quaternion(left)
        set q_b to _q_quaternion(right)
        set q_tolerance to _q_number(tolerance)
        if q_tolerance < 0 then
            give back _q_fail()
        end
        if not _q_within(q_a.w, q_b.w, q_tolerance) then
            give back no
        end
        if not _q_within(q_a.x, q_b.x, q_tolerance) then
            give back no
        end
        if not _q_within(q_a.y, q_b.y, q_tolerance) then
            give back no
        end
        if not _q_within(q_a.z, q_b.z, q_tolerance) then
            give back no
        end
        give back yes
    end

    export new, identity, conjugate, add, subtract, multiply, scale, dot
    export norm_squared, norm, normalize, inverse, from_axis_angle, rotate
    export same, close
end
