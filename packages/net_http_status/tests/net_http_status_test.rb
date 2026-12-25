test "status_reason_phrase resolves common HTTP codes"
    import net_http_status
    expect net_http_status.status_reason_phrase(100) to be "Continue"
    expect net_http_status.status_reason_phrase(200) to be "OK"
    expect net_http_status.status_reason_phrase(201) to be "Created"
    expect net_http_status.status_reason_phrase(204) to be "No Content"
    expect net_http_status.status_reason_phrase(301) to be "Moved Permanently"
    expect net_http_status.status_reason_phrase(302) to be "Found"
    expect net_http_status.status_reason_phrase(304) to be "Not Modified"
    expect net_http_status.status_reason_phrase(400) to be "Bad Request"
    expect net_http_status.status_reason_phrase(401) to be "Unauthorized"
    expect net_http_status.status_reason_phrase(403) to be "Forbidden"
    expect net_http_status.status_reason_phrase(404) to be "Not Found"
    expect net_http_status.status_reason_phrase(418) to be "I'm a Teapot"
    expect net_http_status.status_reason_phrase(429) to be "Too Many Requests"
    expect net_http_status.status_reason_phrase(500) to be "Internal Server Error"
    expect net_http_status.status_reason_phrase(503) to be "Service Unavailable"
end

test "status_reason_phrase returns nothing for unknown or invalid codes"
    import net_http_status
    expect net_http_status.status_reason_phrase(99) to be nothing
    expect net_http_status.status_reason_phrase(209) to be nothing
    expect net_http_status.status_reason_phrase(600) to be nothing
    expect net_http_status.status_reason_phrase(-1) to be nothing
    expect net_http_status.status_reason_phrase(200.5) to be nothing
    expect net_http_status.status_reason_phrase("200") to be nothing
    expect net_http_status.status_reason_phrase(nothing) to be nothing
end

test "is_success_status identifies 2xx codes"
    import net_http_status
    expect net_http_status.is_success_status(200) to be yes
    expect net_http_status.is_success_status(201) to be yes
    expect net_http_status.is_success_status(204) to be yes
    expect net_http_status.is_success_status(299) to be yes
    expect net_http_status.is_success_status(199) to be no
    expect net_http_status.is_success_status(300) to be no
    expect net_http_status.is_success_status(404) to be no
end

test "is_redirect_status identifies 3xx codes"
    import net_http_status
    expect net_http_status.is_redirect_status(300) to be yes
    expect net_http_status.is_redirect_status(301) to be yes
    expect net_http_status.is_redirect_status(302) to be yes
    expect net_http_status.is_redirect_status(307) to be yes
    expect net_http_status.is_redirect_status(399) to be yes
    expect net_http_status.is_redirect_status(200) to be no
    expect net_http_status.is_redirect_status(400) to be no
end

test "is_error_status identifies 4xx and 5xx codes"
    import net_http_status
    expect net_http_status.is_error_status(400) to be yes
    expect net_http_status.is_error_status(404) to be yes
    expect net_http_status.is_error_status(418) to be yes
    expect net_http_status.is_error_status(429) to be yes
    expect net_http_status.is_error_status(499) to be yes
    expect net_http_status.is_error_status(500) to be yes
    expect net_http_status.is_error_status(503) to be yes
    expect net_http_status.is_error_status(599) to be yes
    expect net_http_status.is_error_status(200) to be no
    expect net_http_status.is_error_status(302) to be no
    expect net_http_status.is_error_status(399) to be no
end

test "classification rejects invalid inputs"
    import net_http_status
    expect net_http_status.is_success_status(200.0) to be yes
    expect net_http_status.is_success_status("200") to be no
    expect net_http_status.is_success_status(nothing) to be no
    expect net_http_status.is_redirect_status(301.1) to be no
    expect net_http_status.is_redirect_status([]) to be no
    expect net_http_status.is_error_status(-500) to be no
    expect net_http_status.is_error_status({ code: 500 }) to be no
end
