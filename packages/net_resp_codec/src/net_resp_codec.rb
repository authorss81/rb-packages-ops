// net_resp_codec — Redis RESP2 wire protocol frame parser and encoder.
//
// A frame is returned as a record with these fields:
//   kind      simple, error, integer, bulk or array
//   marker    the RESP type byte as text: +, -, :, $ or *
//   value     the decoded value (text, number, list, or nothing for null)
//   count     the bulk length or array element count (-1 for null)
//   is_null   yes for a null bulk string or null array, otherwise no
//   items     child frame records for an array, empty for every other kind
//   raw       the exact frame text
//   rest      the bytes after the frame, for pipelined input
//   next      the byte offset just past the frame
//
// parse_frame accepts either text or a byte list. A bulk payload that is not
// valid UTF-8 is answered as a byte list rather than being rejected, so RESP's
// binary-safe strings survive the round trip.

module net_resp_codec
    constant CR to "\r"
    constant LF to "\n"
    constant CRLF to "\r\n"

    to no_frame()
        // Redblue has no raise statement; indexing an empty list is the
        // language's own way for a function to fail. Every malformed frame
        // below reaches this, so a caller can handle it with try/catch.
        set nrc_impossible to [][0]
        give back nrc_impossible
    end

    to ensure_text(value)
        if not is_text(value) then
            give back no_frame()
        end
        give back value
    end

    to ensure_number(value)
        if not is_number(value) then
            give back no_frame()
        end
        give back value
    end

    to has_cr_or_lf(value)
        if contains(value, CR) then
            give back yes
        end
        if contains(value, LF) then
            give back yes
        end
        give back no
    end

    to encode_simple(value)
        set nrc_text to ensure_text(value)
        if has_cr_or_lf(nrc_text) then
            give back no_frame()
        end
        give back "+" + nrc_text + CRLF
    end

    to encode_error(value)
        set nrc_text to ensure_text(value)
        if has_cr_or_lf(nrc_text) then
            give back no_frame()
        end
        give back "-" + nrc_text + CRLF
    end

    to encode_integer(value)
        set nrc_number to ensure_number(value)
        if nrc_number is not math.floor(nrc_number) then
            give back no_frame()
        end
        give back ":" + to_text(nrc_number) + CRLF
    end

    to encode_null_bulk()
        give back "$-1" + CRLF
    end

    to encode_null_array()
        give back "*-1" + CRLF
    end

    to encode_bulk(value)
        if value is nothing then
            give back encode_null_bulk()
        end
        set nrc_payload to ""
        if is_text(value) then
            set nrc_payload to value
        else
            if is_list(value) then
                set nrc_payload to bytes.text(value)
            else
                set nrc_payload to to_text(value)
            end
        end
        set nrc_size to length(bytes.from_text(nrc_payload))
        give back "$" + to_text(nrc_size) + CRLF + nrc_payload + CRLF
    end

    to looks_encoded(value)
        if not is_text(value) then
            give back no
        end
        if length(value) < 3 then
            give back no
        end
        if not ends_with(value, CRLF) then
            give back no
        end
        if starts_with(value, "+") then
            give back yes
        end
        if starts_with(value, "-") then
            give back yes
        end
        if starts_with(value, ":") then
            give back yes
        end
        if starts_with(value, "$") then
            give back yes
        end
        if starts_with(value, "*") then
            give back yes
        end
        give back no
    end

    // encode_value is self-recursive for nested lists. It is declared before
    // encode_array so an imported module's by-value closure captures it.
    to encode_value(value)
        if is_list(value) then
            give back "*" + to_text(length(value)) + CRLF + join(map(value, to (item) give back encode_value(item) end), "")
        end
        if is_text(value) then
            if looks_encoded(value) then
                give back value
            end
            give back encode_bulk(value)
        end
        if is_number(value) then
            give back encode_integer(value)
        end
        if value is yes then
            give back encode_integer(1)
        end
        if value is no then
            give back encode_integer(0)
        end
        if value is nothing then
            give back encode_null_bulk()
        end
        give back encode_bulk(to_text(value))
    end

    to encode_array(items)
        // A number is the bare array header, which lets a caller write the
        // elements itself: encode_array(2) is "*2\r\n".
        if is_number(items) then
            if items < 0 then
                give back encode_null_array()
            end
            if items is not math.floor(items) then
                give back no_frame()
            end
            give back "*" + to_text(items) + CRLF
        end
        if not is_list(items) then
            give back no_frame()
        end
        give back "*" + to_text(length(items)) + CRLF + join(map(items, to (item) give back encode_value(item) end), "")
    end

    to byte_slice(data, start, stop)
        if start < 0 then
            set start to 0
        end
        if stop > length(data) then
            set stop to length(data)
        end
        if stop <= start then
            give back []
        end
        give back take(skip(data, start), stop - start)
    end

    to find_crlf(data, start)
        set nrc_index to start
        set nrc_last to length(data) - 2
        while nrc_index <= nrc_last
            if data[nrc_index] is 13 then
                if data[nrc_index + 1] is 10 then
                    give back nrc_index
                end
            end
            set nrc_index to nrc_index + 1
        end
        give back -1
    end

    to decode_bytes(part)
        set nrc_decoded to might fail bytes.text(part)
        if nrc_decoded is nothing then
            give back part
        end
        give back nrc_decoded
    end

    to read_line(data, start)
        if start < 0 then
            give back no_frame()
        end
        if start >= length(data) then
            give back no_frame()
        end
        set nrc_at to find_crlf(data, start)
        if nrc_at < 0 then
            give back no_frame()
        end
        set nrc_part to byte_slice(data, start, nrc_at)
        set nrc_value to decode_bytes(nrc_part)
        give back {value: nrc_value, next: nrc_at + 2}
    end

    to parse_number(value)
        if not is_text(value) then
            give back no_frame()
        end
        set nrc_cleaned to value
        if starts_with(nrc_cleaned, "+") then
            set nrc_cleaned to text.slice(nrc_cleaned, 1, length(nrc_cleaned) - 1)
        end
        if length(nrc_cleaned) is 0 then
            give back no_frame()
        end
        set nrc_number to to_number(nrc_cleaned)
        if nrc_number is not math.floor(nrc_number) then
            give back no_frame()
        end
        give back nrc_number
    end

    to make_frame(kind, marker, value, count, is_null, items, data, start, stop)
        set nrc_raw to decode_bytes(byte_slice(data, start, stop))
        set nrc_rest to decode_bytes(byte_slice(data, stop, length(data)))
        set nrc_failed to no
        if kind is "error" then
            set nrc_failed to yes
        end
        give back {
            kind: kind,
            type: kind,
            marker: marker,
            value: value,
            data: value,
            count: count,
            length: count,
            is_null: is_null,
            error: nrc_failed,
            ok: not nrc_failed,
            items: items,
            raw: nrc_raw,
            rest: nrc_rest,
            remaining: nrc_rest,
            next: stop
        }
    end

    // parse_at parses one frame at `start`. The extra parameters carry the
    // element-collection state for an array; a caller passes only data/start.
    // The function is self-recursive rather than paired with a helper because
    // Redblue closures capture the functions that exist when they are declared.
    to parse_at(data, start, mode, cursor, remaining, values, frames)
        if mode is "items" then
            if remaining is 0 then
                give back {values: values, frames: frames, next: cursor}
            end
            set nrc_child to parse_at(data, cursor)
            give back parse_at(data, cursor, "items", nrc_child.next, remaining - 1, push(values, nrc_child.value), push(frames, nrc_child))
        end

        if start < 0 then
            give back no_frame()
        end
        if start >= length(data) then
            give back no_frame()
        end
        set nrc_marker to data[start]
        set nrc_line to read_line(data, start + 1)
        set nrc_line_value to nrc_line.value
        set nrc_after_line to nrc_line.next

        if nrc_marker is 43 then
            set nrc_value to decode_bytes(byte_slice(data, start + 1, nrc_after_line - 2))
            give back make_frame("simple", "+", nrc_value, 0, no, [], data, start, nrc_after_line)
        end

        if nrc_marker is 45 then
            set nrc_value to decode_bytes(byte_slice(data, start + 1, nrc_after_line - 2))
            give back make_frame("error", "-", nrc_value, 0, no, [], data, start, nrc_after_line)
        end

        if nrc_marker is 58 then
            set nrc_value to parse_number(nrc_line_value)
            give back make_frame("integer", ":", nrc_value, 0, no, [], data, start, nrc_after_line)
        end

        if nrc_marker is 36 then
            set nrc_count to parse_number(nrc_line_value)
            if nrc_count is -1 then
                give back make_frame("bulk", "$", nothing, -1, yes, [], data, start, nrc_after_line)
            end
            if nrc_count < 0 then
                give back no_frame()
            end
            set nrc_data_start to nrc_after_line
            set nrc_data_stop to nrc_data_start + nrc_count
            if nrc_data_stop + 2 > length(data) then
                give back no_frame()
            end
            if data[nrc_data_stop] is not 13 then
                give back no_frame()
            end
            if data[nrc_data_stop + 1] is not 10 then
                give back no_frame()
            end
            set nrc_value to decode_bytes(byte_slice(data, nrc_data_start, nrc_data_stop))
            give back make_frame("bulk", "$", nrc_value, nrc_count, no, [], data, start, nrc_data_stop + 2)
        end

        if nrc_marker is 42 then
            set nrc_count to parse_number(nrc_line_value)
            if nrc_count is -1 then
                give back make_frame("array", "*", nothing, -1, yes, [], data, start, nrc_after_line)
            end
            if nrc_count < 0 then
                give back no_frame()
            end
            set nrc_items_result to parse_at(data, nrc_after_line, "items", nrc_after_line, nrc_count, [], [])
            give back make_frame("array", "*", nrc_items_result.values, length(nrc_items_result.values), no, nrc_items_result.frames, data, start, nrc_items_result.next)
        end

        give back no_frame()
    end

    to parse_frame(input)
        set nrc_data to []
        if is_text(input) then
            set nrc_data to bytes.from_text(input)
        else
            if is_list(input) then
                set nrc_data to input
            else
                give back no_frame()
            end
        end
        if length(nrc_data) is 0 then
            give back no_frame()
        end
        give back parse_at(nrc_data, 0)
    end

    to is_error(frame)
        if frame is nothing then
            give back no
        end
        if is_text(frame) then
            set nrc_value to trim(frame)
            if length(nrc_value) is 0 then
                give back no
            end
            if starts_with(nrc_value, "-") then
                give back yes
            end
            give back no
        end
        if is_record(frame) then
            if frame.kind is "error" then
                give back yes
            end
            if frame.type is "error" then
                give back yes
            end
            if frame.marker is "-" then
                give back yes
            end
            if frame.error is yes then
                give back yes
            end
            give back no
        end
        give back no
    end

    to is_null(frame)
        if not is_record(frame) then
            give back no
        end
        if frame.is_null is yes then
            give back yes
        end
        give back no
    end

    export all
end
