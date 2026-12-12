// Tests for the data_uuid_parse package.

test "uuid_parse reads canonical text into sixteen bytes"
    import data_uuid_parse to U
    expect U.uuid_parse("00112233-4455-6677-8899-aabbccddeeff") to be [0, 17, 34, 51, 68, 85, 102, 119, 136, 153, 170, 187, 204, 221, 238, 255]
    expect U.uuid_parse("00000000-0000-0000-0000-000000000000") to be [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    expect U.uuid_parse("ffffffff-ffff-ffff-ffff-ffffffffffff") to be [255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255]
    expect U.uuid_parse("550e8400-e29b-41d4-a716-446655440000") to be [85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0]
end

test "uuid_parse accepts uppercase compact braced and urn forms"
    import data_uuid_parse to U
    set open to "{"
    set close to "}"
    set expected to [0, 17, 34, 51, 68, 85, 102, 119, 136, 153, 170, 187, 204, 221, 238, 255]
    expect U.uuid_parse("00112233-4455-6677-8899-AABBCCDDEEFF") to be expected
    expect U.uuid_parse("00112233445566778899aabbccddeeff") to be expected
    expect U.uuid_parse("00112233445566778899AABBCCDDEEFF") to be expected
    expect U.uuid_parse(open + "00112233-4455-6677-8899-aabbccddeeff" + close) to be expected
    expect U.uuid_parse("urn:uuid:00112233-4455-6677-8899-aabbccddeeff") to be expected
    expect U.uuid_parse("URN:UUID:00112233-4455-6677-8899-AABBCCDDEEFF") to be expected
end

test "uuid_parse trims surrounding whitespace"
    import data_uuid_parse to U
    set expected to [85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0]
    expect U.uuid_parse("  550e8400-e29b-41d4-a716-446655440000  ") to be expected
    expect U.uuid_parse("\t00000000000000000000000000000000\n") to be [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
end

test "uuid_parse rejects malformed text and non-text values"
    import data_uuid_parse to U
    set open to "{"
    set close to "}"
    expect U.uuid_parse("") to be nothing
    expect U.uuid_parse("   ") to be nothing
    expect U.uuid_parse("not-a-uuid") to be nothing
    expect U.uuid_parse("00000000-0000-0000-0000-00000000000") to be nothing
    expect U.uuid_parse("00000000-0000-0000-0000-0000000000000") to be nothing
    expect U.uuid_parse("00000000-0000-0000-0000-00000000000g") to be nothing
    expect U.uuid_parse("0000000000000000000000000000000g") to be nothing
    expect U.uuid_parse("00000000-0000-0000-0000-0000000000-0") to be nothing
    expect U.uuid_parse("0000000-0000-0000-0000-0000000000000") to be nothing
    expect U.uuid_parse("00000000_0000_0000_0000_000000000000") to be nothing
    expect U.uuid_parse("00000000-0000-0000-0000-000000000000-") to be nothing
    expect U.uuid_parse(open + "00000000-0000-0000-0000-000000000000") to be nothing
    expect U.uuid_parse("00000000-0000-0000-0000-000000000000" + close) to be nothing
    expect U.uuid_parse("urn:uuid:") to be nothing
    expect U.uuid_parse("urn:uuid:00000000-0000-0000-0000-00000000000g") to be nothing
    expect U.uuid_parse("0x00000000-0000-0000-0000-000000000000") to be nothing
    expect U.uuid_parse("00000000 0000 0000 0000 000000000000") to be nothing
    expect U.uuid_parse(42) to be nothing
    expect U.uuid_parse(nothing) to be nothing
    expect U.uuid_parse([0, 0, 0, 0]) to be nothing
end

test "uuid_format renders byte lists as lowercase canonical text"
    import data_uuid_parse to U
    expect U.uuid_format([0, 17, 34, 51, 68, 85, 102, 119, 136, 153, 170, 187, 204, 221, 238, 255]) to be "00112233-4455-6677-8899-aabbccddeeff"
    expect U.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) to be "00000000-0000-0000-0000-000000000000"
    expect U.uuid_format([255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255]) to be "ffffffff-ffff-ffff-ffff-ffffffffffff"
    expect U.uuid_format([85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0]) to be "550e8400-e29b-41d4-a716-446655440000"
end

test "uuid_format canonicalizes every accepted text form"
    import data_uuid_parse to U
    set open to "{"
    set close to "}"
    set canonical to "00112233-4455-6677-8899-aabbccddeeff"
    expect U.uuid_format(canonical) to be canonical
    expect U.uuid_format("00112233-4455-6677-8899-AABBCCDDEEFF") to be canonical
    expect U.uuid_format("00112233445566778899AABBCCDDEEFF") to be canonical
    expect U.uuid_format(open + "00112233-4455-6677-8899-aabbccddeeff" + close) to be canonical
    expect U.uuid_format("urn:uuid:00112233-4455-6677-8899-aabbccddeeff") to be canonical
    expect U.uuid_format("  00112233-4455-6677-8899-aabbccddeeff  ") to be canonical
end

test "uuid_format rejects malformed byte lists and text"
    import data_uuid_parse to U
    expect U.uuid_format([]) to be nothing
    expect U.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) to be nothing
    expect U.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) to be nothing
    expect U.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 256]) to be nothing
    expect U.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -1]) to be nothing
    expect U.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1.5]) to be nothing
    expect U.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "0"]) to be nothing
    expect U.uuid_format("not-a-uuid") to be nothing
    expect U.uuid_format("") to be nothing
    expect U.uuid_format(42) to be nothing
    expect U.uuid_format(nothing) to be nothing
end

test "uuid_version reads the four-bit version field"
    import data_uuid_parse to U
    expect U.uuid_version("f81d4fae-7dec-11d0-a765-00a0c91e6bf6") to be 1
    expect U.uuid_version("000003e8-2363-21ef-b200-325096b39f47") to be 2
    expect U.uuid_version("6fa459ea-ee8a-3ca4-894e-db77e160355e") to be 3
    expect U.uuid_version("550e8400-e29b-41d4-a716-446655440000") to be 4
    expect U.uuid_version("886313e1-3b8a-5372-9b90-0c9aee199e5d") to be 5
    expect U.uuid_version("01890a5d-ac96-774b-bcce-b302099a8057") to be 7
    expect U.uuid_version("00112233-4455-8677-8899-aabbccddeeff") to be 8
end

test "uuid_version handles nil, reserved versions, and alternate forms"
    import data_uuid_parse to U
    set open to "{"
    set close to "}"
    expect U.uuid_version("00000000-0000-0000-0000-000000000000") to be 0
    expect U.uuid_version("ffffffff-ffff-ffff-ffff-ffffffffffff") to be 15
    expect U.uuid_version("550E8400-E29B-41D4-A716-446655440000") to be 4
    expect U.uuid_version("550e8400e29b41d4a716446655440000") to be 4
    expect U.uuid_version(open + "550e8400-e29b-41d4-a716-446655440000" + close) to be 4
    expect U.uuid_version("urn:uuid:550e8400-e29b-41d4-a716-446655440000") to be 4
    expect U.uuid_version([85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0]) to be 4
end

test "uuid_version rejects invalid input"
    import data_uuid_parse to U
    expect U.uuid_version("") to be nothing
    expect U.uuid_version("not-a-uuid") to be nothing
    expect U.uuid_version([0, 0, 0, 0]) to be nothing
    expect U.uuid_version([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 256]) to be nothing
    expect U.uuid_version(42) to be nothing
    expect U.uuid_version(nothing) to be nothing
end

test "uuid_is_nil recognizes the nil UUID in every accepted form"
    import data_uuid_parse to U
    set open to "{"
    set close to "}"
    expect U.uuid_is_nil("00000000-0000-0000-0000-000000000000") to be yes
    expect U.uuid_is_nil("00000000000000000000000000000000") to be yes
    expect U.uuid_is_nil(open + "00000000-0000-0000-0000-000000000000" + close) to be yes
    expect U.uuid_is_nil("urn:uuid:00000000-0000-0000-0000-000000000000") to be yes
    expect U.uuid_is_nil("  00000000-0000-0000-0000-000000000000  ") to be yes
    expect U.uuid_is_nil([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) to be yes
end

test "uuid_is_nil rejects non-nil values"
    import data_uuid_parse to U
    expect U.uuid_is_nil("00112233-4455-6677-8899-aabbccddeeff") to be no
    expect U.uuid_is_nil("10000000-0000-0000-0000-000000000000") to be no
    expect U.uuid_is_nil("00000000-0000-0000-0000-000000000001") to be no
    expect U.uuid_is_nil("ffffffff-ffff-ffff-ffff-ffffffffffff") to be no
    expect U.uuid_is_nil("550e8400-e29b-41d4-a716-446655440000") to be no
    expect U.uuid_is_nil([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]) to be no
end

test "uuid_is_nil returns no for invalid input"
    import data_uuid_parse to U
    expect U.uuid_is_nil("") to be no
    expect U.uuid_is_nil("not-a-uuid") to be no
    expect U.uuid_is_nil([0, 0, 0, 0]) to be no
    expect U.uuid_is_nil([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "0"]) to be no
    expect U.uuid_is_nil(42) to be no
    expect U.uuid_is_nil(nothing) to be no
end

test "parse and format round trip across known UUIDs"
    import data_uuid_parse to U
    set uuids to ["00000000-0000-0000-0000-000000000000", "f81d4fae-7dec-11d0-a765-00a0c91e6bf6", "6fa459ea-ee8a-3ca4-894e-db77e160355e", "550e8400-e29b-41d4-a716-446655440000", "886313e1-3b8a-5372-9b90-0c9aee199e5d", "01890a5d-ac96-774b-bcce-b302099a8057", "ffffffff-ffff-ffff-ffff-ffffffffffff"]
    for each uuid in uuids
        set parsed to U.uuid_parse(uuid)
        expect length(parsed) to be 16
        expect U.uuid_format(parsed) to be uuid
        expect U.uuid_format(U.uuid_format(parsed)) to be uuid
    end
end

test "byte order is preserved at every boundary position"
    import data_uuid_parse to U
    set boundary_bytes to [0, 1, 15, 16, 31, 32, 127, 128, 254, 255, 10, 20, 30, 40, 50, 60]
    set rendered to U.uuid_format(boundary_bytes)
    expect rendered to be "00010f10-1f20-7f80-feff-0a141e28323c"
    expect U.uuid_parse(rendered) to be boundary_bytes
end
