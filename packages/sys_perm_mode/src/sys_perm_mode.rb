module sys_perm_mode
    to require_whole_number(value, label)
        if type_of(value) is not "number" then
            assert(no, label + " must be a number")
        end
        if value is not math.floor(value) then
            assert(no, label + " must be a whole number")
        end
        if value < 0 or value > 4095 then
            assert(no, label + " must be between 0 and 4095")
        end
        give back value
    end
    to from_octal(source)
        if type_of(source) is not "text" then
            assert(no, "octal mode must be text")
        end
        set digits to text.trim(source)
        if text.starts_with(text.lowercase(digits), "0o") then
            set digits to text.slice(digits, 2, length(digits) - 2)
        end
        if length(digits) is 0 then
            assert(no, "octal mode must not be empty")
        end
        if length(digits) > 4 then
            assert(no, "octal mode must have at most four digits")
        end
        set value to 0
        for each i from 0 to length(digits) - 1
            set ch to text.slice(digits, i, 1)
            set digit to text.index_of("01234567", ch)
            if digit is nothing then
                assert(no, "octal mode may only contain digits 0 to 7")
            else
                set value to value * 8 + digit
            end
        end
        if value > 4095 then
            assert(no, "octal mode must be at most 7777")
        end
        give back value
    end
    to as_mode(value)
        if type_of(value) is "text" then
            give back from_octal(value)
        end
        give back require_whole_number(value, "mode")
    end
    to to_octal(mode)
        set value to as_mode(mode)
        set thousands to math.floor(value / 512) % 8
        set hundreds to math.floor(value / 64) % 8
        set tens to math.floor(value / 8) % 8
        set ones to value % 8
        give back to_text(thousands) + to_text(hundreds) + to_text(tens) + to_text(ones)
    end
    to bit_set(value, bit)
        give back math.floor(value / bit) % 2 is 1
    end
    to execute_symbol(special, execute, lower, upper)
        if special then
            if execute then
                give back lower
            else
                give back upper
            end
        end
        if execute then
            give back "x"
        end
        give back "-"
    end
    to to_symbolic(mode)
        set value to as_mode(mode)
        set user_read to bit_set(value, 256)
        set user_write to bit_set(value, 128)
        set user_execute to bit_set(value, 64)
        set group_read to bit_set(value, 32)
        set group_write to bit_set(value, 16)
        set group_execute to bit_set(value, 8)
        set other_read to bit_set(value, 4)
        set other_write to bit_set(value, 2)
        set other_execute to bit_set(value, 1)
        set setuid to bit_set(value, 2048)
        set setgid to bit_set(value, 1024)
        set sticky to bit_set(value, 512)
        set result to ""
        if user_read then
            set result to result + "r"
        else
            set result to result + "-"
        end
        if user_write then
            set result to result + "w"
        else
            set result to result + "-"
        end
        set result to result + execute_symbol(setuid, user_execute, "s", "S")
        if group_read then
            set result to result + "r"
        else
            set result to result + "-"
        end
        if group_write then
            set result to result + "w"
        else
            set result to result + "-"
        end
        set result to result + execute_symbol(setgid, group_execute, "s", "S")
        if other_read then
            set result to result + "r"
        else
            set result to result + "-"
        end
        if other_write then
            set result to result + "w"
        else
            set result to result + "-"
        end
        set result to result + execute_symbol(sticky, other_execute, "t", "T")
        give back result
    end
    to require_single_bit(bit)
        if type_of(bit) is not "number" then
            assert(no, "permission bit must be a number")
        end
        if bit is not math.floor(bit) then
            assert(no, "permission bit must be a whole number")
        end
        if bit < 1 or bit > 2048 then
            assert(no, "permission bit must be between 1 and 2048")
        end
        set allowed to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048]
        if text.contains(allowed, bit) then
            give back bit
        end
        assert(no, "permission bit must be a single power of two")
        give back 1
    end
    to named_bit(name)
        if text.contains(["u+r", "ur", "u_read", "user_read", "owner_read"], name) then
            give back 256
        end
        if text.contains(["u+w", "uw", "u_write", "user_write", "owner_write"], name) then
            give back 128
        end
        if text.contains(["u+x", "ux", "u_execute", "user_execute", "owner_execute"], name) then
            give back 64
        end
        if text.contains(["g+r", "gr", "g_read", "group_read"], name) then
            give back 32
        end
        if text.contains(["g+w", "gw", "g_write", "group_write"], name) then
            give back 16
        end
        if text.contains(["g+x", "gx", "g_execute", "group_execute"], name) then
            give back 8
        end
        if text.contains(["o+r", "or", "o_read", "other_read"], name) then
            give back 4
        end
        if text.contains(["o+w", "ow", "o_write", "other_write"], name) then
            give back 2
        end
        if text.contains(["o+x", "ox", "o_execute", "other_execute"], name) then
            give back 1
        end
        if text.contains(["setuid", "suid", "u+s", "set_user_id"], name) then
            give back 2048
        end
        if text.contains(["setgid", "sgid", "g+s", "set_group_id"], name) then
            give back 1024
        end
        if text.contains(["sticky", "sticky_bit", "o+t", "t"], name) then
            give back 512
        end
        assert(no, "unknown permission bit name")
        give back 0
    end
    to has_bit(mode, bit)
        set value to as_mode(mode)
        set mask to 0
        if type_of(bit) is "text" then
            set mask to named_bit(text.lowercase(text.trim(bit)))
        else
            set mask to require_single_bit(bit)
        end
        if bit_set(value, mask) then
            give back yes
        else
            give back no
        end
    end
    to apply_umask(mode, umask)
        set value to as_mode(mode)
        set mask to as_mode(umask)
        set result to value
        set bits to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048]
        for each bit in bits
            if bit_set(mask, bit) then
                if bit_set(result, bit) then
                    set result to result - bit
                end
            end
        end
        give back result
    end
    export from_octal, to_octal, to_symbolic, has_bit, apply_umask
end
