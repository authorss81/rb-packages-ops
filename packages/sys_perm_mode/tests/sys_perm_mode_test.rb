test "from_octal accepts common octal forms"
    import sys_perm_mode
    expect sys_perm_mode.from_octal("0") to be 0
    expect sys_perm_mode.from_octal("755") to be 493
    expect sys_perm_mode.from_octal("0755") to be 493
    expect sys_perm_mode.from_octal("0o755") to be 493
    expect sys_perm_mode.from_octal("0O755") to be 493
    expect sys_perm_mode.from_octal(" 755 ") to be 493
end
test "from_octal accepts special bits and maximum mask"
    import sys_perm_mode
    expect sys_perm_mode.from_octal("4755") to be 2541
    expect sys_perm_mode.from_octal("2755") to be 1517
    expect sys_perm_mode.from_octal("1777") to be 1023
    expect sys_perm_mode.from_octal("7777") to be 4095
end
test "from_octal rejects invalid input"
    import sys_perm_mode
    set rejected to no
    try
        sys_perm_mode.from_octal("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.from_octal("8")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.from_octal("0o")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.from_octal("12a")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.from_octal("10000")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.from_octal(755)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "to_octal formats masks as four digits"
    import sys_perm_mode
    expect sys_perm_mode.to_octal(0) to be "0000"
    expect sys_perm_mode.to_octal(493) to be "0755"
    expect sys_perm_mode.to_octal(2541) to be "4755"
    expect sys_perm_mode.to_octal(1023) to be "1777"
    expect sys_perm_mode.to_octal(4095) to be "7777"
    expect sys_perm_mode.to_octal("755") to be "0755"
end
test "to_octal rejects invalid masks"
    import sys_perm_mode
    set rejected to no
    try
        sys_perm_mode.to_octal(-1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.to_octal(4096)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.to_octal(1.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.to_octal("bad")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "to_symbolic renders ordinary permissions"
    import sys_perm_mode
    expect sys_perm_mode.to_symbolic(0) to be "---------"
    expect sys_perm_mode.to_symbolic(493) to be "rwxr-xr-x"
    expect sys_perm_mode.to_symbolic(420) to be "rw-r--r--"
    expect sys_perm_mode.to_symbolic(511) to be "rwxrwxrwx"
end
test "to_symbolic renders setuid setgid and sticky bits"
    import sys_perm_mode
    expect sys_perm_mode.to_symbolic(2541) to be "rwsr-xr-x"
    expect sys_perm_mode.to_symbolic(2468) to be "rwSr--r--"
    expect sys_perm_mode.to_symbolic(1517) to be "rwxr-sr-x"
    expect sys_perm_mode.to_symbolic(1444) to be "rw-r-Sr--"
    expect sys_perm_mode.to_symbolic(1023) to be "rwxrwxrwt"
    expect sys_perm_mode.to_symbolic(950) to be "rw-rw-rwT"
end
test "to_symbolic rejects invalid masks"
    import sys_perm_mode
    set rejected to no
    try
        sys_perm_mode.to_symbolic(-1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.to_symbolic(4096)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.to_symbolic(1.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "has_bit reads named permissions"
    import sys_perm_mode
    expect sys_perm_mode.has_bit(493, "u+r") to be yes
    expect sys_perm_mode.has_bit(493, "u+w") to be yes
    expect sys_perm_mode.has_bit(493, "u+x") to be yes
    expect sys_perm_mode.has_bit(493, "g+r") to be yes
    expect sys_perm_mode.has_bit(493, "g+w") to be no
    expect sys_perm_mode.has_bit(493, "g+x") to be yes
    expect sys_perm_mode.has_bit(493, "o+r") to be yes
    expect sys_perm_mode.has_bit(493, "o+w") to be no
    expect sys_perm_mode.has_bit(493, "o+x") to be yes
    expect sys_perm_mode.has_bit(493, "user_read") to be yes
    expect sys_perm_mode.has_bit(493, "owner_write") to be yes
    expect sys_perm_mode.has_bit(493, "group_execute") to be yes
    expect sys_perm_mode.has_bit(493, "other_read") to be yes
end
test "has_bit reads numeric and special bits"
    import sys_perm_mode
    expect sys_perm_mode.has_bit(493, 256) to be yes
    expect sys_perm_mode.has_bit(493, 128) to be yes
    expect sys_perm_mode.has_bit(493, 64) to be yes
    expect sys_perm_mode.has_bit(493, 32) to be yes
    expect sys_perm_mode.has_bit(493, 16) to be no
    expect sys_perm_mode.has_bit(493, 8) to be yes
    expect sys_perm_mode.has_bit(493, 4) to be yes
    expect sys_perm_mode.has_bit(493, 2) to be no
    expect sys_perm_mode.has_bit(493, 1) to be yes
    expect sys_perm_mode.has_bit(2541, "setuid") to be yes
    expect sys_perm_mode.has_bit(2541, "u+s") to be yes
    expect sys_perm_mode.has_bit(2541, "setgid") to be no
    expect sys_perm_mode.has_bit(1517, "setgid") to be yes
    expect sys_perm_mode.has_bit(1517, "g+s") to be yes
    expect sys_perm_mode.has_bit(1023, "sticky") to be yes
    expect sys_perm_mode.has_bit(1023, "o+t") to be yes
    expect sys_perm_mode.has_bit(0, 1) to be no
end
test "has_bit rejects invalid bits and masks"
    import sys_perm_mode
    set rejected to no
    try
        sys_perm_mode.has_bit(493, "bogus")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.has_bit(493, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.has_bit(493, 3)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.has_bit(493, 1.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.has_bit(-1, "u+r")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.has_bit(4096, "u+r")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "apply_umask clears masked permission bits"
    import sys_perm_mode
    expect sys_perm_mode.apply_umask(511, 18) to be 493
    expect sys_perm_mode.apply_umask(511, 63) to be 448
    expect sys_perm_mode.apply_umask(438, 18) to be 420
    expect sys_perm_mode.apply_umask(493, 18) to be 493
    expect sys_perm_mode.apply_umask(4095, 18) to be 4077
    expect sys_perm_mode.apply_umask(511, 0) to be 511
    expect sys_perm_mode.apply_umask(0, 511) to be 0
end
test "apply_umask accepts octal text and rejects invalid input"
    import sys_perm_mode
    expect sys_perm_mode.apply_umask("755", "022") to be 493
    expect sys_perm_mode.apply_umask("0o777", "0o022") to be 493
    set rejected to no
    try
        sys_perm_mode.apply_umask(-1, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.apply_umask(0, 4096)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.apply_umask(0, 1.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_perm_mode.apply_umask("bad", 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
