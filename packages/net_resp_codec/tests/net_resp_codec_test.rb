// net_resp_codec tests: nominal RESP2 frames plus the boundaries and
// malformed inputs the parser must refuse.

test "encode_simple writes a plus frame with CRLF"
    import net_resp_codec
    expect net_resp_codec.encode_simple("OK") to be "+OK\r\n"
    expect net_resp_codec.encode_simple("") to be "+\r\n"
    expect net_resp_codec.encode_simple("PONG") to be "+PONG\r\n"
end

test "edge_encode_simple_refuses_embedded_line_endings"
    import net_resp_codec
    set caught to no
    try
        set bad to net_resp_codec.encode_simple("a\rb")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught_lf to no
    try
        set bad_lf to net_resp_codec.encode_simple("a\nb")
    catch error
        set caught_lf to yes
    end
    expect caught_lf to be yes
end

test "edge_encode_simple_refuses_a_non_text_value"
    import net_resp_codec
    set caught to no
    try
        set bad to net_resp_codec.encode_simple(1)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "encode_error writes a minus frame"
    import net_resp_codec
    expect net_resp_codec.encode_error("ERR bad") to be "-ERR bad\r\n"
    expect net_resp_codec.encode_error("") to be "-\r\n"
end

test "edge_encode_error_refuses_embedded_line_endings"
    import net_resp_codec
    set caught to no
    try
        set bad to net_resp_codec.encode_error("ERR\r\nbad")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "encode_integer writes positive zero and negative integers"
    import net_resp_codec
    expect net_resp_codec.encode_integer(0) to be ":0\r\n"
    expect net_resp_codec.encode_integer(42) to be ":42\r\n"
    expect net_resp_codec.encode_integer(-7) to be ":-7\r\n"
end

test "edge_encode_integer_refuses_fractional_and_non_number_values"
    import net_resp_codec
    set caught_fraction to no
    try
        set bad_fraction to net_resp_codec.encode_integer(1.5)
    catch error
        set caught_fraction to yes
    end
    expect caught_fraction to be yes
    set caught_text to no
    try
        set bad_text to net_resp_codec.encode_integer("1")
    catch error
        set caught_text to yes
    end
    expect caught_text to be yes
end

test "encode_bulk writes the byte length and payload"
    import net_resp_codec
    expect net_resp_codec.encode_bulk("hello") to be "$5\r\nhello\r\n"
    expect net_resp_codec.encode_bulk("") to be "$0\r\n\r\n"
    expect net_resp_codec.encode_bulk("a\r\nb") to be "$4\r\na\r\nb\r\n"
end

test "encode_bulk counts bytes rather than characters"
    import net_resp_codec
    expect net_resp_codec.encode_bulk("héllo") to be "$6\r\nhéllo\r\n"
    expect net_resp_codec.encode_bulk("世界") to be "$6\r\n世界\r\n"
end

test "encode_bulk writes the RESP2 null bulk string"
    import net_resp_codec
    expect net_resp_codec.encode_bulk(nothing) to be "$-1\r\n"
    expect net_resp_codec.encode_null_bulk() to be "$-1\r\n"
end

test "encode_bulk accepts a byte list payload"
    import net_resp_codec
    expect net_resp_codec.encode_bulk([72, 105]) to be "$2\r\nHi\r\n"
end

test "edge_encode_bulk_refuses_a_list_that_is_not_bytes"
    import net_resp_codec
    set caught to no
    try
        set bad to net_resp_codec.encode_bulk([1, 999])
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "encode_array writes a header and encodes each element"
    import net_resp_codec
    expect net_resp_codec.encode_array([]) to be "*0\r\n"
    expect net_resp_codec.encode_array(["one", "two"]) to be "*2\r\n$3\r\none\r\n$3\r\ntwo\r\n"
    expect net_resp_codec.encode_array([1, 2]) to be "*2\r\n:1\r\n:2\r\n"
end

test "encode_array accepts frames that are already encoded"
    import net_resp_codec
    set first to net_resp_codec.encode_bulk("GET")
    set second to net_resp_codec.encode_bulk("key")
    expect net_resp_codec.encode_array([first, second]) to be "*2\r\n$3\r\nGET\r\n$3\r\nkey\r\n"
end

test "encode_array nests lists as nested arrays"
    import net_resp_codec
    expect net_resp_codec.encode_array([["a"], []]) to be "*2\r\n*1\r\n$1\r\na\r\n*0\r\n"
end

test "encode_array writes mixed RESP2 element types"
    import net_resp_codec
    expect net_resp_codec.encode_array([1, "two", yes, no, nothing]) to be "*5\r\n:1\r\n$3\r\ntwo\r\n:1\r\n:0\r\n$-1\r\n"
end

test "encode_array can write a bare header or a null array"
    import net_resp_codec
    expect net_resp_codec.encode_array(2) to be "*2\r\n"
    expect net_resp_codec.encode_array(0) to be "*0\r\n"
    expect net_resp_codec.encode_array(-1) to be "*-1\r\n"
    expect net_resp_codec.encode_null_array() to be "*-1\r\n"
end

test "edge_encode_array_refuses_a_bad_count_or_value"
    import net_resp_codec
    set caught_fraction to no
    try
        set bad_fraction to net_resp_codec.encode_array(1.5)
    catch error
        set caught_fraction to yes
    end
    expect caught_fraction to be yes
    set caught_value to no
    try
        set bad_value to net_resp_codec.encode_array("not a list")
    catch error
        set caught_value to yes
    end
    expect caught_value to be yes
end

test "parse_frame reads a simple string"
    import net_resp_codec
    set frame to net_resp_codec.parse_frame("+OK\r\n")
    expect frame.kind to be "simple"
    expect frame.marker to be "+"
    expect frame.value to be "OK"
    expect frame.rest to be ""
    expect frame.raw to be "+OK\r\n"
    expect frame.is_null to be no
    expect frame.next to be 5
end

test "parse_frame reads an error frame and is_error names it"
    import net_resp_codec
    set frame to net_resp_codec.parse_frame("-ERR unknown command\r\n")
    expect frame.kind to be "error"
    expect frame.value to be "ERR unknown command"
    expect net_resp_codec.is_error(frame) to be yes
    expect net_resp_codec.is_error("-ERR raw\r\n") to be yes
    expect net_resp_codec.is_error("+OK\r\n") to be no
    expect net_resp_codec.is_error(nothing) to be no
end

test "parse_frame reads positive zero and negative integers"
    import net_resp_codec
    expect net_resp_codec.parse_frame(":0\r\n").value to be 0
    expect net_resp_codec.parse_frame(":42\r\n").value to be 42
    expect net_resp_codec.parse_frame(":-7\r\n").value to be -7
    expect net_resp_codec.parse_frame(":+7\r\n").value to be 7
end

test "parse_frame reads bulk strings and null bulk strings"
    import net_resp_codec
    set frame to net_resp_codec.parse_frame("$5\r\nhello\r\n")
    expect frame.kind to be "bulk"
    expect frame.value to be "hello"
    expect frame.count to be 5
    expect frame.is_null to be no
    set empty to net_resp_codec.parse_frame("$0\r\n\r\n")
    expect empty.value to be ""
    set null to net_resp_codec.parse_frame("$-1\r\n")
    expect null.kind to be "bulk"
    expect null.value is nothing to be yes
    expect null.is_null to be yes
    expect net_resp_codec.is_null(null) to be yes
end

test "parse_frame measures bulk lengths in bytes"
    import net_resp_codec
    set frame to net_resp_codec.parse_frame("$6\r\nhéllo\r\n")
    expect frame.value to be "héllo"
    expect frame.count to be 6
    expect length(frame.value) to be 5
end

test "parse_frame preserves a bulk payload that is not valid UTF-8"
    import net_resp_codec
    set frame to net_resp_codec.parse_frame([36, 50, 13, 10, 0, 255, 13, 10])
    expect frame.kind to be "bulk"
    expect frame.value to be [0, 255]
    expect frame.count to be 2
end

test "parse_frame reads arrays and keeps child frame records"
    import net_resp_codec
    set frame to net_resp_codec.parse_frame("*3\r\n$3\r\nSET\r\n$3\r\nkey\r\n$5\r\nvalue\r\n")
    expect frame.kind to be "array"
    expect frame.count to be 3
    expect frame.value to be ["SET", "key", "value"]
    expect length(frame.items) to be 3
    expect frame.items[0].kind to be "bulk"
    expect frame.items[0].value to be "SET"
    expect frame.items[2].raw to be "$5\r\nvalue\r\n"
end

test "parse_frame reads empty nested and null arrays"
    import net_resp_codec
    set empty to net_resp_codec.parse_frame("*0\r\n")
    expect empty.value to be []
    expect empty.count to be 0
    set null to net_resp_codec.parse_frame("*-1\r\n")
    expect null.kind to be "array"
    expect null.value is nothing to be yes
    expect null.is_null to be yes
    set nested to net_resp_codec.parse_frame("*2\r\n*1\r\n:1\r\n$-1\r\n")
    expect nested.value to be [[1], nothing]
    expect nested.items[0].kind to be "array"
    expect nested.items[0].value to be [1]
    expect nested.items[1].kind to be "bulk"
    expect nested.items[1].is_null to be yes
end

test "parse_frame leaves pipelined frames in rest"
    import net_resp_codec
    set first to net_resp_codec.parse_frame("*1\r\n+OK\r\n+PONG\r\n")
    expect first.kind to be "array"
    expect first.value to be ["OK"]
    expect first.rest to be "+PONG\r\n"
    set second to net_resp_codec.parse_frame(first.rest)
    expect second.kind to be "simple"
    expect second.value to be "PONG"
    expect second.rest to be ""
end

test "parse_frame accepts a byte list as well as text"
    import net_resp_codec
    set frame to net_resp_codec.parse_frame([43, 79, 75, 13, 10])
    expect frame.kind to be "simple"
    expect frame.value to be "OK"
    expect frame.rest to be ""
end

test "round trip keeps bulk text and array shape"
    import net_resp_codec
    set wire to net_resp_codec.encode_array(["SET", "key", "héllo"])
    set frame to net_resp_codec.parse_frame(wire)
    expect frame.value to be ["SET", "key", "héllo"]
    expect frame.rest to be ""
    expect net_resp_codec.encode_array(frame.value) to be wire
end

test "edge_parse_frame_refuses_empty_input_and_an_unknown_marker"
    import net_resp_codec
    set caught_empty to no
    try
        set bad_empty to net_resp_codec.parse_frame("")
    catch error
        set caught_empty to yes
    end
    expect caught_empty to be yes
    set caught_marker to no
    try
        set bad_marker to net_resp_codec.parse_frame("?nope\r\n")
    catch error
        set caught_marker to yes
    end
    expect caught_marker to be yes
end

test "edge_parse_frame_refuses_a_non_text_non_list_value"
    import net_resp_codec
    set caught to no
    try
        set bad to net_resp_codec.parse_frame(5)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "edge_parse_frame_refuses_a_line_without_crlf"
    import net_resp_codec
    set caught to no
    try
        set bad to net_resp_codec.parse_frame("+OK")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "edge_parse_frame_refuses_a_bad_length_line"
    import net_resp_codec
    set caught_text to no
    try
        set bad_text to net_resp_codec.parse_frame("$x\r\nhello\r\n")
    catch error
        set caught_text to yes
    end
    expect caught_text to be yes
    set caught_fraction to no
    try
        set bad_fraction to net_resp_codec.parse_frame("$1.5\r\nx\r\n")
    catch error
        set caught_fraction to yes
    end
    expect caught_fraction to be yes
    set caught_negative to no
    try
        set bad_negative to net_resp_codec.parse_frame("$-2\r\n")
    catch error
        set caught_negative to yes
    end
    expect caught_negative to be yes
end

test "edge_parse_frame_refuses_a_truncated_or_mis_terminated_bulk"
    import net_resp_codec
    set caught_short to no
    try
        set bad_short to net_resp_codec.parse_frame("$5\r\nabc\r\n")
    catch error
        set caught_short to yes
    end
    expect caught_short to be yes
    set caught_end to no
    try
        set bad_end to net_resp_codec.parse_frame("$3\r\nabcXX")
    catch error
        set caught_end to yes
    end
    expect caught_end to be yes
end

test "edge_parse_frame_refuses_a_bad_array_count"
    import net_resp_codec
    set caught_fraction to no
    try
        set bad_fraction to net_resp_codec.parse_frame("*1.5\r\n")
    catch error
        set caught_fraction to yes
    end
    expect caught_fraction to be yes
    set caught_negative to no
    try
        set bad_negative to net_resp_codec.parse_frame("*-2\r\n")
    catch error
        set caught_negative to yes
    end
    expect caught_negative to be yes
end

test "edge_parse_frame_refuses_a_bad_array_element"
    import net_resp_codec
    set caught to no
    try
        set bad to net_resp_codec.parse_frame("*2\r\n+OK\r\n?bad\r\n")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught_short to no
    try
        set bad_short to net_resp_codec.parse_frame("*2\r\n+OK\r\n")
    catch error
        set caught_short to yes
    end
    expect caught_short to be yes
end

test "edge_parse_frame_reports_null_without_treating_it_as_an_error"
    import net_resp_codec
    set bulk to net_resp_codec.parse_frame("$-1\r\n")
    set array to net_resp_codec.parse_frame("*-1\r\n")
    expect net_resp_codec.is_error(bulk) to be no
    expect net_resp_codec.is_error(array) to be no
    expect net_resp_codec.is_null(bulk) to be yes
    expect net_resp_codec.is_null(array) to be yes
    expect net_resp_codec.is_null("+OK\r\n") to be no
end
