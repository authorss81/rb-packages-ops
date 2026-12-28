test "simple"
    import media_qr_encode to Q
    expect Q.qr_version("x", "M") to be 1
end
