test "sha256 matches the empty and abc NIST vectors"
    import crypto_sha256_hash to D
    expect D.sha256("") to be "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    expect D.sha256([]) to be D.sha256("")
    expect D.sha256("abc") to be "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    expect D.sha256([97, 98, 99]) to be D.sha256("abc")
    expect D.sha256_hex("abc") to be D.sha256("abc")
end
test "sha256 matches the NIST two-block vector"
    import crypto_sha256_hash to D
    set message to "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
    expect length(message) to be 56
    expect D.sha256(message) to be "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
end
test "sha256 matches the 55 64 and 65 byte padding boundaries"
    import crypto_sha256_hash to D
    set data55 to ""
    set data64 to ""
    set data65 to ""
    set index to 0
    while index < 65
        if index < 55 then
            set data55 to data55 + "a"
        end
        if index < 64 then
            set data64 to data64 + "a"
        end
        set data65 to data65 + "a"
        set index to index + 1
    end
    expect length(data55) to be 55
    expect length(data64) to be 64
    expect length(data65) to be 65
    expect D.sha256(data55) to be "9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318"
    expect D.sha256(data64) to be "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb"
    expect D.sha256(data65) to be "635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0"
end
test "sha256 matches inputs around every relevant block edge"
    import crypto_sha256_hash to D
    expect D.sha256([97]) to be "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb"
    set data56 to ""
    set data63 to ""
    set data127 to ""
    set data128 to ""
    set data129 to ""
    set data1000 to ""
    set index to 0
    while index < 1000
        if index < 56 then
            set data56 to data56 + "a"
        end
        if index < 63 then
            set data63 to data63 + "a"
        end
        if index < 127 then
            set data127 to data127 + "a"
        end
        if index < 128 then
            set data128 to data128 + "a"
        end
        if index < 129 then
            set data129 to data129 + "a"
        end
        set data1000 to data1000 + "a"
        set index to index + 1
    end
    expect D.sha256(data56) to be "b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a"
    expect D.sha256(data63) to be "7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34"
    expect D.sha256(data127) to be "c57e9278af78fa3cab38667bef4ce29d783787a2f731d4e12200270f0c32320a"
    expect D.sha256(data128) to be "6836cf13bac400e9105071cd6af47084dfacad4e5e302c94bfed24e013afb73e"
    expect D.sha256(data129) to be "c12cb024a2e5551cca0e08fce8f1c5e314555cc3fef6329ee994a3db752166ae"
    expect D.sha256(data1000) to be "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3"
end
test "sha256 hashes non-ASCII text as UTF-8 bytes"
    import crypto_sha256_hash to D
    expect D.sha256("café") to be "850f7dc43910ff890f8879c0ed26fe697c93a067ad93a7d50f466a7028a9bf4e"
    expect D.sha256([99, 97, 102, 195, 169]) to be D.sha256("café")
end
test "sha256_bytes and sha256_digest return a 32 byte digest"
    import crypto_sha256_hash to D
    set digest to D.sha256_bytes("abc")
    expect length(digest) to be 32
    expect digest[0] to be 186
    expect digest[31] to be 173
    expect hex.encode(digest) to be D.sha256("abc")
    expect D.sha256_digest("abc") to be digest
    set index to 0
    while index < length(digest)
        expect digest[index] >= 0 to be yes
        expect digest[index] <= 255 to be yes
        expect digest[index] is math.floor(digest[index]) to be yes
        set index to index + 1
    end
end
test "sha256 incremental updates match one-shot hashing"
    import crypto_sha256_hash to D
    set state to D.sha256_update(nothing, "The quick brown ")
    set state to D.sha256_update(state, [102, 111, 120, 32])
    set state to D.sha256_update(state, "jumps over ")
    set state to D.sha256_update(state, "the lazy dog")
    expect hex.encode(D.sha256_final(state)) to be "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592"
    expect hex.encode(D.sha256_final(state)) to be D.sha256("The quick brown fox jumps over the lazy dog")
    expect hex.encode(D.sha256_final(nothing)) to be D.sha256("")
    expect hex.encode(D.sha256_final(D.sha256_init())) to be D.sha256("")
end
test "sha256 incremental updates handle empty and one-byte chunks"
    import crypto_sha256_hash to D
    set state to D.sha256_init()
    set message to "abcdefghij"
    set index to 0
    while index < length(message)
        set state to D.sha256_update(state, "")
        set state to D.sha256_update(state, [])
        set state to D.sha256_update(state, text.slice(message, index, 1))
        set index to index + 1
    end
    expect hex.encode(D.sha256_final(state)) to be D.sha256(message)
end
test "sha256 incremental final does not mutate or consume the state"
    import crypto_sha256_hash to D
    set state to D.sha256_update(nothing, "abc")
    set first to hex.encode(D.sha256_final(state))
    set second to hex.encode(D.sha256_final(state))
    expect first to be second
    expect first to be D.sha256("abc")
    set extended to D.sha256_update(state, "def")
    expect hex.encode(D.sha256_final(extended)) to be D.sha256("abcdef")
end
test "sha256 rejects malformed data and states"
    import crypto_sha256_hash to D
    set caught to no
    try
        D.sha256(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256([256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_bytes([-1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256([1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_update(42, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_final(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sha256 rejects forged incremental state contents"
    import crypto_sha256_hash to D
    set base to D.sha256_init()
    set caught to no
    try
        D.sha256_final({hash: base.hash, buffer: [], length: -1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_final({hash: base.hash, buffer: [], length: 1.5})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_final({hash: base.hash, buffer: [], length: 2305843009213693952})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_final({hash: base.hash, buffer: [256], length: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_final({hash: base.hash, buffer: [-1], length: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_final({hash: [], buffer: [], length: 0})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_final({hash: [0, 0, 0, 0, 0, 0, 0, 4294967296], buffer: [], length: 0})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_final({hash: base.hash, buffer: [1, 2], length: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set long_buffer to []
    set index to 0
    while index < 64
        set long_buffer to push(long_buffer, 0)
        set index to index + 1
    end
    set caught to no
    try
        D.sha256_final({hash: base.hash, buffer: long_buffer, length: 64})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_update({hash: base.hash, buffer: [256], length: 1}, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sha256 accepts well formed states with extra fields"
    import crypto_sha256_hash to D
    set base to D.sha256_init()
    set state to {hash: base.hash, buffer: [], length: 0, extra: yes}
    expect hex.encode(D.sha256_final(state)) to be D.sha256("")
end
test "sha256_hmac rejects forged inner and outer states"
    import crypto_sha256_hash to D
    set base to D.sha256_init()
    set caught to no
    try
        D.hmac_final({inner_state: {hash: base.hash, buffer: [], length: -1}, outer_state: base})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.hmac_final({inner_state: base, outer_state: {hash: base.hash, buffer: [256], length: 1}})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.hmac_update({inner_state: {hash: [], buffer: [], length: 0}, outer_state: base}, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.hmac_update({inner_state: base, outer_state: {hash: base.hash, buffer: [], length: 1.5}}, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set good to D.hmac_init("")
    expect D.hmac_final(good) to be D.sha256_hmac_bytes("", "")
end
test "sha256 accepts boundary byte values"
    import crypto_sha256_hash to D
    expect D.sha256([0]) to be "6e340b9cffb37a989ca544e6bb780a2c78901d3fb33738768511a30617afa01d"
    expect D.sha256([255]) to be "a8100ae6aa1940d0b663bb31cd466142ebbdbd5187131b92d93818987832eb89"
    expect D.sha256([0, 255]) to be "06eb7d6a69ee19e5fbdf749018d3d2abfa04bcbd1365db312eb86dc7169389b8"
end
test "sha256_hmac matches RFC 4231 test cases 1 through 4"
    import crypto_sha256_hash to D
    set key1 to []
    set index to 0
    while index < 20
        set key1 to push(key1, 11)
        set index to index + 1
    end
    expect D.sha256_hmac(key1, "Hi There") to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    expect D.sha256_hmac("Jefe", "what do ya want for nothing?") to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    set key3 to []
    set data3 to []
    set index to 0
    while index < 50
        if index < 20 then
            set key3 to push(key3, 170)
        end
        set data3 to push(data3, 221)
        set index to index + 1
    end
    expect D.sha256_hmac(key3, data3) to be "773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe"
    set key4 to []
    set data4 to []
    set index to 0
    while index < 50
        if index < 25 then
            set key4 to push(key4, index + 1)
        end
        set data4 to push(data4, 205)
        set index to index + 1
    end
    expect D.sha256_hmac(key4, data4) to be "82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b"
end
test "sha256_hmac matches RFC 4231 test cases with truncated and long keys"
    import crypto_sha256_hash to D
    set key5 to []
    set index to 0
    while index < 20
        set key5 to push(key5, 12)
        set index to index + 1
    end
    expect D.sha256_hmac(key5, "Test With Truncation") to be "a3b6167473100ee06e0c796c2955552bfa6f7c0a6a8aef8b93f860aab0cd20c5"
    set long_key to []
    set index to 0
    while index < 131
        set long_key to push(long_key, 170)
        set index to index + 1
    end
    expect length(long_key) to be 131
    expect D.sha256_hmac(long_key, "Test Using Larger Than Block-Size Key - Hash Key First") to be "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"
    set long_data to "This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm."
    expect D.sha256_hmac(long_key, long_data) to be "9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2"
end
test "sha256_hmac handles empty inputs and keys around the block size"
    import crypto_sha256_hash to D
    expect D.sha256_hmac("", "") to be "b613679a0814d9ec772f95d778c35fc5ff1697c493715653c6c712144292c5ad"
    expect D.sha256_hmac("key", "") to be "5d5d139563c95b5967b9bd9a8c9b233a9dedb45072794cd232dc1b74832607d0"
    expect D.sha256_hmac("", "message") to be "eb08c1f56d5ddee07f7bdf80468083da06b64cf4fac64fe3a90883df5feacae4"
    set key63 to ""
    set key64 to ""
    set key65 to ""
    set index to 0
    while index < 65
        if index < 63 then
            set key63 to key63 + "k"
        end
        if index < 64 then
            set key64 to key64 + "k"
        end
        set key65 to key65 + "k"
        set index to index + 1
    end
    expect D.sha256_hmac(key63, "m") to be "e458f5dd7e8afee6b774e5d451ae43f4d268bf11646030143d0b0231dcb02383"
    expect D.sha256_hmac(key64, "m") to be "3b7a8d453e76edb519238a515105a57508d0f169f480ebeee120a9e7803289fa"
    expect D.sha256_hmac(key65, "m") to be "c2d7d4c2256ddb097409ec0c67e1d58fa1a007fc6932cac0d892a525d08af7cc"
end
test "sha256_hmac_bytes agrees with the hexadecimal HMAC"
    import crypto_sha256_hash to D
    set raw to D.sha256_hmac_bytes("Jefe", "what do ya want for nothing?")
    expect length(raw) to be 32
    expect hex.encode(raw) to be D.sha256_hmac("Jefe", "what do ya want for nothing?")
    expect D.sha256_hmac_hex("Jefe", "what do ya want for nothing?") to be D.sha256_hmac("Jefe", "what do ya want for nothing?")
    expect D.hmac_sha256("Jefe", "what do ya want for nothing?") to be raw
    expect D.sha256_hmac("密钥🔑", "message π") to be "4c6226efd431b34b4f9038658100d0c28bcab7e94a738ed3e3277cded1f3a71f"
end
test "streaming hmac matches one-shot hmac across chunk boundaries"
    import crypto_sha256_hash to D
    set state to D.hmac_init("Jefe")
    set state to D.hmac_update(state, "what do ya want ")
    set state to D.hmac_update(state, [102, 111, 114, 32])
    set state to D.hmac_update(state, "nothing?")
    expect hex.encode(D.hmac_final(state)) to be D.sha256_hmac("Jefe", "what do ya want for nothing?")
    expect D.hmac_final_hex(state) to be D.sha256_hmac("Jefe", "what do ya want for nothing?")
    set empty to D.hmac_init("")
    expect D.hmac_final_hex(empty) to be D.sha256_hmac("", "")
end
test "verify_hmac accepts hexadecimal and byte tags"
    import crypto_sha256_hash to D
    set message to "what do ya want for nothing?"
    set tag to D.sha256_hmac("Jefe", message)
    set raw to D.sha256_hmac_bytes("Jefe", message)
    expect D.verify_hmac("Jefe", message, tag) to be yes
    expect D.verify_hmac("Jefe", message, raw) to be yes
    expect D.verify_hmac(tag, "Jefe", message) to be no
    expect D.verify_hmac(message, "Jefe", tag) to be no
    expect D.verify_hmac("Jefe", message, uppercase(tag)) to be yes
    expect D.verify_hmac_sha256("Jefe", message, tag) to be yes
end
test "verify_hmac does not mistake a non-tag argument for the tag"
    import crypto_sha256_hash to D
    set key to "secret"
    set message to "abcd"
    set tag to D.sha256_hmac(key, message)
    expect D.verify_hmac(key, tag, message) to be no
    expect D.verify_hmac(message, tag, key) to be no
    expect D.verify_hmac(tag, key, message) to be no
    expect D.verify_hmac(key, message, message) to be no
    expect D.verify_hmac(key, message, tag) to be yes
end
test "verify_hmac rejects wrong tags and wrong lengths cleanly"
    import crypto_sha256_hash to D
    set message to "what do ya want for nothing?"
    set tag to D.sha256_hmac("Jefe", message)
    set tampered to "00" + text.slice(tag, 2, 62)
    expect D.verify_hmac("Jefe", message, tampered) to be no
    expect D.verify_hmac("Jefe", message + "!", tag) to be no
    expect D.verify_hmac("jefe", message, tag) to be no
    expect D.verify_hmac("Jefe", message, "abcd") to be no
    expect D.verify_hmac("Jefe", message, "") to be no
    expect D.verify_hmac("Jefe", message, [1, 2, 3]) to be no
    set short_tag to []
    set index to 0
    while index < 31
        set short_tag to push(short_tag, 0)
        set index to index + 1
    end
    expect D.verify_hmac("Jefe", message, short_tag) to be no
    expect D.verify_hmac("Jefe", message, "zz" + text.slice(tag, 2, 62)) to be no
    expect D.verify_hmac(42, message, tag) to be no
end
test "constant_time_eq compares equal and unequal byte sequences"
    import crypto_sha256_hash to D
    expect D.constant_time_eq([1, 2, 3], [1, 2, 3]) to be yes
    expect D.constant_time_eq([1, 2, 3], [1, 2, 4]) to be no
    expect D.constant_time_eq([0, 0, 0], [0, 0, 1]) to be no
    expect D.constant_time_eq([255, 128, 0], [255, 128, 0]) to be yes
    expect D.constant_time_eq([1, 2], [1, 2, 3]) to be no
    expect D.constant_time_eq([1, 2, 3], [1, 2]) to be no
    expect D.constant_time_eq([], []) to be yes
    expect D.constant_time_eq([], [0]) to be no
    expect D.constant_time_eq([0], []) to be no
end
test "constant_time_eq accepts text and mixed text-byte inputs"
    import crypto_sha256_hash to D
    expect D.constant_time_eq("", "") to be yes
    expect D.constant_time_eq("abc", "abc") to be yes
    expect D.constant_time_eq("abc", "abd") to be no
    expect D.constant_time_eq("abc", [97, 98, 99]) to be yes
    expect D.constant_time_eq([97, 98, 99], "abc") to be yes
    expect D.constant_time_eq("café", bytes.from_text("café")) to be yes
    expect D.constant_time_eq("café", "cafe") to be no
end
test "constant_time_eq rejects malformed byte values"
    import crypto_sha256_hash to D
    set caught to no
    try
        D.constant_time_eq([256], [0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.constant_time_eq([-1], [0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.constant_time_eq([1.5], [1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.constant_time_eq(1, [1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sha256_hmac rejects malformed keys messages and states"
    import crypto_sha256_hash to D
    set caught to no
    try
        D.sha256_hmac(42, "message")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_hmac("key", 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_hmac([256], "message")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.sha256_hmac("key", [1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.hmac_update(42, "message")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        D.hmac_final({inner_state: []})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
