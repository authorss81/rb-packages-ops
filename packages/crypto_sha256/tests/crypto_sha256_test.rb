test "sha256_hex hashes the empty message"
    import crypto_sha256 to C
    expect C.sha256_hex("") to be "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    expect C.sha256_hex([]) to be "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
end
test "sha256_hex matches the NIST abc vector"
    import crypto_sha256 to C
    expect C.sha256_hex("abc") to be "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    expect C.sha256_hex([97, 98, 99]) to be "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
end
test "sha256_hex matches single byte and short text vectors"
    import crypto_sha256 to C
    expect C.sha256_hex("a") to be "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb"
    expect C.sha256_hex("123456789") to be "15e2b0d3c33891ebb0f1ef609ec419420c20e320ce94c65fbc8c3312448eb225"
    expect C.sha256_hex("hello world") to be "b94d27b9934d3e08a52e52d7da7dabfac484efe37a5380ee9088f7ace2efcde9"
end
test "sha256_hex matches the reference sentence vector"
    import crypto_sha256 to C
    expect C.sha256_hex("The quick brown fox jumps over the lazy dog") to be "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592"
end
test "sha256_hex handles the two-block NIST vector"
    import crypto_sha256 to C
    set message to "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
    expect length(message) to be 56
    expect C.sha256_hex(message) to be "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
end
test "sha256_hex hashes UTF-8 text as its encoded bytes"
    import crypto_sha256 to C
    expect C.sha256_hex("café") to be "850f7dc43910ff890f8879c0ed26fe697c93a067ad93a7d50f466a7028a9bf4e"
    expect C.sha256_hex([99, 97, 102, 195, 169]) to be "850f7dc43910ff890f8879c0ed26fe697c93a067ad93a7d50f466a7028a9bf4e"
end
test "sha256_hex handles a message longer than one block"
    import crypto_sha256 to C
    set message to ""
    set index to 0
    while index < 1000
        set message to message + "a"
        set index to index + 1
    end
    expect C.sha256_hex(message) to be "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3"
end
test "sha256_digest returns 32 bytes in the expected range"
    import crypto_sha256 to C
    set digest to C.sha256_digest("abc")
    expect length(digest) to be 32
    expect digest[0] to be 186
    expect digest[31] to be 173
    set index to 0
    while index < length(digest)
        expect digest[index] >= 0 to be yes
        expect digest[index] <= 255 to be yes
        expect digest[index] is math.floor(digest[index]) to be yes
        set index to index + 1
    end
    expect hex.encode(digest) to be C.sha256_hex("abc")
end
test "sha256_final on an empty incremental state matches the one-shot hash"
    import crypto_sha256 to C
    expect hex.encode(C.sha256_final(nothing)) to be C.sha256_hex("")
    expect hex.encode(C.sha256_final(C.sha256_init())) to be C.sha256_hex("")
end
test "sha256_update accepts a nothing state and chunked data"
    import crypto_sha256 to C
    set state to C.sha256_update(nothing, "The quick brown ")
    set state to C.sha256_update(state, [102, 111, 120, 32])
    set state to C.sha256_update(state, "jumps over ")
    set state to C.sha256_update(state, "the lazy dog")
    expect hex.encode(C.sha256_final(state)) to be "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592"
end
test "sha256_update handles empty updates"
    import crypto_sha256 to C
    set state to C.sha256_init()
    set state to C.sha256_update(state, "")
    set state to C.sha256_update(state, [])
    set state to C.sha256_update(state, "abc")
    set state to C.sha256_update(state, "")
    expect hex.encode(C.sha256_final(state)) to be C.sha256_hex("abc")
end
test "sha256_update handles one byte per update"
    import crypto_sha256 to C
    set state to C.sha256_init()
    set index to 0
    set message to "abcdefghij"
    while index < length(message)
        set state to C.sha256_update(state, text.slice(message, index, 1))
        set index to index + 1
    end
    expect hex.encode(C.sha256_final(state)) to be C.sha256_hex("abcdefghij")
end
test "sha256_update handles a chunk boundary at exactly 64 bytes"
    import crypto_sha256 to C
    set first to ""
    set second to ""
    set index to 0
    while index < 64
        set first to first + "a"
        set index to index + 1
    end
    set second to "bcdef"
    set state to C.sha256_update(nothing, first)
    set state to C.sha256_update(state, second)
    expect hex.encode(C.sha256_final(state)) to be C.sha256_hex(first + second)
end
test "sha256_final can be called more than once without changing the state"
    import crypto_sha256 to C
    set state to C.sha256_update(nothing, "abc")
    set first to hex.encode(C.sha256_final(state))
    set second to hex.encode(C.sha256_final(state))
    expect first to be second
    expect first to be C.sha256_hex("abc")
end
test "sha256 functions reject data that is neither text nor a byte list"
    import crypto_sha256 to C
    set caught to no
    try
        C.sha256_digest(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.sha256_hex({value: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.sha256_update(nothing, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sha256 byte lists reject invalid values"
    import crypto_sha256 to C
    set caught to no
    try
        C.sha256_digest([-1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.sha256_hex([256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.sha256_digest([1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.sha256_update(nothing, ["a"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sha256_update accepts boundary byte values"
    import crypto_sha256 to C
    expect C.sha256_hex([0, 255]) to be "06eb7d6a69ee19e5fbdf749018d3d2abfa04bcbd1365db312eb86dc7169389b8"
    expect C.sha256_hex([0]) to be "6e340b9cffb37a989ca544e6bb780a2c78901d3fb33738768511a30617afa01d"
    expect C.sha256_hex([255]) to be "a8100ae6aa1940d0b663bb31cd466142ebbdbd5187131b92d93818987832eb89"
end
test "sha256_update rejects an invalid state"
    import crypto_sha256 to C
    set caught to no
    try
        C.sha256_update(42, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.sha256_final(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.sha256_update({hash: []}, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
