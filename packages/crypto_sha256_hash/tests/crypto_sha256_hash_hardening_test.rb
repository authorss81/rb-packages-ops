test "sha256 matches independent vectors across padding and block boundaries"
    import crypto_sha256_hash to D
    set lengths to [0, 1, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 255, 256, 257, 511, 512, 513, 1000]
    set expected to [
        "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
        "e7cf46a078fed4fafd0b5e3aff144802b853f8ae459a4f0c14add3314b7cc3a6",
        "2900465fcb533e05a158fd2b3be0e5e3b03740d83060aa3580e0d98a96bf2384",
        "31454ff48ef36af2f08fd511bdc37d9d5855ac23e992e5ff5445cb6b7674a674",
        "bcc0a5d3791b985b7550e04ca660a6c63a589ba1edd2283c8e110e5b515df124",
        "5f6401b96532c36de4e65beec0409b69b1d181864c8009b7a04f43e5d56350d1",
        "94eb5de4943613fd048dc93393ab06877405faa39c11f53e9386083339833e7e",
        "fc518669b6eb4b4dd91827ecacef86689c725bd5bab888fd3b26dbb196eec954",
        "b0dc41b1a384e2f1203f0351b38fbeaafceef577ce1191d5bfc25da39f721eae",
        "5df24dd802ac26132ce608dcb5f09841eef039ee0f152acf98d26d17fe4e88e6",
        "0fe729ff19257bd6fec853acc2ea355f6b34b58e6c0f684c3e188fcdfcd9baae",
        "0aedd4856f8eba0963627336ad5144a9a7dbe12498e6066f0165fc97d8ddee4c",
        "4f1757ae4bffbae86d775b831765b75af154d52f7deaa46dd378051a2d3ad57f",
        "3c835ac0bba7147eaa568a76183d465e72ac456df24b55e01d44dc87be05a971",
        "3ef33734daae0e353f132ff5f3241d8f86ba81f851c0b9685149f079c16eb45b",
        "08570fb3dfab53bcb3e8f4ca60b7331d9c603460a45d978226e18dd019468d07",
        "4c51b4e1960cc998269d0d784119827cb8bf0a5eb077905093cfd359003a21f1",
        "08ac48e649b513d133de8324a7c75f166f3347490afcbe447e8df6debf09208b",
        "e35cd430689e2ecbee05fe150b03307cf9c28520b4137e29f60229dee702deb1",
        "57799de80e3dd6e2ac4d40c41a150d1662f7f87d0d994776a2fdc37c39b0ea4e"
    ]
    set outer to 0
    while outer < length(lengths)
        set data to []
        set inner to 0
        while inner < lengths[outer]
            set data to push(data, (inner * 37 + 11) % 256)
            set inner to inner + 1
        end
        expect D.sha256(data) to be expected[outer]
        expect D.sha256_hex(data) to be expected[outer]
        set outer to outer + 1
    end
end
test "sha256 incremental hashing matches one-shot at independent split points"
    import crypto_sha256_hash to D
    set sizes to [55, 56, 63, 64, 65, 127, 128, 129]
    set splits to [0, 1, 31, 32, 54, 55, 56, 63, 64, 65, 127, 128, 129]
    for each size in sizes
        set data to []
        set index to 0
        while index < size
            set data to push(data, (index * 37 + 11) % 256)
            set index to index + 1
        end
        set expected to D.sha256(data)
        for each split in splits
            if split <= size then
                set first to []
                set cursor to 0
                while cursor < split
                    set first to push(first, data[cursor])
                    set cursor to cursor + 1
                end
                set rest to []
                while cursor < size
                    set rest to push(rest, data[cursor])
                    set cursor to cursor + 1
                end
                set state to D.sha256_update(nothing, first)
                set state to D.sha256_update(state, [])
                set state to D.sha256_update(state, rest)
                expect hex.encode(D.sha256_final(state)) to be expected
            end
        end
    end
end
test "sha256_hmac matches independent vectors for binary keys and messages"
    import crypto_sha256_hash to D
    set cases to [
        [0, 0, "b613679a0814d9ec772f95d778c35fc5ff1697c493715653c6c712144292c5ad"],
        [1, 0, "31688f02faed8d19325c491d8d1a23e8bbd6900a78fc25435abc2795913b7e24"],
        [32, 1, "8ab621aa8e3ecc3bf4121b042aabd8e589631e5d828d5a0840dff0055930e9e4"],
        [63, 55, "4fba72c87e8376c06a4bf858fe164716705358330e10ad08e04f846f0fae3c9d"],
        [64, 56, "a8fc302afad3c8138ee75cdf71cb14afc891ef5344ee470ae5540dff4dd6fcdd"],
        [65, 63, "6711ad5486d37dfde799ddd455183be7de34c2bf8103672d31ad866dc61b92eb"],
        [65, 64, "99e5ca20d3a28bcc6871beb5c02b5996e634facfdb1fefbc4896aa11587c54e0"],
        [65, 65, "d376736daea11dc2f6a9875b11d273f2c76b254d157f6f9aa44ed31adb24caed"],
        [127, 0, "a943a5d504e97d4b3162f916f7637e14184a9a4d952c543774eeafaa3c9b63b9"],
        [128, 1, "e5b460ef9fbd6b96d69ba5ac60735b12027a677dd71ae0e60d43d252ea190ba6"],
        [129, 55, "8cc6860334eb52efe688184070379167ed3d1706e0d6b81fcc50142acb531c62"],
        [131, 64, "68908019e3132ddc3f777fe3bac2d5b7a1b0f1bf29b3ded30ea34f1ae9cfbc72"],
        [200, 65, "433841da19ddc413d18797dd2ffd80b50854a1e16985495d11de54f5e847c76d"]
    ]
    for each entry in cases
        set key to []
        set index to 0
        while index < entry[0]
            set key to push(key, (index * 37 + 11) % 256)
            set index to index + 1
        end
        set message to []
        set index to 0
        while index < entry[1]
            set message to push(message, (index * 37 + 11) % 256)
            set index to index + 1
        end
        expect D.sha256_hmac(key, message) to be entry[2]
        expect D.sha256_hmac_hex(key, message) to be entry[2]
    end
end
test "sha256_hmac normalizes keys longer than the block size"
    import crypto_sha256_hash to D
    set long_key to []
    set index to 0
    while index < 131
        set long_key to push(long_key, (index * 37 + 11) % 256)
        set index to index + 1
    end
    set message to []
    set index to 0
    while index < 257
        set message to push(message, (index * 53 + 7) % 256)
        set index to index + 1
    end
    set hashed_key to D.sha256_bytes(long_key)
    expect D.sha256_hmac(long_key, message) to be D.sha256_hmac(hashed_key, message)
    set boundary_key to []
    set index to 0
    while index < 64
        set boundary_key to push(boundary_key, 170)
        set index to index + 1
    end
    set boundary_hashed to D.sha256_bytes(boundary_key)
    expect D.constant_time_eq(D.sha256_hmac(boundary_key, message), D.sha256_hmac(boundary_hashed, message)) to be no
end
test "streaming hmac matches one-shot across irregular chunk boundaries"
    import crypto_sha256_hash to D
    set cases to [
        [0, 0, "b613679a0814d9ec772f95d778c35fc5ff1697c493715653c6c712144292c5ad"],
        [63, 55, "4fba72c87e8376c06a4bf858fe164716705358330e10ad08e04f846f0fae3c9d"],
        [64, 56, "a8fc302afad3c8138ee75cdf71cb14afc891ef5344ee470ae5540dff4dd6fcdd"],
        [65, 64, "99e5ca20d3a28bcc6871beb5c02b5996e634facfdb1fefbc4896aa11587c54e0"],
        [65, 65, "d376736daea11dc2f6a9875b11d273f2c76b254d157f6f9aa44ed31adb24caed"],
        [127, 0, "a943a5d504e97d4b3162f916f7637e14184a9a4d952c543774eeafaa3c9b63b9"],
        [129, 55, "8cc6860334eb52efe688184070379167ed3d1706e0d6b81fcc50142acb531c62"],
        [131, 64, "68908019e3132ddc3f777fe3bac2d5b7a1b0f1bf29b3ded30ea34f1ae9cfbc72"],
        [200, 65, "433841da19ddc413d18797dd2ffd80b50854a1e16985495d11de54f5e847c76d"]
    ]
    set chunk_sizes to [1, 7, 63, 64, 65, 2, 31, 128]
    for each entry in cases
        set key to []
        set index to 0
        while index < entry[0]
            set key to push(key, (index * 37 + 11) % 256)
            set index to index + 1
        end
        set message to []
        set index to 0
        while index < entry[1]
            set message to push(message, (index * 37 + 11) % 256)
            set index to index + 1
        end
        set state to D.hmac_init(key)
        set state to D.hmac_update(state, [])
        set state to D.hmac_update(state, "")
        set offset to 0
        set turn to 0
        while offset < length(message)
            set take to chunk_sizes[turn % length(chunk_sizes)]
            if offset + take > length(message) then
                set take to length(message) - offset
            end
            set chunk to []
            set inner to 0
            while inner < take
                set chunk to push(chunk, message[offset + inner])
                set inner to inner + 1
            end
            set state to D.hmac_update(state, chunk)
            set state to D.hmac_update(state, [])
            set offset to offset + take
            set turn to turn + 1
        end
        expect D.hmac_final_hex(state) to be entry[2]
        expect hex.encode(D.hmac_final(state)) to be entry[2]
    end
end
test "verify_hmac rejects malformed and wrong-length tags without raising"
    import crypto_sha256_hash to D
    set key to "Jefe"
    set message to "what do ya want for nothing?"
    set tag to D.sha256_hmac(key, message)
    set raw to D.sha256_hmac_bytes(key, message)
    expect D.verify_hmac(key, message, tag) to be yes
    expect D.verify_hmac(key, message, uppercase(tag)) to be yes
    expect D.verify_hmac(key, message, raw) to be yes
    expect D.verify_hmac(bytes.from_text(key), bytes.from_text(message), raw) to be yes
    set zeros to ""
    set index to 0
    while index < 64
        set zeros to zeros + "0"
        set index to index + 1
    end
    set bad_texts to [
        "",
        text.slice(tag, 0, 1),
        text.slice(tag, 0, 62),
        text.slice(tag, 0, 63),
        text.slice(tag, 1, 63),
        tag + "00",
        "0" + tag,
        "zz" + text.slice(tag, 2, 62),
        "  " + text.slice(tag, 2, 62),
        zeros,
        "0x" + text.slice(tag, 2, 62)
    ]
    for each bad in bad_texts
        expect D.verify_hmac(key, message, bad) to be no
    end
    set short_raw to []
    set index to 0
    while index < 31
        set short_raw to push(short_raw, raw[index])
        set index to index + 1
    end
    set long_raw to chain(raw, [0])
    set changed_raw to []
    set index to 0
    while index < 32
        if index is 0 then
            set changed_raw to push(changed_raw, (raw[index] + 1) % 256)
        else
            set changed_raw to push(changed_raw, raw[index])
        end
        set index to index + 1
    end
    set bad_lists to [
        [],
        short_raw,
        long_raw,
        changed_raw,
        [256, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    ]
    for each bad in bad_lists
        expect D.verify_hmac(key, message, bad) to be no
    end
    expect D.verify_hmac("jefe", message, tag) to be no
    expect D.verify_hmac(key, message + "!", tag) to be no
    expect D.verify_hmac(bytes.from_text("jefe"), bytes.from_text(message), raw) to be no
end
test "constant_time_eq detects every length and positional difference"
    import crypto_sha256_hash to D
    set sizes to [0, 1, 31, 32, 63, 64, 65, 127, 129]
    for each size in sizes
        set first to []
        set index to 0
        while index < size
            set first to push(first, (index * 37 + 11) % 256)
            set index to index + 1
        end
        expect D.constant_time_eq(first, first) to be yes
        if size > 0 then
            set positions to [0, math.floor(size / 2), size - 1]
            for each position in positions
                set altered to []
                set cursor to 0
                while cursor < size
                    if cursor is position then
                        set altered to push(altered, (first[cursor] + 1) % 256)
                    else
                        set altered to push(altered, first[cursor])
                    end
                    set cursor to cursor + 1
                end
                expect D.constant_time_eq(first, altered) to be no
            end
            set extended to chain(first, [0])
            expect D.constant_time_eq(first, extended) to be no
            expect D.constant_time_eq(extended, first) to be no
        end
    end
    set long_first to []
    set index to 0
    while index < 1000
        set long_first to push(long_first, (index * 53 + 7) % 256)
        set index to index + 1
    end
    set long_altered to []
    set index to 0
    while index < 1000
        if index is 999 then
            set long_altered to push(long_altered, (long_first[index] + 1) % 256)
        else
            set long_altered to push(long_altered, long_first[index])
        end
        set index to index + 1
    end
    expect D.constant_time_eq(long_first, long_first) to be yes
    expect D.constant_time_eq(long_first, long_altered) to be no
    expect D.constant_time_eq("café", bytes.from_text("café")) to be yes
    expect D.constant_time_eq("café", "cafe") to be no
    expect D.constant_time_eq("", []) to be yes
end
test "sha256 rejects forged states whose buffer cannot follow from their length"
    import crypto_sha256_hash to D
    set data to []
    set index to 0
    while index < 64
        set data to push(data, index)
        set index to index + 1
    end
    set valid to D.sha256_update(nothing, data)
    set accepted to {hash: valid.hash, buffer: valid.buffer, length: valid.length, extra: yes}
    expect hex.encode(D.sha256_final(accepted)) to be D.sha256(data)
    set bad_states to [
        {hash: valid.hash, buffer: [], length: 63},
        {hash: valid.hash, buffer: [1], length: 2},
        {hash: valid.hash, buffer: [1, 2], length: 3},
        {hash: valid.hash, buffer: [1, 2, 3], length: 68}
    ]
    for each bad in bad_states
        set caught to no
        try
            D.sha256_final(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set caught to no
        try
            D.sha256_update(bad, "x")
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set partial to D.sha256_update(nothing, [1, 2, 3])
    set partial_altered to chain(partial.buffer, [4])
    set caught to no
    try
        D.sha256_final({hash: partial.hash, buffer: partial_altered, length: partial.length})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
