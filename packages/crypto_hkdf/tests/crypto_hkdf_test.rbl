test "hkdf_extract matches RFC 5869 test case 1"
    import crypto_hkdf to H
    set ikm to hex.decode("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b")
    set salt to hex.decode("000102030405060708090a0b0c")
    set prk to H.hkdf_extract(salt, ikm)
    expect hex.encode(prk) to be "077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5"
end
test "hkdf_extract treats missing and empty salts as HashLen zero bytes"
    import crypto_hkdf to H
    set ikm to hex.decode("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b")
    set expected to "19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04"
    expect hex.encode(H.hkdf_extract(nothing, ikm)) to be expected
    expect hex.encode(H.hkdf_extract([], ikm)) to be expected
    expect hex.encode(H.hkdf_extract("", ikm)) to be expected
    set zeros to []
    set index to 0
    while index < 32
        set zeros to push(zeros, 0)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_extract(zeros, ikm)) to be expected
end
test "hkdf_extract matches RFC 5869 test case 2 with long salt"
    import crypto_hkdf to H
    set ikm to hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f")
    set salt to hex.decode("606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeaf")
    expect hex.encode(H.hkdf_extract(salt, ikm)) to be "06a6b88c5853361a06104c9ceb35b45cef760014904671014a193f40c15fc244"
end
test "hkdf_expand matches RFC 5869 test case 1"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set info to hex.decode("f0f1f2f3f4f5f6f7f8f9")
    expect hex.encode(H.hkdf_expand(prk, info, 42)) to be "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"
end
test "hkdf_expand handles zero, one block, and two block outputs"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set info to hex.decode("f0f1f2f3f4f5f6f7f8f9")
    expect H.hkdf_expand(prk, info, 0) to be []
    expect hex.encode(H.hkdf_expand(prk, info, 32)) to be "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf"
    expect hex.encode(H.hkdf_expand(prk, info, 64)) to be "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865b4b0a85a993b89b9b65683d60f0106d28fff039d0b6f"
end
test "hkdf_expand matches RFC 5869 test case 2"
    import crypto_hkdf to H
    set prk to hex.decode("06a6b88c5853361a06104c9ceb35b45cef760014904671014a193f40c15fc244")
    set info to hex.decode("b0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff")
    expect hex.encode(H.hkdf_expand(prk, info, 82)) to be "b11e398dc80327a1c8e7f78c596a49344f012eda2d4efad8a050cc4c19afa97c59045a99cac7827271cb41c65e590e09da3275600c2f09b8367793a9aca3db71cc30c58179ec3e87c14c01d5c1f3434f1d87"
end
test "hkdf_expand matches RFC 5869 test case 3 with empty info"
    import crypto_hkdf to H
    set prk to hex.decode("19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04")
    set expected to "8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d9d201395faa4b61a96c8"
    expect hex.encode(H.hkdf_expand(prk, [], 42)) to be expected
    expect hex.encode(H.hkdf_expand(prk, nothing, 42)) to be expected
    expect hex.encode(H.hkdf_expand(prk, "", 42)) to be expected
end
test "hkdf_derive equals extract followed by expand"
    import crypto_hkdf to H
    set ikm to hex.decode("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b")
    set salt to hex.decode("000102030405060708090a0b0c")
    set info to hex.decode("f0f1f2f3f4f5f6f7f8f9")
    set expected to "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"
    expect hex.encode(H.hkdf_derive(ikm, salt, info, 42)) to be expected
    expect hex.encode(H.hkdf_expand(H.hkdf_extract(salt, ikm), info, 42)) to be expected
end
test "hkdf_derive accepts text and hashes its UTF-8 bytes"
    import crypto_hkdf to H
    expect hex.encode(H.hkdf_extract("salt", "password")) to be "84ec44c7d6fc41917953a1dafca3c7d7856f7a9d0328b991b76f0d36be1224b9"
    expect hex.encode(H.hkdf_derive("password", "salt", "info", 40)) to be "38cfafc6eba0b5e2ae3b8e179ec92af63213abc9729f1c26c76ac5e8fb8637586c416f57b3fe81c0"
    expect hex.encode(H.hkdf_derive(bytes.from_text("password"), bytes.from_text("salt"), bytes.from_text("info"), 40)) to be "38cfafc6eba0b5e2ae3b8e179ec92af63213abc9729f1c26c76ac5e8fb8637586c416f57b3fe81c0"
end
test "hkdf hashes non-ASCII UTF-8 text as encoded bytes"
    import crypto_hkdf to H
    set ikm to "pässwörd"
    set salt to "密钥🔑"
    set info to "контекст-π"
    set expected to "ca38e97250eb6a7b4c6e75a3f80eecab862d6f030de678ef52958566173ea1fe0cf1a3eb484fc391"
    expect hex.encode(H.hkdf_extract(salt, ikm)) to be "096ec44583cd464640f4e80daff74a01444b158a5b504a23928ffa226d42447c"
    expect hex.encode(H.hkdf_derive(ikm, salt, info, 40)) to be expected
    expect hex.encode(H.hkdf_derive(bytes.from_text(ikm), bytes.from_text(salt), bytes.from_text(info), 40)) to be expected
end
test "hkdf_expand handles output lengths around block boundaries"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set info to hex.decode("f0f1f2f3f4f5f6f7f8f9")
    expect hex.encode(H.hkdf_expand(prk, info, 1)) to be "3c"
    expect hex.encode(H.hkdf_expand(prk, info, 31)) to be "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5"
    expect hex.encode(H.hkdf_expand(prk, info, 33)) to be "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34"
end
test "hkdf handles empty ikm and prks longer than the HMAC block size"
    import crypto_hkdf to H
    expect hex.encode(H.hkdf_extract("salt", "")) to be "379d7f7966f400cb6e3c0b2cca4bf8a2db03b8c81fef8020015b5a3103c30460"
    expect hex.encode(H.hkdf_derive([], nothing, nothing, 32)) to be "eb70f01dede9afafa449eee1b1286504e1f62388b3f7dd4f956697b0e828fe18"
    set long_prk to hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f60616263")
    expect hex.encode(H.hkdf_expand(long_prk, "long-prk", 48)) to be "cfa2f1c43309873564d5de0de7cccd443236d5b11f793898dcf7e7af764c6b3d97116865721f8986cf2cdc89808d93d2"
end
test "hkdf_expand supports the maximum 8160-byte output"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set okm to H.hkdf_expand(prk, [], 8160)
    expect length(okm) to be 8160
    // Independent Python hashlib reference digest; cross-checked against the
    // package digest rather than using the host primitive as its own oracle.
    expect hex.encode(H.sha256_digest(okm)) to be "23add0c364ae395dc1fe8261a36329d5d6d84dc457b8cf60e9536ea46feacf57"
    expect H.sha256_hex(okm) to be "23add0c364ae395dc1fe8261a36329d5d6d84dc457b8cf60e9536ea46feacf57"
end
test "hkdf_derive supports a salt longer than the HMAC block size"
    import crypto_hkdf to H
    set ikm to hex.decode("101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f")
    set salt to hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f60616263")
    expect hex.encode(H.hkdf_extract(salt, ikm)) to be "dc32dc66ed69cb9927c9d432bf217ef9c4b836bfaf036850363669d76f7e825b"
    expect hex.encode(H.hkdf_derive(ikm, salt, "context-v1", 48)) to be "99c50e253926eec316e127bf879f3d4b13e86c2cee1cf9dea5b71a1f341338db0f7cadfcb7c29d6a69708c0a66dbcf6f"
end
test "hkdf_sha256 returns the same bytes as hkdf_derive"
    import crypto_hkdf to H
    set ikm to hex.decode("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b")
    set salt to hex.decode("000102030405060708090a0b0c")
    set info to hex.decode("f0f1f2f3f4f5f6f7f8f9")
    set expected to "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"
    expect hex.encode(H.hkdf_sha256(ikm, salt, info, 42)) to be expected
    expect H.hkdf_sha256(ikm, salt, info, 42) to be H.hkdf_expand(H.hkdf_extract(salt, ikm), info, 42)
end
test "hkdf output is always a byte list of the requested length"
    import crypto_hkdf to H
    set ikm to "secret key material"
    set okm to H.hkdf_derive(ikm, nothing, nothing, 77)
    expect length(okm) to be 77
    set index to 0
    while index < length(okm)
        expect okm[index] >= 0 to be yes
        expect okm[index] <= 255 to be yes
        expect okm[index] is math.floor(okm[index]) to be yes
        set index to index + 1
    end
end
test "hkdf_expand rejects impossible output lengths"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [], -1)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "output length must not be negative") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [], 1.5)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "output length must be a whole number") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [], "32")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "output length must be a number") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [], nothing)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "output length must be a number") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [], 8161)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "output length must not exceed 8160 bytes (255 * HashLen)") to be yes
end
test "hkdf rejects invalid byte inputs and an empty prk"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set caught to no
    set message to ""
    try
        H.hkdf_extract(42, "ikm")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "salt must be text or a list of byte values") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract("salt", 42)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "ikm must be text or a list of byte values") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract([256], "ikm")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract("salt", [1.5])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand([], [], 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "prk must not be empty") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [256], 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, 42, 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "info must be text or a list of byte values") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(42, [], 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "prk must be text or a list of byte values") to be yes
end
test "hkdf_derive with salt nothing matches RFC 5869 test case 3"
    import crypto_hkdf to H
    set ikm to hex.decode("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b")
    expect hex.encode(H.hkdf_derive(ikm, nothing, nothing, 42)) to be "8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d9d201395faa4b61a96c8"
end
test "hkdf_derive matches RFC 5869 test case 2 end to end"
    import crypto_hkdf to H
    set ikm to hex.decode("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f")
    set salt to hex.decode("606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeaf")
    set info to hex.decode("b0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff")
    expect hex.encode(H.hkdf_derive(ikm, salt, info, 82)) to be "b11e398dc80327a1c8e7f78c596a49344f012eda2d4efad8a050cc4c19afa97c59045a99cac7827271cb41c65e590e09da3275600c2f09b8367793a9aca3db71cc30c58179ec3e87c14c01d5c1f3434f1d87"
end
test "hkdf_expand handles info lengths across SHA-256 block boundaries"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set info63 to []
    set index to 0
    while index < 63
        set info63 to push(info63, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_expand(prk, info63, 100)) to be "6aae724aeb66729aea8a972d59ab6ef9d0017ca4461e626afab55095da58e3d6e0f3adfef1c7e3ef15ae2987543edacf52ae4342779415f6b48f6fe9145e1fad9e1e64bb22d8932565f8830735ac62a44aff1c1d0e0bb0941047e5c475ecb6a898600643"
    set info64 to chain(info63, [63])
    expect hex.encode(H.hkdf_expand(prk, info64, 100)) to be "a6aa96b9416977c7ee55dfcdafcdd00c20ffe5dcb9a04569358003cdd308aacf752449d2f27d022f39ceb4e90bedbfc8719d000d3d33ffa88492ff981a4fa2223dcad542bafeb091925ec3d27320b58fd65035cf7d884da1ca2a9e743049f31f00ab40a8"
    set info65 to chain(info64, [64])
    expect hex.encode(H.hkdf_expand(prk, info65, 100)) to be "c4340e9fb32968c202ea4f9fe6ddd958df478fac1a57ac8912bc8137bedf53aa1f54f6e33de3e61ea511f1bf44b3194b7356c7dfe8b60143b947ca9c45cd0de05b7c15c011514519ef9e3fa691b096d3c74e42552b808210683b012323b1530d34ac2c64"
    set info127 to []
    set index to 0
    while index < 127
        set info127 to push(info127, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_expand(prk, info127, 100)) to be "81656aa956dee46f7d55b2510700d8cf201361485227ff84093e3bef61cbbe1225a9ab9e128c07e5ae20ef4a0d12d07799dff7d2d59befee1785dde7a9b27e239bf4a983b9a2936de4537a6d52fb583567fba78a6fc2dbbf237e91dd453263b97aaa666d"
    set info128 to chain(info127, [127])
    expect hex.encode(H.hkdf_expand(prk, info128, 100)) to be "dd9434ce947c3069225b19ae822c0d364221aaa5d6caee8bcb15047d0516c1bdbad755bcd8afe703a15d675d1c9fd249736db6fe6a64c55b72ed797c956f88667919d34e86fbf1e95c0e424eb796af011aecb80e8038f5b9872d3eb35f309792b6e5a161"
    set info129 to chain(info128, [128])
    expect hex.encode(H.hkdf_expand(prk, info129, 100)) to be "33c0a960f215a6a1a0ac9835ed61abefffcbd0ee572730d6a2b6aa821159b5ff25c0413ea7c4068e9455315111b7f88190dee92a6580b0e0f81533be2896a505c277fca95b3cd3c9e57897b59042b182072b5384992b27c24b0c734e899551d86f688d13"
end
test "hkdf_expand treats 64-byte prks without hashing and longer prks with hashing"
    import crypto_hkdf to H
    set prk63 to []
    set index to 0
    while index < 63
        set prk63 to push(prk63, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_expand(prk63, "ctx", 48)) to be "85c135ced20d04762c605449f04f4e57d20be8fae908ff8fd6ab5ffb94716f09ddc067fa5f807f439d2ff91d60eb6140"
    set prk64 to chain(prk63, [63])
    expect hex.encode(H.hkdf_expand(prk64, "ctx", 48)) to be "40a60bfd23f8ead7cf34ffa7fb0cec1b12eaa206bfd29ea9fc1269e54c7dd7670317693be8bc54d0b5ca7d12be2533bb"
    set prk65 to chain(prk64, [64])
    expect hex.encode(H.hkdf_expand(prk65, "ctx", 48)) to be "ab7ee7efb0786e9d5f7e4972d1f585096721ecbb55db1f3d5a474feb006fcdefbc0864c6986850ceec0d562da6bb76e3"
    set prk128 to []
    set index to 0
    while index < 128
        set prk128 to push(prk128, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_expand(prk128, "ctx", 48)) to be "97ee6c8011392e3a0c85e01e3eb0fb6bc1a9fa2820717fa25d3e98958ffe9dc06e875a6f0e4c35bf13e59db1e5dc968e"
end
test "hkdf_extract handles salts around the HMAC block boundary"
    import crypto_hkdf to H
    set ikm to hex.decode("101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f")
    set salt63 to []
    set index to 0
    while index < 63
        set salt63 to push(salt63, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_extract(salt63, ikm)) to be "807a2670a6732f37e72f904b24ee64863adf89c97512fc2fcdb4080c65189a58"
    expect hex.encode(H.hkdf_derive(ikm, salt63, "context-v1", 48)) to be "02acc4baf6e15753935565436446f633b0944ae35d0503b933e17fa4ce3dccfdccbe698497f0b05ea17e4ac097f5526c"
    set salt64 to chain(salt63, [63])
    expect hex.encode(H.hkdf_extract(salt64, ikm)) to be "b1ad3cac9a5e296c833ca808b9c64f9d175663ba714a168efc7824fbfa33697f"
    expect hex.encode(H.hkdf_derive(ikm, salt64, "context-v1", 48)) to be "7b03a9eb82e03e6bde5a03e1661b5b723d314c02e137e527e5687bd944a46370702f24a552d231a529978f446a587862"
    set salt65 to chain(salt64, [64])
    expect hex.encode(H.hkdf_extract(salt65, ikm)) to be "3a8d9a026bb608a549d941cb9880ab801dd257f5b146c606924ff8649c551ab5"
    expect hex.encode(H.hkdf_derive(ikm, salt65, "context-v1", 48)) to be "b51e212aff4c7a83ff71751b9b3bc358bdd1463a28a3e64f88897017c486cc34f698c8b9ed2fac15747123074e7742d3"
end
test "hkdf_extract handles ikm lengths around SHA-256 block boundaries"
    import crypto_hkdf to H
    set empty to []
    expect hex.encode(H.hkdf_extract("salt", empty)) to be "379d7f7966f400cb6e3c0b2cca4bf8a2db03b8c81fef8020015b5a3103c30460"
    set ikm1 to [0]
    expect hex.encode(H.hkdf_extract("salt", ikm1)) to be "bd9966b49f50456bd6e59f091e1d92e5c0d0a46dd929ae58288b929e89a07b75"
    set ikm55 to []
    set index to 0
    while index < 55
        set ikm55 to push(ikm55, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_extract("salt", ikm55)) to be "22803bd8628bf8fff9ac5ad0189c17cf8dfcf9f00cb8f7a5864919452678dcdd"
    set ikm56 to chain(ikm55, [55])
    expect hex.encode(H.hkdf_extract("salt", ikm56)) to be "906f6996455b4a6e8c50eb2c41912caeabaaab1d0f4c43a13fa47f04c7373733"
    set ikm63 to []
    set index to 0
    while index < 63
        set ikm63 to push(ikm63, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_extract("salt", ikm63)) to be "7f9618250c0cdc9a1369ecb0fac4dbb75bfc99cb062f0798ef7d390ed8c6dccf"
    set ikm64 to chain(ikm63, [63])
    expect hex.encode(H.hkdf_extract("salt", ikm64)) to be "ad6c80b4eb04ce4c0655184e3fd981a974871bc3765deda556454e39695ab7f3"
    set ikm65 to chain(ikm64, [64])
    expect hex.encode(H.hkdf_extract("salt", ikm65)) to be "a2fb7a17162a5e5d422bcd7068b7916ddb743972f63d7d8a9ba70cb97c59d327"
    set ikm128 to []
    set index to 0
    while index < 128
        set ikm128 to push(ikm128, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_extract("salt", ikm128)) to be "5e9a05125b48ecbc2c60dd77bcd7dccc21a059e130e97a850ac92ef4eb084c20"
    set ikm1000 to []
    set index to 0
    while index < 1000
        set ikm1000 to push(ikm1000, index % 256)
        set index to index + 1
    end
    expect hex.encode(H.hkdf_extract("salt", ikm1000)) to be "b455a05dab721d05ccb9c9095c66bc591394347f88134006dff3474783d19fbf"
end
test "hkdf_expand is deterministic and prefix-stable across output lengths"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set info to "context"
    set short to H.hkdf_expand(prk, info, 32)
    set mid to H.hkdf_expand(prk, info, 100)
    set long to H.hkdf_expand(prk, info, 257)
    expect short to be H.hkdf_expand(prk, info, 32)
    expect long to be H.hkdf_expand(prk, info, 257)
    set index to 0
    while index < length(short)
        expect short[index] to be long[index]
        set index to index + 1
    end
    set index to 0
    while index < length(mid)
        expect mid[index] to be long[index]
        set index to index + 1
    end
end
test "hkdf_expand accepts text info equivalently to its UTF-8 bytes"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    expect H.hkdf_expand(prk, "контекст-π", 64) to be H.hkdf_expand(prk, bytes.from_text("контекст-π"), 64)
    expect H.hkdf_expand(prk, [0, 255], 40) to be hex.decode("d5b24dae0ea29ea64b7b78b055ee43c371d3b02dd64bbd22d28f39331a66982dbf2761150a549d0d")
end
test "hkdf stress handles large ikm, salt, info, and output"
    import crypto_hkdf to H
    set ikm to []
    set index to 0
    while index < 1024
        set ikm to push(ikm, index * 7 % 256)
        set index to index + 1
    end
    set salt to []
    set index to 0
    while index < 128
        set salt to push(salt, index * 13 % 256)
        set index to index + 1
    end
    set info to []
    set index to 0
    while index < 64
        set info to push(info, index * 3 % 256)
        set index to index + 1
    end
    set prk to H.hkdf_extract(salt, ikm)
    expect hex.encode(prk) to be "387003afd760ee635db58244d2d3d1f0855a643c4bf6b9e791f6c51bfd42be16"
    set okm to H.hkdf_expand(prk, info, 512)
    expect length(okm) to be 512
    // Independent Python hashlib reference digest for the 512-byte stress OKM.
    expect hex.encode(H.sha256_digest(okm)) to be "71890faf94bad68ea0fe923b30de567d12599f5acb7af3c653e3120661922293"
    expect H.sha256_hex(okm) to be "71890faf94bad68ea0fe923b30de567d12599f5acb7af3c653e3120661922293"
    expect hex.encode(H.hkdf_expand(prk, info, 16)) to be "4c29321e92cc30bfcfb36b0e2ba1e510"
end
test "hkdf_expand rejects empty prks and malformed info even for zero length"
    import crypto_hkdf to H
    set prk to hex.decode("077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5")
    set caught to no
    set message to ""
    try
        H.hkdf_expand("", "info", 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "prk must not be empty") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(nothing, [], 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "prk must be text or a list of byte values") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [256], 0)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [-1], 0)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_expand(prk, [1.5], 0)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
end
test "hkdf_extract rejects malformed salt and ikm values"
    import crypto_hkdf to H
    set caught to no
    set message to ""
    try
        H.hkdf_extract([-1], "ikm")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract([1.5], "ikm")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract(["a"], "ikm")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract("salt", [-1])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract("salt", [256])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract("salt", [[1]])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "byte at index 0 must be a whole number between 0 and 255") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_extract("salt", nothing)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "ikm must be text or a list of byte values") to be yes
end
test "hkdf_derive rejects malformed arguments and impossible lengths"
    import crypto_hkdf to H
    set caught to no
    set message to ""
    try
        H.hkdf_derive(42, "salt", "info", 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "ikm must be text or a list of byte values") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_derive("ikm", 42, "info", 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "salt must be text or a list of byte values") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_derive("ikm", "salt", 42, 32)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "info must be text or a list of byte values") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_derive("ikm", "salt", "info", -1)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "output length must not be negative") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_derive("ikm", "salt", "info", 8161)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "output length must not exceed 8160 bytes (255 * HashLen)") to be yes
    set caught to no
    set message to ""
    try
        H.hkdf_derive("ikm", "salt", "info", "32")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "crypto_hkdf:") to be yes
    expect contains(message, "output length must be a number") to be yes
end
