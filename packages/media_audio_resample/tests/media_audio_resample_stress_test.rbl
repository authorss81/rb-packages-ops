// Slice 2 stress tests for the media_audio_resample package.
//
// These tests keep runtimes bounded while exercising the public API over
// larger inputs, many rate ratios, and multi-channel frame shapes. They assert
// structural invariants, duration preservation, and reconstruction accuracy.
test "linear identity holds for every length up to forty"
    import media_audio_resample to A
    set size to 0
    while size <= 40
        set input to []
        set index to 0
        while index < size
            set input to push(input, index * 3 % 7 - 3)
            set index to index + 1
        end
        set result to A.resample_linear(input, 44100, 44100)
        expect result to be input
        set size to size + 1
    end
end
test "linear resampling stress keeps length and signal bounds"
    import media_audio_resample to A
    set source to []
    set index to 0
    while index < 4096
        set source to push(source, math.sin(2 * 3.141592653589793 * 8 * index / 4096))
        set index to index + 1
    end
    set result to A.resample_linear(source, 4096, 8192)
    expect length(result) to be 8192
    set index to 0
    while index < length(result)
        expect result[index] is result[index] to be yes
        expect math.abs(result[index]) <= 1.000000001 to be yes
        set index to index + 1
    end
    expect math.abs(result[0] - source[0]) < 0.000000001 to be yes
    expect math.abs(result[length(result) - 1] - source[length(source) - 1]) < 0.000000001 to be yes
end
test "linear resampling preserves audio duration across common rates"
    import media_audio_resample to A
    set source to []
    set index to 0
    while index < 1000
        set source to push(source, index % 11 - 5)
        set index to index + 1
    end
    set pairs to [[44100, 48000], [48000, 44100], [8000, 11025], [22050, 44100], [96000, 48000], [16000, 8000]]
    for each pair in pairs
        set result to A.resample_linear(source, pair[0], pair[1])
        set input_duration to length(source) / pair[0]
        set output_duration to length(result) / pair[1]
        expect math.abs(input_duration - output_duration) < 0.001 to be yes
    end
end
test "sinc stress preserves constants over many rate ratios"
    import media_audio_resample to A
    set source to []
    set index to 0
    while index < 256
        set source to push(source, -0.75)
        set index to index + 1
    end
    set pairs to [[8000, 11025], [11025, 8000], [44100, 48000], [48000, 44100], [96000, 44100], [32000, 16000], [16000, 48000]]
    for each pair in pairs
        set result to A.resample_sinc(source, pair[0], pair[1])
        expect length(result) > 0 to be yes
        set offset to 0
        while offset < length(result)
            expect math.abs(result[offset] + 0.75) < 0.000000001 to be yes
            set offset to offset + 1
        end
    end
end
test "sinc stress reconstructs tones when upsampling and downsampling"
    import media_audio_resample to A
    set source to []
    set index to 0
    while index < 1024
        set source to push(source, math.sin(2 * 3.141592653589793 * 5 * index / 1024))
        set index to index + 1
    end
    set up to A.resample_sinc(source, 1024, 2048)
    expect length(up) to be 2048
    set maximum to 0
    set index to 64
    while index < 1984
        set expected to math.sin(2 * 3.141592653589793 * 5 * index / 2048)
        set difference to math.abs(up[index] - expected)
        if difference > maximum then
            set maximum to difference
        end
        set index to index + 1
    end
    expect maximum < 0.001 to be yes
    set down to A.resample_sinc(source, 1024, 512)
    expect length(down) to be 512
    set maximum to 0
    set index to 32
    while index < 480
        set expected to math.sin(2 * 3.141592653589793 * 5 * index / 512)
        set difference to math.abs(down[index] - expected)
        if difference > maximum then
            set maximum to difference
        end
        set index to index + 1
    end
    expect maximum < 0.001 to be yes
end
test "mono to stereo to mono round trip holds for many lengths"
    import media_audio_resample to A
    set size to 0
    while size <= 24
        set input to []
        set index to 0
        while index < size
            set input to push(input, index * 2 - 10)
            set index to index + 1
        end
        set stereo to A.convert_channels(input, 1, 2)
        expect length(stereo) to be size * 2
        set mono to A.convert_channels(stereo, 2, 1)
        expect length(mono) to be size
        set index to 0
        while index < size
            expect math.abs(mono[index] - input[index]) < 0.000000001 to be yes
            set index to index + 1
        end
        set size to size + 1
    end
end
test "multi-channel stress keeps frame shape and finite values"
    import media_audio_resample to A
    set frames to []
    set index to 0
    while index < 512
        set frames to push(frames, [index % 9, 0 - index % 7, index % 5])
        set index to index + 1
    end
    set linear to A.resample_linear(frames, 512, 1000)
    expect length(linear) to be 1000
    set index to 0
    while index < length(linear)
        expect length(linear[index]) to be 3
        expect linear[index][0] is linear[index][0] to be yes
        expect linear[index][1] is linear[index][1] to be yes
        expect linear[index][2] is linear[index][2] to be yes
        set index to index + 1
    end
    set sinc to A.resample_sinc(frames, 512, 256)
    expect length(sinc) to be 256
    set index to 0
    while index < length(sinc)
        expect length(sinc[index]) to be 3
        expect math.abs(sinc[index][0]) < 1000 to be yes
        expect math.abs(sinc[index][1]) < 1000 to be yes
        expect math.abs(sinc[index][2]) < 1000 to be yes
        set index to index + 1
    end
end
