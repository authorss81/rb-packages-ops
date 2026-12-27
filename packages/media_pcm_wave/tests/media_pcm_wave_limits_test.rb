// Near-cap and work-budget regression tests for media_pcm_wave.
//
// These keep the full documented caps exercised so quadratic list building
// and max_length * track_count mixing cannot regress into raw VM step-budget
// failures.

test "mix at the work cap completes with bounded output"
    import media_pcm_wave to W
    set fill to [0]
    while length(fill) < 1000000
        set fill to chain(fill, fill)
    end
    set full to take(fill, 1000000)
    set mixed to W.mix_tracks([full, []])
    expect length(mixed) to be 1000000
    expect mixed[0] to be 0
    expect mixed[500000] to be 0
    expect mixed[999999] to be 0
end
test "rms level at the sample cap validates without copying"
    import media_pcm_wave to W
    set fill to [0]
    while length(fill) < 1000000
        set fill to chain(fill, fill)
    end
    set samples to take(fill, 1000000)
    expect W.rms_level(samples) to be 0
    expect length(samples) to be 1000000
end
test "mix work cap rejects many active tracks over one long track"
    import media_pcm_wave to W
    set tracks to []
    set index to 0
    while index < 20
        append("tracks", [0])
        set index to index + 1
    end
    while index < 255
        append("tracks", [])
        set index to index + 1
    end
    set fill to [0]
    while length(fill) < 100000
        set fill to chain(fill, fill)
    end
    set long_track to take(fill, 100000)
    set tracks to chain([long_track], tracks)
    expect length(tracks) to be 256
    set caught to no
    set message to ""
    try
        W.mix_tracks(tracks)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_pcm_wave:") to be yes
    expect text.contains(message, "mix work must be at most") to be yes
end