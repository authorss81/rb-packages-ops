// Near-cap and work-budget regression tests for media_pcm_wave.
//
// These keep the full documented caps exercised so quadratic list building
// and max_length * track_count mixing cannot regress into raw VM step-budget
// failures.

test "mix at the work cap completes with bounded output"
    import media_pcm_wave to W
    to mpw_lim_fill(value, count)
        if count is 0 then
            give back []
        end
        set mpw_lf_out to [value]
        while length(mpw_lf_out) < count
            set mpw_lf_out to chain(mpw_lf_out, mpw_lf_out)
        end
        give back take(mpw_lf_out, count)
    end
    set full to mpw_lim_fill(0, 1000000)
    set mixed to W.mix_tracks([full, []])
    expect length(mixed) to be 1000000
    expect mixed[0] to be 0
    expect mixed[500000] to be 0
    expect mixed[999999] to be 0
end
test "rms level at the sample cap validates without copying"
    import media_pcm_wave to W
    to mpw_lim_fill(value, count)
        if count is 0 then
            give back []
        end
        set mpw_lf_out to [value]
        while length(mpw_lf_out) < count
            set mpw_lf_out to chain(mpw_lf_out, mpw_lf_out)
        end
        give back take(mpw_lf_out, count)
    end
    set samples to mpw_lim_fill(0, 1000000)
    expect W.rms_level(samples) to be 0
    expect length(samples) to be 1000000
end
test "mix work cap rejects many tracks over one long track"
    import media_pcm_wave to W
    to mpw_lim_fill(value, count)
        if count is 0 then
            give back []
        end
        set mpw_lf_out to [value]
        while length(mpw_lf_out) < count
            set mpw_lf_out to chain(mpw_lf_out, mpw_lf_out)
        end
        give back take(mpw_lf_out, count)
    end
    set tracks to []
    set index to 0
    while index < 255
        append("tracks", [])
        set index to index + 1
    end
    set long_track to mpw_lim_fill(0, 100000)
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
