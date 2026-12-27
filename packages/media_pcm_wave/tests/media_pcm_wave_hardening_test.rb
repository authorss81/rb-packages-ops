// Slice 3 hardening tests for the media_pcm_wave package.
//
// These tests extend the original suite without changing it. They cover
// omitted and explicit-nothing defaults, waveform reference points, phase
// wrapping, degenerate frequencies and duty cycles, numeric bounds, sample
// count caps, malformed inputs, immutability, and package-prefixed error paths.

test "omitted optional arguments match explicit defaults"
    import media_pcm_wave to W
    expect W.sine_wave(3, 8, 0.5) to be W.sine_wave(3, 8, 0.5, 1, 0)
    expect W.square_wave(2, 8, 0.5) to be W.square_wave(2, 8, 0.5, 1, 0.5, 0)
    expect W.triangle_wave(2, 8, 0.5) to be W.triangle_wave(2, 8, 0.5, 1, 0)
    expect W.clamp_sample(4) to be W.clamp_sample(4, 0 - 1, 1)
    expect W.mix_tracks([[0.2], [0.3]]) to be W.mix_tracks([[0.2], [0.3]], 1)
end
test "explicit nothing keeps the documented defaults"
    import media_pcm_wave to W
    expect W.sine_wave(1, 8, 1, nothing, nothing) to be W.sine_wave(1, 8, 1)
    expect W.square_wave(1, 8, 1, nothing, nothing, nothing) to be W.square_wave(1, 8, 1)
    expect W.triangle_wave(1, 8, 1, nothing, nothing) to be W.triangle_wave(1, 8, 1)
    expect W.clamp_sample(5, nothing, nothing) to be W.clamp_sample(5)
    expect W.mix_tracks([[1]], nothing) to be W.mix_tracks([[1]])
    expect W.clamp_sample(5, nothing, 10) to be 5
end
test "generators return empty lists for zero duration"
    import media_pcm_wave to W
    for each rate in [8, 8000, 44100]
        expect W.sine_wave(1, rate, 0) to be []
        expect W.square_wave(1, rate, 0) to be []
        expect W.triangle_wave(1, rate, 0) to be []
    end
end
test "sample counts round fractional durations to the nearest sample"
    import media_pcm_wave to W
    expect length(W.sine_wave(1, 8, 0.5)) to be 4
    expect length(W.sine_wave(1, 8000, 0.0005)) to be 4
    expect length(W.square_wave(1, 10, 0.25)) to be 3
    expect length(W.triangle_wave(1, 10, 0.24)) to be 2
    expect length(W.sine_wave(1, 10, 0.3)) to be 3
    expect length(W.sine_wave(1, 10, 1.2)) to be 12
end
test "sine_wave matches quarter-cycle reference samples"
    import media_pcm_wave to W
    set result to W.sine_wave(1, 4, 1)
    expect length(result) to be 4
    expect math.abs(result[0]) < 0.000000001 to be yes
    expect math.abs(result[1] - 1) < 0.000000001 to be yes
    expect math.abs(result[2]) < 0.000000001 to be yes
    expect math.abs(result[3] + 1) < 0.000000001 to be yes
end
test "sine_wave phase shifts by a quarter cycle"
    import media_pcm_wave to W
    set result to W.sine_wave(1, 4, 1, 1, 3.141592653589793 / 2)
    expect math.abs(result[0] - 1) < 0.000000001 to be yes
    expect math.abs(result[1]) < 0.000000001 to be yes
    expect math.abs(result[2] + 1) < 0.000000001 to be yes
    expect math.abs(result[3]) < 0.000000001 to be yes
end
test "sine_wave frequency controls cycles per duration"
    import media_pcm_wave to W
    set result to W.sine_wave(2, 8, 1)
    set expected to [0, 1, 0, 0 - 1, 0, 1, 0, 0 - 1]
    set index to 0
    while index < length(result)
        expect math.abs(result[index] - expected[index]) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "sine_wave zero frequency is a constant independent of time"
    import media_pcm_wave to W
    set result to W.sine_wave(0, 4, 1, 0.5, 1.5)
    set expected to 0.5 * math.sin(1.5)
    set index to 0
    while index < length(result)
        expect math.abs(result[index] - expected) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "square_wave respects exact duty-cycle boundaries"
    import media_pcm_wave to W
    expect W.square_wave(1, 4, 1) to be [1, 1, 0 - 1, 0 - 1]
    expect W.square_wave(1, 4, 1, 1, 0.75) to be [1, 1, 1, 0 - 1]
    expect W.square_wave(1, 4, 1, 1, 0.5, 3.141592653589793) to be [0 - 1, 0 - 1, 1, 1]
end
test "square_wave zero frequency follows the duty cycle"
    import media_pcm_wave to W
    expect W.square_wave(0, 4, 1) to be [1, 1, 1, 1]
    expect W.square_wave(0, 4, 1, 1, 0.5, 3.141592653589793) to be [0 - 1, 0 - 1, 0 - 1, 0 - 1]
end
test "square_wave negative phase wraps to the leading edge"
    import media_pcm_wave to W
    set result to W.square_wave(1, 8, 1, 1, 0.5, 0 - 3.141592653589793 / 2)
    expect result[0] to be 0 - 1
    set index to 0
    while index < length(result)
        expect math.abs(math.abs(result[index]) - 1) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "triangle_wave matches piecewise reference samples"
    import media_pcm_wave to W
    set result to W.triangle_wave(1, 8, 1)
    expect length(result) to be 8
    expect math.abs(result[0]) < 0.000000001 to be yes
    expect math.abs(result[1] - 0.5) < 0.000000001 to be yes
    expect math.abs(result[2] - 1) < 0.000000001 to be yes
    expect math.abs(result[3] - 0.5) < 0.000000001 to be yes
    expect math.abs(result[4]) < 0.000000001 to be yes
    expect math.abs(result[5] + 0.5) < 0.000000001 to be yes
    expect math.abs(result[6] + 1) < 0.000000001 to be yes
    expect math.abs(result[7] + 0.5) < 0.000000001 to be yes
end
test "triangle_wave negative phase equals the positive wrap"
    import media_pcm_wave to W
    set a to W.triangle_wave(1, 8, 1, 1, 0 - 3.141592653589793 / 2)
    set b to W.triangle_wave(1, 8, 1, 1, 3 * 3.141592653589793 / 2)
    set index to 0
    while index < length(a)
        expect math.abs(a[index] - b[index]) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "triangle_wave zero frequency and zero amplitude are silence"
    import media_pcm_wave to W
    expect W.triangle_wave(0, 8, 1) to be [0, 0, 0, 0, 0, 0, 0, 0]
    expect W.triangle_wave(1, 8, 1, 0) to be [0, 0, 0, 0, 0, 0, 0, 0]
end
test "frequency bounds accept the inclusive maximum and reject beyond"
    import media_pcm_wave to W
    expect length(W.sine_wave(1000000000, 1, 1)) to be 1
    set caught to no
    set caught_message to ""
    try
        W.sine_wave(1000000001, 1, 1)
    catch error of Runtime
        set caught to yes
        set caught_message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(caught_message, "media_pcm_wave:") to be yes
    set caught_high to no
    set caught_high_message to ""
    try
        W.triangle_wave(1.7e308, 1, 1)
    catch error of Runtime
        set caught_high to yes
        set caught_high_message to to_text(error)
    end
    expect caught_high to be yes
    expect text.contains(caught_high_message, "media_pcm_wave:") to be yes
end
test "phase bounds accept the inclusive magnitude and reject beyond"
    import media_pcm_wave to W
    expect length(W.sine_wave(0, 1, 1, 1, 1000000000000)) to be 1
    expect length(W.sine_wave(0, 1, 1, 1, 0 - 1000000000000)) to be 1
    set caught to no
    set caught_message to ""
    try
        W.sine_wave(0, 1, 1, 1, 1000000000001)
    catch error of Runtime
        set caught to yes
        set caught_message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(caught_message, "media_pcm_wave:") to be yes
    set caught_low to no
    set caught_low_message to ""
    try
        W.triangle_wave(0, 1, 1, 1, 0 - 1000000000001)
    catch error of Runtime
        set caught_low to yes
        set caught_low_message to to_text(error)
    end
    expect caught_low to be yes
    expect text.contains(caught_low_message, "media_pcm_wave:") to be yes
end
test "phase bounds change generated sample values"
    import media_pcm_wave to W
    set phase to 1000000000000
    expect W.square_wave(0, 1, 1, 1, 0.5, phase) to be [0 - 1]
    expect math.abs(W.triangle_wave(0, 1, 1, 1, phase)[0] + 0.4186569244649465) < 0.000000001 to be yes
    expect math.abs(W.sine_wave(0, 1, 1, 1, phase)[0] - math.sin(phase)) < 0.000000001 to be yes
    set negative_phase to 0 - phase
    expect W.square_wave(0, 1, 1, 1, 0.5, negative_phase) to be [1]
    expect math.abs(W.triangle_wave(0, 1, 1, 1, negative_phase)[0] - 0.4186569244649465) < 0.000000001 to be yes
    expect math.abs(W.sine_wave(0, 1, 1, 1, negative_phase)[0] - math.sin(negative_phase)) < 0.000000001 to be yes
end
test "huge integer quotient with a representable remainder is accepted"
    import media_pcm_wave to W
    set frequency to 1000000000
    set tiny_rate to 0.000000001
    set long_duration to 2000000000
    set sine to W.sine_wave(frequency, tiny_rate, long_duration)
    expect length(sine) to be 2
    expect math.abs(sine[0]) < 0.000000001 to be yes
    expect math.abs(sine[1] + 0.9803644684161191) < 0.000000001 to be yes
    expect W.square_wave(frequency, tiny_rate, long_duration) to be [1, 0 - 1]
    set ramp to W.triangle_wave(frequency, tiny_rate, long_duration)
    expect length(ramp) to be 2
    expect math.abs(ramp[0]) < 0.000000001 to be yes
    expect math.abs(ramp[1] + 0.87363416888059) < 0.000000001 to be yes
    expect length(W.sine_wave(frequency, 1, 1)) to be 1
end
test "formerly degenerate long spans now use wrapped phase increments"
    import media_pcm_wave to W
    set pulse to W.square_wave(1000000000, 0.15, 4800000)
    expect length(pulse) to be 720000
    set high to 0
    set low to 0
    set index to 0
    while index < length(pulse)
        if pulse[index] > 0 then
            set high to high + 1
        else
            set low to low + 1
        end
        set index to index + 1
    end
    expect high > 0 to be yes
    expect low > 0 to be yes
    expect high + low to be 720000
end
test "incremental phase accumulation removes large-angle error at extreme spans"
    import media_pcm_wave to W
    set tiny_rate to 0.000000001
    set long_duration to 2000000000
    set pulse to W.square_wave(1000000, tiny_rate, long_duration)
    expect length(pulse) to be 2
    expect pulse to be [1, 0 - 1]
    set sine to W.sine_wave(4000000, tiny_rate, long_duration)
    expect length(sine) to be 2
    expect math.abs(sine[0]) < 0.000000001 to be yes
    expect math.abs(sine[1] + 0.9999849343500115) < 0.000000001 to be yes
    set high_pulse to W.square_wave(4000000, tiny_rate, long_duration)
    expect length(high_pulse) to be 2
    expect high_pulse to be [1, 0 - 1]
    set ramp to W.triangle_wave(4000000, tiny_rate, long_duration)
    expect length(ramp) to be 2
    expect math.abs(ramp[0]) < 0.000000001 to be yes
    expect math.abs(ramp[1] + 0.9965054633244774) < 0.000000001 to be yes
end
test "phase increments below and above the former 2^52 boundary keep remainder precision"
    import media_pcm_wave to W
    set tiny_rate to 0.000000001
    set long_duration to 2000000000
    set sine_at_cap to W.sine_wave(4500000, tiny_rate, long_duration)
    expect length(sine_at_cap) to be 2
    expect math.abs(sine_at_cap[0]) < 0.000000001 to be yes
    expect math.abs(sine_at_cap[1] + 0.9819713238706799) < 0.000000001 to be yes
    expect W.square_wave(4500000, tiny_rate, long_duration) to be [1, 0 - 1]
    set triangle_at_cap to W.triangle_wave(4500000, tiny_rate, long_duration)
    expect math.abs(triangle_at_cap[0]) < 0.000000001 to be yes
    expect math.abs(triangle_at_cap[1] + 0.8789313537599628) < 0.000000001 to be yes
    set sine_above to W.sine_wave(4510000, tiny_rate, long_duration)
    expect length(sine_above) to be 2
    expect math.abs(sine_above[0]) < 0.000000001 to be yes
    expect math.abs(sine_above[1] + 0.981224082191147) < 0.000000001 to be yes
    expect W.square_wave(4510000, tiny_rate, long_duration) to be [1, 0 - 1]
    set triangle_above to W.triangle_wave(4510000, tiny_rate, long_duration)
    expect length(triangle_above) to be 2
    expect math.abs(triangle_above[0]) < 0.000000001 to be yes
    expect math.abs(triangle_above[1] + 0.8764400901016516) < 0.000000001 to be yes
end
test "phase offset is wrapped without affecting the per-sample increment"
    import media_pcm_wave to W
    set tiny_rate to 0.000000001
    set long_duration to 2000000000
    set near_cap_frequency to 4503500
    expect length(W.triangle_wave(near_cap_frequency, tiny_rate, long_duration)) to be 2
    set phase to 1000000000000
    set positive to W.square_wave(near_cap_frequency, tiny_rate, long_duration, 1, 0.5, phase)
    expect length(positive) to be 2
    expect positive[0] to be 0 - 1
    set negative to W.square_wave(near_cap_frequency, tiny_rate, long_duration, 1, 0.5, 0 - phase)
    expect length(negative) to be 2
    expect negative[0] to be 1
end
test "unknown module members are rejected"
    import media_pcm_wave to W
    set caught to no
    set message to ""
    try
        W.mpw_definitely_missing_helper(1)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "has no function") to be yes
end
test "internal validation helpers remain callable but validate their inputs"
    import media_pcm_wave to W
    expect W._mpw_sample_count(8, 1) to be 8
    expect W._mpw_wrap01(0.25) to be 0.25
    set caught to no
    set message to ""
    try
        W._mpw_sample_count(0, 1)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_pcm_wave:") to be yes
    expect text.contains(message, "sample_rate must be positive") to be yes
    set wrap_caught to no
    set wrap_message to ""
    try
        W._mpw_wrap01("x")
    catch error of Runtime
        set wrap_caught to yes
        set wrap_message to to_text(error)
    end
    expect wrap_caught to be yes
    expect text.contains(wrap_message, "media_pcm_wave:") to be yes
    set cycle_caught to no
    set cycle_message to ""
    try
        W._mpw_check_cycle_precision(1, 0, 2, 0)
    catch error of Runtime
        set cycle_caught to yes
        set cycle_message to to_text(error)
    end
    expect cycle_caught to be yes
    expect text.contains(cycle_message, "media_pcm_wave:") to be yes
    set increment_caught to no
    try
        W._mpw_check_cycle_precision(1000000000, 0.000000001, 2, 0)
    catch error
        set increment_caught to yes
    end
    expect increment_caught to be no
end
test "sample rate bounds accept the inclusive minimum and maximum"
    import media_pcm_wave to W
    expect length(W.sine_wave(0, 0.000000001, 1000000000)) to be 1
    expect length(W.square_wave(0, 10000000, 0.0001)) to be 1000
    set bad_rates to [0, 0 - 1, 0.0000000001, 10000001, 1e308]
    for each bad in bad_rates
        set caught to no
        set caught_message to ""
        try
            W.sine_wave(1, bad, 1)
        catch error of Runtime
            set caught to yes
            set caught_message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(caught_message, "media_pcm_wave:") to be yes
    end
end
test "oversized sample counts are rejected with package errors"
    import media_pcm_wave to W
    set cases to [[0, 10000000, 0.2], [0, 1, 1000001], [0, 0.000000001, 10000000000000000], [0, 1, 1e308]]
    for each pair in cases
        set caught to no
        set message to ""
        try
            W.square_wave(pair[0], pair[1], pair[2])
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_pcm_wave:") to be yes
        expect text.contains(message, "sample count must be at most") to be yes
    end
end
test "amplitude bounds accept the inclusive maximum and reject beyond"
    import media_pcm_wave to W
    expect W.square_wave(0, 1, 1, 1000000) to be [1000000]
    set bad_amplitudes to [1000001, 1.7e308, 0 - 1]
    for each bad in bad_amplitudes
        set caught to no
        set caught_message to ""
        try
            W.sine_wave(1, 8, 1, bad)
        catch error of Runtime
            set caught to yes
            set caught_message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(caught_message, "media_pcm_wave:") to be yes
    end
end
test "extreme finite sample magnitudes are rejected before arithmetic"
    import media_pcm_wave to W
    set bad_samples to [1.7e308, 0 - 1.7e308, 1e151, 0 - 1e151]
    for each bad in bad_samples
        set rms_caught to no
        set rms_message to ""
        try
            W.rms_level([bad])
        catch error of Runtime
            set rms_caught to yes
            set rms_message to to_text(error)
        end
        set mix_caught to no
        set mix_message to ""
        try
            W.mix_tracks([[bad]])
        catch error of Runtime
            set mix_caught to yes
            set mix_message to to_text(error)
        end
        expect rms_caught to be yes
        expect mix_caught to be yes
        expect text.contains(rms_message, "media_pcm_wave:") to be yes
        expect text.contains(mix_message, "media_pcm_wave:") to be yes
    end
end
test "permitted extreme sample magnitudes remain finite"
    import media_pcm_wave to W
    expect math.abs(W.rms_level([1e150]) - 1e150) < 1e140 to be yes
    expect math.abs(W.rms_level([0 - 1e150]) - 1e150) < 1e140 to be yes
    expect math.abs(W.rms_level([1e150, 1e150]) - 1e150) < 1e140 to be yes
    expect W.mix_tracks([[1e150]], 1e150) to be [1e150]
    expect W.mix_tracks([[0 - 1e150]], 1e150) to be [0 - 1e150]
end
test "clamp_sample handles inclusive bounds within the sample magnitude cap"
    import media_pcm_wave to W
    expect W.clamp_sample(1e308) to be 1
    expect W.clamp_sample(0 - 1e308) to be 0 - 1
    expect W.clamp_sample(1e150, 0 - 1e150, 1e150) to be 1e150
    expect W.clamp_sample(0 - 1e150, 0 - 1e150, 1e150) to be 0 - 1e150
    expect W.clamp_sample(1, 0 - 10, 0 - 5) to be 0 - 5
    expect W.clamp_sample(0 - 7, 0 - 10, 0 - 5) to be 0 - 7
    expect W.clamp_sample(0 - 5, 0 - 10, 0 - 5) to be 0 - 5
end
test "clamp_sample rejects malformed bounds and values"
    import media_pcm_wave to W
    set bad_values to [nothing, yes, no, "1", [1], {value: 1}]
    for each bad in bad_values
        set caught to no
        set caught_message to ""
        try
            W.clamp_sample(bad)
        catch error of Runtime
            set caught to yes
            set caught_message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(caught_message, "media_pcm_wave:") to be yes
    end
    set bad_bounds to [yes, no, "zero", [0], {value: 0}]
    for each bad in bad_bounds
        set min_caught to no
        set min_message to ""
        try
            W.clamp_sample(1, bad, 1)
        catch error of Runtime
            set min_caught to yes
            set min_message to to_text(error)
        end
        set max_caught to no
        set max_message to ""
        try
            W.clamp_sample(1, 0 - 1, bad)
        catch error of Runtime
            set max_caught to yes
            set max_message to to_text(error)
        end
        expect min_caught to be yes
        expect max_caught to be yes
        expect text.contains(min_message, "media_pcm_wave:") to be yes
        expect text.contains(max_message, "media_pcm_wave:") to be yes
    end
    set inverted_caught to no
    set inverted_caught_message to ""
    try
        W.clamp_sample(1, 5, 0)
    catch error of Runtime
        set inverted_caught to yes
        set inverted_caught_message to to_text(error)
    end
    expect inverted_caught to be yes
    expect text.contains(inverted_caught_message, "media_pcm_wave:") to be yes
end
test "mix_tracks sums unequal lengths and clips both directions"
    import media_pcm_wave to W
    expect W.mix_tracks([[1, 0 - 1, 0.5], [0.5, 0 - 1]]) to be [1, 0 - 1, 0.5]
    expect W.mix_tracks([[1, 0 - 1, 0.5], [0.5, 0 - 1]], 0.75) to be [0.75, 0 - 0.75, 0.5]
    expect W.mix_tracks([[5, 0 - 5]]) to be [1, 0 - 1]
end
test "mix_tracks handles empty shapes and single tracks"
    import media_pcm_wave to W
    expect W.mix_tracks([]) to be []
    expect W.mix_tracks([[]]) to be []
    expect W.mix_tracks([[], [], []]) to be []
    expect W.mix_tracks([[1, 2, 3]], 3) to be [1, 2, 3]
    expect W.mix_tracks([[0.1, 0.2, 0.3], [0.1]]) to be [0.2, 0.2, 0.3]
end
test "mix_tracks does not modify the input tracks"
    import media_pcm_wave to W
    set tracks to [[0.5, 0 - 0.5], [0.25, 0.25]]
    set mixed to W.mix_tracks(tracks)
    expect tracks to be [[0.5, 0 - 0.5], [0.25, 0.25]]
    expect mixed to be [0.75, 0 - 0.25]
end
test "mix_tracks rejects malformed tracks"
    import media_pcm_wave to W
    set bad_tracks to [nothing, 1, 3.14, "tracks", yes, no, {tracks: []}]
    for each bad in bad_tracks
        set caught to no
        set caught_message to ""
        try
            W.mix_tracks(bad)
        catch error of Runtime
            set caught to yes
            set caught_message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(caught_message, "media_pcm_wave:") to be yes
    end
    set bad_shapes to [[1, 2], [{samples: [1]}], [[1, "two"]], [[1, yes]], [[1, nothing]], [[1, [2]]]]
    for each bad in bad_shapes
        set shape_caught to no
        set shape_caught_message to ""
        try
            W.mix_tracks(bad)
        catch error of Runtime
            set shape_caught to yes
            set shape_caught_message to to_text(error)
        end
        expect shape_caught to be yes
        expect text.contains(shape_caught_message, "media_pcm_wave:") to be yes
    end
end
test "mix_tracks enforces track count and total sample caps"
    import media_pcm_wave to W
    set empty_tracks to []
    set index to 0
    while index < 256
        set empty_tracks to push(empty_tracks, [])
        set index to index + 1
    end
    expect W.mix_tracks(empty_tracks) to be []
    set too_many to push(empty_tracks, [])
    set count_caught to no
    set count_caught_message to ""
    try
        W.mix_tracks(too_many)
    catch error of Runtime
        set count_caught to yes
        set count_caught_message to to_text(error)
    end
    expect count_caught to be yes
    expect text.contains(count_caught_message, "media_pcm_wave:") to be yes
    set fill to [0]
    while length(fill) < 500001
        set fill to chain(fill, fill)
    end
    set big to take(fill, 500001)
    expect length(big) to be 500001
    set total_caught to no
    set total_caught_message to ""
    try
        W.mix_tracks([big, big])
    catch error of Runtime
        set total_caught to yes
        set total_caught_message to to_text(error)
    end
    expect total_caught to be yes
    expect text.contains(total_caught_message, "media_pcm_wave:") to be yes
end
test "sample list length cap rejects oversized inputs"
    import media_pcm_wave to W
    set mpw_hl_out to [0]
    while length(mpw_hl_out) < 1000001
        set mpw_hl_out to chain(mpw_hl_out, mpw_hl_out)
    end
    set oversized to take(mpw_hl_out, 1000001)
    expect length(oversized) to be 1000001
    set caught to no
    set message to ""
    try
        W.rms_level(oversized)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "samples must contain at most") to be yes
end
test "mix_tracks rejects invalid limits"
    import media_pcm_wave to W
    set bad_limits to [0, 0 - 1, "1", yes, no, 1e151, 1.7e308]
    for each bad in bad_limits
        set caught to no
        set caught_message to ""
        try
            W.mix_tracks([[1]], bad)
        catch error of Runtime
            set caught to yes
            set caught_message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(caught_message, "media_pcm_wave:") to be yes
    end
    expect W.mix_tracks([[0]], 1e150) to be [0]
    expect W.mix_tracks([[1]], nothing) to be [1]
end
test "rms_level computes known values and silence"
    import media_pcm_wave to W
    expect W.rms_level([0 - 1, 1]) to be 1
    expect W.rms_level([5]) to be 5
    expect W.rms_level([0 - 5]) to be 5
    expect W.rms_level([0.5, 0.5]) to be 0.5
    expect W.rms_level([]) to be 0
    expect W.rms_level([0]) to be 0
    expect math.abs(W.rms_level([3, 4]) - 3.5355339059327378) < 0.000000001 to be yes
    expect math.abs(W.rms_level([1, 2, 3, 4]) - 2.7386127875258306) < 0.000000001 to be yes
end
test "rms_level rejects malformed and oversized samples"
    import media_pcm_wave to W
    set bad_lists to [nothing, 1, 3.14, "audio", yes, no, {samples: []}]
    for each bad in bad_lists
        set caught to no
        set caught_message to ""
        try
            W.rms_level(bad)
        catch error of Runtime
            set caught to yes
            set caught_message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(caught_message, "media_pcm_wave:") to be yes
    end
    set bad_values to [[1, "two", 3], [1, yes], [nothing], [1, {v: 2}], [1.7e308]]
    for each bad in bad_values
        set value_caught to no
        set value_caught_message to ""
        try
            W.rms_level(bad)
        catch error of Runtime
            set value_caught to yes
            set value_caught_message to to_text(error)
        end
        expect value_caught to be yes
        expect text.contains(value_caught_message, "media_pcm_wave:") to be yes
    end
end
test "every generator rejects malformed required and optional arguments"
    import media_pcm_wave to W
    to mpw_h_generator_rejects(kind, position, value)
        set caught to no
        set caught_message to ""
        try
            if kind is "sine" then
                if position is 0 then
                    W.sine_wave(value, 8000, 1)
                else if position is 1 then
                    W.sine_wave(440, value, 1)
                else
                    W.sine_wave(440, 8000, value)
                end
            else if kind is "square" then
                if position is 0 then
                    W.square_wave(value, 8000, 1)
                else if position is 1 then
                    W.square_wave(440, value, 1)
                else
                    W.square_wave(440, 8000, value)
                end
            else
                if position is 0 then
                    W.triangle_wave(value, 8000, 1)
                else if position is 1 then
                    W.triangle_wave(440, value, 1)
                else
                    W.triangle_wave(440, 8000, value)
                end
            end
        catch error of Runtime
            set caught_message to to_text(error)
            set caught to text.contains(caught_message, "media_pcm_wave:")
        end
        give back caught
    end
    set bad_required to [nothing, yes, no, "440", [440], {value: 440}]
    set kinds to ["sine", "square", "triangle"]
    for each kind in kinds
        for each bad in bad_required
            set position to 0
            while position < 3
                expect mpw_h_generator_rejects(kind, position, bad) to be yes
                set position to position + 1
            end
        end
    end
    set bad_optional to [yes, no, "440", [440], {value: 440}]
    for each bad in bad_optional
        set sine_amplitude_caught to no
        set sine_amplitude_message to ""
        try
            W.sine_wave(440, 8000, 1, bad)
        catch error of Runtime
            set sine_amplitude_caught to yes
            set sine_amplitude_message to to_text(error)
        end
        set sine_phase_caught to no
        set sine_phase_message to ""
        try
            W.sine_wave(440, 8000, 1, 1, bad)
        catch error of Runtime
            set sine_phase_caught to yes
            set sine_phase_message to to_text(error)
        end
        set square_amplitude_caught to no
        set square_amplitude_message to ""
        try
            W.square_wave(440, 8000, 1, bad)
        catch error of Runtime
            set square_amplitude_caught to yes
            set square_amplitude_message to to_text(error)
        end
        set square_phase_caught to no
        set square_phase_message to ""
        try
            W.square_wave(440, 8000, 1, 1, 0.5, bad)
        catch error of Runtime
            set square_phase_caught to yes
            set square_phase_message to to_text(error)
        end
        set triangle_amplitude_caught to no
        set triangle_amplitude_message to ""
        try
            W.triangle_wave(440, 8000, 1, bad)
        catch error of Runtime
            set triangle_amplitude_caught to yes
            set triangle_amplitude_message to to_text(error)
        end
        set triangle_phase_caught to no
        set triangle_phase_message to ""
        try
            W.triangle_wave(440, 8000, 1, 1, bad)
        catch error of Runtime
            set triangle_phase_caught to yes
            set triangle_phase_message to to_text(error)
        end
        expect sine_amplitude_caught to be yes
        expect sine_phase_caught to be yes
        expect square_amplitude_caught to be yes
        expect square_phase_caught to be yes
        expect triangle_amplitude_caught to be yes
        expect triangle_phase_caught to be yes
        expect text.contains(sine_amplitude_message, "media_pcm_wave:") to be yes
        expect text.contains(sine_phase_message, "media_pcm_wave:") to be yes
        expect text.contains(square_amplitude_message, "media_pcm_wave:") to be yes
        expect text.contains(square_phase_message, "media_pcm_wave:") to be yes
        expect text.contains(triangle_amplitude_message, "media_pcm_wave:") to be yes
        expect text.contains(triangle_phase_message, "media_pcm_wave:") to be yes
    end
end
test "square_wave rejects malformed duty cycles"
    import media_pcm_wave to W
    set bad_duties to [yes, no, "half", [0.5], {duty: 0.5}, 0 - 0.1, 1.1, 1.7e308]
    for each bad in bad_duties
        set caught to no
        set caught_message to ""
        try
            W.square_wave(1, 8, 1, 1, bad)
        catch error of Runtime
            set caught to yes
            set caught_message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(caught_message, "media_pcm_wave:") to be yes
    end
end
test "large integer-turn phases canonicalize exact multiples and keep nearby residuals"
    import media_pcm_wave to W
    set phase to 996808064889.3071
    expect W._mpw_reduce_phase(phase) to be 0
    expect W.square_wave(0, 1, 1, 1, 0.5, phase) to be [1]
    expect W.triangle_wave(0, 1, 1, 1, phase)[0] to be 0
    expect W.sine_wave(0, 1, 1, 1, phase)[0] to be 0
    set negative_phase to 0 - phase
    expect W._mpw_reduce_phase(negative_phase) to be 0
    expect W.square_wave(0, 1, 1, 1, 0.5, negative_phase) to be [1]
    expect W.triangle_wave(0, 1, 1, 1, negative_phase)[0] to be 0
    expect W.sine_wave(0, 1, 1, 1, negative_phase)[0] to be 0
    set above to phase + 0.001
    expect W._mpw_reduce_phase(above) < 0.01 to be yes
    expect W.square_wave(0, 1, 1, 1, 0.5, above) to be [1]
    set below to phase - 0.001
    expect W._mpw_reduce_phase(below) > 0.99 to be yes
    expect W.square_wave(0, 1, 1, 1, 0.5, below) to be [0 - 1]
end
test "large phases just below the former direct threshold keep sub-cycle precision"
    import media_pcm_wave to W
    set phase to 999997.2159715134
    set cycle to W._mpw_reduce_phase(phase)
    expect math.abs(cycle - 0.4999999999876717) < 0.00000001 to be yes
    expect cycle < 0.5 to be yes
    expect W.square_wave(0, 1, 1, 1, 0.5, phase) to be [1]
    expect math.abs(W.triangle_wave(0, 1, 1, 1, phase)[0] - 0.00000000004931323707136605) < 0.00000001 to be yes
    expect math.abs(W.sine_wave(0, 1, 1, 1, phase)[0] - 0.00000000007746105165406771) < 0.00000001 to be yes
    set negative_phase to 0 - phase
    set negative_cycle to W._mpw_reduce_phase(negative_phase)
    expect math.abs(negative_cycle - 0.5000000000123283) < 0.00000001 to be yes
    expect negative_cycle > 0.5 to be yes
    expect W.square_wave(0, 1, 1, 1, 0.5, negative_phase) to be [0 - 1]
    expect math.abs(W.triangle_wave(0, 1, 1, 1, negative_phase)[0] + 0.00000000004931323707136605) < 0.00000001 to be yes
    expect math.abs(W.sine_wave(0, 1, 1, 1, negative_phase)[0] + 0.00000000007746105165406771) < 0.00000001 to be yes
end
test "large phases across the accepted range match high-precision references"
    import media_pcm_wave to W
    set cases to [
        [6283185.307179586, 0, 1, 0],
        [775701882.7163703, 0, 1, 0],
        [628318530.7179586, 0, 1, 0],
        [999999999994.3744, 0, 1, 0],
        [999999999997.516, 0.4999934914257533, 1, 0.000026034316986640588],
        [1000000000000, 0.8953357688837634, 0 - 1, 0 - 0.4186569244649465],
        [0 - 1000000000000, 0.10466423111623663, 1, 0.4186569244649465]
    ]
    for each item in cases
        set phase to item[0]
        set cycle to W._mpw_reduce_phase(phase)
        expect math.abs(cycle - item[1]) < 0.00000001 to be yes
        expect W.square_wave(0, 1, 1, 1, 0.5, phase) to be [item[2]]
        expect math.abs(W.triangle_wave(0, 1, 1, 1, phase)[0] - item[3]) < 0.00000001 to be yes
        if item[1] is 0 then
            expect W.sine_wave(0, 1, 1, 1, phase)[0] to be 0
        else
            expect math.abs(W.sine_wave(0, 1, 1, 1, phase)[0] - math.sin(phase)) < 0.00000001 to be yes
        end
    end
end
test "duty-cycle boundaries stay accurate across large phase spans"
    import media_pcm_wave to W
    set cases to [
        [6283188.4487722395, 0.5, 1, 0.00000000036155193179061566],
        [0 - 6283188.4487722395, 0.5, 0 - 1, 0 - 0.00000000036155193179061566],
        [6283186.877975913, 0.25, 1, 0.9999999996771361],
        [0 - 6283186.877975913, 0.25, 0 - 1, 0 - 0.9999999996771361],
        [6283190.019568566, 0.75, 1, 0 - 0.99999999959976],
        [6283190.019568566, 0.5, 0 - 1, 0 - 0.99999999959976],
        [6283185310.321179, 0.5, 0 - 1, 0 - 0.00000016516369999769167],
        [6283185310.321179, 0.75, 1, 0 - 0.00000016516369999769167],
        [628318530721.1002, 0.5, 1, 0.000013126817027874752454],
        [628318530721.1002, 0.25, 0 - 1, 0.000013126817027874752454],
        [0 - 628318530721.1002, 0.5, 0 - 1, 0 - 0.000013126817027874752454]
    ]
    for each item in cases
        set phase to item[0]
        expect W.square_wave(0, 1, 1, 1, item[1], phase) to be [item[2]]
        expect math.abs(W.triangle_wave(0, 1, 1, 1, phase)[0] - item[3]) < 0.00000001 to be yes
    end
end
test "fractional per-sample increments survive extreme long spans"
    import media_pcm_wave to W
    set tiny_rate to 0.000000001
    set long_duration to 10000000000000
    set frequency to 4000000.000000001
    set sine to W.sine_wave(frequency, tiny_rate, long_duration)
    set pulse to W.square_wave(frequency, tiny_rate, long_duration)
    set ramp to W.triangle_wave(frequency, tiny_rate, long_duration)
    expect length(sine) to be 10000
    expect length(pulse) to be 10000
    expect length(ramp) to be 10000
    set cases to [
        [1, 0 - 0.9106161278587652, 0 - 0.7287848351374362, 0 - 1],
        [13, 0 - 0.7351718936526764, 0 - 0.5257971432133295, 0 - 1],
        [30, 0.212705438220014, 0.1364549458769142, 1],
        [100, 0.9818381048767587, 0.878483513743619, 1],
        [257, 0.8926390344265626, 0.7022973696788992, 1],
        [1000, 0.9434263273065558, 0.7848351374361898, 1],
        [5000, 0 - 0.11882315096362477, 0 - 0.075824312819051, 0 - 1],
        [9999, 0.9824146069528081, 0.8804334607755377, 1]
    ]
    for each item in cases
        set index to item[0]
        expect math.abs(sine[index] - item[1]) < 0.000000001 to be yes
        expect math.abs(ramp[index] - item[2]) < 0.000000001 to be yes
        expect pulse[index] to be item[3]
    end
    set high to 0
    set low to 0
    set index to 0
    while index < length(pulse)
        if pulse[index] > 0 then
            set high to high + 1
        else
            set low to low + 1
        end
        set index to index + 1
    end
    expect high to be 4999
    expect low to be 5001
end
test "sub-cap quotient rounding preserves fractional phase across long buffers"
    import media_pcm_wave to W
    set tiny_rate to 0.000000001
    set long_duration to 10000000000000
    set frequency to 2251799.813935248
    set sine to W.sine_wave(frequency, tiny_rate, long_duration)
    set pulse to W.square_wave(frequency, tiny_rate, long_duration)
    set ramp to W.triangle_wave(frequency, tiny_rate, long_duration)
    expect length(sine) to be 10000
    expect length(pulse) to be 10000
    expect length(ramp) to be 10000
    expect pulse[12] to be 1
    expect pulse[13] to be 0 - 1
    set cases to [
        [1, 0.25463822886678866, 0.16391277307004262, 1],
        [13, 0 - 0.20411923027977497, 0 - 0.13086604991055406, 0 - 1],
        [30, 0.9915911426242345, 0.9173831921012785, 1],
        [100, 0.5766456202889951, 0.3912773070042617, 1],
        [257, 0 - 0.1959879235526718, 0 - 0.12558267900095244, 0 - 1],
        [1000, 0 - 0.13658743683360924, 0 - 0.0872269299573829, 0 - 1],
        [5000, 0 - 0.6327339608841143, 0 - 0.4361346497869145, 0 - 1],
        [9999, 0 - 0.9983853450302276, 0 - 0.963817927356128, 0 - 1]
    ]
    for each item in cases
        set index to item[0]
        expect math.abs(sine[index] - item[1]) < 0.000000001 to be yes
        expect math.abs(ramp[index] - item[2]) < 0.000000001 to be yes
        expect pulse[index] to be item[3]
    end
    set high to 0
    set low to 0
    set index to 0
    while index < length(pulse)
        if pulse[index] > 0 then
            set high to high + 1
        else
            set low to low + 1
        end
        set index to index + 1
    end
    expect high to be 5007
    expect low to be 4993
end
test "large-phase reduction and sine/square stay consistent across the range"
    import media_pcm_wave to W
    set index to 0
    while index < 24
        set phase to 1000000 + index * 41666666666.0 + index * index * 12345.678
        if index % 2 is 1 then
            set phase to 0 - phase
        end
        set cycle to W._mpw_reduce_phase(phase)
        expect cycle >= 0 to be yes
        expect cycle < 1 to be yes
        set sine_value to W.sine_wave(0, 1, 1, 1, phase)[0]
        expect math.abs(sine_value - math.sin(phase)) < 0.00000001 to be yes
        set sine_reference to math.sin(phase)
        if math.abs(sine_reference) > 0.00001 then
            set expected_square to 1
            if sine_reference < 0 then
                set expected_square to 0 - 1
            end
            expect W.square_wave(0, 1, 1, 1, 0.5, phase) to be [expected_square]
        end
        set triangle_value to W.triangle_wave(0, 1, 1, 1, phase)[0]
        expect math.abs(triangle_value) <= 1.000000001 to be yes
        set index to index + 1
    end
end
test "compensated remainder helper validates phase and turns"
    import media_pcm_wave to W
    expect W._mpw_compensated_remainder(0, 0) to be 0
    set valid to W._mpw_compensated_remainder(6.283185307179586, 1)
    expect math.abs(valid) < 0.0000000001 to be yes
    set negative to W._mpw_compensated_remainder(0 - 6.283185307179586, 0 - 1)
    expect math.abs(negative) < 0.0000000001 to be yes
    expect W._mpw_compensated_remainder(nothing, 0) to be 0
    set bad_phases to [1000000000001, 0 - 1000000000001, "1", yes, no, [1], {value: 1}]
    for each bad in bad_phases
        set caught to no
        set message to ""
        try
            W._mpw_compensated_remainder(bad, 0)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_pcm_wave:") to be yes
        expect text.contains(message, "phase") to be yes
    end
    set bad_turns to [1000000000001, 0 - 1000000000001, "1", yes, no, [1], nothing]
    for each bad in bad_turns
        set caught to no
        set message to ""
        try
            W._mpw_compensated_remainder(0, bad)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_pcm_wave:") to be yes
        expect text.contains(message, "turns") to be yes
    end
end
test "compensated remainder matches independent high-precision residuals and boundary signs"
    import media_pcm_wave to W
    set two_pi to 6.283185307179586
    set cases to [
        [5 * two_pi, 5, 0 - 1.2246467991473533e-15, 1e-16],
        [0 - 5 * two_pi, 0 - 5, 1.2246467991473533e-15, 1e-16],
        [8 * two_pi, 8, 0 - 1.959434878635765e-15, 1e-16],
        [0 - 8 * two_pi, 0 - 8, 1.959434878635765e-15, 1e-16],
        [1591 * two_pi, 1591, 0 - 4.252097482766928e-13, 1e-16],
        [0 - 1591 * two_pi, 0 - 1591, 4.252097482766928e-13, 1e-16],
        [999999999997.516, 159154943092, 0 - 3.1416335481992865, 0.000000001],
        [0 - 999999999997.516, 0 - 159154943092, 3.1416335481992865, 0.000000001],
        [999999999994.3744, 159154943091, 0 - 0.00004980351969999055, 0.000000001],
        [0 - 999999999994.3744, 0 - 159154943091, 0.00004980351969999055, 0.000000001]
    ]
    for each item in cases
        set remainder to W._mpw_compensated_remainder(item[0], item[1])
        expect math.abs(remainder - item[2]) < item[3] to be yes
        if item[2] < 0 then
            expect remainder < 0 to be yes
        else
            expect remainder > 0 to be yes
        end
        if math.abs(remainder) < 1 then
            if item[2] < 0 then
                expect W._mpw_wrap01(remainder / two_pi) > 0.99 to be yes
            else
                expect W._mpw_wrap01(remainder / two_pi) < 0.01 to be yes
            end
        end
    end
    set boundary_cases to [
        [999999999997.516, 1, 1],
        [0 - 999999999997.516, 0 - 1, 0 - 1],
        [999999999994.3744, 1, 0],
        [0 - 999999999994.3744, 1, 0],
        [6283188.4487722395, 1, 1],
        [0 - 6283188.4487722395, 0 - 1, 0 - 1]
    ]
    for each item in boundary_cases
        set phase to item[0]
        expect W.square_wave(0, 1, 1, 1, 0.5, phase) to be [item[1]]
        set ramp to W.triangle_wave(0, 1, 1, 1, phase)[0]
        if item[2] > 0 then
            expect ramp > 0 to be yes
        else if item[2] < 0 then
            expect ramp < 0 to be yes
        else
            expect ramp to be 0
        end
    end
end
