module net_http_status
    constant STATUS_PHRASES to [
        { code: 100, phrase: "Continue" },
        { code: 101, phrase: "Switching Protocols" },
        { code: 102, phrase: "Processing" },
        { code: 103, phrase: "Early Hints" },
        { code: 200, phrase: "OK" },
        { code: 201, phrase: "Created" },
        { code: 202, phrase: "Accepted" },
        { code: 203, phrase: "Non-Authoritative Information" },
        { code: 204, phrase: "No Content" },
        { code: 205, phrase: "Reset Content" },
        { code: 206, phrase: "Partial Content" },
        { code: 207, phrase: "Multi-Status" },
        { code: 208, phrase: "Already Reported" },
        { code: 226, phrase: "IM Used" },
        { code: 300, phrase: "Multiple Choices" },
        { code: 301, phrase: "Moved Permanently" },
        { code: 302, phrase: "Found" },
        { code: 303, phrase: "See Other" },
        { code: 304, phrase: "Not Modified" },
        { code: 305, phrase: "Use Proxy" },
        { code: 307, phrase: "Temporary Redirect" },
        { code: 308, phrase: "Permanent Redirect" },
        { code: 400, phrase: "Bad Request" },
        { code: 401, phrase: "Unauthorized" },
        { code: 402, phrase: "Payment Required" },
        { code: 403, phrase: "Forbidden" },
        { code: 404, phrase: "Not Found" },
        { code: 405, phrase: "Method Not Allowed" },
        { code: 406, phrase: "Not Acceptable" },
        { code: 407, phrase: "Proxy Authentication Required" },
        { code: 408, phrase: "Request Timeout" },
        { code: 409, phrase: "Conflict" },
        { code: 410, phrase: "Gone" },
        { code: 411, phrase: "Length Required" },
        { code: 412, phrase: "Precondition Failed" },
        { code: 413, phrase: "Content Too Large" },
        { code: 414, phrase: "URI Too Long" },
        { code: 415, phrase: "Unsupported Media Type" },
        { code: 416, phrase: "Range Not Satisfiable" },
        { code: 417, phrase: "Expectation Failed" },
        { code: 418, phrase: "I'm a Teapot" },
        { code: 421, phrase: "Misdirected Request" },
        { code: 422, phrase: "Unprocessable Content" },
        { code: 423, phrase: "Locked" },
        { code: 424, phrase: "Failed Dependency" },
        { code: 425, phrase: "Too Early" },
        { code: 426, phrase: "Upgrade Required" },
        { code: 428, phrase: "Precondition Required" },
        { code: 429, phrase: "Too Many Requests" },
        { code: 431, phrase: "Request Header Fields Too Large" },
        { code: 451, phrase: "Unavailable For Legal Reasons" },
        { code: 500, phrase: "Internal Server Error" },
        { code: 501, phrase: "Not Implemented" },
        { code: 502, phrase: "Bad Gateway" },
        { code: 503, phrase: "Service Unavailable" },
        { code: 504, phrase: "Gateway Timeout" },
        { code: 505, phrase: "HTTP Version Not Supported" },
        { code: 506, phrase: "Variant Also Negotiates" },
        { code: 507, phrase: "Insufficient Storage" },
        { code: 508, phrase: "Loop Detected" },
        { code: 510, phrase: "Not Extended" },
        { code: 511, phrase: "Network Authentication Required" }
    ]

    to is_status_code(code)
        if not is_number(code) then
            give back no
        end
        if code is not math.floor(code) then
            give back no
        end
        if code < 100 then
            give back no
        end
        if code > 599 then
            give back no
        end
        give back yes
    end

    to status_reason_phrase(code)
        if not is_status_code(code) then
            give back nothing
        end
        for each entry in STATUS_PHRASES
            if entry.code is code then
                give back entry.phrase
            end
        end
        give back nothing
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
end
