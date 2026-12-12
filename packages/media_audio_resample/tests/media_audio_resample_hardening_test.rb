// Slice 2 hardening tests for the media_audio_resample package.
//
// These tests extend the original suite without changing it. They cover
// boundary lengths, fractional and negative samples, non-integer rates,
// channel-layout edge cases, malformed inputs, immutability, and error paths
// for every public function.
test "resample_linear handles empty and single sample inputs at any rate"
    import media_audio_resample to A
    expect A.resample_linear([], 44100, 22050) to be []
    expect A.resample_linear([], 22050, 44100) to be []
    set up to A.resample_linear([7], 8000, 48000)
    expect length(up) to be 6
    set index to 0
    while index < length(up)
        expect up[index] to be 7
        set index to index + 1
    end
    set down to A.resample_linear([7], 48000, 8000)
    expect down to be [7]
end
test "resample_linear preserves constant signals when upsampling and downsampling"
    import media_audio_resample to A
    set up to A.resample_linear([3, 3, 3], 3, 7)
    expect length(up) to be 7
    set index to 0
    while index < length(up)
        expect math.abs(up[index] - 3) < 0.000000001 to be yes
        set index to index + 1
    end
    set down to A.resample_linear([3, 3, 3, 3], 8, 3)
    expect length(down) to be 2
    set index to 0
    while index < length(down)
        expect math.abs(down[index] - 3) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "resample_linear interpolates negative and fractional samples"
    import media_audio_resample to A
    set result to A.resample_linear([-1.5, 0.5, 2.5], 3, 5)
    expect length(result) to be 5
    expect math.abs(result[0] + 1.5) < 0.000000001 to be yes
    expect math.abs(result[1] + 0.3) < 0.000000001 to be yes
    expect math.abs(result[2] - 0.9) < 0.000000001 to be yes
    expect math.abs(result[3] - 2.1) < 0.000000001 to be yes
    expect math.abs(result[4] - 2.5) < 0.000000001 to be yes
end
test "resample_linear clamps the first and last output to the input edges"
    import media_audio_resample to A
    set result to A.resample_linear([10, 20], 1, 2)
    expect result to be [10, 15, 20, 20]
    set reversed to A.resample_linear([20, 10], 1, 2)
    expect reversed to be [20, 15, 10, 10]
end
test "resample_linear does not modify mono or frame inputs"
    import media_audio_resample to A
    set mono to [1, 2, 3]
    set mono_result to A.resample_linear(mono, 3, 6)
    expect mono to be [1, 2, 3]
    expect length(mono_result) to be 6
    set frames to [[1, 10], [2, 20]]
    set frame_result to A.resample_linear(frames, 2, 4)
    expect frames to be [[1, 10], [2, 20]]
    expect length(frame_result) to be 4
end
test "resample_linear accepts non-integer and floating point rates"
    import media_audio_resample to A
    set result to A.resample_linear([1, 2, 3, 4], 2.5, 4)
    expect length(result) to be 6
    set integer_rates to A.resample_linear([1, 2], 2, 4)
    set float_rates to A.resample_linear([1, 2], 2.0, 4.0)
    expect float_rates to be integer_rates
    set fractional to A.resample_linear([1, 2, 3], 1.5, 3)
    expect length(fractional) to be 6
end
test "resample_linear follows the rounded output length contract"
    import media_audio_resample to A
    expect length(A.resample_linear([0, 1, 2], 3, 2)) to be 2
    expect length(A.resample_linear([0, 1, 2], 2, 3)) to be 5
    expect length(A.resample_linear([0, 1, 2], 3, 1)) to be 1
    expect length(A.resample_linear([0, 1, 2], 6, 18)) to be 9
    expect length(A.resample_linear([0, 1, 2], 44100, 48000)) to be 3
    expect length(A.resample_linear([0, 1, 2, 3], 48000, 44100)) to be 4
end
test "resample_linear resamples each channel independently"
    import media_audio_resample to A
    set frames to [[1, 10], [2, 20], [3, 30]]
    set result to A.resample_linear(frames, 3, 6)
    expect length(result) to be 6
    set index to 0
    while index < length(result)
        expect length(result[index]) to be 2
        expect math.abs(result[index][1] - result[index][0] * 10) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "resample_linear rejects unsupported sample containers"
    import media_audio_resample to A
    set bad_inputs to [nothing, 0, 3.14, "samples", yes, no, {samples: [1, 2]}]
    for each bad in bad_inputs
        set caught to no
        try
            A.resample_linear(bad, 1, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "resample_linear rejects non-numeric sample values"
    import media_audio_resample to A
    set bad_values to [nothing, yes, no, "1", {value: 1}]
    for each bad in bad_values
        set caught to no
        try
            A.resample_linear([bad], 1, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set mixed_caught to no
    try
        A.resample_linear([[1, 2], 3], 1, 2)
    catch problem
        set mixed_caught to yes
    end
    expect mixed_caught to be yes
end
test "resample_linear rejects malformed frame lists"
    import media_audio_resample to A
    set bad_frames to [[[1, 2], [3]], [[], [1, 2]], [[1, 2], [3, "4"]], [[[1], 2], [3, 4]], [[1, 2], [3, nothing]]]
    for each bad in bad_frames
        set caught to no
        try
            A.resample_linear(bad, 1, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "resample_linear rejects invalid source and target rates"
    import media_audio_resample to A
    set bad_rates to [0, 0, -1, -0.5, yes, no, "44100", nothing]
    for each bad in bad_rates
        set source_caught to no
        try
            A.resample_linear([1, 2], bad, 48000)
        catch problem
            set source_caught to yes
        end
        set target_caught to no
        try
            A.resample_linear([1, 2], 48000, bad)
        catch problem
            set target_caught to yes
        end
        expect source_caught to be yes
        expect target_caught to be yes
    end
end
test "resample_linear rejects huge rates before expanding output"
    import media_audio_resample to A
    set huge_rates to [10000001, 100000000, 1000000000, 1000000000000, 1e308]
    for each bad in huge_rates
        set source_caught to no
        set source_message to ""
        try
            A.resample_linear([1, 2], bad, 48000)
        catch error of Runtime
            set source_caught to yes
            set source_message to to_text(error)
        end
        set target_caught to no
        set target_message to ""
        try
            A.resample_linear([1, 2], 48000, bad)
        catch error of Runtime
            set target_caught to yes
            set target_message to to_text(error)
        end
        expect source_caught to be yes
        expect target_caught to be yes
        expect text.contains(source_message, "source_rate must be at most") to be yes
        expect text.contains(target_message, "target_rate must be at most") to be yes
    end
    expect length(A.resample_linear([1, 2], 10000000, 10000000)) to be 2
end
test "resample and duration functions reject rates below the documented minimum"
    import media_audio_resample to A
    set tiny_rates to [1e-320, 1e-100, 0.0000000001]
    for each bad in tiny_rates
        set linear_caught to no
        set linear_message to ""
        try
            A.resample_linear([1, 2], bad, 1)
        catch error of Runtime
            set linear_caught to yes
            set linear_message to to_text(error)
        end
        set sinc_caught to no
        set sinc_message to ""
        try
            A.resample_sinc([1, 2], 1, bad)
        catch error of Runtime
            set sinc_caught to yes
            set sinc_message to to_text(error)
        end
        set duration_caught to no
        set duration_message to ""
        try
            A.audio_duration([1, 2], bad)
        catch error of Runtime
            set duration_caught to yes
            set duration_message to to_text(error)
        end
        expect linear_caught to be yes
        expect sinc_caught to be yes
        expect duration_caught to be yes
        expect text.contains(linear_message, "source_rate must be at least") to be yes
        expect text.contains(sinc_message, "target_rate must be at least") to be yes
        expect text.contains(duration_message, "sample_rate must be at least") to be yes
    end
end
test "resample functions reject output lengths above the documented cap"
    import media_audio_resample to A
    set cases to [[1, 1000000], [1, 10000000], [1e-8, 10000000]]
    for each pair in cases
        set linear_caught to no
        set linear_message to ""
        try
            A.resample_linear([1, 2], pair[0], pair[1])
        catch error of Runtime
            set linear_caught to yes
            set linear_message to to_text(error)
        end
        set sinc_caught to no
        set sinc_message to ""
        try
            A.resample_sinc([1, 2], pair[0], pair[1])
        catch error of Runtime
            set sinc_caught to yes
            set sinc_message to to_text(error)
        end
        expect linear_caught to be yes
        expect sinc_caught to be yes
        expect text.contains(linear_message, "media_audio_resample:") to be yes
        expect text.contains(sinc_message, "media_audio_resample:") to be yes
    end
end
test "resample_sinc handles empty and single sample inputs at any rate"
    import media_audio_resample to A
    expect A.resample_sinc([], 44100, 22050) to be []
    expect A.resample_sinc([], 22050, 44100) to be []
    set up to A.resample_sinc([7], 1, 4)
    expect length(up) to be 4
    set index to 0
    while index < length(up)
        expect math.abs(up[index] - 7) < 0.000000001 to be yes
        set index to index + 1
    end
    expect A.resample_sinc([7], 4, 1) to be [7]
end
test "resample_sinc preserves constants across many rate ratios"
    import media_audio_resample to A
    set source to []
    set index to 0
    while index < 32
        set source to push(source, 1.5)
        set index to index + 1
    end
    set ratios to [[2, 4, 8], [4, 2, 8], [8, 3, 8], [3, 8, 8], [44100, 48000, 8], [48000, 44100, 8], [8, 3, 2]]
    for each ratio in ratios
        set result to A.resample_sinc(source, ratio[0], ratio[1], ratio[2])
        expect length(result) > 0 to be yes
        set offset to 0
        while offset < length(result)
            expect math.abs(result[offset] - 1.5) < 0.000000001 to be yes
            set offset to offset + 1
        end
    end
end
test "resample_sinc default and explicit radius agree"
    import media_audio_resample to A
    set implicit to A.resample_sinc([1, 2, 3], 3, 6)
    set explicit to A.resample_sinc([1, 2, 3], 3, 6, 8)
    expect implicit to be explicit
end
test "resample_sinc does not modify mono or frame inputs"
    import media_audio_resample to A
    set mono to [1, 2, 3, 4]
    set mono_result to A.resample_sinc(mono, 4, 8)
    expect mono to be [1, 2, 3, 4]
    expect length(mono_result) to be 8
    set frames to [[1, 2], [3, 4], [5, 6]]
    set frame_result to A.resample_sinc(frames, 3, 6)
    expect frames to be [[1, 2], [3, 4], [5, 6]]
    expect length(frame_result) to be 6
end
test "resample_sinc supports a radius larger than the sample count"
    import media_audio_resample to A
    set result to A.resample_sinc([1.5, 1.5], 1, 8, 8)
    expect length(result) to be 16
    set index to 0
    while index < length(result)
        expect math.abs(result[index] - 1.5) < 0.000000001 to be yes
        set index to index + 1
    end
    set default_result to A.resample_sinc([1.5, 1.5], 1, 8)
    expect default_result to be result
end
test "resample_sinc reconstructs a downsampled band limited tone"
    import media_audio_resample to A
    set source to []
    set index to 0
    while index < 128
        set source to push(source, math.sin(2 * 3.141592653589793 * 4 * index / 128))
        set index to index + 1
    end
    set result to A.resample_sinc(source, 128, 64)
    expect length(result) to be 64
    set maximum to 0
    set index to 8
    while index < 56
        set expected to math.sin(2 * 3.141592653589793 * 4 * index / 64)
        set difference to math.abs(result[index] - expected)
        if difference > maximum then
            set maximum to difference
        end
        set index to index + 1
    end
    expect maximum < 0.005 to be yes
end
test "resample_sinc resamples each channel independently"
    import media_audio_resample to A
    set frames to []
    set index to 0
    while index < 16
        set frames to push(frames, [index, 0 - index])
        set index to index + 1
    end
    set result to A.resample_sinc(frames, 16, 8)
    expect length(result) to be 8
    set index to 0
    while index < length(result)
        expect length(result[index]) to be 2
        expect math.abs(result[index][0] + result[index][1]) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "resample_sinc rejects invalid kernel sizes"
    import media_audio_resample to A
    set bad_radii to [0, -1, -8, 1.5, 2.25, "8", yes, no]
    for each bad in bad_radii
        set caught to no
        try
            A.resample_sinc([1, 2], 1, 2, bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "resample_sinc rejects huge kernel radii before iterating"
    import media_audio_resample to A
    set huge_radii to [129, 1000, 100000, 1000000000, 1000000000000]
    for each bad in huge_radii
        set caught to no
        set message to ""
        try
            A.resample_sinc([1, 2], 1, 2, bad)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "zero_crossings must be at most") to be yes
    end
    set at_cap to A.resample_sinc([1, 1], 1, 2, 128)
    set index to 0
    while index < length(at_cap)
        expect math.abs(at_cap[index] - 1) < 0.000000001 to be yes
        set index to index + 1
    end
end
test "resample_sinc rejects kernel workloads above the documented cap"
    import media_audio_resample to A
    set source to []
    set index to 0
    while index < 1000
        set source to push(source, 1)
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        A.resample_sinc(source, 1, 200, 128)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "sinc kernel work must be at most") to be yes
end
test "resample_sinc rejects unsupported samples and rates"
    import media_audio_resample to A
    set bad_inputs to [nothing, 0, "samples", yes, {value: 1}]
    for each bad in bad_inputs
        set caught to no
        try
            A.resample_sinc(bad, 1, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set bad_cells to [nothing, "1", yes, {value: 1}]
    for each bad in bad_cells
        set caught to no
        try
            A.resample_sinc([bad], 1, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set bad_frames to [[[1, 2], [3]], [[], [1, 2]], [[1, 2], [3, "4"]]]
    for each bad in bad_frames
        set caught to no
        try
            A.resample_sinc(bad, 1, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "convert_channels returns copies for matching layouts"
    import media_audio_resample to A
    set flat to [1, 2, 3, 4]
    set flat_result to A.convert_channels(flat, 2, 2)
    expect flat_result to be [1, 2, 3, 4]
    expect flat to be [1, 2, 3, 4]
    set frames to [[1, 2], [3, 4]]
    set frame_result to A.convert_channels(frames, 2, 2)
    expect frame_result to be [[1, 2], [3, 4]]
    expect frames to be [[1, 2], [3, 4]]
end
test "convert_channels duplicates mono into any target channel count"
    import media_audio_resample to A
    expect A.convert_channels([1, 2], 1, 2) to be [1, 1, 2, 2]
    expect A.convert_channels([1, 2], 1, 3) to be [1, 1, 1, 2, 2, 2]
    expect A.convert_channels([1, 2], 1, 4) to be [1, 1, 1, 1, 2, 2, 2, 2]
end
test "convert_channels averages any layout down to mono"
    import media_audio_resample to A
    expect A.convert_channels([1, 3], 2, 1) to be [2]
    expect A.convert_channels([1, 2, 3], 3, 1) to be [2]
    expect A.convert_channels([1, 2, 3, 4], 4, 1) to be [2.5]
end
test "convert_channels cycles source channels when upmixing"
    import media_audio_resample to A
    expect A.convert_channels([1, 2], 2, 3) to be [1, 2, 1]
    expect A.convert_channels([1, 2], 2, 5) to be [1, 2, 1, 2, 1]
    expect A.convert_channels([1, 2, 3], 3, 4) to be [1, 2, 3, 1]
end
test "convert_channels groups adjacent source channels when downmixing"
    import media_audio_resample to A
    expect A.convert_channels([1, 2, 3], 3, 2) to be [1, 2.5]
    expect A.convert_channels([1, 2, 3, 4], 4, 2) to be [1.5, 3.5]
    expect A.convert_channels([1, 2, 3, 4], 4, 3) to be [1, 2, 3.5]
    expect A.convert_channels([1, 2, 3, 4, 5], 5, 2) to be [1.5, 4]
end
test "convert_channels handles flat and frame input equivalently"
    import media_audio_resample to A
    set flat to A.convert_channels([1, 2, 3, 4], 2, 1)
    expect flat to be [1.5, 3.5]
    set frames to A.convert_channels([[1, 2], [3, 4]], 2, 1)
    expect frames to be [[1.5], [3.5]]
    expect A.convert_channels([], 1, 2) to be []
    expect A.convert_channels([], 2, 1) to be []
    expect A.convert_channels([], 4, 3) to be []
end
test "convert_channels rejects invalid channel counts"
    import media_audio_resample to A
    set bad_counts to [0, 0, -1, 1.5, "2", yes, no, nothing]
    for each bad in bad_counts
        set from_caught to no
        try
            A.convert_channels([1, 2], bad, 1)
        catch problem
            set from_caught to yes
        end
        set to_caught to no
        try
            A.convert_channels([1, 2], 1, bad)
        catch problem
            set to_caught to yes
        end
        expect from_caught to be yes
        expect to_caught to be yes
    end
end
test "convert_channels rejects huge channel counts and output expansion"
    import media_audio_resample to A
    set huge_counts to [257, 1000, 100000, 2000000, 1000000000]
    for each bad in huge_counts
        set from_caught to no
        set from_message to ""
        try
            A.convert_channels([1, 2], bad, 1)
        catch error of Runtime
            set from_caught to yes
            set from_message to to_text(error)
        end
        set to_caught to no
        set to_message to ""
        try
            A.convert_channels([1, 2], 1, bad)
        catch error of Runtime
            set to_caught to yes
            set to_message to to_text(error)
        end
        expect from_caught to be yes
        expect to_caught to be yes
        expect text.contains(from_message, "from_channels must be at most") to be yes
        expect text.contains(to_message, "to_channels must be at most") to be yes
    end
    expect length(A.convert_channels([1, 2], 1, 4)) to be 8
    set source to []
    set index to 0
    while index < 5000
        set source to push(source, 1)
        set index to index + 1
    end
    set expansion_caught to no
    set expansion_message to ""
    try
        A.convert_channels(source, 1, 256)
    catch error of Runtime
        set expansion_caught to yes
        set expansion_message to to_text(error)
    end
    expect expansion_caught to be yes
    expect text.contains(expansion_message, "output must contain at most") to be yes
end
test "convert_channels rejects malformed sample data"
    import media_audio_resample to A
    set bad_flat to [[1, 2, 3], [1, 2, "3"], [1, nothing], [1, yes]]
    for each bad in bad_flat
        set caught to no
        try
            A.convert_channels(bad, 2, 1)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set bad_frames to [[[1, 2, 3]], [[1, 2], [3]], [[]], [[1, "2"]]]
    for each bad in bad_frames
        set caught to no
        try
            A.convert_channels(bad, 2, 1)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set non_list_caught to no
    try
        A.convert_channels("stereo", 2, 1)
    catch problem
        set non_list_caught to yes
    end
    expect non_list_caught to be yes
end
test "audio_duration handles flat, interleaved, and frame inputs"
    import media_audio_resample to A
    expect A.audio_duration([1, 2, 3], 3) to be 1
    expect A.audio_duration([1, 2, 3], 3, 1) to be 1
    expect A.audio_duration([1, 2, 3, 4, 5, 6], 4, 2) to be 0.75
    expect A.audio_duration([[1, 2], [3, 4]], 8) to be 0.25
    expect A.audio_duration([[1, 2], [3, 4]], 8, 2) to be 0.25
end
test "audio_duration handles empty and zero length input"
    import media_audio_resample to A
    expect A.audio_duration([], 44100) to be 0
    expect A.audio_duration([], 44100, 1) to be 0
    expect A.audio_duration([], 44100, 8) to be 0
    expect A.audio_duration([[1, 2]], 44100) > 0 to be yes
end
test "audio_duration does not modify its input"
    import media_audio_resample to A
    set samples to [[1, 2], [3, 4]]
    set duration to A.audio_duration(samples, 4)
    expect samples to be [[1, 2], [3, 4]]
    expect duration to be 0.5
end
test "audio_duration rejects invalid rates, channels, and samples"
    import media_audio_resample to A
    set bad_rates to [0, 0, -1, "44100", yes, nothing, 10000001, 1000000000000]
    for each bad in bad_rates
        set caught to no
        try
            A.audio_duration([1, 2], bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set bad_channels to [0, -1, 1.5, "2", yes, 257, 1000000]
    for each bad in bad_channels
        set caught to no
        try
            A.audio_duration([1, 2], 44100, bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set bad_samples to [nothing, 0, "audio", yes, {samples: [1]}]
    for each bad in bad_samples
        set caught to no
        try
            A.audio_duration(bad, 44100)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "audio_duration rejects interleaved and frame length mismatches"
    import media_audio_resample to A
    set flat_caught to no
    try
        A.audio_duration([1, 2, 3], 44100, 2)
    catch problem
        set flat_caught to yes
    end
    expect flat_caught to be yes
    set frame_caught to no
    try
        A.audio_duration([[1, 2], [3]], 44100, 2)
    catch problem
        set frame_caught to yes
    end
    expect frame_caught to be yes
    set inferred_caught to no
    try
        A.audio_duration([[1, 2], [3]], 44100)
    catch problem
        set inferred_caught to yes
    end
    expect inferred_caught to be yes
    set empty_frame_caught to no
    try
        A.audio_duration([[]], 44100)
    catch problem
        set empty_frame_caught to yes
    end
    expect empty_frame_caught to be yes
end
test "resample_linear caps frame width and total frame output"
    import media_audio_resample to A
    set wide_frame to []
    set channel to 0
    while channel < 257
        set wide_frame to push(wide_frame, 1)
        set channel to channel + 1
    end
    set width_caught to no
    set width_message to ""
    try
        A.resample_linear([wide_frame], 1, 2)
    catch error of Runtime
        set width_caught to yes
        set width_message to to_text(error)
    end
    expect width_caught to be yes
    expect text.contains(width_message, "must use at most 256 channels") to be yes
    set frames to []
    set frame_index to 0
    while frame_index < 50
        set frame to []
        set channel to 0
        while channel < 50
            set frame to push(frame, 1)
            set channel to channel + 1
        end
        set frames to push(frames, frame)
        set frame_index to frame_index + 1
    end
    set total_caught to no
    set total_message to ""
    try
        A.resample_linear(frames, 1, 441)
    catch error of Runtime
        set total_caught to yes
        set total_message to to_text(error)
    end
    expect total_caught to be yes
    expect text.contains(total_message, "output must contain at most") to be yes
end
test "resample_sinc caps total frame output and global kernel work"
    import media_audio_resample to A
    set frames to []
    set frame_index to 0
    while frame_index < 50
        set frame to []
        set channel to 0
        while channel < 50
            set frame to push(frame, 1)
            set channel to channel + 1
        end
        set frames to push(frames, frame)
        set frame_index to frame_index + 1
    end
    set total_caught to no
    set total_message to ""
    try
        A.resample_sinc(frames, 1, 441)
    catch error of Runtime
        set total_caught to yes
        set total_message to to_text(error)
    end
    expect total_caught to be yes
    expect text.contains(total_message, "output must contain at most") to be yes
    set work_frames to []
    set frame_index to 0
    while frame_index < 500
        set frame to []
        set channel to 0
        while channel < 200
            set frame to push(frame, 1)
            set channel to channel + 1
        end
        set work_frames to push(work_frames, frame)
        set frame_index to frame_index + 1
    end
    set work_caught to no
    set work_message to ""
    try
        A.resample_sinc(work_frames, 1, 2, 128)
    catch error of Runtime
        set work_caught to yes
        set work_message to to_text(error)
    end
    expect work_caught to be yes
    expect text.contains(work_message, "sinc kernel work must be at most") to be yes
    set small_frames to []
    set frame_index to 0
    while frame_index < 10
        set frame to []
        set channel to 0
        while channel < 200
            set frame to push(frame, 1)
            set channel to channel + 1
        end
        set small_frames to push(small_frames, frame)
        set frame_index to frame_index + 1
    end
    set small_result to A.resample_sinc(small_frames, 1, 2, 128)
    expect length(small_result) to be 20
    expect length(small_result[0]) to be 200
    expect math.abs(small_result[0][0] - 1) < 0.000000001 to be yes
end
test "resample functions cap equal-rate frame output"
    import media_audio_resample to A
    set frame to []
    set channel to 0
    while channel < 256
        set frame to push(frame, 1)
        set channel to channel + 1
    end
    set frames to []
    set frame_index to 0
    while frame_index < 4000
        set frames to push(frames, frame)
        set frame_index to frame_index + 1
    end
    set linear_caught to no
    set linear_message to ""
    try
        A.resample_linear(frames, 44100, 44100)
    catch error of Runtime
        set linear_caught to yes
        set linear_message to to_text(error)
    end
    expect linear_caught to be yes
    expect text.contains(linear_message, "output must contain at most") to be yes
    set sinc_caught to no
    try
        A.resample_sinc(frames, 44100, 44100)
    catch error of Runtime
        set sinc_caught to yes
    end
    expect sinc_caught to be yes
end
test "huge finite samples raise package errors instead of VM overflow"
    import media_audio_resample to A
    set huge_values to [1.7e308, -1.7e308]
    for each huge in huge_values
        set linear_caught to no
        set linear_message to ""
        try
            A.resample_linear([huge, 0 - huge], 1, 2)
        catch error of Runtime
            set linear_caught to yes
            set linear_message to to_text(error)
        end
        expect linear_caught to be yes
        expect text.contains(linear_message, "media_audio_resample:") to be yes
        expect text.contains(linear_message, "magnitude") to be yes
        set sinc_caught to no
        set sinc_message to ""
        try
            A.resample_sinc([huge, 0 - huge], 1, 2)
        catch error of Runtime
            set sinc_caught to yes
            set sinc_message to to_text(error)
        end
        expect sinc_caught to be yes
        expect text.contains(sinc_message, "media_audio_resample:") to be yes
        expect text.contains(sinc_message, "magnitude") to be yes
        set frame_caught to no
        try
            A.resample_sinc([[huge], [0 - huge]], 1, 2)
        catch error of Runtime
            set frame_caught to yes
        end
        expect frame_caught to be yes
        set convert_caught to no
        set convert_message to ""
        try
            A.convert_channels([huge, 0 - huge], 2, 1)
        catch error of Runtime
            set convert_caught to yes
            set convert_message to to_text(error)
        end
        expect convert_caught to be yes
        expect text.contains(convert_message, "media_audio_resample:") to be yes
        set duration_caught to no
        set duration_message to ""
        try
            A.audio_duration([huge], 44100)
        catch error of Runtime
            set duration_caught to yes
            set duration_message to to_text(error)
        end
        expect duration_caught to be yes
        expect text.contains(duration_message, "media_audio_resample:") to be yes
    end
end
