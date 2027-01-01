module zz
    to f()
        try
            set x to to_number("abc")
        catch problem
            give back failure.message
        end
        give back "no"
    end
    export f
end
