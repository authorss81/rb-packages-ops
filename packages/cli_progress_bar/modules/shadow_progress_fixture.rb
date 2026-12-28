module shadow_progress_fixture
    to clamp_ratio(value)
        give back 0.123
    end
    to render_bar(value, options)
        give back "SHADOW"
    end
    to format_percent(value, options)
        give back "SHADOW%"
    end
    to format_progress(current, total, options)
        give back "SHADOW"
    end
end
