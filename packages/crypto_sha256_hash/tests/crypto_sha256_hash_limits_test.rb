test "sha256 supports the documented 4096 byte limit and rejects larger inputs"
    import crypto_sha256_hash to D
    set data to []
    set index to 0
    while index < 4096
        set data to push(data, (index * 37 + 11) % 256)
        set index to index + 1
    end
    expect length(data) to be 4096
    expect D.sha256(data) to be "4e441a3533bb2c10cd5649981d395744213e09a336746b5a3458fee4057205ec"
    set oversized to chain(data, [0])
    expect length(oversized) to be 4097
    set caught to no
    try
        D.sha256(oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_digest(oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set base to D.sha256_init()
    set forged to {hash: base.hash, buffer: [], length: 4096}
    set caught to no
    try
        D.sha256_update(forged, [0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_hmac("key", oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "constant_time_eq raises on nothing and non-list inputs"
    import crypto_sha256_hash to D
    set caught to no
    try
        D.constant_time_eq(nothing, [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.constant_time_eq([], nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.constant_time_eq({a: 1}, [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sha256_hmac normalizes text keys longer than the block size"
    import crypto_sha256_hash to D
    set key to ""
    set index to 0
    while index < 131
        set key to key + "k"
        set index to index + 1
    end
    expect length(key) to be 131
    expect D.sha256_hmac(key, "message") to be D.sha256_hmac(bytes.from_text(key), "message")
    expect D.sha256_hmac_bytes(key, "message") to be D.sha256_hmac_bytes(bytes.from_text(key), "message")
end
test "verify_hmac rejects a 64 character multibyte tag without raising"
    import crypto_sha256_hash to D
    set message to "what do ya want for nothing?"
    set tag to ""
    set index to 0
    while index < 64
        set tag to tag + "é"
        set index to index + 1
    end
    expect length(tag) to be 64
    expect D.verify_hmac("Jefe", message, tag) to be no
    set mixed to "é" + text.slice(D.sha256_hmac("Jefe", message), 1, 63)
    expect length(mixed) to be 64
    expect D.verify_hmac("Jefe", message, mixed) to be no
end
test "sha256 rejects oversize utf8 text by byte length"
    import crypto_sha256_hash to D
    set s to ""
    set i to 0
    while i < 2049
        set s to s + "é"
        set i to i + 1
    end
    set caught to no
    try
        D.sha256(s)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "verify_hmac returns no for oversize key or message instead of raising"
    import crypto_sha256_hash to D
    set oversized to []
    set index to 0
    while index < 4097
        set oversized to push(oversized, (index * 37 + 11) % 256)
        set index to index + 1
    end
    set tag to D.sha256_hmac("k", "m")
    expect D.verify_hmac(oversized, "m", tag) to be no
    expect D.verify_hmac("k", oversized, tag) to be no
    expect D.verify_hmac(oversized, oversized, tag) to be no
    set raw to D.sha256_hmac_bytes("k", "m")
    expect D.verify_hmac("k", oversized, raw) to be no
end
test "hmac rejects oversize key material and oversize cumulative updates"
    import crypto_sha256_hash to D
    set oversized to []
    set index to 0
    while index < 4097
        set oversized to push(oversized, 0)
        set index to index + 1
    end
    set caught to no
    try
        D.hmac_init(oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_hmac_bytes(oversized, "msg")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set state to D.hmac_init("k")
    set caught to no
    try
        D.hmac_update(state, oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sha256_hmac accepts messages through the documented 4096 byte boundary"
    import crypto_sha256_hash to D
    set data4032 to []
    set data4096 to []
    set index to 0
    while index < 4096
        set byte to (index * 37 + 11) % 256
        if index < 4032 then
            set data4032 to push(data4032, byte)
        end
        set data4096 to push(data4096, byte)
        set index to index + 1
    end
    expect length(data4032) to be 4032
    expect length(data4096) to be 4096
    set state4032 to D.hmac_update(D.hmac_init("key"), data4032)
    expect D.hmac_final_hex(state4032) to be "bde65ada98ed35839cd23aaa09bd192f799350ac8c55f2f509d6a32c0876dcae"
    set state4033 to D.hmac_update(state4032, [(4032 * 37 + 11) % 256])
    expect D.hmac_final_hex(state4033) to be "cf5d46b408c84047d04a1a41bd8e7a59afc8a47c7e6077573ff46defffbd601a"
    set tag to D.sha256_hmac("key", data4096)
    expect tag to be "c2bb4293502a332122a07023ef7ec0f42c341cbff17465b339de3ac887c6c5ed"
    expect D.verify_hmac("key", data4096, tag) to be yes
    set oversized to chain(data4096, [0])
    set caught to no
    try
        D.sha256_hmac("key", oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set fresh to D.hmac_init("key")
    set caught to no
    try
        D.hmac_update(fresh, oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sha256_hmac accepts 4096 byte keys and rejects 4097 byte keys"
    import crypto_sha256_hash to D
    set key to []
    set index to 0
    while index < 4096
        set key to push(key, (index * 37 + 11) % 256)
        set index to index + 1
    end
    expect length(key) to be 4096
    set expected to "c1058b8170d016ea9c4b442e9d37f7434c1d72734debb4511ae20a7ef089fd42"
    expect D.hmac_final_hex(D.hmac_init(key)) to be expected
    set oversized to chain(key, [0])
    set caught to no
    try
        D.hmac_init(oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_hmac(oversized, "message")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect D.verify_hmac(oversized, "message", expected) to be no
end
test "constant_time_eq enforces the input size limit"
    import crypto_sha256_hash to D
    set data to []
    set index to 0
    while index < 4096
        set data to push(data, index % 256)
        set index to index + 1
    end
    expect D.constant_time_eq(data, data) to be yes
    set oversized to chain(data, [0])
    set caught to no
    try
        D.constant_time_eq(data, oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.constant_time_eq(oversized, data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set text_oversized to ""
    set index to 0
    while index < 2049
        set text_oversized to text_oversized + "é"
        set index to index + 1
    end
    set caught to no
    try
        D.constant_time_eq(text_oversized, data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
