test "sine_wave generates a normalized full sine cycle"
    import media_pcm_wave to W
    set result to W.sine_wave(1, 8, 1)
    expect length(result) to be 8
    expect math.abs(result[0]) < 0.000000001 to be yes
    expect math.abs(result[1] - 0.7071067811865475) < 0.000000001 to be yes
    expect math.abs(result[2] - 1) < 0.000000001 to be yes
    expect math.abs(result[4]) < 0.000000001 to be yes
    expect math.abs(result[6] + 1) < 0.000000001 to be yes
end
test "sine_wave applies amplitude and phase"
    import media_pcm_wave to W
    set result to W.sine_wave(1, 8, 1, 2, 3.141592653589793 / 2)
    expect math.abs(result[0] - 2) < 0.000000001 to be yes
    expect math.abs(result[2]) < 0.000000001 to be yes
    expect math.abs(result[4] + 2) < 0.000000001 to be yes
end
test "sine_wave supports dc and zero duration"
    import media_pcm_wave to W
    expect W.sine_wave(0, 8, 1) to be [0, 0, 0, 0, 0, 0, 0, 0]
    expect W.sine_wave(1, 8, 0) to be []
end
test "sine_wave rounds fractional durations to a sample count"
    import media_pcm_wave to W
    expect length(W.sine_wave(1, 10, 0.25)) to be 3
    expect length(W.sine_wave(1, 10, 0.24)) to be 2
end
test "sine_wave rejects invalid parameters"
    import media_pcm_wave to W
    set rejected to no
    try
        W.sine_wave(-1, 8000, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.sine_wave(440, 0, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.sine_wave(440, 8000, -1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.sine_wave(440, 8000, 1, -0.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.sine_wave("440", 8000, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "square_wave generates a 50 percent duty cycle starting high"
    import media_pcm_wave to W
    expect W.square_wave(1, 8, 1) to be [1, 1, 1, 1, -1, -1, -1, -1]
end
test "square_wave honors duty cycle amplitude and phase"
    import media_pcm_wave to W
    expect W.square_wave(1, 8, 1, 0.5, 0.25) to be [0.5, 0.5, -0.5, -0.5, -0.5, -0.5, -0.5, -0.5]
    expect W.square_wave(1, 8, 1, 1, 0.5, 3.141592653589793) to be [-1, -1, -1, -1, 1, 1, 1, 1]
end
test "square_wave accepts degenerate duty cycles"
    import media_pcm_wave to W
    expect W.square_wave(1, 4, 1, 1, 1) to be [1, 1, 1, 1]
    expect W.square_wave(1, 4, 1, 1, 0) to be [-1, -1, -1, -1]
end
test "square_wave rejects invalid duty cycles and parameters"
    import media_pcm_wave to W
    set rejected to no
    try
        W.square_wave(1, 8, 1, 1, -0.1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.square_wave(1, 8, 1, 1, 1.1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.square_wave(1, -8, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.square_wave(1, 8, 1, 1, "half")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "triangle_wave generates a full triangle cycle"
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
test "triangle_wave applies amplitude phase and zero duration"
    import media_pcm_wave to W
    set result to W.triangle_wave(1, 8, 1, 3, 3.141592653589793 / 2)
    expect math.abs(result[0] - 3) < 0.000000001 to be yes
    expect math.abs(result[4] + 3) < 0.000000001 to be yes
    expect W.triangle_wave(1, 8, 0) to be []
end
test "triangle_wave rejects invalid parameters"
    import media_pcm_wave to W
    set rejected to no
    try
        W.triangle_wave(1, 0, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.triangle_wave(-1, 8, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.triangle_wave(1, 8, 1, -2)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "clamp_sample clamps to the normalized audio range by default"
    import media_pcm_wave to W
    expect W.clamp_sample(5) to be 1
    expect W.clamp_sample(-5) to be -1
    expect W.clamp_sample(0.25) to be 0.25
end
test "clamp_sample supports custom bounds and boundary values"
    import media_pcm_wave to W
    expect W.clamp_sample(50, 0, 10) to be 10
    expect W.clamp_sample(-3, 0, 10) to be 0
    expect W.clamp_sample(10, 0, 10) to be 10
    expect W.clamp_sample(5, 5, 5) to be 5
end
test "clamp_sample rejects invalid bounds and values"
    import media_pcm_wave to W
    set rejected to no
    try
        W.clamp_sample(1, 5, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.clamp_sample("one")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.clamp_sample(1, "zero", 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "mix_tracks sums tracks sample by sample"
    import media_pcm_wave to W
    expect W.mix_tracks([[0.5, -0.5], [0.25, 0.25]]) to be [0.75, -0.25]
end
test "mix_tracks clips the summed signal to the default limit"
    import media_pcm_wave to W
    expect W.mix_tracks([[0.8, -0.8], [0.8, -0.8]]) to be [1, -1]
end
test "mix_tracks supports a custom clipping limit"
    import media_pcm_wave to W
    expect W.mix_tracks([[0.8, 0.8], [0.8, 0.8]], 2) to be [1.6, 1.6]
end
test "mix_tracks pads shorter tracks with silence"
    import media_pcm_wave to W
    expect W.mix_tracks([[0.1, 0.2, 0.3], [0.1]]) to be [0.2, 0.2, 0.3]
end
test "mix_tracks handles empty inputs"
    import media_pcm_wave to W
    expect W.mix_tracks([]) to be []
    expect W.mix_tracks([[], []]) to be []
end
test "mix_tracks rejects malformed tracks and limits"
    import media_pcm_wave to W
    set rejected to no
    try
        W.mix_tracks([1, 2])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.mix_tracks([[1, "two"]])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.mix_tracks([[1]], 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.mix_tracks([[1]], -2)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.mix_tracks("tracks")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "rms_level computes the root mean square of a signal"
    import media_pcm_wave to W
    expect math.abs(W.rms_level([3, 4]) - 3.5355339059327378) < 0.000000001 to be yes
    expect W.rms_level([-1, 1]) to be 1
    expect W.rms_level([0, 0]) to be 0
end
test "rms_level returns zero for silence and empty input"
    import media_pcm_wave to W
    expect W.rms_level([]) to be 0
end
test "rms_level rejects malformed input"
    import media_pcm_wave to W
    set rejected to no
    try
        W.rms_level("audio")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        W.rms_level([1, "two", 3])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "generators mix and analyze as a complete pipeline"
    import media_pcm_wave to W
    set tone to W.sine_wave(2, 8, 1, 0.5)
    set pulse to W.square_wave(1, 8, 1, 0.25)
    set mixed to W.mix_tracks([tone, pulse])
    expect length(mixed) to be 8
    expect W.rms_level(mixed) > 0 to be yes
    set clipped to []
    for each sample in mixed
        set clipped to push(clipped, W.clamp_sample(sample))
    end
    expect length(clipped) to be 8
end
