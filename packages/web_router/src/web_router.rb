// web_router - a pure Redblue HTTP route matcher.
//
// Routes are registered with new_router and add_route. A route pattern is a
// slash separated path whose segments may be static text, named parameters
// (:id), optional trailing parameters (:id?) or a trailing catch-all (*path).
// match_route returns a result record describing the winning route, the
// captured parameters, the status (200, 404 or 405) and the allowed methods.
//
// The implementation is deliberately value oriented: a router is an ordinary
// record created by new_router, and add_route returns the updated router. A
// small module level registry keeps the latest router value for each router id
// so that callers that ignore the returned record still observe later updates.
// Long-lived processes can prune that registry with release_router (or its
// forget_router alias); a released handle then behaves as a stable snapshot.
//
// Semantics are modeled on the well-tested Express/path-to-regexp router
// (MIT), Go net/http ServeMux and chi (MIT), and the route matching described
// by RFC 9110 (HTTP Semantics). The implementation is original pure Redblue
// and performs no host calls.
module web_router
    constant WR_NUL to bytes.text([0])
    constant WR_REPLACEMENT to bytes.text([239, 191, 189])
    constant WR_KNOWN_METHODS to ["GET", "HEAD", "POST", "PUT", "DELETE", "CONNECT", "OPTIONS", "TRACE", "PATCH", "PROPFIND", "PROPPATCH", "MKCOL", "COPY", "MOVE", "LOCK", "UNLOCK", "PURGE"]

    set _wr_routers to []
    set _wr_id_states to []
    set _wr_next_id to 1
    set _wr_next_order to 1

    to _wr_fail(reason)
        assert(no, "web_router: " + reason)
        give back nothing
    end

    to _wr_control_sequence_length(byte_list, index)
        set wr_csl_total to length(byte_list)
        set wr_csl_first to byte_list[index]
        if wr_csl_first >= 194 and wr_csl_first <= 223 then
            if index + 1 < wr_csl_total then
                set wr_csl_second to byte_list[index + 1]
                if wr_csl_first is 194 then
                    if wr_csl_second >= 128 and wr_csl_second <= 159 then
                        give back 2
                    end
                    if wr_csl_second is 173 then
                        give back 2
                    end
                else if wr_csl_first is 216 then
                    if wr_csl_second >= 128 and wr_csl_second <= 133 then
                        give back 2
                    end
                    if wr_csl_second is 156 then
                        give back 2
                    end
                else if wr_csl_first is 219 then
                    if wr_csl_second is 157 then
                        give back 2
                    end
                else if wr_csl_first is 220 then
                    if wr_csl_second is 143 then
                        give back 2
                    end
                end
            end
            give back 0
        end
        if wr_csl_first >= 224 and wr_csl_first <= 239 then
            if index + 2 < wr_csl_total then
                set wr_csl_second to byte_list[index + 1]
                set wr_csl_third to byte_list[index + 2]
                if wr_csl_first is 224 then
                    if wr_csl_second is 162 then
                        if wr_csl_third is 144 or wr_csl_third is 145 then
                            give back 3
                        end
                    end
                    if wr_csl_second is 163 and wr_csl_third is 162 then
                        give back 3
                    end
                else if wr_csl_first is 225 then
                    if wr_csl_second is 160 and wr_csl_third is 142 then
                        give back 3
                    end
                else if wr_csl_first is 226 then
                    if wr_csl_second is 128 then
                        if wr_csl_third >= 139 and wr_csl_third <= 143 then
                            give back 3
                        end
                        if wr_csl_third >= 168 and wr_csl_third <= 174 then
                            give back 3
                        end
                    end
                    if wr_csl_second is 129 then
                        if wr_csl_third >= 160 and wr_csl_third <= 175 then
                            give back 3
                        end
                    end
                else if wr_csl_first is 239 then
                    if wr_csl_second is 187 and wr_csl_third is 191 then
                        give back 3
                    end
                    if wr_csl_second is 191 then
                        if wr_csl_third >= 185 and wr_csl_third <= 187 then
                            give back 3
                        end
                    end
                end
            end
            give back 0
        end
        if wr_csl_first >= 240 and wr_csl_first <= 244 then
            if index + 3 < wr_csl_total then
                set wr_csl_second to byte_list[index + 1]
                set wr_csl_third to byte_list[index + 2]
                set wr_csl_fourth to byte_list[index + 3]
                if wr_csl_first is 240 then
                    if wr_csl_second is 145 then
                        if wr_csl_third is 130 and wr_csl_fourth is 189 then
                            give back 4
                        end
                        if wr_csl_third is 131 and wr_csl_fourth is 141 then
                            give back 4
                        end
                    end
                    if wr_csl_second is 147 and wr_csl_third is 144 then
                        if wr_csl_fourth >= 176 and wr_csl_fourth <= 191 then
                            give back 4
                        end
                    end
                    if wr_csl_second is 155 and wr_csl_third is 178 then
                        if wr_csl_fourth >= 160 and wr_csl_fourth <= 163 then
                            give back 4
                        end
                    end
                    if wr_csl_second is 157 and wr_csl_third is 133 then
                        if wr_csl_fourth >= 179 and wr_csl_fourth <= 186 then
                            give back 4
                        end
                    end
                else if wr_csl_first is 243 then
                    if wr_csl_second is 160 then
                        if wr_csl_third is 128 then
                            if wr_csl_fourth is 129 then
                                give back 4
                            end
                            if wr_csl_fourth >= 160 and wr_csl_fourth <= 191 then
                                give back 4
                            end
                        end
                        if wr_csl_third is 129 then
                            if wr_csl_fourth >= 128 and wr_csl_fourth <= 191 then
                                give back 4
                            end
                        end
                    end
                end
            end
            give back 0
        end
        give back 0
    end

    to _wr_has_control_byte(value)
        set wr_hcb_bytes to bytes.from_text(value)
        set wr_hcb_total to length(wr_hcb_bytes)
        set wr_hcb_index to 0
        while wr_hcb_index < wr_hcb_total
            set wr_hcb_byte to wr_hcb_bytes[wr_hcb_index]
            if wr_hcb_byte < 32 then
                give back yes
            end
            if wr_hcb_byte is 127 then
                give back yes
            end
            if wr_hcb_byte >= 194 then
                if _wr_control_sequence_length(wr_hcb_bytes, wr_hcb_index) > 0 then
                    give back yes
                end
            end
            set wr_hcb_index to wr_hcb_index + 1
        end
        give back no
    end

    to _wr_require_text(value, label)
        if not is_text(value) then
            _wr_fail(label + " must be text")
        end
        if text.contains(value, WR_NUL) then
            _wr_fail(label + " must not contain a NUL character")
        end
        if _wr_has_control_byte(value) then
            _wr_fail(label + " must not contain ASCII control characters")
        end
        give back value
    end

    to _wr_trim_ascii_sp(value)
        set wr_tas_bytes to bytes.from_text(value)
        set wr_tas_total to length(wr_tas_bytes)
        set wr_tas_start to 0
        while wr_tas_start < wr_tas_total
            if wr_tas_bytes[wr_tas_start] is not 32 then
                break
            end
            set wr_tas_start to wr_tas_start + 1
        end
        set wr_tas_end to wr_tas_total
        while wr_tas_end > wr_tas_start
            if wr_tas_bytes[wr_tas_end - 1] is not 32 then
                break
            end
            set wr_tas_end to wr_tas_end - 1
        end
        if wr_tas_start is 0 and wr_tas_end is wr_tas_total then
            give back value
        end
        set wr_tas_output to []
        set wr_tas_index to wr_tas_start
        while wr_tas_index < wr_tas_end
            append("wr_tas_output", wr_tas_bytes[wr_tas_index])
            set wr_tas_index to wr_tas_index + 1
        end
        give back bytes.text(wr_tas_output)
    end

    to _wr_unicode_space_sequence_length(byte_list, index)
        set wr_uss_total to length(byte_list)
        set wr_uss_first to byte_list[index]
        if wr_uss_first is 194 then
            if index + 1 < wr_uss_total then
                if byte_list[index + 1] is 160 then
                    give back 2
                end
            end
            give back 0
        end
        if wr_uss_first is 225 then
            if index + 2 < wr_uss_total then
                if byte_list[index + 1] is 154 and byte_list[index + 2] is 128 then
                    give back 3
                end
            end
            give back 0
        end
        if wr_uss_first is 226 then
            if index + 2 < wr_uss_total then
                set wr_uss_second to byte_list[index + 1]
                set wr_uss_third to byte_list[index + 2]
                if wr_uss_second is 128 then
                    if wr_uss_third >= 128 and wr_uss_third <= 138 then
                        give back 3
                    end
                    if wr_uss_third is 175 then
                        give back 3
                    end
                end
                if wr_uss_second is 129 then
                    if wr_uss_third is 159 then
                        give back 3
                    end
                end
            end
            give back 0
        end
        if wr_uss_first is 227 then
            if index + 2 < wr_uss_total then
                if byte_list[index + 1] is 128 and byte_list[index + 2] is 128 then
                    give back 3
                end
            end
            give back 0
        end
        give back 0
    end

    to _wr_has_unicode_edge_space(value)
        set wr_hues_bytes to bytes.from_text(value)
        set wr_hues_total to length(wr_hues_bytes)
        if wr_hues_total is 0 then
            give back no
        end
        if _wr_unicode_space_sequence_length(wr_hues_bytes, 0) > 0 then
            give back yes
        end
        if wr_hues_total >= 2 then
            if _wr_unicode_space_sequence_length(wr_hues_bytes, wr_hues_total - 2) is 2 then
                give back yes
            end
        end
        if wr_hues_total >= 3 then
            if _wr_unicode_space_sequence_length(wr_hues_bytes, wr_hues_total - 3) is 3 then
                give back yes
            end
        end
        give back no
    end

    to _wr_require_router(router)
        if not is_record(router) then
            _wr_fail("a router must be a record created by new_router")
        end
        if not is_list(router.routes) then
            _wr_fail("a router must contain a routes list")
        end
        give back router
    end

    to _wr_id_state(id)
        for each wr_is_state in _wr_id_states
            if wr_is_state.id is id then
                give back wr_is_state
            end
        end
        give back nothing
    end

    to _wr_put_id_state(state)
        set wr_pis_kept to []
        set wr_pis_replaced to no
        for each wr_pis_state in _wr_id_states
            if wr_pis_state.id is state.id then
                set wr_pis_kept to push(wr_pis_kept, state)
                set wr_pis_replaced to yes
            else
                set wr_pis_kept to push(wr_pis_kept, wr_pis_state)
            end
        end
        if wr_pis_replaced is no then
            set wr_pis_kept to push(wr_pis_kept, state)
        end
        set _wr_id_states to wr_pis_kept
        give back state
    end

    to _wr_reusable_id_state()
        for each wr_ris_state in _wr_id_states
            if wr_ris_state.released then
                give back wr_ris_state
            end
        end
        give back nothing
    end

    to _wr_retired(router)
        if router.id is nothing then
            give back no
        end
        set wr_rt_state to _wr_id_state(router.id)
        if wr_rt_state is nothing then
            give back no
        end
        if router.generation is not wr_rt_state.generation then
            give back yes
        end
        give back wr_rt_state.released
    end

    to _wr_find(router)
        _wr_require_router(router)
        if router.id is not nothing then
            if _wr_retired(router) then
                give back router
            end
            for each wr_find_stored in _wr_routers
                if wr_find_stored.id is router.id and wr_find_stored.generation is router.generation then
                    give back wr_find_stored
                end
            end
        end
        give back router
    end

    to _wr_save(router)
        if router.id is nothing then
            give back router
        end
        if _wr_retired(router) then
            give back router
        end
        set wr_save_kept to []
        set wr_save_replaced to no
        for each wr_save_stored in _wr_routers
            if wr_save_stored.id is router.id and wr_save_stored.generation is router.generation then
                set wr_save_kept to push(wr_save_kept, router)
                set wr_save_replaced to yes
            else
                set wr_save_kept to push(wr_save_kept, wr_save_stored)
            end
        end
        if wr_save_replaced is no then
            set wr_save_kept to push(wr_save_kept, router)
        end
        set _wr_routers to wr_save_kept
        give back router
    end

    to release_router(router)
        _wr_require_router(router)
        set wr_release_router to _wr_find(router)
        if wr_release_router.id is nothing then
            give back wr_release_router
        end
        set wr_release_state to _wr_id_state(wr_release_router.id)
        if wr_release_state is not nothing then
            if wr_release_router.generation is wr_release_state.generation then
                _wr_put_id_state({id: wr_release_state.id, generation: wr_release_state.generation, released: yes})
            end
        end
        set wr_release_kept to []
        for each wr_release_stored in _wr_routers
            if wr_release_stored.id is not wr_release_router.id or wr_release_stored.generation is not wr_release_router.generation then
                set wr_release_kept to push(wr_release_kept, wr_release_stored)
            end
        end
        set _wr_routers to wr_release_kept
        give back wr_release_router
    end

    to forget_router(router)
        give back release_router(router)
    end

    to _wr_option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end

    to _wr_yes_no(value, label)
        if value is yes or value is no then
            give back value
        end
        if value is 1 then
            give back yes
        end
        if value is 0 then
            give back no
        end
        if is_text(value) then
            set wr_yn_word to lowercase(trim(value))
            if wr_yn_word is "yes" or wr_yn_word is "true" or wr_yn_word is "1" or wr_yn_word is "on" then
                give back yes
            end
            if wr_yn_word is "no" or wr_yn_word is "false" or wr_yn_word is "0" or wr_yn_word is "off" then
                give back no
            end
        end
        _wr_fail(label + " must be a yes/no value")
        give back no
    end

    to _wr_name_start_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte is 95 then
            give back yes
        end
        give back no
    end

    to _wr_name_part_byte(byte)
        if _wr_name_start_byte(byte) then
            give back yes
        end
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte is 45 then
            give back yes
        end
        give back no
    end

    to _wr_valid_param_name(name)
        if not is_text(name) then
            give back no
        end
        set wr_vpn_bytes to bytes.from_text(name)
        set wr_vpn_total to length(wr_vpn_bytes)
        if wr_vpn_total is 0 then
            give back no
        end
        if not _wr_name_start_byte(wr_vpn_bytes[0]) then
            give back no
        end
        set wr_vpn_index to 1
        while wr_vpn_index < wr_vpn_total
            if not _wr_name_part_byte(wr_vpn_bytes[wr_vpn_index]) then
                give back no
            end
            set wr_vpn_index to wr_vpn_index + 1
        end
        give back yes
    end

    to _wr_method_token_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte is 33 or byte is 35 or byte is 36 or byte is 37 or byte is 38 or byte is 39 or byte is 42 or byte is 43 or byte is 45 or byte is 46 or byte is 94 or byte is 95 or byte is 96 or byte is 124 or byte is 126 then
            give back yes
        end
        give back no
    end

    to _wr_is_method_token(value)
        if not is_text(value) then
            give back no
        end
        set wr_imt_text to _wr_trim_ascii_sp(value)
        if wr_imt_text is "" then
            give back no
        end
        set wr_imt_bytes to bytes.from_text(wr_imt_text)
        set wr_imt_index to 0
        while wr_imt_index < length(wr_imt_bytes)
            if not _wr_method_token_byte(wr_imt_bytes[wr_imt_index]) then
                give back no
            end
            set wr_imt_index to wr_imt_index + 1
        end
        give back yes
    end

    to _wr_normalize_method(method)
        set wr_nm_text to _wr_require_text(method, "a route method")
        set wr_nm_text to _wr_trim_ascii_sp(wr_nm_text)
        if wr_nm_text is "" then
            _wr_fail("a route method must not be empty")
        end
        set wr_nm_bytes to bytes.from_text(wr_nm_text)
        set wr_nm_total to length(wr_nm_bytes)
        set wr_nm_index to 0
        while wr_nm_index < wr_nm_total
            if not _wr_method_token_byte(wr_nm_bytes[wr_nm_index]) then
                _wr_fail("a route method may only contain RFC 9110 token characters")
            end
            set wr_nm_index to wr_nm_index + 1
        end
        set wr_nm_upper to uppercase(wr_nm_text)
        if wr_nm_upper is "ANY" or wr_nm_upper is "ALL" or wr_nm_upper is "*" then
            give back "*"
        end
        give back wr_nm_upper
    end

    to _wr_normalize_methods(method)
        set wr_nms_result to []
        if is_text(method) then
            set wr_nms_result to push(wr_nms_result, _wr_normalize_method(method))
        else if is_list(method) then
            if length(method) is 0 then
                _wr_fail("a route needs at least one method")
            end
            for each wr_nms_item in method
                set wr_nms_result to push(wr_nms_result, _wr_normalize_method(wr_nms_item))
            end
        else
            _wr_fail("a route method must be text or a list of methods")
        end
        set wr_nms_unique to []
        set wr_nms_wildcard to no
        for each wr_nms_name in wr_nms_result
            if wr_nms_name is "*" then
                set wr_nms_wildcard to yes
            else if not (wr_nms_name is in wr_nms_unique) then
                set wr_nms_unique to push(wr_nms_unique, wr_nms_name)
            end
        end
        if wr_nms_wildcard then
            give back ["*"]
        end
        if length(wr_nms_unique) is 0 then
            _wr_fail("a route needs at least one method")
        end
        give back wr_nms_unique
    end

    to _wr_parse_pattern(pattern)
        set wr_pp_text to _wr_require_text(pattern, "a route pattern")
        set wr_pp_text to _wr_trim_ascii_sp(wr_pp_text)
        if _wr_has_unicode_edge_space(wr_pp_text) then
            _wr_fail("a route pattern must not start or end with Unicode whitespace")
        end
        if wr_pp_text is "" then
            set wr_pp_text to "/"
        end
        if not starts_with(wr_pp_text, "/") then
            set wr_pp_text to "/" + wr_pp_text
        end
        if text.contains(wr_pp_text, "#") then
            _wr_fail("a route pattern must not contain '#'")
        end

        set wr_pp_parts to []
        for each wr_pp_part in text.split(wr_pp_text, "/")
            if wr_pp_part is not "" then
                set wr_pp_parts to push(wr_pp_parts, wr_pp_part)
            end
        end

        set wr_pp_segments to []
        set wr_pp_names to []
        set wr_pp_static to 0
        set wr_pp_params to 0
        set wr_pp_wildcard to no
        set wr_pp_index to 0
        while wr_pp_index < length(wr_pp_parts)
            set wr_pp_part to wr_pp_parts[wr_pp_index]
            set wr_pp_is_last to wr_pp_index is length(wr_pp_parts) - 1
            if starts_with(wr_pp_part, ":") then
                set wr_pp_name to text.slice(wr_pp_part, 1, length(wr_pp_part) - 1)
                set wr_pp_optional to no
                if ends_with(wr_pp_name, "?") then
                    set wr_pp_optional to yes
                    set wr_pp_name to text.slice(wr_pp_name, 0, length(wr_pp_name) - 1)
                end
                if not _wr_valid_param_name(wr_pp_name) then
                    _wr_fail("invalid parameter name '" + wr_pp_name + "' in pattern '" + wr_pp_text + "'")
                end
                if wr_pp_name is in wr_pp_names then
                    _wr_fail("duplicate parameter name '" + wr_pp_name + "' in pattern '" + wr_pp_text + "'")
                end
                if wr_pp_optional and not wr_pp_is_last then
                    _wr_fail("an optional parameter must be the final pattern segment")
                end
                set wr_pp_names to push(wr_pp_names, wr_pp_name)
                set wr_pp_params to wr_pp_params + 1
                if wr_pp_optional then
                    set wr_pp_segments to push(wr_pp_segments, {kind: "optional", name: wr_pp_name, value: ""})
                else
                    set wr_pp_segments to push(wr_pp_segments, {kind: "param", name: wr_pp_name, value: ""})
                end
            else if starts_with(wr_pp_part, "*") then
                if not wr_pp_is_last then
                    _wr_fail("a catch-all parameter must be the final pattern segment")
                end
                if wr_pp_wildcard then
                    _wr_fail("a route pattern may contain only one catch-all parameter")
                end
                set wr_pp_star_name to text.slice(wr_pp_part, 1, length(wr_pp_part) - 1)
                set wr_pp_star_bytes to bytes.from_text(wr_pp_star_name)
                set wr_pp_star_index to 0
                while wr_pp_star_index < length(wr_pp_star_bytes)
                    if wr_pp_star_bytes[wr_pp_star_index] is not 42 then
                        break
                    end
                    set wr_pp_star_index to wr_pp_star_index + 1
                end
                set wr_pp_name to text.slice(wr_pp_star_name, wr_pp_star_index, length(wr_pp_star_name) - wr_pp_star_index)
                if wr_pp_name is "" then
                    set wr_pp_name to "wildcard"
                end
                if not _wr_valid_param_name(wr_pp_name) then
                    _wr_fail("invalid catch-all name '" + wr_pp_name + "' in pattern '" + wr_pp_text + "'")
                end
                if wr_pp_name is in wr_pp_names then
                    _wr_fail("duplicate parameter name '" + wr_pp_name + "' in pattern '" + wr_pp_text + "'")
                end
                set wr_pp_wildcard to yes
                set wr_pp_names to push(wr_pp_names, wr_pp_name)
                set wr_pp_params to wr_pp_params + 1
                set wr_pp_segments to push(wr_pp_segments, {kind: "wildcard", name: wr_pp_name, value: ""})
            else
                if text.contains(wr_pp_part, "?") then
                    _wr_fail("a static route segment must not contain '?'")
                end
                set wr_pp_static to wr_pp_static + 1
                set wr_pp_segments to push(wr_pp_segments, {kind: "static", name: "", value: wr_pp_part})
            end
            set wr_pp_index to wr_pp_index + 1
        end

        give back {
            pattern: wr_pp_text,
            segments: wr_pp_segments,
            param_names: wr_pp_names,
            static_count: wr_pp_static,
            param_count: wr_pp_params,
            has_wildcard: wr_pp_wildcard
        }
    end

    to _wr_hex_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back byte - 48
        end
        if byte >= 65 and byte <= 70 then
            give back byte - 55
        end
        if byte >= 97 and byte <= 102 then
            give back byte - 87
        end
        give back nothing
    end

    to _wr_bytes_to_text_or_nothing(byte_list)
        try
            give back bytes.text(byte_list)
        catch wr_bytes_problem
            give back nothing
        end
    end

    to _wr_utf8_sequence_length(byte)
        if byte < 128 then
            give back 1
        end
        if byte >= 194 and byte <= 223 then
            give back 2
        end
        if byte >= 224 and byte <= 239 then
            give back 3
        end
        if byte >= 240 and byte <= 244 then
            give back 4
        end
        give back nothing
    end

    to _wr_percent_decode_safe(value)
        if text.index_of(value, "%") is nothing then
            give back value
        end
        set wr_pds_bytes to bytes.from_text(value)
        set wr_pds_total to length(wr_pds_bytes)
        set wr_pds_tokens to []
        set wr_pds_index to 0
        while wr_pds_index < wr_pds_total
            set wr_pds_byte to wr_pds_bytes[wr_pds_index]
            if wr_pds_byte is not 37 then
                append("wr_pds_tokens", {esc: no, byte: wr_pds_byte, high: 0, low: 0})
                set wr_pds_index to wr_pds_index + 1
            else
                set wr_pds_high to nothing
                set wr_pds_low to nothing
                if wr_pds_index + 2 < wr_pds_total then
                    set wr_pds_high to _wr_hex_byte(wr_pds_bytes[wr_pds_index + 1])
                    set wr_pds_low to _wr_hex_byte(wr_pds_bytes[wr_pds_index + 2])
                end
                if wr_pds_high is not nothing and wr_pds_low is not nothing then
                    append("wr_pds_tokens", {esc: yes, byte: wr_pds_high * 16 + wr_pds_low, high: wr_pds_bytes[wr_pds_index + 1], low: wr_pds_bytes[wr_pds_index + 2]})
                    set wr_pds_index to wr_pds_index + 3
                else
                    append("wr_pds_tokens", {esc: no, byte: 37, high: 0, low: 0})
                    set wr_pds_index to wr_pds_index + 1
                end
            end
        end

        set wr_pds_output to []
        set wr_pds_token_count to length(wr_pds_tokens)
        set wr_pds_index to 0
        while wr_pds_index < wr_pds_token_count
            set wr_pds_token to wr_pds_tokens[wr_pds_index]
            if wr_pds_token.esc is no then
                append("wr_pds_output", wr_pds_token.byte)
                set wr_pds_index to wr_pds_index + 1
            else
                set wr_pds_run_end to wr_pds_index
                while wr_pds_run_end < wr_pds_token_count
                    if wr_pds_tokens[wr_pds_run_end].esc is no then
                        break
                    end
                    set wr_pds_run_end to wr_pds_run_end + 1
                end
                set wr_pds_cursor to wr_pds_index
                while wr_pds_cursor < wr_pds_run_end
                    set wr_pds_lead to wr_pds_tokens[wr_pds_cursor].byte
                    set wr_pds_need to _wr_utf8_sequence_length(wr_pds_lead)
                    set wr_pds_decoded to nothing
                    if wr_pds_need is not nothing then
                        if wr_pds_cursor + wr_pds_need <= wr_pds_run_end then
                            set wr_pds_candidate to []
                            set wr_pds_candidate_index to wr_pds_cursor
                            while wr_pds_candidate_index < wr_pds_cursor + wr_pds_need
                                append("wr_pds_candidate", wr_pds_tokens[wr_pds_candidate_index].byte)
                                set wr_pds_candidate_index to wr_pds_candidate_index + 1
                            end
                            set wr_pds_decoded to _wr_bytes_to_text_or_nothing(wr_pds_candidate)
                        end
                    end
                    if wr_pds_decoded is nothing then
                        append("wr_pds_output", 37)
                        append("wr_pds_output", wr_pds_tokens[wr_pds_cursor].high)
                        append("wr_pds_output", wr_pds_tokens[wr_pds_cursor].low)
                        set wr_pds_cursor to wr_pds_cursor + 1
                    else
                        for each wr_pds_decoded_byte in bytes.from_text(wr_pds_decoded)
                            append("wr_pds_output", wr_pds_decoded_byte)
                        end
                        set wr_pds_cursor to wr_pds_cursor + wr_pds_need
                    end
                end
                set wr_pds_index to wr_pds_run_end
            end
        end
        give back bytes.text(wr_pds_output)
    end

    to _wr_sanitize_controls(value)
        set wr_sc_bytes to bytes.from_text(value)
        set wr_sc_total to length(wr_sc_bytes)
        set wr_sc_output to []
        set wr_sc_changed to no
        set wr_sc_index to 0
        while wr_sc_index < wr_sc_total
            set wr_sc_byte to wr_sc_bytes[wr_sc_index]
            if wr_sc_byte < 32 or wr_sc_byte is 127 then
                for each wr_sc_replacement_byte in bytes.from_text(WR_REPLACEMENT)
                    append("wr_sc_output", wr_sc_replacement_byte)
                end
                set wr_sc_changed to yes
                set wr_sc_index to wr_sc_index + 1
            else
                set wr_sc_sequence to 0
                if wr_sc_byte >= 194 then
                    set wr_sc_sequence to _wr_control_sequence_length(wr_sc_bytes, wr_sc_index)
                end
                if wr_sc_sequence > 0 then
                    for each wr_sc_replacement_byte in bytes.from_text(WR_REPLACEMENT)
                        append("wr_sc_output", wr_sc_replacement_byte)
                    end
                    set wr_sc_changed to yes
                    set wr_sc_index to wr_sc_index + wr_sc_sequence
                else
                    append("wr_sc_output", wr_sc_byte)
                    set wr_sc_index to wr_sc_index + 1
                end
            end
        end
        if wr_sc_changed is no then
            give back value
        end
        give back bytes.text(wr_sc_output)
    end

    to _wr_percent_decode(value)
        give back _wr_sanitize_controls(_wr_percent_decode_safe(value))
    end

    to _wr_path_only(path)
        set wr_po_text to _wr_require_text(path, "a request path")
        set wr_po_text to _wr_trim_ascii_sp(wr_po_text)
        set wr_po_cut to nothing
        set wr_po_question to text.index_of(wr_po_text, "?")
        if wr_po_question is not nothing then
            set wr_po_cut to wr_po_question
        end
        set wr_po_hash to text.index_of(wr_po_text, "#")
        if wr_po_hash is not nothing then
            if wr_po_cut is nothing then
                set wr_po_cut to wr_po_hash
            else if wr_po_hash < wr_po_cut then
                set wr_po_cut to wr_po_hash
            end
        end
        if wr_po_cut is not nothing then
            set wr_po_text to text.slice(wr_po_text, 0, wr_po_cut)
        end
        if _wr_has_unicode_edge_space(wr_po_text) then
            _wr_fail("a request path must not start or end with Unicode whitespace")
        end
        if wr_po_text is "" then
            set wr_po_text to "/"
        end
        give back wr_po_text
    end

    to _wr_canonical_path(segments)
        if length(segments) is 0 then
            give back "/"
        end
        give back "/" + text.join(segments, "/")
    end

    to _wr_looks_like_path(value)
        if not is_text(value) then
            give back no
        end
        if _wr_is_method_token(value) then
            give back no
        end
        if value is "" then
            give back yes
        end
        if starts_with(value, "/") then
            give back yes
        end
        if text.contains(value, "/") or text.contains(value, "?") or text.contains(value, "#") then
            give back yes
        end
        give back no
    end

    to _wr_is_known_method(value)
        if not _wr_is_method_token(value) then
            give back no
        end
        give back uppercase(_wr_trim_ascii_sp(value)) is in WR_KNOWN_METHODS
    end

    to _wr_first_static_key(route, case_sensitive)
        if length(route.segments) is 0 then
            give back nothing
        end
        set wr_fsk_first to route.segments[0]
        if wr_fsk_first.kind is not "static" then
            give back nothing
        end
        set wr_fsk_key to _wr_percent_decode(wr_fsk_first.value)
        if case_sensitive is no then
            set wr_fsk_key to lowercase(wr_fsk_key)
        end
        give back wr_fsk_key
    end

    to _wr_candidates(router, request_segments)
        if not ("static_index" is in keys(router)) then
            give back router.routes
        end
        if not ("dynamic_routes" is in keys(router)) then
            give back router.routes
        end
        if not is_record(router.static_index) then
            give back router.routes
        end
        if not is_list(router.dynamic_routes) then
            give back router.routes
        end

        set wr_cand_result to []
        for each wr_cand_route in router.dynamic_routes
            set wr_cand_result to push(wr_cand_result, wr_cand_route)
        end
        if length(request_segments) > 0 then
            set wr_cand_key to _wr_percent_decode(request_segments[0])
            if router.case_sensitive is no then
                set wr_cand_key to lowercase(wr_cand_key)
            end
            set wr_cand_bucket to collections.get(router.static_index, wr_cand_key).value
            if wr_cand_bucket is not nothing then
                for each wr_cand_route in wr_cand_bucket
                    set wr_cand_result to push(wr_cand_result, wr_cand_route)
                end
            end
        end
        give back wr_cand_result
    end

    to _wr_better(score, static_count, param_count, has_wildcard, order, best_score, best_static, best_param, best_wildcard, best_order, has_best)
        if has_best is no then
            give back yes
        end
        if score > best_score then
            give back yes
        end
        if score < best_score then
            give back no
        end
        if static_count > best_static then
            give back yes
        end
        if static_count < best_static then
            give back no
        end
        if param_count < best_param then
            give back yes
        end
        if param_count > best_param then
            give back no
        end
        if has_wildcard is no and best_wildcard is yes then
            give back yes
        end
        if has_wildcard is yes and best_wildcard is no then
            give back no
        end
        if order < best_order then
            give back yes
        end
        give back no
    end

    to _wr_captured_value(captures, name)
        for each wr_cv_pair in captures
            if wr_cv_pair[0] is name then
                give back wr_cv_pair[1]
            end
        end
        give back nothing
    end

    to _wr_build_params(names, captures)
        set wr_bp_values to []
        for each wr_bp_name in names
            set wr_bp_values to push(wr_bp_values, _wr_captured_value(captures, wr_bp_name))
        end
        give back collections.namedtuple(names, wr_bp_values)
    end

    to _wr_match_segments(route, request_segments, case_sensitive)
        set wr_ms_pattern to route.segments
        set wr_ms_pattern_count to length(wr_ms_pattern)
        set wr_ms_request_count to length(request_segments)
        set wr_ms_has_wildcard to no
        set wr_ms_has_optional to no
        if wr_ms_pattern_count > 0 then
            set wr_ms_last to wr_ms_pattern[wr_ms_pattern_count - 1]
            if wr_ms_last.kind is "wildcard" then
                set wr_ms_has_wildcard to yes
            else if wr_ms_last.kind is "optional" then
                set wr_ms_has_optional to yes
            end
        end

        set wr_ms_required to wr_ms_pattern_count
        if wr_ms_has_wildcard or wr_ms_has_optional then
            set wr_ms_required to wr_ms_pattern_count - 1
        end

        if wr_ms_has_wildcard then
            if wr_ms_request_count < wr_ms_required then
                give back {matched: no}
            end
        else if wr_ms_has_optional then
            if wr_ms_request_count < wr_ms_required or wr_ms_request_count > wr_ms_required + 1 then
                give back {matched: no}
            end
        else
            if wr_ms_request_count is not wr_ms_pattern_count then
                give back {matched: no}
            end
        end

        set wr_ms_captures to []
        set wr_ms_score to 0
        set wr_ms_static to 0
        set wr_ms_index to 0
        while wr_ms_index < wr_ms_required
            set wr_ms_part to wr_ms_pattern[wr_ms_index]
            set wr_ms_request to request_segments[wr_ms_index]
            if wr_ms_part.kind is "static" then
                set wr_ms_expected to _wr_percent_decode(wr_ms_part.value)
                set wr_ms_actual to _wr_percent_decode(wr_ms_request)
                if case_sensitive is no then
                    set wr_ms_expected to lowercase(wr_ms_expected)
                    set wr_ms_actual to lowercase(wr_ms_actual)
                end
                if wr_ms_expected is not wr_ms_actual then
                    give back {matched: no}
                end
                set wr_ms_score to wr_ms_score + 4
                set wr_ms_static to wr_ms_static + 1
            else
                set wr_ms_captures to push(wr_ms_captures, [wr_ms_part.name, _wr_percent_decode(wr_ms_request)])
                set wr_ms_score to wr_ms_score + 2
            end
            set wr_ms_index to wr_ms_index + 1
        end

        if wr_ms_has_wildcard then
            set wr_ms_wildcard to wr_ms_pattern[wr_ms_pattern_count - 1]
            set wr_ms_rest to []
            set wr_ms_rest_index to wr_ms_required
            while wr_ms_rest_index < wr_ms_request_count
                set wr_ms_rest to push(wr_ms_rest, _wr_percent_decode(request_segments[wr_ms_rest_index]))
                set wr_ms_rest_index to wr_ms_rest_index + 1
            end
            set wr_ms_captures to push(wr_ms_captures, [wr_ms_wildcard.name, text.join(wr_ms_rest, "/")])
            if length(wr_ms_rest) > 0 then
                set wr_ms_score to wr_ms_score + 1
            end
        else if wr_ms_has_optional then
            if wr_ms_request_count is wr_ms_required + 1 then
                set wr_ms_optional to wr_ms_pattern[wr_ms_pattern_count - 1]
                set wr_ms_captures to push(wr_ms_captures, [wr_ms_optional.name, _wr_percent_decode(request_segments[wr_ms_required])])
                set wr_ms_score to wr_ms_score + 2
            end
        end

        give back {
            matched: yes,
            captures: wr_ms_captures,
            score: wr_ms_score,
            static_count: wr_ms_static
        }
    end

    to _wr_route_method(route, method)
        if "*" is in route.methods then
            give back method
        end
        if method is in route.methods then
            give back method
        end
        if method is "HEAD" and "GET" is in route.methods then
            give back "GET"
        end
        give back nothing
    end

    to _wr_add_allowed(allowed, route)
        if "*" is in allowed then
            give back allowed
        end
        if "*" is in route.methods then
            give back ["*"]
        end
        set wr_aa_result to allowed
        for each wr_aa_method in route.methods
            if not (wr_aa_method is in wr_aa_result) then
                set wr_aa_result to push(wr_aa_result, wr_aa_method)
            end
            if wr_aa_method is "GET" and not ("HEAD" is in wr_aa_result) then
                set wr_aa_result to push(wr_aa_result, "HEAD")
            end
        end
        give back wr_aa_result
    end

    to _wr_unique_sorted(values)
        set wr_us_unique to []
        for each wr_us_value in values
            if not (wr_us_value is in wr_us_unique) then
                set wr_us_unique to push(wr_us_unique, wr_us_value)
            end
        end
        give back sort(wr_us_unique)
    end

    to new_router(options)
        set wr_new_options to options
        if wr_new_options is nothing then
            set wr_new_options to {}
        end
        if not is_record(wr_new_options) then
            _wr_fail("new_router options must be a record")
        end
        set wr_new_case_sensitive to _wr_yes_no(_wr_option(wr_new_options, "case_sensitive", yes), "case_sensitive")
        set wr_new_reusable to _wr_reusable_id_state()
        if wr_new_reusable is nothing then
            set wr_new_id to _wr_next_id
            set wr_new_generation to 1
            set _wr_next_id to _wr_next_id + 1
            set _wr_id_states to push(_wr_id_states, {id: wr_new_id, generation: wr_new_generation, released: no})
        else
            set wr_new_id to wr_new_reusable.id
            set wr_new_generation to wr_new_reusable.generation + 1
            _wr_put_id_state({id: wr_new_id, generation: wr_new_generation, released: no})
        end
        set wr_new_router to {
            id: wr_new_id,
            generation: wr_new_generation,
            routes: [],
            route_count: 0,
            case_sensitive: wr_new_case_sensitive,
            static_index: collections.defaultdict(nothing),
            dynamic_routes: []
        }
        give back _wr_save(wr_new_router)
    end

    to add_route(router, method, pattern, handler, name)
        if is_record(method) and pattern is nothing then
            set wr_ar_spec to method
            set wr_ar_method to wr_ar_spec.method
            set wr_ar_pattern to wr_ar_spec.path
            if wr_ar_pattern is nothing then
                set wr_ar_pattern to wr_ar_spec.pattern
            end
            set wr_ar_handler to wr_ar_spec.handler
            set wr_ar_name to wr_ar_spec.name
        else
            set wr_ar_method to method
            set wr_ar_pattern to pattern
            set wr_ar_handler to handler
            set wr_ar_name to name
            if wr_ar_handler is nothing and is_text(wr_ar_method) and _wr_looks_like_path(wr_ar_method) then
                if wr_ar_pattern is nothing then
                    _wr_fail("a short-form route needs a handler")
                end
                set wr_ar_handler to wr_ar_pattern
                set wr_ar_pattern to wr_ar_method
                set wr_ar_method to "GET"
            end
        end

        set wr_ar_router to _wr_find(router)
        set wr_ar_methods to _wr_normalize_methods(wr_ar_method)
        set wr_ar_parsed to _wr_parse_pattern(wr_ar_pattern)
        set wr_ar_route to {
            methods: wr_ar_methods,
            pattern: wr_ar_parsed.pattern,
            segments: wr_ar_parsed.segments,
            param_names: wr_ar_parsed.param_names,
            static_count: wr_ar_parsed.static_count,
            param_count: wr_ar_parsed.param_count,
            has_wildcard: wr_ar_parsed.has_wildcard,
            handler: wr_ar_handler,
            name: wr_ar_name,
            order: _wr_next_order
        }
        set _wr_next_order to _wr_next_order + 1
        set wr_ar_router.routes to push(wr_ar_router.routes, wr_ar_route)
        set wr_ar_router.route_count to length(wr_ar_router.routes)
        if "static_index" is in keys(wr_ar_router) then
            if "dynamic_routes" is in keys(wr_ar_router) then
                if is_record(wr_ar_router.static_index) then
                    if is_list(wr_ar_router.dynamic_routes) then
                        set wr_ar_key to _wr_first_static_key(wr_ar_route, wr_ar_router.case_sensitive)
                        if wr_ar_key is nothing then
                            set wr_ar_router.dynamic_routes to push(wr_ar_router.dynamic_routes, wr_ar_route)
                        else
                            set wr_ar_bucket to collections.get(wr_ar_router.static_index, wr_ar_key).value
                            if wr_ar_bucket is nothing then
                                set wr_ar_bucket to []
                            end
                            set wr_ar_bucket to push(wr_ar_bucket, wr_ar_route)
                            set wr_ar_router.static_index to collections.put(wr_ar_router.static_index, wr_ar_key, wr_ar_bucket)
                        end
                    end
                end
            end
        end
        give back _wr_save(wr_ar_router)
    end

    to split_segments(path)
        set wr_ss_text to _wr_require_text(path, "a path")
        set wr_ss_segments to []
        if wr_ss_text is "" then
            give back wr_ss_segments
        end
        for each wr_ss_part in text.split(wr_ss_text, "/")
            if wr_ss_part is not "" then
                set wr_ss_segments to push(wr_ss_segments, wr_ss_part)
            end
        end
        give back wr_ss_segments
    end

    to match_route(router, method, path)
        if path is nothing then
            if is_text(method) then
                if _wr_is_known_method(method) then
                    _wr_fail("a request path is required for method '" + trim(method) + "'")
                end
                set path to method
                set method to "GET"
            end
        end
        if is_text(method) and is_text(path) then
            if _wr_is_method_token(path) and _wr_looks_like_path(method) and not _wr_is_method_token(method) then
                set wr_mr_swap to method
                set method to path
                set path to wr_mr_swap
            end
        end
        if method is nothing then
            set method to "GET"
        end
        set wr_mr_method to _wr_normalize_method(method)
        set wr_mr_raw_path to _wr_path_only(path)
        set wr_mr_segments to split_segments(wr_mr_raw_path)
        set wr_mr_path to _wr_canonical_path(wr_mr_segments)
        set wr_mr_router to _wr_find(router)

        set wr_mr_allowed to []
        set wr_mr_best_found to no
        set wr_mr_best_route to nothing
        set wr_mr_best_match to nothing
        set wr_mr_best_method to nothing
        set wr_mr_best_score to 0
        set wr_mr_best_static to 0
        set wr_mr_best_param to 0
        set wr_mr_best_wildcard to no
        set wr_mr_best_order to 0
        set wr_mr_best_priority to 0
        set wr_mr_best_head_fallback to no

        set wr_mr_any_found to no
        set wr_mr_any_score to 0
        set wr_mr_any_static to 0
        set wr_mr_any_param to 0
        set wr_mr_any_wildcard to no
        set wr_mr_any_order to 0

        set wr_mr_candidates to _wr_candidates(wr_mr_router, wr_mr_segments)
        for each wr_mr_route in wr_mr_candidates
            set wr_mr_trial to _wr_match_segments(wr_mr_route, wr_mr_segments, wr_mr_router.case_sensitive)
            if wr_mr_trial.matched is yes then
                set wr_mr_allowed to _wr_add_allowed(wr_mr_allowed, wr_mr_route)
                if _wr_better(wr_mr_trial.score, wr_mr_trial.static_count, wr_mr_route.param_count, wr_mr_route.has_wildcard, wr_mr_route.order, wr_mr_any_score, wr_mr_any_static, wr_mr_any_param, wr_mr_any_wildcard, wr_mr_any_order, wr_mr_any_found) then
                    set wr_mr_any_found to yes
                    set wr_mr_any_score to wr_mr_trial.score
                    set wr_mr_any_static to wr_mr_trial.static_count
                    set wr_mr_any_param to wr_mr_route.param_count
                    set wr_mr_any_wildcard to wr_mr_route.has_wildcard
                    set wr_mr_any_order to wr_mr_route.order
                end
                set wr_mr_used to _wr_route_method(wr_mr_route, wr_mr_method)
                if wr_mr_used is not nothing then
                    set wr_mr_priority to 2
                    if "*" is in wr_mr_route.methods then
                        set wr_mr_priority to 1
                    else if wr_mr_used is "GET" and wr_mr_method is "HEAD" then
                        set wr_mr_priority to 0
                    end
                    set wr_mr_take to no
                    if wr_mr_best_found is no then
                        set wr_mr_take to yes
                    else if wr_mr_priority > wr_mr_best_priority then
                        set wr_mr_take to yes
                    else if wr_mr_priority is wr_mr_best_priority then
                        if _wr_better(wr_mr_trial.score, wr_mr_trial.static_count, wr_mr_route.param_count, wr_mr_route.has_wildcard, wr_mr_route.order, wr_mr_best_score, wr_mr_best_static, wr_mr_best_param, wr_mr_best_wildcard, wr_mr_best_order, wr_mr_best_found) then
                            set wr_mr_take to yes
                        end
                    end
                    if wr_mr_take then
                        set wr_mr_best_found to yes
                        set wr_mr_best_route to wr_mr_route
                        set wr_mr_best_match to wr_mr_trial
                        set wr_mr_best_method to wr_mr_used
                        set wr_mr_best_score to wr_mr_trial.score
                        set wr_mr_best_static to wr_mr_trial.static_count
                        set wr_mr_best_param to wr_mr_route.param_count
                        set wr_mr_best_wildcard to wr_mr_route.has_wildcard
                        set wr_mr_best_order to wr_mr_route.order
                        set wr_mr_best_priority to wr_mr_priority
                        if wr_mr_used is "GET" and wr_mr_method is "HEAD" then
                            set wr_mr_best_head_fallback to yes
                        else
                            set wr_mr_best_head_fallback to no
                        end
                    end
                end
            end
        end

        set wr_mr_allowed_sorted to _wr_unique_sorted(wr_mr_allowed)

        if wr_mr_best_found then
            set wr_mr_params to _wr_build_params(wr_mr_best_route.param_names, wr_mr_best_match.captures)
            give back {
                matched: yes,
                status: 200,
                method_allowed: yes,
                path: wr_mr_path,
                raw_path: wr_mr_raw_path,
                method: wr_mr_method,
                route_method: wr_mr_best_method,
                head_fallback: wr_mr_best_head_fallback,
                route: wr_mr_best_route,
                handler: wr_mr_best_route.handler,
                params: wr_mr_params,
                allowed_methods: wr_mr_allowed_sorted
            }
        end

        if wr_mr_any_found then
            give back {
                matched: no,
                status: 405,
                method_allowed: no,
                path: wr_mr_path,
                raw_path: wr_mr_raw_path,
                method: wr_mr_method,
                route_method: nothing,
                head_fallback: no,
                route: nothing,
                handler: nothing,
                params: collections.namedtuple([], []),
                allowed_methods: wr_mr_allowed_sorted
            }
        end

        give back {
            matched: no,
            status: 404,
            method_allowed: no,
            path: wr_mr_path,
            raw_path: wr_mr_raw_path,
            method: wr_mr_method,
            route_method: nothing,
            head_fallback: no,
            route: nothing,
            handler: nothing,
            params: collections.namedtuple([], []),
            allowed_methods: wr_mr_allowed_sorted
        }
    end

    to method_allowed(router, first, second)
        set wr_ma_method to nothing
        set wr_ma_path to nothing
        if second is nothing then
            if _wr_is_known_method(first) then
                set wr_ma_method to first
                set wr_ma_path to "/"
            else
                set wr_ma_path to first
                set wr_ma_method to "GET"
            end
        else if _wr_looks_like_path(first) and _wr_is_method_token(second) and not _wr_is_method_token(first) then
            set wr_ma_path to first
            set wr_ma_method to second
        else
            set wr_ma_method to first
            set wr_ma_path to second
        end
        if wr_ma_path is nothing then
            _wr_fail("a request path is required")
        end
        set wr_ma_result to match_route(router, wr_ma_method, wr_ma_path)
        give back wr_ma_result.method_allowed
    end

    to allowed_methods(router, path)
        set wr_am_path to _wr_require_text(path, "a request path")
        set wr_am_result to match_route(router, "GET", wr_am_path)
        give back wr_am_result.allowed_methods
    end

    to route_count(router)
        give back length(_wr_find(router).routes)
    end

    to clear_routes(router)
        set wr_cr_router to _wr_find(router)
        set wr_cr_router.routes to []
        set wr_cr_router.route_count to 0
        if "static_index" is in keys(wr_cr_router) then
            set wr_cr_router.static_index to collections.defaultdict(nothing)
        end
        if "dynamic_routes" is in keys(wr_cr_router) then
            set wr_cr_router.dynamic_routes to []
        end
        give back _wr_save(wr_cr_router)
    end

    export all
end
