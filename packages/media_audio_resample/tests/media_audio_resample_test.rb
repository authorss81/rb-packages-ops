test "resample_linear returns an unchanged copy when rates match"
    import media_audio_resample to A
    set result to A.resample_linear([1, 2, 3, 4], 44100, 44100)
    expect result to be [1, 2, 3, 4]
end
test "resample_linear upsamples with interpolation and edge clamping"
    import media_audio_resample to A
    set result to A.resample_linear([0, 1], 1, 2)
    expect length(result) to be 4
    expect result[0] to be 0
    expect result[1] to be 0.5
    expect result[2] to be 1
    expect result[3] to be 1
end
test "resample_linear downsamples by selecting interpolated positions"
    import media_audio_resample to A
    set result to A.resample_linear([0, 1, 2, 3], 4, 2)
    expect length(result) to be 2
    expect result[0] to be 0
    expect result[1] to be 2
end
test "resample_linear handles a non integer rate ratio"
    import media_audio_resample to A
    set result to A.resample_linear([1, 2, 3, 4], 4, 6)
    expect length(result) to be 6
    expect math.abs(result[0] - 1) < 0.000000001 to be yes
    expect math.abs(result[1] - 1.6666666666666665) < 0.000000001 to be yes
    expect math.abs(result[2] - 2.3333333333333335) < 0.000000001 to be yes
    expect result[3] to be 3
    expect math.abs(result[4] - 3.6666666666666665) < 0.000000001 to be yes
    expect result[5] to be 4
end
test "resample_linear upsamples a ramp and clamps the tail"
    import media_audio_resample to A
    set result to A.resample_linear([0, 2, 4], 2, 4)
    expect length(result) to be 6
    expect result[0] to be 0
    expect result[1] to be 1
    expect result[2] to be 2
    expect result[3] to be 3
    expect result[4] to be 4
    expect result[5] to be 4
end
test "resample_linear keeps a single sample at every output position"
    import media_audio_resample to A
    set result to A.resample_linear([9], 1, 3)
    expect length(result) to be 3
    expect result[0] to be 9
    expect result[1] to be 9
    expect result[2] to be 9
end
test "resample_linear resamples multi-channel frame lists per channel"
    import media_audio_resample to A
    set result to A.resample_linear([[0, 10], [1, 11]], 1, 2)
    expect length(result) to be 4
    expect result[0] to be [0, 10]
    expect result[1] to be [0.5, 10.5]
    expect result[2] to be [1, 11]
    expect result[3] to be [1, 11]
end
test "resample_linear rejects frame lists with unequal widths"
    import media_audio_resample to A
    set rejected to no
    try
        A.resample_linear([[1, 2], [3]], 1, 2)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "resample_linear returns an empty list for empty input"
    import media_audio_resample to A
    expect A.resample_linear([], 8000, 48000) to be []
end
test "resample_linear rejects invalid samples and rates"
    import media_audio_resample to A
    set rejected to no
    try
        A.resample_linear([1, 2], 0, 48000)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.resample_linear([1, 2], 48000, -1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.resample_linear([1, "two"], 8000, 48000)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.resample_linear("not samples", 8000, 48000)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "resample_sinc returns an unchanged copy when rates match"
    import media_audio_resample to A
    set result to A.resample_sinc([1, 2, 3, 4], 48000, 48000)
    expect result to be [1, 2, 3, 4]
end
test "resample_sinc preserves a constant signal when upsampling"
    import media_audio_resample to A
    set result to A.resample_sinc([1, 1, 1, 1], 2, 4)
    expect length(result) to be 8
    expect math.abs(result[0] - 1) < 0.000000001 to be yes
    expect math.abs(result[3] - 1) < 0.000000001 to be yes
    expect math.abs(result[7] - 1) < 0.000000001 to be yes
end
test "resample_sinc preserves a constant signal when downsampling"
    import media_audio_resample to A
    set result to A.resample_sinc([1, 1, 1, 1, 1, 1], 6, 3)
    expect length(result) to be 3
    expect math.abs(result[0] - 1) < 0.000000001 to be yes
    expect math.abs(result[1] - 1) < 0.000000001 to be yes
    expect math.abs(result[2] - 1) < 0.000000001 to be yes
end
test "resample_sinc accepts an explicit zero crossing radius"
    import media_audio_resample to A
    set result to A.resample_sinc([1, 1, 1, 1], 4, 8, 4)
    expect length(result) to be 8
    expect math.abs(result[0] - 1) < 0.000000001 to be yes
    expect math.abs(result[4] - 1) < 0.000000001 to be yes
    expect math.abs(result[7] - 1) < 0.000000001 to be yes
end
test "resample_sinc reconstructs a band limited sine tone"
    import media_audio_resample to A
    set source to []
    set index to 0
    while index < 64
        set source to push(source, math.sin(2 * 3.141592653589793 * 4 * index / 64))
        set index to index + 1
    end
    set result to A.resample_sinc(source, 64, 128)
    expect length(result) to be 128
    set maximum to 0
    set index to 16
    while index < 112
        set expected to math.sin(2 * 3.141592653589793 * 4 * index / 128)
        set difference to math.abs(result[index] - expected)
        if difference > maximum then
            set maximum to difference
        end
        set index to index + 1
    end
    expect maximum < 0.001 to be yes
end
test "resample_sinc resamples multi-channel frame lists per channel"
    import media_audio_resample to A
    expect A.resample_sinc([[1, 2], [3, 4]], 2, 2) to be [[1, 2], [3, 4]]
    set result to A.resample_sinc([[1, 2], [1, 2]], 2, 4)
    expect length(result) to be 4
    expect math.abs(result[0][0] - 1) < 0.000000001 to be yes
    expect math.abs(result[0][1] - 2) < 0.000000001 to be yes
    expect math.abs(result[3][0] - 1) < 0.000000001 to be yes
    expect math.abs(result[3][1] - 2) < 0.000000001 to be yes
end
test "resample_sinc returns an empty list for empty input"
    import media_audio_resample to A
    expect A.resample_sinc([], 44100, 22050) to be []
end
test "resample_sinc rejects invalid rates and kernel sizes"
    import media_audio_resample to A
    set rejected to no
    try
        A.resample_sinc([1, 2], 0, 48000)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.resample_sinc([1, 2], 48000, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.resample_sinc([1, 2], 1, 2, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.resample_sinc([1, 2], 1, 2, 2.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "convert_channels duplicates mono samples into stereo"
    import media_audio_resample to A
    expect A.convert_channels([1, 2, 3], 1, 2) to be [1, 1, 2, 2, 3, 3]
end
test "convert_channels averages stereo frames into mono"
    import media_audio_resample to A
    expect A.convert_channels([1, 3, 2, 4], 2, 1) to be [2, 3]
end
test "convert_channels returns an unchanged copy when channel counts match"
    import media_audio_resample to A
    expect A.convert_channels([1, 2, 3, 4], 2, 2) to be [1, 2, 3, 4]
end
test "convert_channels handles frame list input"
    import media_audio_resample to A
    set stereo to [[1, 3], [2, 4]]
    expect A.convert_channels(stereo, 2, 1) to be [[2], [3]]
    set mono to [[1], [2], [3]]
    expect A.convert_channels(mono, 1, 2) to be [[1, 1], [2, 2], [3, 3]]
end
test "convert_channels groups source channels when downmixing"
    import media_audio_resample to A
    expect A.convert_channels([[1, 2, 3, 4]], 4, 2) to be [[1.5, 3.5]]
    expect A.convert_channels([[1, 2, 3]], 3, 2) to be [[1, 2.5]]
end
test "convert_channels repeats channels when upmixing"
    import media_audio_resample to A
    expect A.convert_channels([1, 2], 2, 4) to be [1, 2, 1, 2]
end
test "convert_channels returns an empty list for empty input"
    import media_audio_resample to A
    expect A.convert_channels([], 1, 2) to be []
    expect A.convert_channels([], 2, 1) to be []
end
test "convert_channels rejects malformed input"
    import media_audio_resample to A
    set rejected to no
    try
        A.convert_channels([1, 2, 3], 2, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.convert_channels([[1, 2], [3]], 2, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.convert_channels([1, 2], 0, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.convert_channels([1, 2], 1, 2.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.convert_channels("stereo", 2, 1)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "audio_duration returns seconds for mono sample lists"
    import media_audio_resample to A
    expect A.audio_duration([1, 2, 3, 4], 2, 1) to be 2
    expect A.audio_duration([1, 2, 3, 4], 4) to be 1
end
test "audio_duration accounts for interleaved channels"
    import media_audio_resample to A
    set samples to []
    set index to 0
    while index < 96
        set samples to push(samples, index)
        set index to index + 1
    end
    expect A.audio_duration(samples, 48, 2) to be 1
    expect A.audio_duration(samples, 48) to be 2
end
test "audio_duration infers channels from frame list input"
    import media_audio_resample to A
    set frames to [[1, 2], [3, 4], [5, 6]]
    expect A.audio_duration(frames, 3) to be 1
    expect A.audio_duration(frames, 6, 2) to be 0.5
end
test "audio_duration returns zero for empty input"
    import media_audio_resample to A
    expect A.audio_duration([], 44100) to be 0
    expect A.audio_duration([], 44100, 2) to be 0
end
test "audio_duration rejects invalid input"
    import media_audio_resample to A
    set rejected to no
    try
        A.audio_duration([1, 2], 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.audio_duration([1, 2], -44100)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.audio_duration([1, 2, 3], 44100, 2)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.audio_duration([1, 2], 44100, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.audio_duration([[1, 2], [3]], 44100, 2)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        A.audio_duration("audio", 44100)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
