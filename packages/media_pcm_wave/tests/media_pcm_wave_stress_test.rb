// Slice 3 stress tests for the media_pcm_wave package.
//
// These tests keep runtimes bounded while exercising the public API over
// larger sample counts, many tracks, mixed waveforms, and analytic RMS
// invariants.

test "sine stress preserves length bounds and RMS"
    import media_pcm_wave to W
    set tone to W.sine_wave(8, 4096, 1)
    expect length(tone) to be 4096
    set index to 0
    while index < length(tone)
        expect math.abs(tone[index]) <= 1.000000001 to be yes
        set index to index + 1
    end
    expect math.abs(W.rms_level(tone) - 0.7071067811865476) < 0.01 to be yes
end
test "square stress keeps exact levels and a balanced duty cycle"
    import media_pcm_wave to W
    set pulse to W.square_wave(8, 4096, 1)
    expect length(pulse) to be 4096
    set high to 0
    set index to 0
    while index < length(pulse)
        expect math.abs(math.abs(pulse[index]) - 1) < 0.000000001 to be yes
        if pulse[index] > 0 then
            set high to high + 1
        end
        set index to index + 1
    end
    expect high to be 2048
    expect W.rms_level(pulse) to be 1
end
test "triangle stress stays bounded with the expected RMS"
    import media_pcm_wave to W
    set ramp to W.triangle_wave(8, 4096, 1)
    expect length(ramp) to be 4096
    set index to 0
    while index < length(ramp)
        expect math.abs(ramp[index]) <= 1.000000001 to be yes
        set index to index + 1
    end
    expect math.abs(W.rms_level(ramp) - 0.5773502691896258) < 0.02 to be yes
end
test "mix stress keeps a many-track signal inside the limit"
    import media_pcm_wave to W
    set tracks to []
    set track_index to 0
    while track_index < 16
        set tone to W.sine_wave(track_index + 1, 1024, 1, 0.05, track_index * 0.2)
        expect length(tone) to be 1024
        set tracks to push(tracks, tone)
        set track_index to track_index + 1
    end
    set mixed to W.mix_tracks(tracks, 0.2)
    expect length(mixed) to be 1024
    set index to 0
    while index < length(mixed)
        expect math.abs(mixed[index]) <= 0.200000001 to be yes
        set index to index + 1
    end
    expect W.rms_level(mixed) > 0 to be yes
end
test "near-cap sine generator completes with a full precise cycle"
    import media_pcm_wave to W
    set tone to W.sine_wave(1, 1000000, 1)
    expect length(tone) to be 1000000
    expect math.abs(tone[0]) < 0.000000001 to be yes
    expect math.abs(tone[250000] - 1) < 0.000000001 to be yes
    expect math.abs(tone[500000]) < 0.000000001 to be yes
    expect math.abs(tone[750000] + 1) < 0.000000001 to be yes
end
test "rms stress matches analytic constant and alternating levels"
    import media_pcm_wave to W
    set steady to W.square_wave(0, 4096, 1, 0.25)
    expect length(steady) to be 4096
    expect math.abs(W.rms_level(steady) - 0.25) < 0.000000001 to be yes
    set alternating to W.square_wave(2048, 4096, 1)
    expect length(alternating) to be 4096
    expect W.rms_level(alternating) to be 1
end
test "sample count stress follows the rounded duration contract"
    import media_pcm_wave to W
    set cases to [[8, 1, 8], [8000, 0.001, 8], [44100, 0.01, 441], [48000, 0.01, 480], [1000, 0.5, 500], [10, 0.25, 3], [10, 0.24, 2]]
    for each item in cases
        set result to W.square_wave(1, item[0], item[1])
        expect length(result) to be item[2]
    end
end
test "clamp stress keeps every sample inside inclusive bounds"
    import media_pcm_wave to W
    set index to 0
    while index < 4096
        set raw to index * 0.001 - 2
        set value to W.clamp_sample(raw, 0 - 0.5, 0.5)
        expect value >= 0 - 0.500000001 to be yes
        expect value <= 0.500000001 to be yes
        set index to index + 1
    end
end
test "pipeline stress mixes and normalizes generated tracks"
    import media_pcm_wave to W
    set tone to W.sine_wave(4, 2048, 1, 0.6)
    set pulse to W.square_wave(2, 2048, 1, 0.3)
    set ramp to W.triangle_wave(1, 2048, 1, 0.4)
    set mixed to W.mix_tracks([tone, pulse, ramp])
    expect length(mixed) to be 2048
    set normalized to []
    set index to 0
    while index < length(mixed)
        set normalized to push(normalized, W.clamp_sample(mixed[index]))
        set index to index + 1
    end
    expect length(normalized) to be 2048
    set level to W.rms_level(normalized)
    expect level > 0 to be yes
    expect level <= 1.000000001 to be yes
end
