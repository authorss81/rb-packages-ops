test "fft of a unit impulse is a flat spectrum"
    import math_fft to F
    set result to F.fft([1, 0, 0, 0])
    expect length(result) to be 4
    expect math.abs(result[0].real - 1) < 0.000000001 to be yes
    expect math.abs(result[0].imag) < 0.000000001 to be yes
    expect math.abs(result[1].real - 1) < 0.000000001 to be yes
    expect math.abs(result[2].real - 1) < 0.000000001 to be yes
    expect math.abs(result[3].real - 1) < 0.000000001 to be yes
end
test "fft of a constant signal concentrates energy at zero frequency"
    import math_fft to F
    set result to F.fft([1, 1, 1, 1])
    expect math.abs(result[0].real - 4) < 0.000000001 to be yes
    expect math.abs(result[0].imag) < 0.000000001 to be yes
    expect math.abs(result[1].real) < 0.000000001 to be yes
    expect math.abs(result[2].real) < 0.000000001 to be yes
    expect math.abs(result[3].real) < 0.000000001 to be yes
end
test "fft matches a hand computed four point transform"
    import math_fft to F
    set result to F.fft([1, 2, 3, 4])
    expect math.abs(result[0].real - 10) < 0.000000001 to be yes
    expect math.abs(result[1].real + 2) < 0.000000001 to be yes
    expect math.abs(result[1].imag - 2) < 0.000000001 to be yes
    expect math.abs(result[2].real + 2) < 0.000000001 to be yes
    expect math.abs(result[2].imag) < 0.000000001 to be yes
    expect math.abs(result[3].real + 2) < 0.000000001 to be yes
    expect math.abs(result[3].imag + 2) < 0.000000001 to be yes
end
test "fft of a pure imaginary rotation produces signed imaginary bins"
    import math_fft to F
    set result to F.fft([0, 1, 0, -1])
    expect math.abs(result[0].real) < 0.000000001 to be yes
    expect math.abs(result[0].imag) < 0.000000001 to be yes
    expect math.abs(result[1].real) < 0.000000001 to be yes
    expect math.abs(result[1].imag + 2) < 0.000000001 to be yes
    expect math.abs(result[2].real) < 0.000000001 to be yes
    expect math.abs(result[2].imag) < 0.000000001 to be yes
    expect math.abs(result[3].real) < 0.000000001 to be yes
    expect math.abs(result[3].imag - 2) < 0.000000001 to be yes
end
test "fft handles a single sample"
    import math_fft to F
    set result to F.fft([5])
    expect length(result) to be 1
    expect result[0].real to be 5
    expect result[0].imag to be 0
end
test "fft of an empty signal is empty"
    import math_fft to F
    expect F.fft([]) to be []
end
test "fft accepts complex records"
    import math_fft to F
    set result to F.fft([{real: 1, imag: 2}, {real: 3, imag: 4}])
    expect length(result) to be 2
    expect math.abs(result[0].real - 4) < 0.000000001 to be yes
    expect math.abs(result[0].imag - 6) < 0.000000001 to be yes
    expect math.abs(result[1].real + 2) < 0.000000001 to be yes
    expect math.abs(result[1].imag + 2) < 0.000000001 to be yes
end
test "fft accepts two element complex lists"
    import math_fft to F
    set result to F.fft([[1, 2], [3, 4]])
    expect math.abs(result[0].real - 4) < 0.000000001 to be yes
    expect math.abs(result[0].imag - 6) < 0.000000001 to be yes
    expect math.abs(result[1].real + 2) < 0.000000001 to be yes
    expect math.abs(result[1].imag + 2) < 0.000000001 to be yes
end
test "fft supports non power of two lengths via direct transform"
    import math_fft to F
    set result to F.fft([1, 0, 0])
    expect length(result) to be 3
    expect math.abs(result[0].real - 1) < 0.000000001 to be yes
    expect math.abs(result[1].real - 1) < 0.000000001 to be yes
    expect math.abs(result[2].real - 1) < 0.000000001 to be yes
    expect math.abs(result[0].imag) < 0.000000001 to be yes
    expect math.abs(result[1].imag) < 0.000000001 to be yes
    expect math.abs(result[2].imag) < 0.000000001 to be yes
end
test "fft of five samples keeps five bins"
    import math_fft to F
    set result to F.fft([1, 2, 3, 4, 5])
    expect length(result) to be 5
    expect math.abs(result[0].real - 15) < 0.000000001 to be yes
    expect math.abs(result[0].imag) < 0.000000001 to be yes
end
test "fft is linear"
    import math_fft to F
    set a to F.fft([1, 2, 3, 4])
    set b to F.fft([4, 3, 2, 1])
    set combined to F.fft([5, 5, 5, 5])
    expect math.abs(a[1].real + b[1].real - combined[1].real) < 0.000000001 to be yes
    expect math.abs(a[1].imag + b[1].imag - combined[1].imag) < 0.000000001 to be yes
    expect math.abs(a[2].real + b[2].real - combined[2].real) < 0.000000001 to be yes
end
test "ifft inverts fft for a power of two signal"
    import math_fft to F
    set original to [3, -1, 4, 1, 5, 9, 2, 6]
    set restored to F.ifft(F.fft(original))
    expect length(restored) to be 8
    set index to 0
    while index < 8
        expect math.abs(restored[index].real - original[index]) < 0.000000001 to be yes
        expect math.abs(restored[index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "ifft inverts fft for a non power of two signal"
    import math_fft to F
    set original to [1, 2, 3, 4, 5, 6]
    set restored to F.ifft(F.fft(original))
    expect length(restored) to be 6
    set index to 0
    while index < 6
        expect math.abs(restored[index].real - original[index]) < 0.000000001 to be yes
        expect math.abs(restored[index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "ifft inverts fft for an odd length signal"
    import math_fft to F
    set original to [2, 4, 8, 16, 32]
    set restored to F.ifft(F.fft(original))
    expect length(restored) to be 5
    set index to 0
    while index < 5
        expect math.abs(restored[index].real - original[index]) < 0.000000001 to be yes
        expect math.abs(restored[index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "ifft of a single sample is itself"
    import math_fft to F
    set result to F.ifft([7])
    expect length(result) to be 1
    expect result[0].real to be 7
    expect result[0].imag to be 0
end
test "ifft of an empty spectrum is empty"
    import math_fft to F
    expect F.ifft([]) to be []
end
test "ifft of an impulse spectrum is constant"
    import math_fft to F
    set result to F.ifft([1, 0, 0, 0])
    expect length(result) to be 4
    set index to 0
    while index < 4
        expect math.abs(result[index].real - 0.25) < 0.000000001 to be yes
        expect math.abs(result[index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "fft_shift moves zero frequency to the center for even length"
    import math_fft to F
    set shifted to F.fft_shift([0, 1, 2, 3])
    expect shifted[0] to be 2
    expect shifted[1] to be 3
    expect shifted[2] to be 0
    expect shifted[3] to be 1
end
test "fft_shift matches the standard odd length roll"
    import math_fft to F
    set shifted to F.fft_shift([0, 1, 2, 3, 4])
    expect shifted[0] to be 3
    expect shifted[1] to be 4
    expect shifted[2] to be 0
    expect shifted[3] to be 1
    expect shifted[4] to be 2
end
test "fft_shift of an empty list is empty"
    import math_fft to F
    expect F.fft_shift([]) to be []
end
test "fft_shift twice restores an even length spectrum"
    import math_fft to F
    set original to [0, 1, 2, 3]
    set restored to F.fft_shift(F.fft_shift(original))
    expect restored to be original
end
test "fft_shift keeps complex records intact"
    import math_fft to F
    set shifted to F.fft_shift([{real: 1, imag: 0}, {real: 2, imag: 0}, {real: 3, imag: 0}, {real: 4, imag: 0}])
    expect shifted[0].real to be 3
    expect shifted[1].real to be 4
    expect shifted[2].real to be 1
    expect shifted[3].real to be 2
end
test "magnitude_spectrum of an impulse is flat"
    import math_fft to F
    set result to F.magnitude_spectrum([1, 0, 0, 0])
    expect length(result) to be 4
    expect math.abs(result[0] - 1) < 0.000000001 to be yes
    expect math.abs(result[1] - 1) < 0.000000001 to be yes
    expect math.abs(result[2] - 1) < 0.000000001 to be yes
    expect math.abs(result[3] - 1) < 0.000000001 to be yes
end
test "magnitude_spectrum of a constant signal is zero except at DC"
    import math_fft to F
    set result to F.magnitude_spectrum([3, 3, 3, 3])
    expect math.abs(result[0] - 12) < 0.000000001 to be yes
    expect math.abs(result[1]) < 0.000000001 to be yes
    expect math.abs(result[2]) < 0.000000001 to be yes
    expect math.abs(result[3]) < 0.000000001 to be yes
end
test "magnitude_spectrum uses both parts of a complex sample"
    import math_fft to F
    set result to F.magnitude_spectrum([{real: 3, imag: 4}])
    expect length(result) to be 1
    expect math.abs(result[0] - 5) < 0.000000001 to be yes
end
test "magnitude_spectrum of an empty signal is empty"
    import math_fft to F
    expect F.magnitude_spectrum([]) to be []
end
test "magnitude_spectrum matches the square root of the power spectrum"
    import math_fft to F
    set spectrum to F.fft([1, -2, 3, -4])
    set magnitudes to F.magnitude_spectrum([1, -2, 3, -4])
    expect math.abs(magnitudes[1] - math.sqrt(spectrum[1].real * spectrum[1].real + spectrum[1].imag * spectrum[1].imag)) < 0.000000001 to be yes
end
test "fft rejects a non-list signal"
    import math_fft to F
    set caught to no
    try
        F.fft(42)
    catch error of Runtime failure
        expect contains(failure.message, "math_fft:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "fft rejects a signal containing a string"
    import math_fft to F
    set caught to no
    try
        F.fft([1, "two", 3])
    catch error of Runtime failure
        expect contains(failure.message, "math_fft:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "fft rejects a complex record without an imaginary part"
    import math_fft to F
    set caught to no
    try
        F.fft([{real: 1}])
    catch error of Runtime failure
        expect contains(failure.message, "math_fft:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "fft rejects a three element complex list"
    import math_fft to F
    set caught to no
    try
        F.fft([[1, 2, 3]])
    catch error of Runtime failure
        expect contains(failure.message, "math_fft:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "ifft rejects a non-list spectrum"
    import math_fft to F
    set caught to no
    try
        F.ifft("spectrum")
    catch error of Runtime failure
        expect contains(failure.message, "math_fft:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "ifft rejects a complex list with a non-number part"
    import math_fft to F
    set caught to no
    try
        F.ifft([[1, "2"]])
    catch error of Runtime failure
        expect contains(failure.message, "math_fft:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "fft_shift rejects a non-list spectrum"
    import math_fft to F
    set caught to no
    try
        F.fft_shift({real: 1, imag: 0})
    catch error of Runtime failure
        expect contains(failure.message, "math_fft:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "magnitude_spectrum rejects an invalid sample"
    import math_fft to F
    set caught to no
    try
        F.magnitude_spectrum([1, nothing])
    catch error of Runtime failure
        expect contains(failure.message, "math_fft:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
