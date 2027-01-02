// Slice 2 hardening tests for the math_fft package.
//
// These tests extend the original suite without changing it. They cover every
// supported input length, complex samples, immutable inputs, spectrum
// invariants, malformed sample forms, non-list inputs, and deterministic
// stress sweeps over both the radix-2 and direct transform paths.
test "fft of an all zero signal is all zero"
    import math_fft to F
    set result to F.fft([0, 0, 0, 0, 0, 0, 0, 0])
    expect length(result) to be 8
    set index to 0
    while index < 8
        expect math.abs(result[index].real) < 0.000000001 to be yes
        expect math.abs(result[index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "fft and ifft round trip every length from zero to seventeen"
    import math_fft to F
    set size to 0
    while size <= 17
        set original to []
        set index to 0
        while index < size
            set original to push(original, index % 5 - 2)
            set index to index + 1
        end
        set spectrum to F.fft(original)
        expect length(spectrum) to be size
        set restored to F.ifft(spectrum)
        expect length(restored) to be size
        set index to 0
        while index < size
            expect math.abs(restored[index].real - original[index]) < 0.000000001 to be yes
            expect math.abs(restored[index].imag) < 0.000000001 to be yes
            set index to index + 1
        end
        set size to size + 1
    end
end
test "ifft round trip recovers complex samples"
    import math_fft to F
    set original to [{real: 1, imag: -2}, {real: -3, imag: 4}, {real: 0.5, imag: 0}, {real: 7, imag: -1}]
    set restored to F.ifft(F.fft(original))
    expect length(restored) to be 4
    set index to 0
    while index < 4
        expect math.abs(restored[index].real - original[index].real) < 0.000000001 to be yes
        expect math.abs(restored[index].imag - original[index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "ifft round trip recovers complex samples at a non power of two length"
    import math_fft to F
    set original to [{real: 2, imag: 1}, {real: -1, imag: 3}, {real: 0, imag: -2}, {real: 4, imag: 0}, {real: -3, imag: -1}]
    set restored to F.ifft(F.fft(original))
    expect length(restored) to be 5
    set index to 0
    while index < 5
        expect math.abs(restored[index].real - original[index].real) < 0.000000001 to be yes
        expect math.abs(restored[index].imag - original[index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "fft and ifft do not modify their list inputs"
    import math_fft to F
    set signal to [1, -2, 3, -4]
    set spectrum to F.fft(signal)
    expect signal to be [1, -2, 3, -4]
    set first_real to spectrum[0].real
    set first_imag to spectrum[0].imag
    set restored to F.ifft(spectrum)
    expect spectrum[0].real to be first_real
    expect spectrum[0].imag to be first_imag
    expect length(restored) to be 4
end
test "fft DC bin equals the sum of the samples for many lengths"
    import math_fft to F
    for each size in [1, 2, 3, 4, 5, 7, 8, 9, 16, 17]
        set signal to []
        set total to 0
        set index to 0
        while index < size
            set value to index % 4 - 1
            set signal to push(signal, value)
            set total to total + value
            set index to index + 1
        end
        set spectrum to F.fft(signal)
        expect math.abs(spectrum[0].real - total) < 0.000000001 to be yes
        expect math.abs(spectrum[0].imag) < 0.000000001 to be yes
    end
end
test "fft Nyquist bin equals the alternating sum for an even real signal"
    import math_fft to F
    set signal to [1, 2, 3, 4, 5, 6, 7, 8]
    set expected to 1 - 2 + 3 - 4 + 5 - 6 + 7 - 8
    set spectrum to F.fft(signal)
    expect math.abs(spectrum[4].real - expected) < 0.000000001 to be yes
    expect math.abs(spectrum[4].imag) < 0.000000001 to be yes
end
test "fft conjugate symmetry holds for a real signal"
    import math_fft to F
    set signal to [2, -1, 4, 1, -3, 5, 0, 7, -2, 6, 3, -5, 1, 8, -4, 2]
    set spectrum to F.fft(signal)
    set index to 1
    while index < 8
        expect math.abs(spectrum[index].real - spectrum[16 - index].real) < 0.000000001 to be yes
        expect math.abs(spectrum[index].imag + spectrum[16 - index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "fft satisfies the Parseval energy identity"
    import math_fft to F
    set signal to [3, 1, -4, 1, 5, -9, 2, 6]
    set spectrum to F.fft(signal)
    set time_energy to 0
    set freq_energy to 0
    set index to 0
    while index < 8
        set time_energy to time_energy + signal[index] * signal[index]
        set freq_energy to freq_energy + spectrum[index].real * spectrum[index].real + spectrum[index].imag * spectrum[index].imag
        set index to index + 1
    end
    expect math.abs(freq_energy / 8 - time_energy) < 0.000000001 to be yes
end
test "fft of a three sample impulse matches exact roots of unity"
    import math_fft to F
    set result to F.fft([0, 1, 0])
    set root to math.sqrt(3) / 2
    expect math.abs(result[0].real - 1) < 0.000000001 to be yes
    expect math.abs(result[1].real + 0.5) < 0.000000001 to be yes
    expect math.abs(result[1].imag + root) < 0.000000001 to be yes
    expect math.abs(result[2].real + 0.5) < 0.000000001 to be yes
    expect math.abs(result[2].imag - root) < 0.000000001 to be yes
end
test "ifft scales every bin by one over the length"
    import math_fft to F
    set result to F.ifft([8, 0, 0, 0, 0, 0, 0, 0])
    expect length(result) to be 8
    set index to 0
    while index < 8
        expect math.abs(result[index].real - 1) < 0.000000001 to be yes
        expect math.abs(result[index].imag) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "fft_shift of a single element returns the same list"
    import math_fft to F
    set shifted to F.fft_shift([42])
    expect length(shifted) to be 1
    expect shifted[0] to be 42
end
test "fft_shift swaps two elements and twice restores them"
    import math_fft to F
    set shifted to F.fft_shift([1, 2])
    expect shifted to be [2, 1]
    expect F.fft_shift(shifted) to be [1, 2]
end
test "fft_shift of an odd length twice rolls by length minus one"
    import math_fft to F
    set shifted to F.fft_shift(F.fft_shift([0, 1, 2, 3, 4]))
    expect shifted to be [1, 2, 3, 4, 0]
end
test "fft_shift does not modify the source list"
    import math_fft to F
    set original to [0, 1, 2, 3]
    set shifted to F.fft_shift(original)
    expect original to be [0, 1, 2, 3]
    expect shifted to be [2, 3, 0, 1]
end
test "fft_shift rolls any list values without inspecting them"
    import math_fft to F
    set shifted to F.fft_shift(["a", "b", "c", "d"])
    expect shifted to be ["c", "d", "a", "b"]
end
test "magnitude_spectrum is non-negative and matches the forward transform"
    import math_fft to F
    set signal to [1, -2, 3, -4, 5, -6]
    set magnitudes to F.magnitude_spectrum(signal)
    set spectrum to F.fft(signal)
    expect length(magnitudes) to be 6
    set index to 0
    while index < 6
        expect magnitudes[index] >= 0 to be yes
        expect math.abs(magnitudes[index] - math.sqrt(spectrum[index].real * spectrum[index].real + spectrum[index].imag * spectrum[index].imag)) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "fft accepts complex records with additional fields"
    import math_fft to F
    set result to F.fft([{real: 1, imag: 2, label: "sample"}])
    expect length(result) to be 1
    expect result[0].real to be 1
    expect result[0].imag to be 2
end
test "fft rejects every malformed sample form"
    import math_fft to F
    set bad_samples to [nothing, yes, no, "1", {imag: 2}, {real: 1}, {real: 1, imag: "2"}, {real: "1", imag: 2}, [], [1], [1, 2, 3], [1, nothing], [{real: 1}]]
    for each bad in bad_samples
        set caught to no
        try
            F.fft([bad])
        catch error of Runtime failure
            expect contains(failure.message, "math_fft:") to be yes
            set caught to yes
        end
        expect caught to be yes
    end
end
test "ifft and magnitude_spectrum reject malformed samples"
    import math_fft to F
    set bad_samples to [nothing, "1", {imag: 2}, {real: 1}, {real: 1, imag: "2"}, [], [1], [1, 2, 3], [1, nothing]]
    for each bad in bad_samples
        set ifft_caught to no
        try
            F.ifft([bad])
        catch error of Runtime failure
            expect contains(failure.message, "math_fft:") to be yes
            set ifft_caught to yes
        end
        set magnitude_caught to no
        try
            F.magnitude_spectrum([bad])
        catch error of Runtime failure
            expect contains(failure.message, "math_fft:") to be yes
            set magnitude_caught to yes
        end
        expect ifft_caught to be yes
        expect magnitude_caught to be yes
    end
end
test "all transforms reject non-list inputs"
    import math_fft to F
    set bad_inputs to [nothing, 0, 3.14, "signal", yes, no, {real: 0, imag: 0}]
    for each bad in bad_inputs
        set fft_caught to no
        try
            F.fft(bad)
        catch error of Runtime failure
            expect contains(failure.message, "math_fft:") to be yes
            set fft_caught to yes
        end
        set ifft_caught to no
        try
            F.ifft(bad)
        catch error of Runtime failure
            expect contains(failure.message, "math_fft:") to be yes
            set ifft_caught to yes
        end
        set magnitude_caught to no
        try
            F.magnitude_spectrum(bad)
        catch error of Runtime failure
            expect contains(failure.message, "math_fft:") to be yes
            set magnitude_caught to yes
        end
        set shift_caught to no
        try
            F.fft_shift(bad)
        catch error of Runtime failure
            expect contains(failure.message, "math_fft:") to be yes
            set shift_caught to yes
        end
        expect fft_caught to be yes
        expect ifft_caught to be yes
        expect magnitude_caught to be yes
        expect shift_caught to be yes
    end
end
test "fft stress round trips one thousand twenty-four samples"
    import math_fft to F
    set size to 1024
    set original to []
    set total to 0
    set index to 0
    while index < size
        set value to index * 7 % 13 - 6
        set original to push(original, value)
        set total to total + value
        set index to index + 1
    end
    set spectrum to F.fft(original)
    expect length(spectrum) to be size
    expect math.abs(spectrum[0].real - total) < 0.000000001 to be yes
    set restored to F.ifft(spectrum)
    expect length(restored) to be size
    set max_error to 0
    set index to 0
    while index < size
        set error to math.abs(restored[index].real - original[index])
        if error > max_error then
            set max_error to error
        end
        set imaginary_error to math.abs(restored[index].imag)
        if imaginary_error > max_error then
            set max_error to imaginary_error
        end
        set index to index + 1
    end
    expect max_error < 0.000000001 to be yes
end
test "fft stress round trips a prime length direct transform"
    import math_fft to F
    set size to 97
    set original to []
    set total to 0
    set index to 0
    while index < size
        set value to index * 11 % 17 - 8
        set original to push(original, value)
        set total to total + value
        set index to index + 1
    end
    set spectrum to F.fft(original)
    expect length(spectrum) to be size
    expect math.abs(spectrum[0].real - total) < 0.000001 to be yes
    set restored to F.ifft(spectrum)
    set max_error to 0
    set index to 0
    while index < size
        set error to math.abs(restored[index].real - original[index])
        if error > max_error then
            set max_error to error
        end
        set imaginary_error to math.abs(restored[index].imag)
        if imaginary_error > max_error then
            set max_error to imaginary_error
        end
        set index to index + 1
    end
    expect max_error < 0.000000001 to be yes
end
