// net_http_status — pure Redblue HTTP status code utilities.
//
// Status phrases follow the IANA HTTP Status Code Registry and RFC 9110.
// No mutable module-level lookup table is kept: each registered code maps to a
// fresh primitive string literal inside a private helper. Every public helper
// validates its argument before any classification or lookup so invalid,
// fractional, out-of-range, non-finite, or non-numeric values never crash or
// leak into a class check.
module net_http_status
    // Private-by-convention helper (underscore-prefixed and omitted from the
    // export list below). It takes only the value and performs its own type
    // check so calling it directly can never fail open on non-numbers.
    to _nhs_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        // NaN fails self-equality; +/-Infinity fails x - x is zero.
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end

    to is_status_code(code)
        if not _nhs_is_finite_number(code) then
            give back no
        end
        // Range-check before modulo so arbitrarily large integers cannot be
        // converted to a lossy float representation.
        if code < 100 or code > 599 then
            give back no
        end
        // Accept finite integral values (including integral floats such as
        // 200.0), rejecting fractions without depending on math.floor.
        if code % 1 is not 0 then
            give back no
        end
        give back yes
    end

    to _nhs_phrase_for(code)
        if code is 100 then
            give back "Continue"
        end
        if code is 101 then
            give back "Switching Protocols"
        end
        if code is 102 then
            give back "Processing"
        end
        if code is 103 then
            give back "Early Hints"
        end
        if code is 200 then
            give back "OK"
        end
        if code is 201 then
            give back "Created"
        end
        if code is 202 then
            give back "Accepted"
        end
        if code is 203 then
            give back "Non-Authoritative Information"
        end
        if code is 204 then
            give back "No Content"
        end
        if code is 205 then
            give back "Reset Content"
        end
        if code is 206 then
            give back "Partial Content"
        end
        if code is 207 then
            give back "Multi-Status"
        end
        if code is 208 then
            give back "Already Reported"
        end
        if code is 226 then
            give back "IM Used"
        end
        if code is 300 then
            give back "Multiple Choices"
        end
        if code is 301 then
            give back "Moved Permanently"
        end
        if code is 302 then
            give back "Found"
        end
        if code is 303 then
            give back "See Other"
        end
        if code is 304 then
            give back "Not Modified"
        end
        if code is 305 then
            give back "Use Proxy"
        end
        if code is 307 then
            give back "Temporary Redirect"
        end
        if code is 308 then
            give back "Permanent Redirect"
        end
        if code is 400 then
            give back "Bad Request"
        end
        if code is 401 then
            give back "Unauthorized"
        end
        if code is 402 then
            give back "Payment Required"
        end
        if code is 403 then
            give back "Forbidden"
        end
        if code is 404 then
            give back "Not Found"
        end
        if code is 405 then
            give back "Method Not Allowed"
        end
        if code is 406 then
            give back "Not Acceptable"
        end
        if code is 407 then
            give back "Proxy Authentication Required"
        end
        if code is 408 then
            give back "Request Timeout"
        end
        if code is 409 then
            give back "Conflict"
        end
        if code is 410 then
            give back "Gone"
        end
        if code is 411 then
            give back "Length Required"
        end
        if code is 412 then
            give back "Precondition Failed"
        end
        if code is 413 then
            give back "Content Too Large"
        end
        if code is 414 then
            give back "URI Too Long"
        end
        if code is 415 then
            give back "Unsupported Media Type"
        end
        if code is 416 then
            give back "Range Not Satisfiable"
        end
        if code is 417 then
            give back "Expectation Failed"
        end
        if code is 418 then
            give back "I'm a Teapot"
        end
        if code is 421 then
            give back "Misdirected Request"
        end
        if code is 422 then
            give back "Unprocessable Content"
        end
        if code is 423 then
            give back "Locked"
        end
        if code is 424 then
            give back "Failed Dependency"
        end
        if code is 425 then
            give back "Too Early"
        end
        if code is 426 then
            give back "Upgrade Required"
        end
        if code is 428 then
            give back "Precondition Required"
        end
        if code is 429 then
            give back "Too Many Requests"
        end
        if code is 431 then
            give back "Request Header Fields Too Large"
        end
        if code is 451 then
            give back "Unavailable For Legal Reasons"
        end
        if code is 500 then
            give back "Internal Server Error"
        end
        if code is 501 then
            give back "Not Implemented"
        end
        if code is 502 then
            give back "Bad Gateway"
        end
        if code is 503 then
            give back "Service Unavailable"
        end
        if code is 504 then
            give back "Gateway Timeout"
        end
        if code is 505 then
            give back "HTTP Version Not Supported"
        end
        if code is 506 then
            give back "Variant Also Negotiates"
        end
        if code is 507 then
            give back "Insufficient Storage"
        end
        if code is 508 then
            give back "Loop Detected"
        end
        if code is 510 then
            give back "Not Extended"
        end
        if code is 511 then
            give back "Network Authentication Required"
        end
        give back nothing
    end

    to status_reason_phrase(code)
        if not is_status_code(code) then
            give back nothing
        end
        give back _nhs_phrase_for(code)
    end

    to is_success_status(code)
        if not is_status_code(code) then
            give back no
        end
        if code >= 200 and code < 300 then
            give back yes
        end
        give back no
    end

    to is_redirect_status(code)
        if not is_status_code(code) then
            give back no
        end
        if code >= 300 and code < 400 then
            give back yes
        end
        give back no
    end

    to is_error_status(code)
        if not is_status_code(code) then
            give back no
        end
        if code >= 400 and code < 600 then
            give back yes
        end
        give back no
    end

    export is_status_code, status_reason_phrase, is_success_status, is_redirect_status, is_error_status
end
