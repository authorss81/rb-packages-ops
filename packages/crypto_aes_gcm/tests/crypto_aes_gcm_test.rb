test "aes_gcm_encrypt matches NIST SP 800-38D test case 1"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_educational_encrypt(hex.decode("00000000000000000000000000000000"), hex.decode("000000000000000000000000"), hex.decode("00000000000000000000000000000000"), nothing, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "0388dace60b6a392f328c2b971b2fe78"
    expect hex.encode(result.tag) to be "ab6e47d42cec13bdf53a67b21257bddf"
end
test "aes_gcm_encrypt matches NIST SP 800-38D test case 2"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_educational_encrypt(hex.decode("feffe9928665731c6d6a8f9467308308"), hex.decode("cafebabefacedbaddecaf888"), hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255"), nothing, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e091473f5985"
    expect hex.encode(result.tag) to be "4d5c2af327cd64a62cf35abd2ba6fab4"
end
test "aes_gcm_encrypt authenticates additional data in NIST test case 3"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_educational_encrypt(hex.decode("feffe9928665731c6d6a8f9467308308"), hex.decode("cafebabefacedbaddecaf888"), hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39"), hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2"), A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e091"
    expect hex.encode(result.tag) to be "5bc94fbc3221a5db94fae95ae7121a47"
end
test "aes_gcm_encrypt handles an eight byte nonce in NIST test case 4"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_educational_encrypt(hex.decode("feffe9928665731c6d6a8f9467308308"), hex.decode("cafebabefacedbad"), hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39"), hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2"), A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "61353b4c2806934a777ff51fa22a4755699b2a714fcdc6f83766e5f97b6c742373806900e49f24b22b097544d4896b424989b5e1ebac0f07c23f4598"
    expect hex.encode(result.tag) to be "3612d2e79e3b0785561be14aaca2fccb"
end
test "aes_gcm_encrypt handles a sixty byte nonce in NIST test case 5"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_educational_encrypt(hex.decode("feffe9928665731c6d6a8f9467308308"), hex.decode("9313225df88406e555909c5aff5269aa6a7a9538534f7da1e4c303d2a318a728c3c0c95156809539fcf0e2429a6b525416aedbf5a0de6a57a637b39b"), hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39"), hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2"), A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "8ce24998625615b603a033aca13fb894be9112a5c3a211a8ba262a3cca7e2ca701e4a9a4fba43c90ccdcb281d48c7c6fd62875d2aca417034c34aee5"
    expect hex.encode(result.tag) to be "619cc5aefffe0bfa462af43c1699d050"
end
test "aes_gcm_encrypt supports AES-192 keys"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_educational_encrypt(hex.decode("000000000000000000000000000000000000000000000000"), hex.decode("000000000000000000000000"), hex.decode("00000000000000000000000000000000"), nothing, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "98e7247c07f0fe411c267e4384b0f600"
    expect hex.encode(result.tag) to be "2ff58d80033927ab8ef4d4587514f0fb"
end
test "aes_gcm_encrypt supports AES-256 keys"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_educational_encrypt(hex.decode("0000000000000000000000000000000000000000000000000000000000000000"), hex.decode("000000000000000000000000"), hex.decode("00000000000000000000000000000000"), nothing, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "cea7403d4d606b6e074ec5d3baf39d18"
    expect hex.encode(result.tag) to be "d0d1c8a799996bf0265b98b5d48ab919"
end
test "aes_gcm_decrypt recovers the NIST plaintext and verifies the tag"
    import crypto_aes_gcm to A
    set key to hex.decode("feffe9928665731c6d6a8f9467308308")
    set nonce to hex.decode("cafebabefacedbaddecaf888")
    set plaintext to hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255")
    set result to A.aes_gcm_educational_encrypt(key, nonce, plaintext, nothing, A.aes_gcm_educational_acknowledgment())
    expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
    expect A.aes_gcm_educational_decrypt(key, nonce, result, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
end
test "aes_gcm_seal and aes_gcm_open round trip bytes and text"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set plaintext to hex.decode("68656c6c6f20776f726c64")
    set sealed to A.aes_gcm_educational_seal(key, nonce, plaintext, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    expect length(sealed) to be 27
    expect A.aes_gcm_educational_open(key, nonce, sealed, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
    set text_sealed to A.aes_gcm_educational_seal("0123456789abcdef", "0123456789ab", "attack at dawn", nothing, nothing, A.aes_gcm_educational_acknowledgment())
    expect A.aes_gcm_educational_open("0123456789abcdef", "0123456789ab", text_sealed, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be bytes.from_text("attack at dawn")
end
test "aes_gcm handles empty plaintext, empty aad, and exact block boundaries"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set empty to A.aes_gcm_educational_encrypt(key, nonce, [], nothing, A.aes_gcm_educational_acknowledgment())
    expect empty.ciphertext to be []
    expect hex.encode(empty.tag) to be "58e2fccefa7e3061367f1d57a4e7455a"
    expect A.aes_gcm_educational_decrypt(key, nonce, empty, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be []
    set sixteen to []
    set index to 0
    while index < 16
        set sixteen to push(sixteen, index)
        set index to index + 1
    end
    set result to A.aes_gcm_educational_encrypt(key, nonce, sixteen, [], A.aes_gcm_educational_acknowledgment())
    expect length(result.ciphertext) to be 16
    expect A.aes_gcm_educational_decrypt(key, nonce, result, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be sixteen
end
test "aes_gcm handles plaintext spanning many counter blocks"
    import crypto_aes_gcm to A
    set key to hex.decode("2b7e151628aed2a6abf7158809cf4f3c")
    set nonce to hex.decode("000102030405060708090a0b")
    set plaintext to []
    set index to 0
    while index < 100
        set plaintext to push(plaintext, index % 256)
        set index to index + 1
    end
    set sealed to A.aes_gcm_educational_seal(key, nonce, plaintext, "header", nothing, A.aes_gcm_educational_acknowledgment())
    expect length(sealed) to be 116
    expect A.aes_gcm_educational_open(key, nonce, sealed, "header", nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
end
test "aes_gcm_decrypt accepts truncated tags only when an explicit tag_length opts in"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "truncated tag test", nothing, A.aes_gcm_educational_acknowledgment())
    set size to 12
    while size <= 16
        set short_tag to []
        set index to 0
        while index < size
            set short_tag to push(short_tag, result.tag[index])
            set index to index + 1
        end
        expect length(short_tag) to be size
        expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, short_tag, nothing, size, A.aes_gcm_educational_acknowledgment()) to be bytes.from_text("truncated tag test")
        set size to size + 1
    end
end
test "aes_gcm_decrypt rejects truncated tags by default without an explicit tag_length"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "default full tag", nothing, A.aes_gcm_educational_acknowledgment())
    set size to 12
    while size < 16
        set short_tag to []
        set index to 0
        while index < size
            set short_tag to push(short_tag, result.tag[index])
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, short_tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set size to size + 1
    end
end
test "aes_gcm_decrypt rejects tag_length that disagrees with the supplied tag"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "tag length mismatch", nothing, A.aes_gcm_educational_acknowledgment())
    set short_tag to []
    set index to 0
    while index < 12
        set short_tag to push(short_tag, result.tag[index])
        set index to index + 1
    end
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, short_tag, nothing, 16, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, nothing, 12, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_decrypt rejects invalid explicit tag_length values"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "bad tag length", nothing, A.aes_gcm_educational_acknowledgment())
    set bad_lengths to [0, 1, 8, 11, 17, 20, -12, 12.5, "16", yes, no]
    set length_index to 0
    while length_index < length(bad_lengths)
        set caught to no
        try
            A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, nothing, bad_lengths[length_index], A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set length_index to length_index + 1
    end
end
test "aes_gcm_decrypt rejects tags shorter than 12 bytes"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "short tag test", nothing, A.aes_gcm_educational_acknowledgment())
    set size to 0
    while size < 12
        set short_tag to []
        set index to 0
        while index < size
            set short_tag to push(short_tag, result.tag[index])
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, short_tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set size to size + 1
    end
end
test "aes_gcm_decrypt rejects a wrong truncated authentication prefix"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "wrong prefix test", nothing, A.aes_gcm_educational_acknowledgment())
    set truncated to []
    set index to 0
    while index < 12
        if index is 0 then
            set truncated to push(truncated, (result.tag[index] + 1) % 256)
        else
            set truncated to push(truncated, result.tag[index])
        end
        set index to index + 1
    end
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, truncated, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_decrypt rejects a wrong key or nonce"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set other_key to hex.decode("0f0e0d0c0b0a09080706050403020100")
    set nonce to hex.decode("101112131415161718191a1b")
    set other_nonce to hex.decode("1b1a19181716151413121110")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "authenticated secret", nothing, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_decrypt(other_key, nonce, result.ciphertext, result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, other_nonce, result.ciphertext, result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be bytes.from_text("authenticated secret")
end
test "aes_gcm_decrypt rejects a modified tag"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "secret", nothing, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_decrypt rejects modified ciphertext and wrong additional data"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "secret", "aad", A.aes_gcm_educational_acknowledgment())
    set tampered to []
    set index to 0
    while index < length(result.ciphertext)
        if index is 0 then
            set tampered to push(tampered, result.ciphertext[index] + 1)
        else
            set tampered to push(tampered, result.ciphertext[index])
        end
        set index to index + 1
    end
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, tampered, result.tag, "aad", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, "other", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, "aad", nothing, A.aes_gcm_educational_acknowledgment()) to be bytes.from_text("secret")
end
test "aes_gcm_open rejects tampered and short sealed data"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set sealed to A.aes_gcm_educational_seal(key, nonce, "payload", nothing, nothing, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_open(key, nonce, "short", nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect A.aes_gcm_educational_open(key, nonce, sealed, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be bytes.from_text("payload")
    set corrupted to []
    set index to 0
    while index < length(sealed)
        if index is 0 then
            set corrupted to push(corrupted, (sealed[index] + 1) % 256)
        else
            set corrupted to push(corrupted, sealed[index])
        end
        set index to index + 1
    end
    set caught to no
    try
        A.aes_gcm_educational_open(key, nonce, corrupted, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_seal and aes_gcm_open handle empty and malformed sealed data"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set empty_sealed to A.aes_gcm_educational_seal(key, nonce, [], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    expect length(empty_sealed) to be 16
    expect A.aes_gcm_educational_open(key, nonce, empty_sealed, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be []
    set caught to no
    try
        A.aes_gcm_educational_open(key, nonce, [], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set invalid_256 to []
    set index to 0
    while index < 15
        set invalid_256 to push(invalid_256, 0)
        set index to index + 1
    end
    set invalid_256 to push(invalid_256, 256)
    set caught to no
    try
        A.aes_gcm_educational_open(key, nonce, invalid_256, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set invalid_negative to []
    set index to 0
    while index < 15
        set invalid_negative to push(invalid_negative, 0)
        set index to index + 1
    end
    set invalid_negative to push(invalid_negative, -1)
    set caught to no
    try
        A.aes_gcm_educational_open(key, nonce, invalid_negative, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects invalid key and nonce lengths"
    import crypto_aes_gcm to A
    set caught to no
    try
        A.aes_gcm_educational_encrypt(hex.decode("00000000000000"), hex.decode("000000000000000000000000"), "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(hex.decode("0000000000000000000000000000000000"), hex.decode("000000000000000000000000"), "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(hex.decode("00000000000000000000000000000000"), [], "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects invalid tags"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "data", nothing, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, [], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects byte lists with out of range values"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, [256], nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, [-1], nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, [1.5], nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, [""], nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, 42, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects invalid bytes in key, nonce, aad, ciphertext, and tag"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "byte validation", nothing, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_encrypt([256], nonce, "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt([1.5], nonce, "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(42, nonce, "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, [256], "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, [1.5], "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, 42, "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, "data", [256], A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, "data", [1.5], A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, "data", 42, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, [256], result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, [1.5], result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, 42, result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, [256], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, [1.5], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, 42, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects malformed ciphertext records and unauthenticated data"
    import crypto_aes_gcm to A
    set caught to no
    try
        A.aes_gcm_educational_decrypt("0123456789abcdef", "0123456789ab", {value: [1]}, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt("0123456789abcdef", "0123456789ab", [1, 2, 3], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_decrypt uses a record tag and rejects conflicting explicit tags"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set plaintext to bytes.from_text("record tag test")
    set result to A.aes_gcm_educational_encrypt(key, nonce, plaintext, nothing, A.aes_gcm_educational_acknowledgment())
    set wrong_tag to []
    set index to 0
    while index < length(result.tag)
        set wrong_tag to push(wrong_tag, (result.tag[index] + 1) % 256)
        set index to index + 1
    end
    expect A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: result.tag}, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
    expect A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: result.ciphertext}, result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: wrong_tag}, result.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: result.tag}, wrong_tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: result.ciphertext}, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: wrong_tag}, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm matches an AAD-only known-answer vector"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set aad to hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2")
    set result to A.aes_gcm_educational_encrypt(key, nonce, [], aad, A.aes_gcm_educational_acknowledgment())
    expect result.ciphertext to be []
    expect hex.encode(result.tag) to be "9c60dd25fcd13af7285e129414805603"
    expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be []
    expect A.aes_gcm_educational_decrypt(key, nonce, result, nothing, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be []
end
test "aes_gcm_decrypt rejects aad in the tag slot even at the full 16-byte tag length"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set plaintext to bytes.from_text("record aad placeholder")
    set aad to bytes.from_text("0123456789abcdef")
    expect length(aad) to be 16
    set result to A.aes_gcm_educational_encrypt(key, nonce, plaintext, aad, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result, aad, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect A.aes_gcm_educational_decrypt(key, nonce, result, nothing, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
    set no_aad to A.aes_gcm_educational_encrypt(key, nonce, plaintext, nothing, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, no_aad, no_aad.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm matches known-answer vectors for short and extended nonces"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set one to A.aes_gcm_educational_encrypt(key, hex.decode("00"), hex.decode("616263"), nothing, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(one.ciphertext) to be "5b009d"
    expect hex.encode(one.tag) to be "235c9f4f71d15cd724efcaf8227dd0c0"
    set seven to A.aes_gcm_educational_encrypt(key, hex.decode("00010203040506"), hex.decode("616263"), nothing, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(seven.ciphertext) to be "8b80db"
    expect hex.encode(seven.tag) to be "1514483209528e001b76958683c4a995"
    set eleven to A.aes_gcm_educational_encrypt(key, hex.decode("000102030405060708090a"), hex.decode("000102030405060708090a0b0c0d0e0f"), nothing, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(eleven.ciphertext) to be "24dfa9ac16966e8127a48c4de6bcb494"
    expect hex.encode(eleven.tag) to be "8b0ecd81284b38585bacbcefaff72341"
    set thirteen to A.aes_gcm_educational_encrypt(key, hex.decode("000102030405060708090a0b0c"), hex.decode("000102030405060708090a0b0c0d0e0f10"), hex.decode("000102030405060708090a0b0c0d0e"), A.aes_gcm_educational_acknowledgment())
    expect hex.encode(thirteen.ciphertext) to be "da149056e20a370eae35fdbf2e86eff00b"
    expect hex.encode(thirteen.tag) to be "6fc04699b77bde1bfec12a3796e24852"
    set sixteen to A.aes_gcm_educational_encrypt(key, hex.decode("000102030405060708090a0b0c0d0e0f"), hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f"), hex.decode("000102030405060708090a0b0c0d0e0f"), A.aes_gcm_educational_acknowledgment())
    expect hex.encode(sixteen.ciphertext) to be "aaa9919d9d87cfc4f9b11d658872a6f054f0aeb0dd4cdb773f38cafef988f56f"
    expect hex.encode(sixteen.tag) to be "13e0a341bffc3d300d9cf90441a2276d"
end
test "aes_gcm AES-192 matches a known-answer vector with additional data"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f1011121314151617")
    set nonce to hex.decode("000102030405060708090a0b")
    set plaintext to hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e")
    set aad to hex.decode("0001020304")
    set result to A.aes_gcm_educational_encrypt(key, nonce, plaintext, aad, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "e6f820989dbccf09d83ad689f3a4d27f1e8e21182cb440a967467123d18b3f"
    expect hex.encode(result.tag) to be "fdd87dd86e9e4d737c4afed67fcc8b01"
    expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
end
test "aes_gcm AES-256 matches known-answer vectors with and without additional data"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f")
    set nonce to hex.decode("000102030405060708090a0b")
    set plaintext to hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f")
    set result to A.aes_gcm_educational_encrypt(key, nonce, plaintext, nothing, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "4703d418c1e0c41c85489d80bde4766293c79527e46e496b207eff9e01741ead21318cdf8be434bf5c8d55c6a4aa0617de6852be6ee395ed07ae102224decbd1"
    expect hex.encode(result.tag) to be "44fb31796b7c5af2318f12e1ec2c4362"
    set short to A.aes_gcm_educational_encrypt(key, hex.decode("0001020304050607"), hex.decode("7f"), hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f20"), A.aes_gcm_educational_acknowledgment())
    expect hex.encode(short.ciphertext) to be "36"
    expect hex.encode(short.tag) to be "c2833a3ff2144cf4a7e64fcccdc785f5"
    expect A.aes_gcm_educational_decrypt(key, hex.decode("0001020304050607"), short.ciphertext, short.tag, hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f20"), nothing, A.aes_gcm_educational_acknowledgment()) to be hex.decode("7f")
end
test "aes_gcm matches a multi-block known-answer vector"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("000102030405060708090a0b")
    set plaintext to hex.decode("070a0d101316191c1f2225282b2e3134373a3d404346494c4f5255585b5e6164676a6d707376797c7f8285888b8e9194979a9da0a3a6a9acafb2b5b8bbbec1c4c7cacdd0d3d6d9dcdfe2e5e8ebeef1f4f7fafd000306090c0f1215181b1e2124272a2d303336393c3f4245484b4e5154575a5d606366696c6f7275787b7e8184")
    set aad to hex.decode("0b10151a1f24292e33383d42474c51565b60656a6f74797e")
    set result to A.aes_gcm_educational_encrypt(key, nonce, plaintext, aad, A.aes_gcm_educational_acknowledgment())
    expect hex.encode(result.ciphertext) to be "9466aade750dee4854f044a21d8d413c841c27a610abb4baa973a4754f1ac308e2ceb68787f6ce9f3f768c6f4b0746065b058950a7219fd781fcc76a11f2d7205dc4389e8c9a13c2fcd294b797d4f9af9f56786b0a9a94cef9efd2cfa757ab2c470f6624253de6489f1d3b97b8a7874f8c89e680c02b63954aceeb0ab7947dfd"
    expect hex.encode(result.tag) to be "744917ee5008805fef340ba0b05aa893"
    expect A.aes_gcm_educational_decrypt(key, nonce, result, nothing, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
end
test "aes_gcm round trips nonces from one to thirty-two bytes"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce_size to 1
    while nonce_size <= 32
        set nonce to []
        set index to 0
        while index < nonce_size
            set nonce to push(nonce, (index * 7 + nonce_size) % 256)
            set index to index + 1
        end
        set plaintext to bytes.from_text("nonce length " + to_text(nonce_size))
        set aad to bytes.from_text("aad " + to_text(nonce_size))
        set sealed to A.aes_gcm_educational_seal(key, nonce, plaintext, aad, nothing, A.aes_gcm_educational_acknowledgment())
        expect A.aes_gcm_educational_open(key, nonce, sealed, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
        set nonce_size to nonce_size + 1
    end
end
test "aes_gcm round trips every supported key size with seal and open"
    import crypto_aes_gcm to A
    set sizes to [16, 24, 32]
    set size_index to 0
    while size_index < length(sizes)
        set key_size to sizes[size_index]
        set key to []
        set index to 0
        while index < key_size
            set key to push(key, (index * 3 + key_size) % 256)
            set index to index + 1
        end
        set nonce to hex.decode("000102030405060708090a0b")
        set plaintext to []
        set index to 0
        while index < 47
            set plaintext to push(plaintext, (index * 11 + 5) % 256)
            set index to index + 1
        end
        set aad to []
        set index to 0
        while index < 19
            set aad to push(aad, (index * 13 + 7) % 256)
            set index to index + 1
        end
        set sealed to A.aes_gcm_educational_seal(key, nonce, plaintext, aad, nothing, A.aes_gcm_educational_acknowledgment())
        expect length(sealed) to be 63
        expect A.aes_gcm_educational_open(key, nonce, sealed, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
        set size_index to size_index + 1
    end
end
test "aes_gcm treats omitted, nothing, empty list, and empty text aad identically"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set plaintext to bytes.from_text("same plaintext")
    set omitted to A.aes_gcm_educational_encrypt(key, nonce, plaintext, nothing, A.aes_gcm_educational_acknowledgment())
    set nothing_aad to A.aes_gcm_educational_encrypt(key, nonce, plaintext, nothing, A.aes_gcm_educational_acknowledgment())
    set list_aad to A.aes_gcm_educational_encrypt(key, nonce, plaintext, [], A.aes_gcm_educational_acknowledgment())
    set text_aad to A.aes_gcm_educational_encrypt(key, nonce, plaintext, "", A.aes_gcm_educational_acknowledgment())
    expect nothing_aad.ciphertext to be omitted.ciphertext
    expect nothing_aad.tag to be omitted.tag
    expect list_aad.ciphertext to be omitted.ciphertext
    expect list_aad.tag to be omitted.tag
    expect text_aad.ciphertext to be omitted.ciphertext
    expect text_aad.tag to be omitted.tag
    expect A.aes_gcm_educational_decrypt(key, nonce, omitted.ciphertext, omitted.tag, [], nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
    expect A.aes_gcm_educational_decrypt(key, nonce, omitted.ciphertext, omitted.tag, "", nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
end
test "aes_gcm treats empty text and empty byte list plaintext identically"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set text_empty to A.aes_gcm_educational_encrypt(key, nonce, "", nothing, A.aes_gcm_educational_acknowledgment())
    set list_empty to A.aes_gcm_educational_encrypt(key, nonce, [], nothing, A.aes_gcm_educational_acknowledgment())
    expect text_empty.ciphertext to be []
    expect list_empty.ciphertext to be []
    expect text_empty.tag to be list_empty.tag
    expect A.aes_gcm_educational_decrypt(key, nonce, text_empty, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be []
end
test "aes_gcm accepts text and byte-list inputs interchangeably"
    import crypto_aes_gcm to A
    set text_result to A.aes_gcm_educational_encrypt("0123456789abcdef", "0123456789ab", "attack at dawn", "header", A.aes_gcm_educational_acknowledgment())
    set list_key to bytes.from_text("0123456789abcdef")
    set list_nonce to bytes.from_text("0123456789ab")
    set list_plaintext to bytes.from_text("attack at dawn")
    set list_aad to bytes.from_text("header")
    set list_result to A.aes_gcm_educational_encrypt(list_key, list_nonce, list_plaintext, list_aad, A.aes_gcm_educational_acknowledgment())
    expect list_result.ciphertext to be text_result.ciphertext
    expect list_result.tag to be text_result.tag
    expect A.aes_gcm_educational_decrypt(list_key, list_nonce, list_result.ciphertext, list_result.tag, list_aad, nothing, A.aes_gcm_educational_acknowledgment()) to be list_plaintext
end
test "aes_gcm leaves inputs unchanged and is deterministic"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set plaintext to hex.decode("000102030405060708090a0b0c0d0e0f1011")
    set aad to hex.decode("a0a1a2a3a4a5")
    set key_copy to []
    set index to 0
    while index < length(key)
        set key_copy to push(key_copy, key[index])
        set index to index + 1
    end
    set plaintext_copy to []
    set index to 0
    while index < length(plaintext)
        set plaintext_copy to push(plaintext_copy, plaintext[index])
        set index to index + 1
    end
    set first to A.aes_gcm_educational_encrypt(key, nonce, plaintext, aad, A.aes_gcm_educational_acknowledgment())
    set second to A.aes_gcm_educational_encrypt(key, nonce, plaintext, aad, A.aes_gcm_educational_acknowledgment())
    expect first.ciphertext to be second.ciphertext
    expect first.tag to be second.tag
    expect key to be key_copy
    expect plaintext to be plaintext_copy
    expect A.aes_gcm_educational_decrypt(key, nonce, first.ciphertext, first.tag, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
    expect key to be key_copy
    expect plaintext to be plaintext_copy
end
test "aes_gcm stress detects tampering at every ciphertext, tag, and aad position"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set plaintext to bytes.from_text("stress-test-payload-of-32-bytes!!")
    set aad to bytes.from_text("stress-aad-0123456789")
    set result to A.aes_gcm_educational_encrypt(key, nonce, plaintext, aad, A.aes_gcm_educational_acknowledgment())
    expect A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, aad, nothing, A.aes_gcm_educational_acknowledgment()) to be plaintext
    set position to 0
    while position < length(result.ciphertext)
        set tampered to []
        set index to 0
        while index < length(result.ciphertext)
            if index is position then
                set tampered to push(tampered, (result.ciphertext[index] + 1) % 256)
            else
                set tampered to push(tampered, result.ciphertext[index])
            end
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_educational_decrypt(key, nonce, tampered, result.tag, aad, nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set position to position + 1
    end
    set position to 0
    while position < length(result.tag)
        set tampered to []
        set index to 0
        while index < length(result.tag)
            if index is position then
                set tampered to push(tampered, (result.tag[index] + 1) % 256)
            else
                set tampered to push(tampered, result.tag[index])
            end
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, tampered, aad, nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set position to position + 1
    end
    set position to 0
    while position < length(aad)
        set tampered to []
        set index to 0
        while index < length(aad)
            if index is position then
                set tampered to push(tampered, (aad[index] + 1) % 256)
            else
                set tampered to push(tampered, aad[index])
            end
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, tampered, nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set position to position + 1
    end
end
test "aes_gcm rejects every invalid key length"
    import crypto_aes_gcm to A
    set bad_lengths to [0, 1, 2, 8, 15, 17, 20, 23, 25, 28, 31, 33, 48, 64]
    set length_index to 0
    while length_index < length(bad_lengths)
        set key to []
        set index to 0
        while index < bad_lengths[length_index]
            set key to push(key, index % 256)
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_educational_encrypt(key, hex.decode("000000000000000000000000"), "data", nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set length_index to length_index + 1
    end
end
test "aes_gcm rejects empty and malformed nonces"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set bad_nonces to ["", [], [256], [1.5], [-1], 0, nothing, {value: 1}]
    set nonce_index to 0
    while nonce_index < length(bad_nonces)
        set caught to no
        try
            A.aes_gcm_educational_encrypt(key, bad_nonces[nonce_index], "data", nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set nonce_index to nonce_index + 1
    end
end
test "aes_gcm rejects over-long nonces and additional data before processing"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set long_nonce to "n"
    set doubling to 0
    while doubling < 12
        set long_nonce to long_nonce + long_nonce
        set doubling to doubling + 1
    end
    set long_nonce to long_nonce + "n"
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, long_nonce, "data", nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set long_aad to "a"
    set doubling to 0
    while doubling < 20
        set long_aad to long_aad + long_aad
        set doubling to doubling + 1
    end
    set long_aad to long_aad + "a"
    set caught to no
    try
        A.aes_gcm_educational_encrypt(key, nonce, "data", long_aad, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set result to A.aes_gcm_educational_encrypt(key, nonce, "data", nothing, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, result.tag, long_aad, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm nonce cap accepts exactly 256 bytes and rejects 257"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set max_nonce to []
    set index to 0
    while index < 256
        set max_nonce to push(max_nonce, index % 256)
        set index to index + 1
    end
    set sealed to A.aes_gcm_educational_seal(key, max_nonce, "max nonce", nothing, nothing, A.aes_gcm_educational_acknowledgment())
    expect A.aes_gcm_educational_open(key, max_nonce, sealed, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be bytes.from_text("max nonce")
    set over_nonce to push(max_nonce, 0)
    set caught to no
    try
        A.aes_gcm_educational_seal(key, over_nonce, "max nonce", nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm nonce text is capped by encoded byte length not character count"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set accepted to "é"
    set doubling to 0
    while doubling < 7
        set accepted to accepted + accepted
        set doubling to doubling + 1
    end
    expect length(accepted) to be 128
    expect length(bytes.from_text(accepted)) to be 256
    set sealed to A.aes_gcm_educational_seal(key, accepted, "encoded nonce", nothing, nothing, A.aes_gcm_educational_acknowledgment())
    expect A.aes_gcm_educational_open(key, accepted, sealed, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be bytes.from_text("encoded nonce")
    set multibyte to accepted + accepted
    expect length(multibyte) to be 256
    expect length(bytes.from_text(multibyte)) to be 512
    set caught to no
    try
        A.aes_gcm_educational_seal(key, multibyte, "encoded nonce", nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm counter blocks stay aligned across sixteen-byte boundaries"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set block16 to []
    set index to 0
    while index < 16
        set block16 to push(block16, 0)
        set index to index + 1
    end
    set block17 to push(block16, 0)
    set block32 to chain(block16, block16)
    set result16 to A.aes_gcm_educational_encrypt(key, nonce, block16, nothing, A.aes_gcm_educational_acknowledgment())
    set result17 to A.aes_gcm_educational_encrypt(key, nonce, block17, nothing, A.aes_gcm_educational_acknowledgment())
    set result32 to A.aes_gcm_educational_encrypt(key, nonce, block32, nothing, A.aes_gcm_educational_acknowledgment())
    expect result16.ciphertext to be hex.decode("0388dace60b6a392f328c2b971b2fe78")
    set prefix16 to []
    set index to 0
    while index < 16
        set prefix16 to push(prefix16, result17.ciphertext[index])
        set index to index + 1
    end
    expect prefix16 to be result16.ciphertext
    expect hex.encode(result16.ciphertext) to be "0388dace60b6a392f328c2b971b2fe78"
    expect hex.encode(result17.ciphertext) to be "0388dace60b6a392f328c2b971b2fe78f7"
    // Independent counter-block known answer: counter 2 keystream then
    // counter 3 keystream, not a copy of the implementation output.
    expect hex.encode(result32.ciphertext) to be "0388dace60b6a392f328c2b971b2fe78f795aaab494b5923f7fd89ff948bc1e0"
    set second_half to []
    set index to 16
    while index < 32
        set second_half to push(second_half, result32.ciphertext[index])
        set index to index + 1
    end
    expect second_half to be hex.decode("f795aaab494b5923f7fd89ff948bc1e0")
    expect result32.ciphertext is not result16.ciphertext to be yes
    expect A.aes_gcm_educational_decrypt(key, nonce, result32.ciphertext, result32.tag, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be block32
end
test "aes_gcm_open rejects every sealed length shorter than a tag"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set size to 0
    while size < 16
        set sealed to []
        set index to 0
        while index < size
            set sealed to push(sealed, 0)
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_educational_open(key, nonce, sealed, nothing, nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set size to size + 1
    end
end
test "aes_gcm_decrypt rejects over-long tags of seventeen to twenty bytes"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "long tag test", nothing, A.aes_gcm_educational_acknowledgment())
    set size to 17
    while size <= 20
        set long_tag to []
        set index to 0
        while index < size
            if index < length(result.tag) then
                set long_tag to push(long_tag, result.tag[index])
            else
                set long_tag to push(long_tag, 0)
            end
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_educational_decrypt(key, nonce, result.ciphertext, long_tag, nothing, nothing, A.aes_gcm_educational_acknowledgment())
        catch error of Runtime problem
            expect contains(problem.message, "crypto_aes_gcm:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set size to size + 1
    end
end
test "aes_gcm_decrypt rejects malformed ciphertext records"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set result to A.aes_gcm_educational_encrypt(key, nonce, "record shapes", nothing, A.aes_gcm_educational_acknowledgment())
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, {tag: result.tag}, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: result.ciphertext}, 42, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: nothing, tag: result.tag}, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment())
    catch error of Runtime problem
        expect contains(problem.message, "crypto_aes_gcm:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect A.aes_gcm_educational_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: result.tag, extra: yes}, nothing, nothing, nothing, A.aes_gcm_educational_acknowledgment()) to be bytes.from_text("record shapes")
end
