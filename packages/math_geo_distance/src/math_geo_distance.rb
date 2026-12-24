module math_geo_distance
    to _geo_pi()
        give back 3.141592653589793
    end
    to _geo_earth_radius()
        give back 6371008.8
    end
    to _geo_wgs84_a()
        give back 6378137.0
    end
    to _geo_wgs84_f()
        give back 0.0033528106647474805
    end
    to _geo_wgs84_b()
        give back 6356752.314245179
    end
    to _geo_fail(message)
        assert(no, "math_geo_distance: " + message)
        give back nothing
    end
    to _geo_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _geo_require_number(value, label)
        if not _geo_is_finite_number(value) then
            give back _geo_fail(label + " must be a finite number")
        end
        give back value
    end
    to _geo_abs(value)
        set geo_v to _geo_require_number(value, "abs input")
        if geo_v is 0 then
            give back 0
        end
        if geo_v < 0 then
            give back 0 - geo_v
        end
        give back geo_v
    end
    to _geo_require_lat(value, label)
        set geo_v to _geo_require_number(value, label)
        if geo_v < -90 or geo_v > 90 then
            give back _geo_fail(label + " must be between -90 and 90 degrees")
        end
        give back geo_v
    end
    to _geo_require_lon(value, label)
        set geo_v to _geo_require_number(value, label)
        if geo_v < -180 or geo_v > 180 then
            give back _geo_fail(label + " must be between -180 and 180 degrees")
        end
        give back geo_v
    end
    to _geo_deg_to_rad(value)
        give back _geo_require_number(value, "degrees") * _geo_pi() / 180
    end
    to _geo_rad_to_deg(value)
        give back _geo_require_number(value, "radians") * 180 / _geo_pi()
    end
    to _geo_clamp_unit(value)
        set geo_v to _geo_require_number(value, "clamp input")
        if geo_v > 1 then
            give back 1
        end
        if geo_v < -1 then
            give back -1
        end
        if geo_v is 0 then
            give back 0
        end
        give back geo_v
    end
    to _geo_atan(x)
        set geo_x to _geo_require_number(x, "atan input")
        set geo_sign to 1
        if geo_x < 0 then
            set geo_sign to -1
            set geo_x to 0 - geo_x
        end
        set geo_offset to 0
        if geo_x > 1 then
            set geo_x to 1 / geo_x
            set geo_offset to _geo_pi() / 2
        end
        set geo_halvings to 0
        while geo_halvings < 8
            set geo_x to geo_x / (1 + math.sqrt(1 + geo_x * geo_x))
            set geo_halvings to geo_halvings + 1
        end
        set geo_term to geo_x
        set geo_sum to geo_x
        set geo_x2 to geo_x * geo_x
        set geo_n to 1
        while geo_n < 20
            set geo_term to (0 - geo_term) * geo_x2
            set geo_sum to geo_sum + geo_term / (2 * geo_n + 1)
            set geo_n to geo_n + 1
        end
        set geo_result to geo_sum
        set geo_k to 0
        while geo_k < geo_halvings
            set geo_result to geo_result * 2
            set geo_k to geo_k + 1
        end
        if geo_offset > 0 then
            set geo_result to geo_offset - geo_result
        end
        if geo_sign < 0 then
            set geo_result to 0 - geo_result
        end
        give back geo_result
    end
    to _geo_atan2(y, x)
        set geo_y to _geo_require_number(y, "atan2 y")
        set geo_x to _geo_require_number(x, "atan2 x")
        if geo_x > 0 then
            give back _geo_atan(geo_y / geo_x)
        end
        if geo_x < 0 then
            if geo_y >= 0 then
                give back _geo_atan(geo_y / geo_x) + _geo_pi()
            end
            give back _geo_atan(geo_y / geo_x) - _geo_pi()
        end
        if geo_y > 0 then
            give back _geo_pi() / 2
        end
        if geo_y < 0 then
            give back (0 - _geo_pi()) / 2
        end
        give back 0
    end
    to _geo_asin(value)
        set geo_v to _geo_clamp_unit(_geo_require_number(value, "asin input"))
        set geo_one_minus to 1 - geo_v * geo_v
        if geo_one_minus < 0 then
            set geo_one_minus to 0
        end
        give back _geo_atan2(geo_v, math.sqrt(geo_one_minus))
    end
    to _geo_acos(value)
        set geo_v to _geo_clamp_unit(_geo_require_number(value, "acos input"))
        set geo_one_minus to 1 - geo_v * geo_v
        if geo_one_minus < 0 then
            set geo_one_minus to 0
        end
        give back _geo_atan2(math.sqrt(geo_one_minus), geo_v)
    end
    to _geo_normalize_lon(value)
        set geo_lon to _geo_require_number(value, "longitude") % 360
        if geo_lon > 180 then
            set geo_lon to geo_lon - 360
        end
        if geo_lon <= -180 then
            set geo_lon to geo_lon + 360
        end
        if geo_lon is 0 then
            give back 0
        end
        give back geo_lon
    end
    to _geo_same_point(lat1, lon1, lat2, lon2)
        if lat1 is not lat2 then
            give back no
        end
        if _geo_abs(lat1) is 90 then
            give back yes
        end
        if _geo_normalize_lon(lon2 - lon1) is 0 then
            give back yes
        end
        give back no
    end
    to _geo_normalize_bearing(value)
        set geo_b to _geo_require_number(value, "bearing") % 360
        if geo_b < 0 then
            set geo_b to geo_b + 360
        end
        if geo_b >= 360 then
            set geo_b to 0
        end
        if geo_b is 0 then
            give back 0
        end
        give back geo_b
    end
    to haversine_distance(lat1, lon1, lat2, lon2)
        set geo_lat1 to _geo_require_lat(lat1, "lat1")
        set geo_lon1 to _geo_require_lon(lon1, "lon1")
        set geo_lat2 to _geo_require_lat(lat2, "lat2")
        set geo_lon2 to _geo_require_lon(lon2, "lon2")
        if _geo_same_point(geo_lat1, geo_lon1, geo_lat2, geo_lon2) then
            give back 0
        end
        set geo_phi1 to _geo_deg_to_rad(geo_lat1)
        set geo_phi2 to _geo_deg_to_rad(geo_lat2)
        set geo_dphi to _geo_deg_to_rad(geo_lat2 - geo_lat1)
        set geo_dlambda to _geo_deg_to_rad(geo_lon2 - geo_lon1)
        set geo_sin_dphi to math.sin(geo_dphi / 2)
        set geo_sin_dlambda to math.sin(geo_dlambda / 2)
        set geo_a to geo_sin_dphi * geo_sin_dphi + math.cos(geo_phi1) * math.cos(geo_phi2) * geo_sin_dlambda * geo_sin_dlambda
        set geo_a to _geo_clamp_unit(geo_a)
        set geo_c to 2 * _geo_atan2(math.sqrt(geo_a), math.sqrt(1 - geo_a))
        give back _geo_earth_radius() * geo_c
    end
    to initial_bearing(lat1, lon1, lat2, lon2)
        set geo_lat1 to _geo_require_lat(lat1, "lat1")
        set geo_lon1 to _geo_require_lon(lon1, "lon1")
        set geo_lat2 to _geo_require_lat(lat2, "lat2")
        set geo_lon2 to _geo_require_lon(lon2, "lon2")
        if _geo_same_point(geo_lat1, geo_lon1, geo_lat2, geo_lon2) then
            give back 0
        end
        set geo_phi1 to _geo_deg_to_rad(geo_lat1)
        set geo_phi2 to _geo_deg_to_rad(geo_lat2)
        set geo_dlambda to _geo_deg_to_rad(_geo_normalize_lon(geo_lon2 - geo_lon1))
        set geo_y to math.sin(geo_dlambda) * math.cos(geo_phi2)
        set geo_x to math.cos(geo_phi1) * math.sin(geo_phi2) - math.sin(geo_phi1) * math.cos(geo_phi2) * math.cos(geo_dlambda)
        set geo_bearing to _geo_rad_to_deg(_geo_atan2(geo_y, geo_x))
        give back _geo_normalize_bearing(geo_bearing)
    end
    to destination_point(lat, lon, bearing_deg, distance_m)
        set geo_lat to _geo_require_lat(lat, "lat")
        set geo_start_lon to _geo_require_lon(lon, "lon")
        set geo_bearing to _geo_require_number(bearing_deg, "bearing_deg")
        set geo_bearing to _geo_normalize_bearing(geo_bearing)
        set geo_distance to _geo_require_number(distance_m, "distance_m")
        if geo_distance < 0 then
            give back _geo_fail("distance_m must not be negative")
        end
        if geo_distance is 0 then
            give back {latitude: geo_lat, longitude: _geo_normalize_lon(geo_start_lon)}
        end
        set geo_phi1 to _geo_deg_to_rad(geo_lat)
        set geo_lambda1 to _geo_deg_to_rad(geo_start_lon)
        set geo_theta to _geo_deg_to_rad(geo_bearing)
        set geo_delta to (geo_distance / _geo_earth_radius()) % (2 * _geo_pi())
        set geo_sin_phi1 to math.sin(geo_phi1)
        set geo_cos_phi1 to math.cos(geo_phi1)
        set geo_sin_delta to math.sin(geo_delta)
        set geo_cos_delta to math.cos(geo_delta)
        set geo_sin_phi2 to geo_sin_phi1 * geo_cos_delta + geo_cos_phi1 * geo_sin_delta * math.cos(geo_theta)
        set geo_phi2 to _geo_asin(geo_sin_phi2)
        set geo_y to math.sin(geo_theta) * geo_sin_delta * geo_cos_phi1
        set geo_x to geo_cos_delta - geo_sin_phi1 * geo_sin_phi2
        set geo_lambda2 to geo_lambda1 + _geo_atan2(geo_y, geo_x)
        set geo_lat2 to _geo_rad_to_deg(geo_phi2)
        if not _geo_is_finite_number(geo_lat2) then
            give back _geo_fail("destination latitude is not finite")
        end
        if not _geo_is_finite_number(geo_lambda2) then
            give back _geo_fail("destination longitude is not finite")
        end
        if geo_lat2 > 90 then
            set geo_lat2 to 90
        end
        if geo_lat2 < -90 then
            set geo_lat2 to -90
        end
        set geo_lon2 to _geo_normalize_lon(_geo_rad_to_deg(geo_lambda2))
        if _geo_abs(geo_lat) is 90 then
            if geo_lat > 0 then
                set geo_lon2 to _geo_normalize_lon(geo_start_lon + 180 - geo_bearing)
            else
                set geo_lon2 to _geo_normalize_lon(geo_start_lon + geo_bearing)
            end
            if geo_delta > _geo_pi() then
                set geo_lon2 to _geo_normalize_lon(geo_lon2 + 180)
            end
        end
        give back {latitude: geo_lat2, longitude: geo_lon2}
    end
    to vincenty_distance(lat1, lon1, lat2, lon2)
        set geo_lat1 to _geo_require_lat(lat1, "lat1")
        set geo_lon1 to _geo_require_lon(lon1, "lon1")
        set geo_lat2 to _geo_require_lat(lat2, "lat2")
        set geo_lon2 to _geo_require_lon(lon2, "lon2")
        if _geo_same_point(geo_lat1, geo_lon1, geo_lat2, geo_lon2) then
            give back 0
        end
        set geo_a to _geo_wgs84_a()
        set geo_f to _geo_wgs84_f()
        set geo_b to _geo_wgs84_b()
        set geo_phi1 to _geo_deg_to_rad(geo_lat1)
        set geo_phi2 to _geo_deg_to_rad(geo_lat2)
        set geo_u1 to _geo_atan2((1 - geo_f) * math.sin(geo_phi1), math.cos(geo_phi1))
        set geo_u2 to _geo_atan2((1 - geo_f) * math.sin(geo_phi2), math.cos(geo_phi2))
        set geo_sin_u1 to math.sin(geo_u1)
        set geo_cos_u1 to math.cos(geo_u1)
        set geo_sin_u2 to math.sin(geo_u2)
        set geo_cos_u2 to math.cos(geo_u2)
        set geo_l to _geo_deg_to_rad(_geo_normalize_lon(geo_lon2 - geo_lon1))
        set geo_lambda to geo_l
        set geo_lambda_prev to geo_l
        set geo_iter to 0
        set geo_converged to no
        set geo_sin_sigma to 0
        set geo_cos_sigma to 0
        set geo_sigma to 0
        set geo_sin_alpha to 0
        set geo_cos_sq_alpha to 0
        set geo_cos2_sigma_m to 0
        while geo_iter < 200
            set geo_sin_lambda to math.sin(geo_lambda)
            set geo_cos_lambda to math.cos(geo_lambda)
            set geo_sin_sigma_term1 to geo_cos_u2 * geo_sin_lambda
            set geo_sin_sigma_term2 to geo_cos_u1 * geo_sin_u2 - geo_sin_u1 * geo_cos_u2 * geo_cos_lambda
            set geo_sin_sigma to math.sqrt(geo_sin_sigma_term1 * geo_sin_sigma_term1 + geo_sin_sigma_term2 * geo_sin_sigma_term2)
            if geo_sin_sigma is 0 then
                give back haversine_distance(lat1, lon1, lat2, lon2)
            end
            set geo_cos_sigma to geo_sin_u1 * geo_sin_u2 + geo_cos_u1 * geo_cos_u2 * geo_cos_lambda
            set geo_sigma to _geo_atan2(geo_sin_sigma, geo_cos_sigma)
            set geo_sin_alpha to geo_cos_u1 * geo_cos_u2 * geo_sin_lambda / geo_sin_sigma
            set geo_cos_sq_alpha to 1 - geo_sin_alpha * geo_sin_alpha
            if geo_cos_sq_alpha < 0 then
                set geo_cos_sq_alpha to 0
            end
            if _geo_abs(geo_cos_sq_alpha) < 0.000000000001 then
                set geo_cos2_sigma_m to 0
            else
                set geo_cos2_sigma_m to geo_cos_sigma - 2 * geo_sin_u1 * geo_sin_u2 / geo_cos_sq_alpha
            end
            set geo_c to geo_f / 16 * geo_cos_sq_alpha * (4 + geo_f * (4 - 3 * geo_cos_sq_alpha))
            set geo_lambda_prev to geo_lambda
            set geo_lambda to geo_l + (1 - geo_c) * geo_f * geo_sin_alpha * (geo_sigma + geo_c * geo_sin_sigma * (geo_cos2_sigma_m + geo_c * geo_cos_sigma * ((0 - 1) + 2 * geo_cos2_sigma_m * geo_cos2_sigma_m)))
            if _geo_abs(geo_lambda - geo_lambda_prev) < 0.000000000001 then
                set geo_converged to yes
                break
            end
            set geo_iter to geo_iter + 1
        end
        if not geo_converged then
            give back haversine_distance(lat1, lon1, lat2, lon2)
        end
        set geo_u_sq to geo_cos_sq_alpha * (geo_a * geo_a - geo_b * geo_b) / (geo_b * geo_b)
        set geo_a_coeff to 1 + geo_u_sq / 16384 * (4096 + geo_u_sq * ((0 - 768) + geo_u_sq * (320 - 175 * geo_u_sq)))
        set geo_b_coeff to geo_u_sq / 1024 * (256 + geo_u_sq * ((0 - 128) + geo_u_sq * (74 - 47 * geo_u_sq)))
        set geo_delta_sigma to geo_b_coeff * geo_sin_sigma * (geo_cos2_sigma_m + geo_b_coeff / 4 * (geo_cos_sigma * ((0 - 1) + 2 * geo_cos2_sigma_m * geo_cos2_sigma_m) - geo_b_coeff / 6 * geo_cos2_sigma_m * ((0 - 3) + 4 * geo_sin_sigma * geo_sin_sigma) * ((0 - 3) + 4 * geo_cos2_sigma_m * geo_cos2_sigma_m)))
        set geo_s to geo_b * geo_a_coeff * (geo_sigma - geo_delta_sigma)
        if not _geo_is_finite_number(geo_s) then
            give back haversine_distance(lat1, lon1, lat2, lon2)
        end
        if geo_s < 0 then
            give back haversine_distance(lat1, lon1, lat2, lon2)
        end
        give back geo_s
    end
end
