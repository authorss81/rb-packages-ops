// media_image_resize — pure Redblue image resampling and geometry helpers.
//
// An image is a record {width, height, pixels} whose pixels are stored in
// row-major order. Each pixel is either one number (grayscale) or a non-empty
// list of numbers (for example RGB or RGBA). A list of rows is also accepted
// on input, so [[p00, p01], [p10, p11]] is equivalent to the flattened form.
//
// Resampling maps destination pixel centers back to source coordinates. Edge
// coordinates are clamped, which keeps single-row and single-column images
// well defined. Whole-number inputs produce whole-number outputs after
// bilinear interpolation; fractional inputs keep fractional results.
module media_image_resize
    constant MIR_PI to 3.141592653589793
    constant MIR_MAX_DIMENSION to 1000000
    constant MIR_MAX_PIXELS to 4000000
    constant MIR_MAX_CHANNELS to 256
    constant MIR_MAX_SAMPLE_MAGNITUDE to 1e300
    constant MIR_MAX_SAMPLES to 16000000
    constant MIR_MAX_ERROR_REASON_CHARS to 200
    // Rotation/bilinear charge up to 14x samples: validation plus source copy
    // (2x source) and 12x output for free rotation or bilinear, with a base
    // per output pixel for geometry, clamping, and copying. Exact quadrant
    // rotations charge 5x output, nearest and crop charge 1x. The hard ceiling
    // covers free rotation at the sample ceiling: 2 * max_samples +
    // 12 * max_samples + 10 * max_pixels plus both row pre-scans (2 * 2 *
    // MIR_MAX_DIMENSION = 4,000,000) for record row-form inputs, while
    // bilinear, nearest, crop, and exact rotation stay below it. At the hard
    // caps this is 2*16,000,000 + 12*16,000,000 + 10*4,000,000 + 4,000,000 =
    // 268,000,000.
    constant MIR_MAX_WORK to 268000000
    // Normalized images carry the documented image fields plus an internal
    // validation_work total (channels * width * height * 2 plus any row
    // pre-scan charge). Exact-shape checks reconstruct the allowed record with
    // the same fetched field references: record key-count mismatches fail
    // before values, and matching payload references compare by identity in
    // O(1), so hostile wide, deep, or cyclic payloads are never traversed.
    constant MIR_DEFAULT_MAX_PIXELS to 1000000
    constant MIR_DEFAULT_MAX_SAMPLES to 4000000
    // Default ceiling scales identically: 2*4,000,000 + 12*4,000,000 +
    // 10*1,000,000 + 2*2*1,000,000 = 70,000,000.
    constant MIR_DEFAULT_MAX_WORK to 70000000
    // Near-quadrant angles are snapped to exact turns. The geometry helpers
    // use trig, so the extent tolerance below is only safe once angles within
    // the snap window are treated as exact quadrants; a slightly wider snap
    // window absorbs small trig residuals (for example 90.000002 degrees)
    // that would otherwise ceil an integer extent up by one phantom pixel.
    constant MIR_ANGLE_TOLERANCE to 0.000005
    // Conservative upward slack for trig-derived expanded rotation extents.
    // Host sin/cos and the degree-to-radian conversion can round downward by a
    // few ULPs; scaling by the source side sum also covers a near-zero trig
    // residual multiplied by a large side. Exact integer source diagonals are
    // capped separately at their Cauchy-Schwarz maximum.
    constant MIR_EXTENT_ROUNDING_SLACK to 0.00000000000001
    // Free rotation charges a base per output pixel for the channel-independent
    // geometry, coverage, clamping and sampling path plus a conservative
    // per-channel cost covering interpolation multiplies/adds, optional
    // rounding, two magnitude clamps, and output append. This keeps
    // one-channel canvases from being billed as cheap as channel-heavy ones.
    constant MIR_FREE_PIXEL_BASE_WORK to 10
    constant MIR_FREE_PIXEL_CHANNEL_WORK to 12
    // Shared per-channel interpolation charge for public and direct bilinear
    // helpers: four neighbor fetches, blend multiplies/adds, optional rounding,
    // two magnitude clamps, and output append/copy costs.
    constant MIR_BILINEAR_CHANNEL_WORK to 12
    // Base charge per output pixel for channel-independent work in nearest,
    // crop, and bilinear output loops. Bilinear adds MIR_BILINEAR_CHANNEL_WORK
    // per target sample for interpolation, clamping, and list appends.
    constant MIR_OUTPUT_PIXEL_BASE_WORK to 4
    to _mir_fail(reason)
        // Direct callers may pass any value as the reason. Keep the package
        // prefix and a text reason even for malformed helper arguments.
        set mir_fail_reason to "validation failed"
        if is_text(reason) then
            set mir_fail_reason to reason
            if length(mir_fail_reason) > MIR_MAX_ERROR_REASON_CHARS then
                set mir_fail_reason to text.slice(mir_fail_reason, 0, MIR_MAX_ERROR_REASON_CHARS)
            end
        end
        set mir_fail_message to "media_image_resize: " + mir_fail_reason
        assert(no, mir_fail_message)
        // Defense in depth: if a host disables or strips assertions, still
        // raise an unconditional runtime failure instead of returning a usable
        // value or continuing with unchecked inputs. Non-numeric conversion is
        // a language-guaranteed runtime failure (not a removable assertion) and
        // embeds the package-prefixed message in the host error text.
        set mir_fail_converted to to_number("x" + mir_fail_message)
        set mir_fail_guard to [][0]
        give back mir_fail_guard
    end
    to _mir_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _mir_is_whole(value)
        if not _mir_is_finite(value) then
            give back no
        end
        give back value is math.floor(value)
    end
    to _mir_limit_value(value, label, ceiling)
        set mir_lv_label to "limit"
        if is_text(label) then
            set mir_lv_label to label
        end
        if not is_number(ceiling) then
            give back _mir_fail("limit ceiling must be a positive finite whole number")
        end
        if not _mir_is_finite(ceiling) or not _mir_is_whole(ceiling) then
            give back _mir_fail("limit ceiling must be a positive finite whole number")
        end
        if ceiling <= 0 then
            give back _mir_fail("limit ceiling must be a positive finite whole number")
        end
        if not is_number(value) then
            give back _mir_fail(mir_lv_label + " must be a number")
        end
        if not _mir_is_finite(value) then
            give back _mir_fail(mir_lv_label + " must be a finite number")
        end
        if not _mir_is_whole(value) then
            give back _mir_fail(mir_lv_label + " must be a whole number")
        end
        if value <= 0 then
            give back _mir_fail(mir_lv_label + " must be positive")
        end
        if value > ceiling then
            give back _mir_fail(mir_lv_label + " must be at most " + to_text(ceiling))
        end
        give back math.floor(value)
    end
    to _mir_record_has_field(record, field)
        // Presence probe without enumerating keys(). Hostile wide records
        // therefore cost O(1) per probed documented field instead of
        // materializing an unbounded key list before the field-count cap.
        if not is_record(record) then
            give back no
        end
        if not is_text(field) then
            give back no
        end
        try
            set mir_rhf_probe to collections.field(record, field)
            give back yes
        catch mir_rhf_error
            give back no
        end
        give back no
    end
    to _mir_limits_shape_exact(record, has_pixels, has_samples, has_work)
        // Exact-shape equality rejects extra/unknown fields without keys().
        if not is_record(record) then
            give back no
        end
        if not (has_pixels is yes or has_pixels is no) then
            give back no
        end
        if not (has_samples is yes or has_samples is no) then
            give back no
        end
        if not (has_work is yes or has_work is no) then
            give back no
        end
        // Probe stored presence against caller flags before touching any field.
        // Direct callers can pass mismatched flags; returning no must never
        // dereference a missing record field and leak a host error.
        if _mir_record_has_field(record, "max_pixels") is not has_pixels then
            give back no
        end
        if _mir_record_has_field(record, "max_samples") is not has_samples then
            give back no
        end
        if _mir_record_has_field(record, "max_work") is not has_work then
            give back no
        end
        if has_pixels and has_samples and has_work then
            give back record is {max_pixels: collections.field(record, "max_pixels"), max_samples: collections.field(record, "max_samples"), max_work: collections.field(record, "max_work")}
        end
        if has_pixels and has_samples then
            give back record is {max_pixels: collections.field(record, "max_pixels"), max_samples: collections.field(record, "max_samples")}
        end
        if has_pixels and has_work then
            give back record is {max_pixels: collections.field(record, "max_pixels"), max_work: collections.field(record, "max_work")}
        end
        if has_samples and has_work then
            give back record is {max_samples: collections.field(record, "max_samples"), max_work: collections.field(record, "max_work")}
        end
        if has_pixels then
            give back record is {max_pixels: collections.field(record, "max_pixels")}
        end
        if has_samples then
            give back record is {max_samples: collections.field(record, "max_samples")}
        end
        if has_work then
            give back record is {max_work: collections.field(record, "max_work")}
        end
        give back record is {}
    end
    to _mir_image_shape_exact(record, has_pixels, has_data, has_channels, has_all_whole)
        // Exact-shape equality rejects unknown fields and oversized records
        // without ever allocating a keys() list. Width and height are probed
        // here too so direct helper calls fail closed. Every expected field is
        // rebuilt from the exact reference fetched from `record`, so equality
        // checks key count first and then short-circuits matching payload
        // references by identity without traversing lists or records.
        if not is_record(record) then
            give back no
        end
        if not (has_pixels is yes or has_pixels is no) then
            give back no
        end
        if not (has_data is yes or has_data is no) then
            give back no
        end
        if not (has_channels is yes or has_channels is no) then
            give back no
        end
        if not (has_all_whole is yes or has_all_whole is no) then
            give back no
        end
        if not _mir_record_has_field(record, "width") then
            give back no
        end
        if not _mir_record_has_field(record, "height") then
            give back no
        end
        if has_pixels and has_data then
            give back no
        end
        if not has_pixels and not has_data then
            give back no
        end
        // Verify each flag agrees with actual field presence before rebuilding
        // the canonical record, so mismatched direct calls return no instead
        // of raising a host missing-field error inside the equality check.
        if _mir_record_has_field(record, "pixels") is not has_pixels then
            give back no
        end
        if _mir_record_has_field(record, "data") is not has_data then
            give back no
        end
        if _mir_record_has_field(record, "channels") is not has_channels then
            give back no
        end
        if _mir_record_has_field(record, "all_whole") is not has_all_whole then
            give back no
        end
        set mir_ise_width to collections.field(record, "width")
        set mir_ise_height to collections.field(record, "height")
        if has_pixels then
            set mir_ise_payload to collections.field(record, "pixels")
            if has_channels and has_all_whole then
                give back record is {width: mir_ise_width, height: mir_ise_height, pixels: mir_ise_payload, channels: collections.field(record, "channels"), all_whole: collections.field(record, "all_whole")}
            end
            if has_channels then
                give back record is {width: mir_ise_width, height: mir_ise_height, pixels: mir_ise_payload, channels: collections.field(record, "channels")}
            end
            if has_all_whole then
                give back record is {width: mir_ise_width, height: mir_ise_height, pixels: mir_ise_payload, all_whole: collections.field(record, "all_whole")}
            end
            give back record is {width: mir_ise_width, height: mir_ise_height, pixels: mir_ise_payload}
        end
        set mir_ise_payload to collections.field(record, "data")
        if has_channels and has_all_whole then
            give back record is {width: mir_ise_width, height: mir_ise_height, data: mir_ise_payload, channels: collections.field(record, "channels"), all_whole: collections.field(record, "all_whole")}
        end
        if has_channels then
            give back record is {width: mir_ise_width, height: mir_ise_height, data: mir_ise_payload, channels: collections.field(record, "channels")}
        end
        if has_all_whole then
            give back record is {width: mir_ise_width, height: mir_ise_height, data: mir_ise_payload, all_whole: collections.field(record, "all_whole")}
        end
        give back record is {width: mir_ise_width, height: mir_ise_height, data: mir_ise_payload}
    end
    to _mir_parse_limits(limits)
        set mir_pl_max_pixels to MIR_DEFAULT_MAX_PIXELS
        set mir_pl_max_samples to MIR_DEFAULT_MAX_SAMPLES
        set mir_pl_max_work to MIR_DEFAULT_MAX_WORK
        if limits is nothing then
            give back {max_pixels: mir_pl_max_pixels, max_samples: mir_pl_max_samples, max_work: mir_pl_max_work}
        end
        if not is_record(limits) then
            give back _mir_fail("limits must be a record with max_pixels, max_samples, or max_work")
        end
        set mir_pl_has_pixels to _mir_record_has_field(limits, "max_pixels")
        set mir_pl_has_samples to _mir_record_has_field(limits, "max_samples")
        set mir_pl_has_work to _mir_record_has_field(limits, "max_work")
        if not _mir_limits_shape_exact(limits, mir_pl_has_pixels, mir_pl_has_samples, mir_pl_has_work) then
            give back _mir_fail("limits contains an unknown field or too many fields")
        end
        if mir_pl_has_pixels then
            set mir_pl_max_pixels to _mir_limit_value(limits.max_pixels, "max_pixels", MIR_MAX_PIXELS)
        end
        if mir_pl_has_samples then
            set mir_pl_max_samples to _mir_limit_value(limits.max_samples, "max_samples", MIR_MAX_SAMPLES)
        end
        if mir_pl_has_work then
            set mir_pl_max_work to _mir_limit_value(limits.max_work, "max_work", MIR_MAX_WORK)
        end
        give back {max_pixels: mir_pl_max_pixels, max_samples: mir_pl_max_samples, max_work: mir_pl_max_work}
    end
    to _mir_enforce_work(work, limits, label)
        set mir_ew_label to "operation"
        if is_text(label) then
            set mir_ew_label to label
        end
        set mir_ew_limits to _mir_parse_limits(limits)
        if not is_number(work) then
            give back _mir_fail(mir_ew_label + " work must be a number")
        end
        set mir_ew_work to work
        if not _mir_is_finite(mir_ew_work) then
            give back _mir_fail(mir_ew_label + " work must be a finite number")
        end
        if not _mir_is_whole(mir_ew_work) then
            give back _mir_fail(mir_ew_label + " work must be a whole number")
        end
        if mir_ew_work < 0 then
            give back _mir_fail(mir_ew_label + " work must not be negative")
        end
        if mir_ew_work > mir_ew_limits.max_work then
            give back _mir_fail(mir_ew_label + " exceeds configured work limit of " + to_text(mir_ew_limits.max_work))
        end
        if mir_ew_work > MIR_MAX_WORK then
            give back _mir_fail(mir_ew_label + " exceeds hard work limit of " + to_text(MIR_MAX_WORK))
        end
    end
    to _mir_image_key_allowed(key)
        // Image records accept only the documented public/normalized fields.
        // Unknown keys are rejected so metadata cannot be smuggled through a
        // record whose count and known fields otherwise look valid.
        give back key is "width" or key is "height" or key is "pixels" or key is "data" or key is "channels" or key is "all_whole"
    end
    to _mir_pixel_details(pixel)
        if is_number(pixel) then
            if not _mir_is_finite(pixel) then
                give back _mir_fail("every pixel must be a number or a non-empty list of finite numbers")
            end
            if math.abs(pixel) > MIR_MAX_SAMPLE_MAGNITUDE then
                give back _mir_fail("pixel channels must have magnitude at most " + to_text(MIR_MAX_SAMPLE_MAGNITUDE))
            end
            give back [no, 1, _mir_is_whole(pixel)]
        end
        if is_list(pixel) then
            set mir_pd_pixel_channels to length(pixel)
            if mir_pd_pixel_channels is 0 then
                give back _mir_fail("every pixel must be a number or a non-empty list of finite numbers")
            end
            if mir_pd_pixel_channels > MIR_MAX_CHANNELS then
                give back _mir_fail("image pixels must use at most " + to_text(MIR_MAX_CHANNELS) + " channels")
            end
            set mir_pd_pixel_whole to yes
            for each mir_pd_channel in pixel
                if not _mir_is_finite(mir_pd_channel) then
                    give back _mir_fail("every pixel must be a number or a non-empty list of finite numbers")
                end
                if math.abs(mir_pd_channel) > MIR_MAX_SAMPLE_MAGNITUDE then
                    give back _mir_fail("pixel channels must have magnitude at most " + to_text(MIR_MAX_SAMPLE_MAGNITUDE))
                end
                if not _mir_is_whole(mir_pd_channel) then
                    set mir_pd_pixel_whole to no
                end
            end
            give back [yes, mir_pd_pixel_channels, mir_pd_pixel_whole]
        end
        give back _mir_fail("every pixel must be a number or a non-empty list of finite numbers")
    end
    to _mir_positive_int(value, label)
        if not is_number(value) then
            give back _mir_fail(label + " must be a number")
        end
        if not _mir_is_finite(value) then
            give back _mir_fail(label + " must be a finite number")
        end
        if not _mir_is_whole(value) then
            give back _mir_fail(label + " must be a whole number")
        end
        if value <= 0 then
            give back _mir_fail(label + " must be positive")
        end
        if value > MIR_MAX_DIMENSION then
            give back _mir_fail(label + " must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        give back math.floor(value)
    end
    to _mir_nonnegative_int(value, label)
        if not is_number(value) then
            give back _mir_fail(label + " must be a number")
        end
        if not _mir_is_finite(value) then
            give back _mir_fail(label + " must be a finite number")
        end
        if not _mir_is_whole(value) then
            give back _mir_fail(label + " must be a whole number")
        end
        if value < 0 then
            give back _mir_fail(label + " must not be negative")
        end
        if value > MIR_MAX_DIMENSION then
            give back _mir_fail(label + " must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        set mir_nni_int to math.floor(value)
        if mir_nni_int is 0 then
            give back 0
        end
        give back mir_nni_int
    end
    to _mir_pixel_is_valid(pixel)
        if is_number(pixel) then
            if not _mir_is_finite(pixel) then
                give back no
            end
            give back math.abs(pixel) <= MIR_MAX_SAMPLE_MAGNITUDE
        end
        if not is_list(pixel) then
            give back no
        end
        if length(pixel) is 0 then
            give back no
        end
        if length(pixel) > MIR_MAX_CHANNELS then
            give back no
        end
        set mir_pv_valid to yes
        for each mir_pv_channel in pixel
            if not _mir_is_finite(mir_pv_channel) then
                set mir_pv_valid to no
            else if math.abs(mir_pv_channel) > MIR_MAX_SAMPLE_MAGNITUDE then
                set mir_pv_valid to no
            end
        end
        give back mir_pv_valid
    end
    to _mir_pixel_in_range(pixel)
        if not _mir_pixel_is_valid(pixel) then
            give back no
        end
        if not is_list(pixel) then
            give back math.abs(pixel) <= MIR_MAX_SAMPLE_MAGNITUDE
        end
        for each mir_pr_channel in pixel
            if math.abs(mir_pr_channel) > MIR_MAX_SAMPLE_MAGNITUDE then
                give back no
            end
        end
        give back yes
    end
    to _mir_pixel_width(pixel)
        if is_list(pixel) then
            give back length(pixel)
        end
        give back 1
    end
    to _mir_copy_pixel(pixel)
        if not is_list(pixel) then
            _mir_pixel_details(pixel)
            give back pixel
        end
        set mir_cp_count to length(pixel)
        if mir_cp_count is 0 or mir_cp_count > MIR_MAX_CHANNELS then
            give back _mir_fail("every pixel must be a number or a non-empty list of finite numbers")
        end
        set mir_cp_copy to []
        for each mir_cp_channel in pixel
            if not _mir_is_finite(mir_cp_channel) then
                give back _mir_fail("every pixel must be a number or a non-empty list of finite numbers")
            end
            if math.abs(mir_cp_channel) > MIR_MAX_SAMPLE_MAGNITUDE then
                give back _mir_fail("pixel channels must have magnitude at most " + to_text(MIR_MAX_SAMPLE_MAGNITUDE))
            end
            append("mir_cp_copy", mir_cp_channel)
        end
        give back mir_cp_copy
    end
    to _mir_rows_have_shape_limited(raw, width, height, limits)
        set mir_rhl_width to _mir_positive_int(width, "image width")
        set mir_rhl_height to _mir_positive_int(height, "image height")
        set mir_rhl_limits to _mir_parse_limits(limits)
        if not is_list(raw) then
            give back no
        end
        if mir_rhl_width * mir_rhl_height > MIR_MAX_PIXELS then
            give back _mir_fail("image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        if mir_rhl_width * mir_rhl_height > mir_rhl_limits.max_pixels then
            give back _mir_fail("image exceeds configured pixel limit of " + to_text(mir_rhl_limits.max_pixels))
        end
        if length(raw) is not mir_rhl_height then
            give back no
        end
        // Charge the row-shape pre-scan before walking any row so callers
        // cannot force unbounded validation work with a tiny max_work budget.
        _mir_enforce_work(length(raw) * 2, mir_rhl_limits, "image row validation")
        for each mir_rh_row in raw
            if not is_list(mir_rh_row) then
                give back no
            end
            if length(mir_rh_row) is not mir_rhl_width then
                give back no
            end
        end
        give back yes
    end
    to _mir_rows_have_shape(raw, width, height)
        give back _mir_rows_have_shape_limited(raw, width, height, nothing)
    end
    to _mir_image_from_rows(rows, limits, prior_work)
        // prior_work carries charges already made by an earlier phase (for
        // example the row-shape pre-scan on record row-form input). It must be
        // charged cumulatively before any copying/flattening so two separate
        // phase checks can never each stay under max_work while their sum does
        // not.
        set mir_ir_prior to 0
        if prior_work is not nothing then
            if not is_number(prior_work) then
                give back _mir_fail("image validation prior work must be a number")
            end
            if not _mir_is_finite(prior_work) then
                give back _mir_fail("image validation prior work must be a finite number")
            end
            if not _mir_is_whole(prior_work) then
                give back _mir_fail("image validation prior work must be a whole number")
            end
            if prior_work < 0 then
                give back _mir_fail("image validation prior work must not be negative")
            end
            set mir_ir_prior to prior_work
        end
        if not is_list(rows) then
            give back _mir_fail("image rows must be a list")
        end
        if length(rows) is 0 then
            give back _mir_fail("image must contain at least one row")
        end
        set mir_ir_height to length(rows)
        if mir_ir_height > MIR_MAX_DIMENSION then
            give back _mir_fail("image height must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        set mir_ir_first to rows[0]
        if not is_list(mir_ir_first) then
            give back _mir_fail("image rows must be lists of pixels")
        end
        set mir_ir_width to length(mir_ir_first)
        if mir_ir_width is 0 then
            give back _mir_fail("image rows must contain at least one pixel")
        end
        if mir_ir_width > MIR_MAX_DIMENSION then
            give back _mir_fail("image width must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        if mir_ir_width * mir_ir_height > MIR_MAX_PIXELS then
            give back _mir_fail("image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        set mir_ir_limits to _mir_parse_limits(limits)
        if mir_ir_width * mir_ir_height > mir_ir_limits.max_pixels then
            give back _mir_fail("image exceeds configured pixel limit of " + to_text(mir_ir_limits.max_pixels))
        end
        // Always derive the row pre-scan charge internally (length(rows) * 2)
        // before traversing rows so direct callers that omit prior_work cannot
        // bypass it with a tight budget. A supplied prior_work (for example an
        // external row-shape pre-scan on record row-form input) is charged
        // cumulatively on top of this internal row scan, never max-replaced.
        set mir_ir_row_work to length(rows) * 2
        set mir_ir_prior to mir_ir_prior + mir_ir_row_work
        _mir_enforce_work(mir_ir_prior, mir_ir_limits, "image row validation")
        // Validate every row and pixel before constructing the flattened
        // intermediate list. Hostile row inputs therefore fail on the first
        // bad pixel or sample-budget overflow without allocating the payload.
        set mir_ir_channel_count to 0
        set mir_ir_channel_known to no
        set mir_ir_shape_known to no
        set mir_ir_shape_is_list to no
        set mir_ir_all_whole to yes
        set mir_ir_y to 0
        while mir_ir_y < mir_ir_height
            set mir_ir_row to rows[mir_ir_y]
            if not is_list(mir_ir_row) then
                give back _mir_fail("image rows must be lists of pixels")
            end
            if length(mir_ir_row) is not mir_ir_width then
                give back _mir_fail("image rows must all have the same length")
            end
            set mir_ir_x to 0
            while mir_ir_x < mir_ir_width
                set mir_ir_details to _mir_pixel_details(mir_ir_row[mir_ir_x])
                set mir_ir_pixel_is_list to mir_ir_details[0]
                set mir_ir_pixel_channels to mir_ir_details[1]
                if not mir_ir_details[2] then
                    set mir_ir_all_whole to no
                end
                if mir_ir_shape_known then
                    if mir_ir_pixel_is_list is not mir_ir_shape_is_list then
                        give back _mir_fail("image pixels must either all be numbers or all be lists")
                    end
                else
                    set mir_ir_shape_is_list to mir_ir_pixel_is_list
                    set mir_ir_shape_known to yes
                end
                if mir_ir_channel_known then
                    if mir_ir_pixel_channels is not mir_ir_channel_count then
                        give back _mir_fail("image pixels must use a consistent channel count")
                    end
                else
                    set mir_ir_channel_count to mir_ir_pixel_channels
                    set mir_ir_channel_known to yes
                    if mir_ir_channel_count * mir_ir_width * mir_ir_height > MIR_MAX_SAMPLES then
                        give back _mir_fail("image must contain at most " + to_text(MIR_MAX_SAMPLES) + " samples")
                    end
                    if mir_ir_channel_count * mir_ir_width * mir_ir_height > mir_ir_limits.max_samples then
                        give back _mir_fail("image exceeds configured sample limit of " + to_text(mir_ir_limits.max_samples))
                    end
                    _mir_enforce_work(mir_ir_prior + mir_ir_channel_count * mir_ir_width * mir_ir_height * 2, mir_ir_limits, "image validation")
                end
                set mir_ir_x to mir_ir_x + 1
            end
            set mir_ir_y to mir_ir_y + 1
        end
        set mir_ir_pixels to []
        set mir_ir_y to 0
        while mir_ir_y < mir_ir_height
            set mir_ir_row to rows[mir_ir_y]
            set mir_ir_x to 0
            while mir_ir_x < mir_ir_width
                append("mir_ir_pixels", _mir_copy_pixel(mir_ir_row[mir_ir_x]))
                set mir_ir_x to mir_ir_x + 1
            end
            set mir_ir_y to mir_ir_y + 1
        end
        give back {
            width: mir_ir_width,
            height: mir_ir_height,
            pixels: mir_ir_pixels,
            all_whole: mir_ir_all_whole,
            channels: mir_ir_channel_count,
            validation_work: mir_ir_prior + mir_ir_channel_count * mir_ir_width * mir_ir_height * 2
        }
    end
    to _mir_helper_validate_image(image, limits, ignore_metadata)
        // Lightweight standalone validation for private helpers that may be
        // called in the middle of a public operation. Uses only mir_hv_*
        // scratch names so it cannot clobber caller state in this dialect.
        // Every cap (including defaults) and the validation scan itself are
        // charged so direct helper calls cannot bypass a caller budget.
        if is_list(image) then
            give back _mir_image_from_rows(image, limits, nothing)
        end
        if not is_record(image) then
            give back _mir_fail("image must be a record with width, height, and pixels, or a list of rows")
        end
        set mir_hv_has_width to _mir_record_has_field(image, "width")
        set mir_hv_has_height to _mir_record_has_field(image, "height")
        set mir_hv_has_pixels to _mir_record_has_field(image, "pixels")
        set mir_hv_has_data to _mir_record_has_field(image, "data")
        if not mir_hv_has_width then
            give back _mir_fail("image record needs a width field")
        end
        if not mir_hv_has_height then
            give back _mir_fail("image record needs a height field")
        end
        if not mir_hv_has_pixels and not mir_hv_has_data then
            give back _mir_fail("image record needs a pixels or data list")
        end
        if mir_hv_has_pixels and mir_hv_has_data then
            give back _mir_fail("image record cannot contain both pixels and data")
        end
        // Validate normalized metadata when present. Either field may appear
        // alone on a general image record (forged channels are ignored and
        // recomputed from pixels), but malformed flag types and inconsistent
        // normalized records must fail closed.
        set mir_hv_has_channels to _mir_record_has_field(image, "channels")
        set mir_hv_has_all_whole to _mir_record_has_field(image, "all_whole")
        if not _mir_image_shape_exact(image, mir_hv_has_pixels, mir_hv_has_data, mir_hv_has_channels, mir_hv_has_all_whole) then
            give back _mir_fail("image record contains an unknown field or too many fields")
        end
        set mir_hv_declared_channels to 0
        set mir_hv_declared_whole to no
        if mir_hv_has_channels then
            set mir_hv_declared_channels to _mir_limit_value(collections.field(image, "channels"), "image channel count", MIR_MAX_CHANNELS)
        end
        if mir_hv_has_all_whole then
            set mir_hv_declared_whole to collections.field(image, "all_whole")
            if not (mir_hv_declared_whole is yes or mir_hv_declared_whole is no) then
                give back _mir_fail("image all_whole flag must be yes or no")
            end
        end
        set mir_hv_limits to _mir_parse_limits(limits)
        set mir_hv_width to _mir_positive_int(collections.field(image, "width"), "image width")
        set mir_hv_height to _mir_positive_int(collections.field(image, "height"), "image height")
        if mir_hv_width * mir_hv_height > MIR_MAX_PIXELS then
            give back _mir_fail("image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        if mir_hv_width * mir_hv_height > mir_hv_limits.max_pixels then
            give back _mir_fail("image exceeds configured pixel limit of " + to_text(mir_hv_limits.max_pixels))
        end
        set mir_hv_raw to nothing
        if mir_hv_has_pixels then
            set mir_hv_raw to collections.field(image, "pixels")
        else
            set mir_hv_raw to collections.field(image, "data")
        end
        if not is_list(mir_hv_raw) then
            give back _mir_fail("image pixels must be a list")
        end
        if length(mir_hv_raw) is not mir_hv_width * mir_hv_height then
            if _mir_rows_have_shape_limited(mir_hv_raw, mir_hv_width, mir_hv_height, mir_hv_limits) then
                set mir_hv_row_image to _mir_image_from_rows(mir_hv_raw, mir_hv_limits, length(mir_hv_raw) * 2)
                set mir_hv_row_work to mir_hv_row_image.validation_work
                if mir_hv_has_all_whole and ignore_metadata is not yes then
                    if mir_hv_declared_whole is not mir_hv_row_image.all_whole then
                        give back _mir_fail("image all_whole flag must match its pixels")
                    end
                end
                if mir_hv_has_channels and ignore_metadata is not yes then
                    if mir_hv_declared_channels is not mir_hv_row_image.channels then
                        give back _mir_fail("image pixels must use a consistent channel count")
                    end
                end
                give back {
                    width: mir_hv_row_image.width,
                    height: mir_hv_row_image.height,
                    pixels: mir_hv_row_image.pixels,
                    all_whole: mir_hv_row_image.all_whole,
                    channels: mir_hv_row_image.channels,
                    validation_work: mir_hv_row_work
                }
            end
            give back _mir_fail("image pixels length must equal width times height")
        end
        set mir_hv_shape_known to no
        set mir_hv_shape_list to no
        set mir_hv_channel_known to no
        set mir_hv_channels to 0
        set mir_hv_all_whole to yes
        for each mir_hv_pixel in mir_hv_raw
            set mir_hv_details to _mir_pixel_details(mir_hv_pixel)
            set mir_hv_pixel_list to mir_hv_details[0]
            set mir_hv_pixel_channels to mir_hv_details[1]
            if not mir_hv_details[2] then
                set mir_hv_all_whole to no
            end
            if mir_hv_shape_known then
                if mir_hv_pixel_list is not mir_hv_shape_list then
                    give back _mir_fail("image pixels must either all be numbers or all be lists")
                end
            else
                set mir_hv_shape_list to mir_hv_pixel_list
                set mir_hv_shape_known to yes
            end
            if mir_hv_channel_known then
                if mir_hv_pixel_channels is not mir_hv_channels then
                    give back _mir_fail("image pixels must use a consistent channel count")
                end
            else
                set mir_hv_channels to mir_hv_pixel_channels
                set mir_hv_channel_known to yes
                if mir_hv_channels * mir_hv_width * mir_hv_height > MIR_MAX_SAMPLES then
                    give back _mir_fail("image must contain at most " + to_text(MIR_MAX_SAMPLES) + " samples")
                end
                if mir_hv_channels * mir_hv_width * mir_hv_height > mir_hv_limits.max_samples then
                    give back _mir_fail("image exceeds configured sample limit of " + to_text(mir_hv_limits.max_samples))
                end
                _mir_enforce_work(mir_hv_channels * mir_hv_width * mir_hv_height * 2, mir_hv_limits, "image validation")
            end
        end
        if mir_hv_has_all_whole and ignore_metadata is not yes then
            if mir_hv_declared_whole is not mir_hv_all_whole then
                give back _mir_fail("image all_whole flag must match its pixels")
            end
        end
        if mir_hv_has_channels and ignore_metadata is not yes then
            if mir_hv_declared_channels is not mir_hv_channels then
                give back _mir_fail("image pixels must use a consistent channel count")
            end
        end
        set mir_hv_pixels to []
        for each mir_hv_pixel in mir_hv_raw
            append("mir_hv_pixels", _mir_copy_pixel(mir_hv_pixel))
        end
        give back {
            width: mir_hv_width,
            height: mir_hv_height,
            pixels: mir_hv_pixels,
            all_whole: mir_hv_all_whole,
            channels: mir_hv_channels,
            validation_work: mir_hv_channels * mir_hv_width * mir_hv_height * 2
        }
    end
    to _mir_guard_normalized_image(image, limits)
        // Full-verify path for helpers that expect an already-normalized
        // image. Direct callers can forge all_whole, channels, or corrupt
        // samples beyond the first pixel, so verify every pixel and return a
        // detached record instead of trusting metadata. The trailing limits
        // argument is parsed and charged against the caller's/default work
        // budget instead of a hard-coded MIR_MAX_WORK bypass.
        if not is_record(image) then
            give back _mir_fail("image must be a normalized record with width, height, pixels, channels, and all_whole")
        end
        if _mir_record_has_field(image, "data") then
            give back _mir_fail("image record contains an unknown field")
        end
        if not _mir_record_has_field(image, "width") then
            give back _mir_fail("image is missing normalized field width")
        end
        if not _mir_record_has_field(image, "height") then
            give back _mir_fail("image is missing normalized field height")
        end
        if not _mir_record_has_field(image, "pixels") then
            give back _mir_fail("image is missing normalized field pixels")
        end
        set mir_gn_has_channels to _mir_record_has_field(image, "channels")
        set mir_gn_has_all_whole to _mir_record_has_field(image, "all_whole")
        // Reconstruct the exact record implied by the present normalized
        // fields and compare with equality. Any extra/unknown field fails
        // here without enumerating keys(), even when another field is also
        // missing. Payload fields reuse the same fetched references, so a
        // matching shape compares them by O(1) identity and never walks the
        // attacker-controlled pixels list.
        if mir_gn_has_channels and mir_gn_has_all_whole then
            set mir_gn_canonical to {width: image.width, height: image.height, pixels: image.pixels, channels: image.channels, all_whole: image.all_whole}
        else if mir_gn_has_channels then
            set mir_gn_canonical to {width: image.width, height: image.height, pixels: image.pixels, channels: image.channels}
        else if mir_gn_has_all_whole then
            set mir_gn_canonical to {width: image.width, height: image.height, pixels: image.pixels, all_whole: image.all_whole}
        else
            set mir_gn_canonical to {width: image.width, height: image.height, pixels: image.pixels}
        end
        if not (image is mir_gn_canonical) then
            give back _mir_fail("image record contains an unknown field or too many fields")
        end
        if not mir_gn_has_channels then
            give back _mir_fail("image is missing normalized field channels")
        end
        if not mir_gn_has_all_whole then
            give back _mir_fail("image is missing normalized field all_whole")
        end
        set mir_gn_limits to _mir_parse_limits(limits)
        set mir_gn_checked to _mir_helper_validate_image(image, mir_gn_limits)
        set mir_gn_details to _mir_pixel_details(mir_gn_checked.pixels[0])
        give back {
            width: mir_gn_checked.width,
            height: mir_gn_checked.height,
            pixels: mir_gn_checked.pixels,
            channels: mir_gn_checked.channels,
            all_whole: mir_gn_checked.all_whole,
            validation_work: mir_gn_checked.validation_work,
            first_is_list: mir_gn_details[0]
        }
    end
    to _mir_background_against_channels(channels, background)
        // Validate a background pixel against a channel count that the caller
        // has already derived from a fully validated image. This keeps the
        // background contract identical without a second full image scan.
        if not is_number(channels) or not _mir_is_finite(channels) or not _mir_is_whole(channels) then
            give back _mir_fail("rotation requires a validated channel count")
        end
        if channels < 1 or channels > MIR_MAX_CHANNELS then
            give back _mir_fail("rotation requires a validated channel count")
        end
        if background is nothing then
            give back nothing
        end
        if not _mir_pixel_is_valid(background) then
            give back _mir_fail("rotation background must be a number or a non-empty list of finite numbers within the magnitude cap")
        end
        if _mir_pixel_width(background) is not channels then
            give back _mir_fail("rotation background must match the image channel count")
        end
        if not _mir_pixel_in_range(background) then
            give back _mir_fail("rotation background channels must have magnitude at most " + to_text(MIR_MAX_SAMPLE_MAGNITUDE))
        end
        give back _mir_copy_pixel(background)
    end
    to _mir_background_for_trusted(image, background, limits)
        // Direct callers can reach this helper, so guard the record exactly
        // once against the caller/default limits, then validate only the
        // background against the derived channel count. No second full image
        // scan is performed and the validation work is charged to limits.
        set mir_bg_guard to _mir_guard_normalized_image(image, limits)
        give back _mir_background_against_channels(mir_bg_guard.channels, background)
    end
    to _mir_background_for_validated(image, background, limits)
        // Even "validated" helper entry points are reachable with arbitrary
        // records, so validate the whole image exactly once, then inspect only
        // the background against the freshly derived channel count.
        set mir_bfv_image to _mir_helper_validate_image(image, limits, yes)
        give back _mir_background_against_channels(mir_bfv_image.channels, background)
    end
    to _mir_validate_background(image, background, limits)
        // Validate the image itself first so direct helper calls fail closed
        // with a package error instead of indexing a malformed image.
        give back _mir_background_for_validated(image, background, limits)
    end
    to _mir_copy_image(image, limits)
        // The validation helper already returns detached pixel storage, so
        // avoid a third full copy pass beyond validation and copy.
        set mir_ci_image to _mir_helper_validate_image(image, limits)
        give back {width: mir_ci_image.width, height: mir_ci_image.height, pixels: mir_ci_image.pixels}
    end
    to _mir_channel_count(image, limits)
        set mir_cc_image to _mir_helper_validate_image(image, limits)
        give back mir_cc_image.channels
    end
    to _mir_validate_pixels(raw, width, height, limits)
        set mir_vp_width to _mir_positive_int(width, "image width")
        set mir_vp_height to _mir_positive_int(height, "image height")
        set mir_vp_limits to _mir_parse_limits(limits)
        if not is_list(raw) then
            give back _mir_fail("image pixels must be a list")
        end
        if mir_vp_width * mir_vp_height > MIR_MAX_PIXELS then
            give back _mir_fail("image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        if mir_vp_width * mir_vp_height > mir_vp_limits.max_pixels then
            give back _mir_fail("image exceeds configured pixel limit of " + to_text(mir_vp_limits.max_pixels))
        end
        if length(raw) is not mir_vp_width * mir_vp_height then
            give back _mir_fail("image pixels length must equal width times height")
        end
        set mir_vp_channel_count to 0
        set mir_vp_channel_known to no
        set mir_vp_shape_known to no
        set mir_vp_shape_is_list to no
        set mir_vp_all_whole to yes
        for each mir_vp_pixel in raw
            set mir_vp_details to _mir_pixel_details(mir_vp_pixel)
            set mir_vp_pixel_is_list to mir_vp_details[0]
            set mir_vp_pixel_channels to mir_vp_details[1]
            if not mir_vp_details[2] then
                set mir_vp_all_whole to no
            end
            if mir_vp_shape_known then
                if mir_vp_pixel_is_list is not mir_vp_shape_is_list then
                    give back _mir_fail("image pixels must either all be numbers or all be lists")
                end
            else
                set mir_vp_shape_is_list to mir_vp_pixel_is_list
                set mir_vp_shape_known to yes
            end
            if mir_vp_channel_known then
                if mir_vp_pixel_channels is not mir_vp_channel_count then
                    give back _mir_fail("image pixels must use a consistent channel count")
                end
            else
                set mir_vp_channel_count to mir_vp_pixel_channels
                set mir_vp_channel_known to yes
                if mir_vp_channel_count * mir_vp_width * mir_vp_height > MIR_MAX_SAMPLES then
                    give back _mir_fail("image must contain at most " + to_text(MIR_MAX_SAMPLES) + " samples")
                end
                if mir_vp_channel_count * mir_vp_width * mir_vp_height > mir_vp_limits.max_samples then
                    give back _mir_fail("image exceeds configured sample limit of " + to_text(mir_vp_limits.max_samples))
                end
                _mir_enforce_work(mir_vp_channel_count * mir_vp_width * mir_vp_height * 2, mir_vp_limits, "image validation")
            end
        end
        set mir_vp_pixels_copy to []
        for each mir_vp_pixel in raw
            append("mir_vp_pixels_copy", _mir_copy_pixel(mir_vp_pixel))
        end
        give back {
            width: mir_vp_width,
            height: mir_vp_height,
            pixels: mir_vp_pixels_copy,
            all_whole: mir_vp_all_whole,
            channels: mir_vp_channel_count,
            validation_work: mir_vp_channel_count * mir_vp_width * mir_vp_height * 2
        }
    end
    to _mir_normalize(image, limits)
        if is_record(image) then
            set mir_nm_has_width to _mir_record_has_field(image, "width")
            set mir_nm_has_height to _mir_record_has_field(image, "height")
            set mir_nm_has_pixels to _mir_record_has_field(image, "pixels")
            set mir_nm_has_data to _mir_record_has_field(image, "data")
            if not mir_nm_has_width then
                give back _mir_fail("image record needs a width field")
            end
            if not mir_nm_has_height then
                give back _mir_fail("image record needs a height field")
            end
            if not mir_nm_has_pixels and not mir_nm_has_data then
                give back _mir_fail("image record needs a pixels or data list")
            end
            if mir_nm_has_pixels and mir_nm_has_data then
                give back _mir_fail("image record cannot contain both pixels and data")
            end
            set mir_nm_has_channels to _mir_record_has_field(image, "channels")
            set mir_nm_has_all_whole to _mir_record_has_field(image, "all_whole")
            if not _mir_image_shape_exact(image, mir_nm_has_pixels, mir_nm_has_data, mir_nm_has_channels, mir_nm_has_all_whole) then
                give back _mir_fail("image record contains an unknown field or too many fields")
            end
            set mir_nm_width to _mir_positive_int(collections.field(image, "width"), "image width")
            set mir_nm_height to _mir_positive_int(collections.field(image, "height"), "image height")
            if mir_nm_width * mir_nm_height > MIR_MAX_PIXELS then
                give back _mir_fail("image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
            end
            set mir_nm_limits to _mir_parse_limits(limits)
            if mir_nm_width * mir_nm_height > mir_nm_limits.max_pixels then
                give back _mir_fail("image exceeds configured pixel limit of " + to_text(mir_nm_limits.max_pixels))
            end
            set mir_nm_raw to nothing
            if mir_nm_has_pixels then
                set mir_nm_raw to collections.field(image, "pixels")
            else
                set mir_nm_raw to collections.field(image, "data")
            end
            if not is_list(mir_nm_raw) then
                give back _mir_fail("image pixels must be a list")
            end
            set mir_nm_declared_channels to 0
            set mir_nm_declared_whole to no
            if mir_nm_has_channels then
                set mir_nm_declared_channels to _mir_limit_value(collections.field(image, "channels"), "image channel count", MIR_MAX_CHANNELS)
            end
            if mir_nm_has_all_whole then
                set mir_nm_declared_whole to collections.field(image, "all_whole")
                if not (mir_nm_declared_whole is yes or mir_nm_declared_whole is no) then
                    give back _mir_fail("image all_whole flag must be yes or no")
                end
            end
            set mir_nm_norm_result to nothing
            if length(mir_nm_raw) is not mir_nm_width * mir_nm_height then
                if not _mir_rows_have_shape_limited(mir_nm_raw, mir_nm_width, mir_nm_height, mir_nm_limits) then
                    give back _mir_fail("image pixels length must equal width times height")
                end
                set mir_nm_row_image to _mir_image_from_rows(mir_nm_raw, mir_nm_limits, length(mir_nm_raw) * 2)
                set mir_nm_norm_result to {
                    width: mir_nm_row_image.width,
                    height: mir_nm_row_image.height,
                    pixels: mir_nm_row_image.pixels,
                    all_whole: mir_nm_row_image.all_whole,
                    channels: mir_nm_row_image.channels,
                    validation_work: mir_nm_row_image.validation_work
                }
            else
                // Flat pixels win deterministically whenever the outer length
                // matches width * height. Consequently a width-one record whose
                // outer length also matches height is interpreted as flat
                // list-pixel data (for example [[7], [8]]) rather than rows;
                // callers with intended scalar row-form data can pass a top-
                // level list of rows or a flat scalar pixels list.
                set mir_nm_norm_result to _mir_validate_pixels(mir_nm_raw, mir_nm_width, mir_nm_height, mir_nm_limits)
            end
            if mir_nm_has_all_whole then
                if mir_nm_declared_whole is not mir_nm_norm_result.all_whole then
                    give back _mir_fail("image all_whole flag must match its pixels")
                end
            end
            if mir_nm_has_channels then
                if mir_nm_declared_channels is not mir_nm_norm_result.channels then
                    give back _mir_fail("image pixels must use a consistent channel count")
                end
            end
            give back mir_nm_norm_result
        end
        if is_list(image) then
            give back _mir_image_from_rows(image, limits, nothing)
        end
        give back _mir_fail("image must be a record with width, height, and pixels, or a list of rows")
        give back nothing
    end
    // Rotation extents are computed with exact upward ceiling. Quadrant
    // angles are snapped before trig and use exact sine/cosine assignments, so
    // no downward tolerance is needed or safe: a representable extent just
    // above an integer must keep its ceiling to avoid clipping a row/column.
    to _mir_ceil_extent(value)
        if not is_number(value) then
            give back _mir_fail("rotation extent must be a number")
        end
        if not _mir_is_finite(value) then
            give back _mir_fail("rotation extent must be a finite number")
        end
        if value < 0 then
            give back _mir_fail("rotation extent must not be negative")
        end
        set mir_ce_extent to math.ceil(value)
        if not _mir_is_finite(mir_ce_extent) then
            give back _mir_fail("rotation extent must remain finite")
        end
        give back mir_ce_extent
    end
    to _mir_ceil_rotated_extent(width, height, extent)
        if not _mir_is_finite(width) or not _mir_is_finite(height) then
            give back _mir_fail("rotation extent source dimensions must be finite numbers")
        end
        if width < 1 or height < 1 then
            give back _mir_fail("rotation extent source dimensions must be positive")
        end
        if not is_number(extent) then
            give back _mir_fail("rotation extent must be a number")
        end
        if not _mir_is_finite(extent) then
            give back _mir_fail("rotation extent must be a finite number")
        end
        if extent < 0 then
            give back _mir_fail("rotation extent must not be negative")
        end
        set mir_cre_scale to width + height
        set mir_cre_bound to extent + mir_cre_scale * MIR_EXTENT_ROUNDING_SLACK
        // Cauchy-Schwarz bounds every rotated extent by the source diagonal
        // sqrt(width^2 + height^2). When that diagonal is exactly an integer,
        // cap the conservative bound there so exact rational angles such as
        // 3-4-5 and 5-12-13 keep their true integer extents without a phantom
        // row or column, while all other inputs retain upward rounding slack.
        set mir_cre_diag_sq to width * width + height * height
        set mir_cre_diag to math.sqrt(mir_cre_diag_sq)
        if _mir_is_whole(mir_cre_diag) and mir_cre_diag * mir_cre_diag is mir_cre_diag_sq then
            if mir_cre_bound > mir_cre_diag then
                set mir_cre_bound to mir_cre_diag
            end
        end
        give back _mir_ceil_extent(mir_cre_bound)
    end
    to _mir_all_whole(image, limits)
        // Normalize first so malformed direct-helper inputs fail with a
        // package-prefixed validation error instead of indexing blindly.
        set mir_aw_image to _mir_helper_validate_image(image, limits)
        give back collections.field(mir_aw_image, "all_whole")
    end
    to _mir_image_whole(image, limits)
        // Validation records carry the whole-number result; normalizing also
        // protects direct callers supplying malformed records with this field.
        set mir_iw_image to _mir_helper_validate_image(image, limits)
        give back collections.field(mir_iw_image, "all_whole")
    end
    to _mir_pixel_values(pixel)
        if is_list(pixel) then
            give back pixel
        end
        give back [pixel]
    end
    to _mir_source_coord(index, source_size, target_size)
        if not _mir_is_finite(index) or not _mir_is_finite(source_size) or not _mir_is_finite(target_size) then
            give back _mir_fail("source coordinate inputs must be finite numbers")
        end
        if not _mir_is_whole(index) or not _mir_is_whole(source_size) or not _mir_is_whole(target_size) then
            give back _mir_fail("source coordinate inputs must be whole numbers")
        end
        if index < 0 then
            give back _mir_fail("source coordinate index must not be negative")
        end
        if source_size < 1 or target_size < 1 then
            give back _mir_fail("source coordinate sizes must be positive")
        end
        if source_size > MIR_MAX_DIMENSION or target_size > MIR_MAX_DIMENSION then
            give back _mir_fail("source coordinate sizes must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        if index >= target_size then
            give back _mir_fail("source coordinate index must be less than the target size")
        end
        set mir_sc_coord to (index + 0.5) * source_size / target_size - 0.5
        if not _mir_is_finite(mir_sc_coord) then
            give back _mir_fail("source coordinate must remain finite")
        end
        if mir_sc_coord < 0 then
            set mir_sc_coord to 0
        end
        if mir_sc_coord > source_size - 1 then
            set mir_sc_coord to source_size - 1
        end
        give back mir_sc_coord
    end
    to _mir_clamp_sample(value)
        if not _mir_is_finite(value) then
            give back _mir_fail("resampled pixel channels must be finite numbers")
        end
        if value > MIR_MAX_SAMPLE_MAGNITUDE then
            give back MIR_MAX_SAMPLE_MAGNITUDE
        end
        if value < 0 - MIR_MAX_SAMPLE_MAGNITUDE then
            give back 0 - MIR_MAX_SAMPLE_MAGNITUDE
        end
        give back value
    end
    to _mir_build_pixel(values, template, should_round)
        if not is_list(values) or length(values) is 0 then
            give back _mir_fail("pixel builder requires a non-empty list of finite channel values")
        end
        if length(values) > MIR_MAX_CHANNELS then
            give back _mir_fail("pixel builder values must use at most " + to_text(MIR_MAX_CHANNELS) + " channels")
        end
        if not (should_round is yes or should_round is no) then
            give back _mir_fail("pixel rounding flag must be yes or no")
        end
        set mir_bpd_template_details to _mir_pixel_details(template)
        if mir_bpd_template_details[0] then
            if mir_bpd_template_details[1] is not length(values) then
                give back _mir_fail("pixel builder values must match the template channel count")
            end
        else
            if length(values) is not 1 then
                give back _mir_fail("scalar pixel builder requires exactly one value")
            end
        end
        for each mir_bpd_value in values
            if not _mir_is_finite(mir_bpd_value) then
                give back _mir_fail("pixel builder values must be finite numbers")
            end
        end
        if mir_bpd_template_details[0] then
            set mir_bpd_out to []
            for each mir_bpd_value in values
                if should_round then
                    set mir_bpd_built to math.round(mir_bpd_value)
                else
                    set mir_bpd_built to mir_bpd_value
                end
                append("mir_bpd_out", _mir_clamp_sample(mir_bpd_built))
            end
            give back mir_bpd_out
        end
        if should_round then
            give back _mir_clamp_sample(math.round(values[0]))
        end
        give back _mir_clamp_sample(values[0])
    end
    to _mir_interpolate_pixels(p00, p10, p01, p11, fx, fy, should_round, channels)
        if not _mir_is_finite(fx) or not _mir_is_finite(fy) then
            give back _mir_fail("bilinear weights must be finite numbers")
        end
        if fx < 0 or fx > 1 or fy < 0 or fy > 1 then
            give back _mir_fail("bilinear weights must be between 0 and 1")
        end
        if not (should_round is yes or should_round is no) then
            give back _mir_fail("bilinear rounding flag must be yes or no")
        end
        if not is_number(channels) or not _mir_is_finite(channels) or not _mir_is_whole(channels) then
            give back _mir_fail("bilinear sampling requires a validated channel count")
        end
        if channels < 1 or channels > MIR_MAX_CHANNELS then
            give back _mir_fail("bilinear sampling requires a validated channel count")
        end
        set mir_ip_d00 to _mir_pixel_details(p00)
        set mir_ip_d10 to _mir_pixel_details(p10)
        set mir_ip_d01 to _mir_pixel_details(p01)
        set mir_ip_d11 to _mir_pixel_details(p11)
        if mir_ip_d00[1] is not channels or mir_ip_d10[1] is not channels or mir_ip_d01[1] is not channels or mir_ip_d11[1] is not channels then
            give back _mir_fail("image pixels must use a consistent channel count")
        end
        if mir_ip_d00[0] is not mir_ip_d10[0] or mir_ip_d00[0] is not mir_ip_d01[0] or mir_ip_d00[0] is not mir_ip_d11[0] then
            give back _mir_fail("image pixels must either all be numbers or all be lists")
        end
        set mir_ip_v00 to _mir_pixel_values(p00)
        set mir_ip_v10 to _mir_pixel_values(p10)
        set mir_ip_v01 to _mir_pixel_values(p01)
        set mir_ip_v11 to _mir_pixel_values(p11)
        set mir_ip_out to []
        set mir_ip_index to 0
        while mir_ip_index < length(mir_ip_v00)
            set mir_ip_top to mir_ip_v00[mir_ip_index] * (1 - fx) + mir_ip_v10[mir_ip_index] * fx
            set mir_ip_bottom to mir_ip_v01[mir_ip_index] * (1 - fx) + mir_ip_v11[mir_ip_index] * fx
            set mir_ip_value to mir_ip_top * (1 - fy) + mir_ip_bottom * fy
            append("mir_ip_out", mir_ip_value)
            set mir_ip_index to mir_ip_index + 1
        end
        give back _mir_build_pixel(mir_ip_out, p00, should_round)
    end
    to _mir_bilinear_sample_validated(image, source_x, source_y, should_round, limits)
        // This entry point is reachable directly, so a record claiming to be
        // "validated" is not trusted. Fully validate shape, samples, limits,
        // and work before reading any neighborhood pixel.
        set mir_bsv_bp_image to _mir_helper_validate_image(image, limits)
        if not is_number(source_x) or not _mir_is_finite(source_x) then
            give back _mir_fail("bilinear source coordinates must be finite numbers")
        end
        if not is_number(source_y) or not _mir_is_finite(source_y) then
            give back _mir_fail("bilinear source coordinates must be finite numbers")
        end
        if not (should_round is yes or should_round is no) then
            give back _mir_fail("bilinear rounding flag must be yes or no")
        end
        // Direct helper callers must also pay the per-output-pixel base and
        // interpolation/output channel work, not only the source validation
        // scan, matching the public resize_bilinear charge exactly.
        _mir_enforce_work(mir_bsv_bp_image.validation_work + MIR_OUTPUT_PIXEL_BASE_WORK + mir_bsv_bp_image.channels * MIR_BILINEAR_CHANNEL_WORK, limits, "bilinear sample")
        set mir_bsv_bp_width to mir_bsv_bp_image.width
        set mir_bsv_bp_height to mir_bsv_bp_image.height
        set mir_bsv_x0 to math.floor(source_x)
        set mir_bsv_y0 to math.floor(source_y)
        set mir_bsv_x1 to mir_bsv_x0 + 1
        set mir_bsv_y1 to mir_bsv_y0 + 1
        if mir_bsv_x0 < 0 then
            set mir_bsv_x0 to 0
        end
        if mir_bsv_y0 < 0 then
            set mir_bsv_y0 to 0
        end
        if mir_bsv_x0 > mir_bsv_bp_image.width - 1 then
            set mir_bsv_x0 to mir_bsv_bp_image.width - 1
        end
        if mir_bsv_y0 > mir_bsv_bp_image.height - 1 then
            set mir_bsv_y0 to mir_bsv_bp_image.height - 1
        end
        if mir_bsv_x1 < 0 then
            set mir_bsv_x1 to 0
        end
        if mir_bsv_y1 < 0 then
            set mir_bsv_y1 to 0
        end
        if mir_bsv_x1 > mir_bsv_bp_image.width - 1 then
            set mir_bsv_x1 to mir_bsv_bp_image.width - 1
        end
        if mir_bsv_y1 > mir_bsv_bp_image.height - 1 then
            set mir_bsv_y1 to mir_bsv_bp_image.height - 1
        end
        set mir_bsv_fx to source_x - mir_bsv_x0
        set mir_bsv_fy to source_y - mir_bsv_y0
        if mir_bsv_fx < 0 then
            set mir_bsv_fx to 0
        end
        if mir_bsv_fx > 1 then
            set mir_bsv_fx to 1
        end
        if mir_bsv_fy < 0 then
            set mir_bsv_fy to 0
        end
        if mir_bsv_fy > 1 then
            set mir_bsv_fy to 1
        end
        set mir_bsv_p00 to mir_bsv_bp_image.pixels[mir_bsv_y0 * mir_bsv_bp_image.width + mir_bsv_x0]
        set mir_bsv_p10 to mir_bsv_bp_image.pixels[mir_bsv_y0 * mir_bsv_bp_image.width + mir_bsv_x1]
        set mir_bsv_p01 to mir_bsv_bp_image.pixels[mir_bsv_y1 * mir_bsv_bp_image.width + mir_bsv_x0]
        set mir_bsv_p11 to mir_bsv_bp_image.pixels[mir_bsv_y1 * mir_bsv_bp_image.width + mir_bsv_x1]
        give back _mir_interpolate_pixels(mir_bsv_p00, mir_bsv_p10, mir_bsv_p01, mir_bsv_p11, mir_bsv_fx, mir_bsv_fy, should_round, mir_bsv_bp_image.channels)
    end
    to _mir_bilinear_sample(image, source_x, source_y, should_round, limits)
        // Direct helper entry point: fully validate the image and limits first
        // so forged metadata or off-neighborhood corruption fails closed.
        give back _mir_bilinear_sample_validated(image, source_x, source_y, should_round, limits)
    end
    to _mir_bilinear_pixel(image, source_x, source_y, should_round, limits)
        // Fully validate the whole image (shape, channel consistency,
        // magnitude, hard and configured caps, and validation work) before
        // reading any neighborhood sample. Off-neighborhood corruption must
        // not be ignorable just because the four sampled neighbors look good.
        give back _mir_bilinear_sample_validated(image, source_x, source_y, should_round, limits)
    end
    to _mir_blank_against_channels(channels, first_is_list, background)
        // Shared blank-pixel derivation for callers that already validated the
        // image. Channels and pixel shape come from that validation, so this
        // helper never re-scans the image. Validate the shape flag because
        // direct callers can reach this helper with arbitrary values.
        if not (first_is_list is yes or first_is_list is no) then
            give back _mir_fail("pixel shape flag must be yes or no")
        end
        set mir_ba_bg to _mir_background_against_channels(channels, background)
        if mir_ba_bg is not nothing then
            if first_is_list then
                if is_list(mir_ba_bg) then
                    give back _mir_copy_pixel(mir_ba_bg)
                end
                give back [mir_ba_bg]
            end
            if is_list(mir_ba_bg) then
                give back mir_ba_bg[0]
            end
            give back mir_ba_bg
        end
        if not first_is_list then
            give back 0
        end
        set mir_ba_out to []
        set mir_ba_index to 0
        while mir_ba_index < channels
            append("mir_ba_out", 0)
            set mir_ba_index to mir_ba_index + 1
        end
        give back mir_ba_out
    end
    to _mir_blank_for_trusted(image, background, limits)
        // The image must already be normalized/validated by the caller. Guard
        // it exactly once against the caller/default limits, then derive the
        // blank pixel from that validated metadata so free rotation performs
        // one full image scan charged to the work budget.
        set mir_bt_guard to _mir_guard_normalized_image(image, limits)
        give back _mir_blank_against_channels(mir_bt_guard.channels, mir_bt_guard.first_is_list, background)
    end
    to _mir_blank_for_validated(image, background, limits)
        // Never trust raw image fields here: malformed direct calls must fail
        // with a package error instead of hitting a host indexing error. The
        // image is validated exactly once and its metadata feeds the blank.
        set mir_bv_blank_image to _mir_helper_validate_image(image, limits, yes)
        set mir_bv_blank_details to _mir_pixel_details(mir_bv_blank_image.pixels[0])
        give back _mir_blank_against_channels(mir_bv_blank_image.channels, mir_bv_blank_details[0], background)
    end
    to _mir_blank_pixel(image, background, limits)
        give back _mir_blank_for_validated(image, background, limits)
    end
    to _mir_rotate_turns_valid(turns)
        if not is_number(turns) then
            give back _mir_fail("turns must be an integer from 0 to 3")
        end
        if not _mir_is_finite(turns) then
            give back _mir_fail("turns must be an integer from 0 to 3")
        end
        if not _mir_is_whole(turns) then
            give back _mir_fail("turns must be an integer from 0 to 3")
        end
        if turns < 0 or turns > 3 then
            give back _mir_fail("turns must be an integer from 0 to 3")
        end
        give back math.floor(turns)
    end
    to _mir_rotate_exact_trusted(image, turns, limits, expand, background)
        // Every direct helper caller is validated here: forged "normalized"
        // records, malformed turns/expand flags, bad backgrounds, bad work
        // limits, and corrupt pixels all fail closed with a package error.
        set mir_rx_limits to _mir_parse_limits(limits)
        set mir_rx_turns to _mir_rotate_turns_valid(turns)
        set mir_rx_expand to yes
        if expand is not nothing then
            if not (expand is yes or expand is no) then
                give back _mir_fail("expand must be yes or no")
            end
            set mir_rx_expand to expand
        end
        set mir_rx_image to _mir_helper_validate_image(image, mir_rx_limits)
        // The validated image supplies the channel count; validate the
        // background against it without scanning the image again.
        set mir_rx_bg to _mir_background_against_channels(mir_rx_image.channels, background)
        set mir_rx_channels to mir_rx_image.channels
        set mir_rx_validation_work to mir_rx_image.validation_work
        set mir_rx_src_width to mir_rx_image.width
        set mir_rx_src_height to mir_rx_image.height
        set mir_rx_dst_width to mir_rx_src_width
        set mir_rx_dst_height to mir_rx_src_height
        if (mir_rx_turns is 1 or mir_rx_turns is 3) and mir_rx_expand then
            set mir_rx_dst_width to mir_rx_src_height
            set mir_rx_dst_height to mir_rx_src_width
        end
        _mir_enforce_work(mir_rx_validation_work + mir_rx_channels * mir_rx_dst_width * mir_rx_dst_height * 5, mir_rx_limits, "rotated image")
        if mir_rx_turns is 0 then
            set mir_rx_copy_pixels to []
            for each mir_rx_copy_pixel in mir_rx_image.pixels
                append("mir_rx_copy_pixels", _mir_copy_pixel(mir_rx_copy_pixel))
            end
            give back {width: mir_rx_dst_width, height: mir_rx_dst_height, pixels: mir_rx_copy_pixels}
        end
        // expand=no with a quarter turn keeps the source canvas and center-crops
        // the exact expanded rotation around the shared centre, filling exposed
        // samples with background. Integer pixel remapping is used directly so
        // odd/even canvas differences never introduce half-pixel bilinear
        // samples that would blur or drop coverage.
        if (mir_rx_turns is 1 or mir_rx_turns is 3) and not mir_rx_expand then
            set mir_rx_first_is_list to _mir_pixel_details(mir_rx_image.pixels[0])[0]
            set mir_rx_blank to _mir_blank_against_channels(mir_rx_image.channels, mir_rx_first_is_list, background)
            set mir_rx_exp_width to mir_rx_src_height
            set mir_rx_exp_height to mir_rx_src_width
            set mir_rx_off_x to math.floor((mir_rx_exp_width - mir_rx_dst_width) / 2)
            set mir_rx_off_y to math.floor((mir_rx_exp_height - mir_rx_dst_height) / 2)
            set mir_rx_pixels to []
            set mir_rx_dy to 0
            while mir_rx_dy < mir_rx_dst_height
                set mir_rx_dx to 0
                while mir_rx_dx < mir_rx_dst_width
                    set mir_rx_ex to mir_rx_dx + mir_rx_off_x
                    set mir_rx_ey to mir_rx_dy + mir_rx_off_y
                    if mir_rx_ex < 0 or mir_rx_ey < 0 or mir_rx_ex > mir_rx_exp_width - 1 or mir_rx_ey > mir_rx_exp_height - 1 then
                        append("mir_rx_pixels", _mir_copy_pixel(mir_rx_blank))
                    else
                        set mir_rx_sx to 0
                        set mir_rx_sy to 0
                        if mir_rx_turns is 1 then
                            set mir_rx_sx to mir_rx_ey
                            set mir_rx_sy to mir_rx_src_height - 1 - mir_rx_ex
                        else
                            set mir_rx_sx to mir_rx_src_width - 1 - mir_rx_ey
                            set mir_rx_sy to mir_rx_ex
                        end
                        set mir_rx_pixel to mir_rx_image.pixels[mir_rx_sy * mir_rx_src_width + mir_rx_sx]
                        append("mir_rx_pixels", _mir_copy_pixel(mir_rx_pixel))
                    end
                    set mir_rx_dx to mir_rx_dx + 1
                end
                set mir_rx_dy to mir_rx_dy + 1
            end
            give back {width: mir_rx_dst_width, height: mir_rx_dst_height, pixels: mir_rx_pixels}
        end
        set mir_rx_pixels to []
        set mir_rx_dy to 0
        while mir_rx_dy < mir_rx_dst_height
            set mir_rx_dx to 0
            while mir_rx_dx < mir_rx_dst_width
                set mir_rx_sx to 0
                set mir_rx_sy to 0
                if mir_rx_turns is 1 then
                    set mir_rx_sx to mir_rx_dy
                    set mir_rx_sy to mir_rx_src_height - 1 - mir_rx_dx
                else if mir_rx_turns is 2 then
                    set mir_rx_sx to mir_rx_src_width - 1 - mir_rx_dx
                    set mir_rx_sy to mir_rx_src_height - 1 - mir_rx_dy
                else
                    set mir_rx_sx to mir_rx_src_width - 1 - mir_rx_dy
                    set mir_rx_sy to mir_rx_dx
                end
                set mir_rx_pixel to mir_rx_image.pixels[mir_rx_sy * mir_rx_src_width + mir_rx_sx]
                append("mir_rx_pixels", _mir_copy_pixel(mir_rx_pixel))
                set mir_rx_dx to mir_rx_dx + 1
            end
            set mir_rx_dy to mir_rx_dy + 1
        end
        give back {width: mir_rx_dst_width, height: mir_rx_dst_height, pixels: mir_rx_pixels}
    end
    to _mir_rotate_exact_validated(image, turns, limits, expand, background)
        // Direct callers may pass unvalidated records; the trusted core now
        // performs validation itself (one scan, charged by the validator).
        give back _mir_rotate_exact_trusted(image, turns, limits, expand, background)
    end
    to _mir_rotate_exact_core(image, turns, limits, expand, background)
        // Direct private-helper callers bypass public dispatch, so the
        // validated entry point normalizes and charges validation itself.
        give back _mir_rotate_exact_validated(image, turns, limits, expand, background)
    end
    to _mir_rotate_exact_normalized(image, turns, limits, expand, background)
        // The core validates and normalizes its own inputs so direct callers
        // of any rotation helper cannot bypass image checks.
        give back _mir_rotate_exact_core(image, turns, limits, expand, background)
    end
    to _mir_rotate_exact(image, turns, limits, expand, background)
        give back _mir_rotate_exact_normalized(image, turns, limits, expand, background)
    end
    to _mir_normalize_angle(degrees)
        if not is_number(degrees) then
            give back _mir_fail("angle must be a number")
        end
        if not _mir_is_finite(degrees) then
            give back _mir_fail("angle must be a finite number")
        end
        // Normalize with bounded arithmetic: host remainder semantics may be
        // either sign for negative inputs, but one adjustment must land in
        // [0, 360). Anything else is rejected instead of spinning in loops.
        set mir_na_angle to degrees % 360
        if not _mir_is_finite(mir_na_angle) then
            give back _mir_fail("angle normalization must remain finite")
        end
        if mir_na_angle < 0 then
            set mir_na_angle to mir_na_angle + 360
        end
        if mir_na_angle >= 360 then
            set mir_na_angle to mir_na_angle - 360
        end
        if not _mir_is_finite(mir_na_angle) then
            give back _mir_fail("angle normalization must remain finite")
        end
        if mir_na_angle < 0 or mir_na_angle >= 360 then
            give back _mir_fail("angle normalization must stay between 0 and 360 degrees")
        end
        if mir_na_angle is 0 then
            set mir_na_angle to 0
        end
        give back mir_na_angle
    end
    to _mir_snap_quadrant_angle(angle)
        if not is_number(angle) then
            give back _mir_fail("angle must be a number")
        end
        if not _mir_is_finite(angle) then
            give back _mir_fail("angle must be a finite number")
        end
        set mir_sq_snap_angle to angle
        if mir_sq_snap_angle < 0 or mir_sq_snap_angle >= 360 then
            set mir_sq_snap_angle to _mir_normalize_angle(mir_sq_snap_angle)
        end
        if mir_sq_snap_angle <= MIR_ANGLE_TOLERANCE or mir_sq_snap_angle >= 360 - MIR_ANGLE_TOLERANCE then
            give back 0
        end
        if math.abs(mir_sq_snap_angle - 90) <= MIR_ANGLE_TOLERANCE then
            give back 90
        end
        if math.abs(mir_sq_snap_angle - 180) <= MIR_ANGLE_TOLERANCE then
            give back 180
        end
        if math.abs(mir_sq_snap_angle - 270) <= MIR_ANGLE_TOLERANCE then
            give back 270
        end
        give back mir_sq_snap_angle
    end
    to _mir_rotate_free_validated(image, angle, expand, background, limits)
        // Direct callers may pass unvalidated records; normalize and charge the
        // validation scan against the same work budget as the operation.
        set mir_rf_limits to _mir_parse_limits(limits)
        set mir_rf_image to _mir_normalize(image, mir_rf_limits)
        set mir_rf_validation_work to mir_rf_image.validation_work
        set mir_rf_angle to _mir_snap_quadrant_angle(_mir_normalize_angle(angle))
        if not (expand is yes or expand is no) then
            give back _mir_fail("expand must be yes or no")
        end
        set mir_rf_blank to _mir_blank_against_channels(mir_rf_image.channels, _mir_pixel_details(mir_rf_image.pixels[0])[0], background)
        set mir_rf_cos to math.cos(mir_rf_angle * MIR_PI / 180)
        set mir_rf_sin to math.sin(mir_rf_angle * MIR_PI / 180)
        // Exact quadrant classification keeps trig roundoff from producing
        // extra canvas rows/columns or clamping outside samples. Other angles
        // use the raw sine/cosine without tolerance subtraction.
        if mir_rf_angle is 0 then
            set mir_rf_cos to 1
            set mir_rf_sin to 0
        else if mir_rf_angle is 90 then
            set mir_rf_cos to 0
            set mir_rf_sin to 1
        else if mir_rf_angle is 180 then
            set mir_rf_cos to 0 - 1
            set mir_rf_sin to 0
        else if mir_rf_angle is 270 then
            set mir_rf_cos to 0
            set mir_rf_sin to 0 - 1
        end
        set mir_rf_abs_cos to math.abs(mir_rf_cos)
        set mir_rf_abs_sin to math.abs(mir_rf_sin)
        set mir_rf_dst_width to mir_rf_image.width
        set mir_rf_dst_height to mir_rf_image.height
        // Exact quadrant angles use integer pixel remapping, including the
        // expand=no center-crop path, so free-helper callers agree with the
        // public exact path and never sample half-pixel bilinear blends.
        set mir_rf_is_quadrant to mir_rf_angle is 0 or mir_rf_angle is 90 or mir_rf_angle is 180 or mir_rf_angle is 270
        if expand then
            if mir_rf_is_quadrant then
                set mir_rf_dst_width to _mir_ceil_extent(mir_rf_image.width * mir_rf_abs_cos + mir_rf_image.height * mir_rf_abs_sin)
                set mir_rf_dst_height to _mir_ceil_extent(mir_rf_image.width * mir_rf_abs_sin + mir_rf_image.height * mir_rf_abs_cos)
            else
                set mir_rf_dst_width to _mir_ceil_rotated_extent(mir_rf_image.width, mir_rf_image.height, mir_rf_image.width * mir_rf_abs_cos + mir_rf_image.height * mir_rf_abs_sin)
                set mir_rf_dst_height to _mir_ceil_rotated_extent(mir_rf_image.width, mir_rf_image.height, mir_rf_image.width * mir_rf_abs_sin + mir_rf_image.height * mir_rf_abs_cos)
            end
        end
        if not _mir_is_finite(mir_rf_dst_width) or not _mir_is_finite(mir_rf_dst_height) then
            give back _mir_fail("rotated image dimensions must be finite")
        end
        if mir_rf_dst_width < 1 then
            set mir_rf_dst_width to 1
        end
        if mir_rf_dst_height < 1 then
            set mir_rf_dst_height to 1
        end
        if mir_rf_dst_width > MIR_MAX_DIMENSION or mir_rf_dst_height > MIR_MAX_DIMENSION then
            give back _mir_fail("rotated image dimensions must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        if mir_rf_dst_width * mir_rf_dst_height > MIR_MAX_PIXELS then
            give back _mir_fail("rotated image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        set mir_rf_channels to mir_rf_image.channels
        if mir_rf_channels * mir_rf_dst_width * mir_rf_dst_height > MIR_MAX_SAMPLES then
            give back _mir_fail("rotated image must contain at most " + to_text(MIR_MAX_SAMPLES) + " samples")
        end
        if mir_rf_dst_width * mir_rf_dst_height > mir_rf_limits.max_pixels then
            give back _mir_fail("rotated image exceeds configured pixel limit of " + to_text(mir_rf_limits.max_pixels))
        end
        if mir_rf_channels * mir_rf_dst_width * mir_rf_dst_height > mir_rf_limits.max_samples then
            give back _mir_fail("rotated image exceeds configured sample limit of " + to_text(mir_rf_limits.max_samples))
        end
        set mir_rf_output_pixels to mir_rf_dst_width * mir_rf_dst_height
        if mir_rf_is_quadrant then
            _mir_enforce_work(mir_rf_validation_work + mir_rf_channels * mir_rf_output_pixels * 5, mir_rf_limits, "rotated image")
        else
            _mir_enforce_work(mir_rf_validation_work + mir_rf_output_pixels * (MIR_FREE_PIXEL_BASE_WORK + mir_rf_channels * MIR_FREE_PIXEL_CHANNEL_WORK), mir_rf_limits, "rotated image")
        end
        if mir_rf_is_quadrant then
            set mir_rf_turns to 0
            if mir_rf_angle is 90 then
                set mir_rf_turns to 1
            else if mir_rf_angle is 180 then
                set mir_rf_turns to 2
            else if mir_rf_angle is 270 then
                set mir_rf_turns to 3
            end
            set mir_rf_pixels to []
            if mir_rf_turns is 0 then
                for each mir_rf_copy_pixel in mir_rf_image.pixels
                    append("mir_rf_pixels", _mir_copy_pixel(mir_rf_copy_pixel))
                end
                give back {width: mir_rf_dst_width, height: mir_rf_dst_height, pixels: mir_rf_pixels}
            end
            if (mir_rf_turns is 1 or mir_rf_turns is 3) and not expand then
                set mir_rf_exp_width to mir_rf_image.height
                set mir_rf_exp_height to mir_rf_image.width
                set mir_rf_off_x to math.floor((mir_rf_exp_width - mir_rf_dst_width) / 2)
                set mir_rf_off_y to math.floor((mir_rf_exp_height - mir_rf_dst_height) / 2)
                set mir_rf_dy to 0
                while mir_rf_dy < mir_rf_dst_height
                    set mir_rf_dx to 0
                    while mir_rf_dx < mir_rf_dst_width
                        set mir_rf_ex to mir_rf_dx + mir_rf_off_x
                        set mir_rf_ey to mir_rf_dy + mir_rf_off_y
                        if mir_rf_ex < 0 or mir_rf_ey < 0 or mir_rf_ex > mir_rf_exp_width - 1 or mir_rf_ey > mir_rf_exp_height - 1 then
                            append("mir_rf_pixels", _mir_copy_pixel(mir_rf_blank))
                        else
                            set mir_rf_sx to 0
                            set mir_rf_sy to 0
                            if mir_rf_turns is 1 then
                                set mir_rf_sx to mir_rf_ey
                                set mir_rf_sy to mir_rf_image.height - 1 - mir_rf_ex
                            else
                                set mir_rf_sx to mir_rf_image.width - 1 - mir_rf_ey
                                set mir_rf_sy to mir_rf_ex
                            end
                            set mir_rf_pixel to mir_rf_image.pixels[mir_rf_sy * mir_rf_image.width + mir_rf_sx]
                            append("mir_rf_pixels", _mir_copy_pixel(mir_rf_pixel))
                        end
                        set mir_rf_dx to mir_rf_dx + 1
                    end
                    set mir_rf_dy to mir_rf_dy + 1
                end
                give back {width: mir_rf_dst_width, height: mir_rf_dst_height, pixels: mir_rf_pixels}
            end
            set mir_rf_dy to 0
            while mir_rf_dy < mir_rf_dst_height
                set mir_rf_dx to 0
                while mir_rf_dx < mir_rf_dst_width
                    set mir_rf_sx to 0
                    set mir_rf_sy to 0
                    if mir_rf_turns is 1 then
                        set mir_rf_sx to mir_rf_dy
                        set mir_rf_sy to mir_rf_image.height - 1 - mir_rf_dx
                    else if mir_rf_turns is 2 then
                        set mir_rf_sx to mir_rf_image.width - 1 - mir_rf_dx
                        set mir_rf_sy to mir_rf_image.height - 1 - mir_rf_dy
                    else
                        set mir_rf_sx to mir_rf_image.width - 1 - mir_rf_dy
                        set mir_rf_sy to mir_rf_dx
                    end
                    set mir_rf_pixel to mir_rf_image.pixels[mir_rf_sy * mir_rf_image.width + mir_rf_sx]
                    append("mir_rf_pixels", _mir_copy_pixel(mir_rf_pixel))
                    set mir_rf_dx to mir_rf_dx + 1
                end
                set mir_rf_dy to mir_rf_dy + 1
            end
            give back {width: mir_rf_dst_width, height: mir_rf_dst_height, pixels: mir_rf_pixels}
        end
        set mir_rf_should_round to mir_rf_image.all_whole
        set mir_rf_src_cx to (mir_rf_image.width - 1) / 2
        set mir_rf_src_cy to (mir_rf_image.height - 1) / 2
        set mir_rf_dst_cx to (mir_rf_dst_width - 1) / 2
        set mir_rf_dst_cy to (mir_rf_dst_height - 1) / 2
        // Non-quadrant angles use destination pixel area coverage: a pixel is
        // covered when its 1x1 footprint overlaps the continuous source
        // rectangle. This prevents 1x1 and thin images from losing all samples
        // under inverse point sampling while genuinely exposed corners still
        // receive the background pixel.
        set mir_rf_first_is_list to is_list(mir_rf_image.pixels[0])
        set mir_rf_half_w to mir_rf_image.width / 2
        set mir_rf_half_h to mir_rf_image.height / 2
        set mir_rf_pixel_radius to (mir_rf_abs_cos + mir_rf_abs_sin) / 2
        set mir_rf_box_half_w to mir_rf_half_w * mir_rf_abs_cos + mir_rf_half_h * mir_rf_abs_sin + 0.5
        set mir_rf_box_half_h to mir_rf_half_w * mir_rf_abs_sin + mir_rf_half_h * mir_rf_abs_cos + 0.5
        set mir_rf_pixels to []
        set mir_rf_dy to 0
        while mir_rf_dy < mir_rf_dst_height
            set mir_rf_dx to 0
            while mir_rf_dx < mir_rf_dst_width
                set mir_rf_ux to mir_rf_dx - mir_rf_dst_cx
                set mir_rf_uy to mir_rf_dy - mir_rf_dst_cy
                set mir_rf_sx to mir_rf_cos * mir_rf_ux + mir_rf_sin * mir_rf_uy + mir_rf_src_cx
                set mir_rf_sy to (0 - mir_rf_sin) * mir_rf_ux + mir_rf_cos * mir_rf_uy + mir_rf_src_cy
                set mir_rf_covered to yes
                set mir_rf_pcx to mir_rf_sx - mir_rf_src_cx
                set mir_rf_pcy to mir_rf_sy - mir_rf_src_cy
                // Separating-axis test between the axis-aligned source
                // rectangle and the rotated destination pixel square.
                if math.abs(mir_rf_pcx) > mir_rf_half_w + mir_rf_pixel_radius then
                    set mir_rf_covered to no
                end
                if math.abs(mir_rf_pcy) > mir_rf_half_h + mir_rf_pixel_radius then
                    set mir_rf_covered to no
                end
                if math.abs(mir_rf_ux) > mir_rf_box_half_w then
                    set mir_rf_covered to no
                end
                if math.abs(mir_rf_uy) > mir_rf_box_half_h then
                    set mir_rf_covered to no
                end
                if not mir_rf_covered then
                    append("mir_rf_pixels", _mir_copy_pixel(mir_rf_blank))
                else
                    if mir_rf_sx < 0 then
                        set mir_rf_sx to 0
                    end
                    if mir_rf_sy < 0 then
                        set mir_rf_sy to 0
                    end
                    if mir_rf_sx > mir_rf_image.width - 1 then
                        set mir_rf_sx to mir_rf_image.width - 1
                    end
                    if mir_rf_sy > mir_rf_image.height - 1 then
                        set mir_rf_sy to mir_rf_image.height - 1
                    end
                    // mir_rf_image has already been fully normalized/validated above;
                    // sample inline without re-validating pixels per output sample.
                    set mir_rf_x0 to math.floor(mir_rf_sx)
                    set mir_rf_y0 to math.floor(mir_rf_sy)
                    set mir_rf_x1 to mir_rf_x0 + 1
                    set mir_rf_y1 to mir_rf_y0 + 1
                    if mir_rf_x1 > mir_rf_image.width - 1 then
                        set mir_rf_x1 to mir_rf_image.width - 1
                    end
                    if mir_rf_y1 > mir_rf_image.height - 1 then
                        set mir_rf_y1 to mir_rf_image.height - 1
                    end
                    set mir_rf_fx to mir_rf_sx - mir_rf_x0
                    set mir_rf_fy to mir_rf_sy - mir_rf_y0
                    if mir_rf_fx > 1 then
                        set mir_rf_fx to 1
                    end
                    if mir_rf_fy > 1 then
                        set mir_rf_fy to 1
                    end
                    set mir_rf_p00 to mir_rf_image.pixels[mir_rf_y0 * mir_rf_image.width + mir_rf_x0]
                    set mir_rf_p10 to mir_rf_image.pixels[mir_rf_y0 * mir_rf_image.width + mir_rf_x1]
                    set mir_rf_p01 to mir_rf_image.pixels[mir_rf_y1 * mir_rf_image.width + mir_rf_x0]
                    set mir_rf_p11 to mir_rf_image.pixels[mir_rf_y1 * mir_rf_image.width + mir_rf_x1]
                    if mir_rf_first_is_list then
                        set mir_rf_out to []
                        set mir_rf_channel to 0
                        while mir_rf_channel < mir_rf_channels
                            set mir_rf_top to mir_rf_p00[mir_rf_channel] * (1 - mir_rf_fx) + mir_rf_p10[mir_rf_channel] * mir_rf_fx
                            set mir_rf_bottom to mir_rf_p01[mir_rf_channel] * (1 - mir_rf_fx) + mir_rf_p11[mir_rf_channel] * mir_rf_fx
                            set mir_rf_value to mir_rf_top * (1 - mir_rf_fy) + mir_rf_bottom * mir_rf_fy
                            if mir_rf_should_round then
                                set mir_rf_value to math.round(mir_rf_value)
                            end
                            if mir_rf_value > MIR_MAX_SAMPLE_MAGNITUDE then
                                set mir_rf_value to MIR_MAX_SAMPLE_MAGNITUDE
                            end
                            if mir_rf_value < 0 - MIR_MAX_SAMPLE_MAGNITUDE then
                                set mir_rf_value to 0 - MIR_MAX_SAMPLE_MAGNITUDE
                            end
                            append("mir_rf_out", mir_rf_value)
                            set mir_rf_channel to mir_rf_channel + 1
                        end
                        append("mir_rf_pixels", mir_rf_out)
                    else
                        set mir_rf_top to mir_rf_p00 * (1 - mir_rf_fx) + mir_rf_p10 * mir_rf_fx
                        set mir_rf_bottom to mir_rf_p01 * (1 - mir_rf_fx) + mir_rf_p11 * mir_rf_fx
                        set mir_rf_value to mir_rf_top * (1 - mir_rf_fy) + mir_rf_bottom * mir_rf_fy
                        if mir_rf_should_round then
                            set mir_rf_value to math.round(mir_rf_value)
                        end
                        if mir_rf_value > MIR_MAX_SAMPLE_MAGNITUDE then
                            set mir_rf_value to MIR_MAX_SAMPLE_MAGNITUDE
                        end
                        if mir_rf_value < 0 - MIR_MAX_SAMPLE_MAGNITUDE then
                            set mir_rf_value to 0 - MIR_MAX_SAMPLE_MAGNITUDE
                        end
                        append("mir_rf_pixels", mir_rf_value)
                    end
                end
                set mir_rf_dx to mir_rf_dx + 1
            end
            set mir_rf_dy to mir_rf_dy + 1
        end
        give back {width: mir_rf_dst_width, height: mir_rf_dst_height, pixels: mir_rf_pixels}
    end
    to _mir_rotate_free_normalized(image, angle, expand, background, limits)
        // Direct private-helper callers bypass public dispatch, so the
        // validated entry point normalizes and charges validation itself.
        give back _mir_rotate_free_validated(image, angle, expand, background, limits)
    end
    to _mir_rotate_free(image, angle, expand, background, limits)
        give back _mir_rotate_free_normalized(image, angle, expand, background, limits)
    end
    to resize_nearest(image, new_width, new_height, limits)
        set mir_resn_limits to _mir_parse_limits(limits)
        set mir_resn_image to _mir_normalize(image, mir_resn_limits)
        set mir_resn_width to _mir_positive_int(new_width, "target width")
        set mir_resn_height to _mir_positive_int(new_height, "target height")
        if mir_resn_width * mir_resn_height > MIR_MAX_PIXELS then
            give back _mir_fail("target image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        set mir_resn_channels to mir_resn_image.channels
        if mir_resn_channels * mir_resn_width * mir_resn_height > MIR_MAX_SAMPLES then
            give back _mir_fail("target image must contain at most " + to_text(MIR_MAX_SAMPLES) + " samples")
        end
        if mir_resn_width * mir_resn_height > mir_resn_limits.max_pixels then
            give back _mir_fail("target image exceeds configured pixel limit of " + to_text(mir_resn_limits.max_pixels))
        end
        if mir_resn_channels * mir_resn_width * mir_resn_height > mir_resn_limits.max_samples then
            give back _mir_fail("target image exceeds configured sample limit of " + to_text(mir_resn_limits.max_samples))
        end
        set mir_resn_source_samples to mir_resn_channels * mir_resn_image.width * mir_resn_image.height
        set mir_resn_target_samples to mir_resn_channels * mir_resn_width * mir_resn_height
        set mir_resn_output_pixels to mir_resn_width * mir_resn_height
        _mir_enforce_work(mir_resn_image.validation_work + mir_resn_output_pixels * MIR_OUTPUT_PIXEL_BASE_WORK + mir_resn_target_samples, mir_resn_limits, "resize_nearest")
        set mir_resn_pixels to []
        set mir_resn_y to 0
        while mir_resn_y < mir_resn_height
            set mir_resn_source_y to math.floor((mir_resn_y + 0.5) * mir_resn_image.height / mir_resn_height)
            if mir_resn_source_y > mir_resn_image.height - 1 then
                set mir_resn_source_y to mir_resn_image.height - 1
            end
            set mir_resn_x to 0
            while mir_resn_x < mir_resn_width
                set mir_resn_source_x to math.floor((mir_resn_x + 0.5) * mir_resn_image.width / mir_resn_width)
                if mir_resn_source_x > mir_resn_image.width - 1 then
                    set mir_resn_source_x to mir_resn_image.width - 1
                end
                set mir_resn_pixel to mir_resn_image.pixels[mir_resn_source_y * mir_resn_image.width + mir_resn_source_x]
                append("mir_resn_pixels", _mir_copy_pixel(mir_resn_pixel))
                set mir_resn_x to mir_resn_x + 1
            end
            set mir_resn_y to mir_resn_y + 1
        end
        give back {width: mir_resn_width, height: mir_resn_height, pixels: mir_resn_pixels}
    end
    to resize_bilinear(image, new_width, new_height, limits)
        set mir_resb_limits to _mir_parse_limits(limits)
        set mir_resb_image to _mir_normalize(image, mir_resb_limits)
        set mir_resb_width to _mir_positive_int(new_width, "target width")
        set mir_resb_height to _mir_positive_int(new_height, "target height")
        if mir_resb_width * mir_resb_height > MIR_MAX_PIXELS then
            give back _mir_fail("target image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        set mir_resb_channels to mir_resb_image.channels
        if mir_resb_channels * mir_resb_width * mir_resb_height > MIR_MAX_SAMPLES then
            give back _mir_fail("target image must contain at most " + to_text(MIR_MAX_SAMPLES) + " samples")
        end
        if mir_resb_width * mir_resb_height > mir_resb_limits.max_pixels then
            give back _mir_fail("target image exceeds configured pixel limit of " + to_text(mir_resb_limits.max_pixels))
        end
        if mir_resb_channels * mir_resb_width * mir_resb_height > mir_resb_limits.max_samples then
            give back _mir_fail("target image exceeds configured sample limit of " + to_text(mir_resb_limits.max_samples))
        end
        set mir_resb_source_samples to mir_resb_channels * mir_resb_image.width * mir_resb_image.height
        set mir_resb_target_samples to mir_resb_channels * mir_resb_width * mir_resb_height
        set mir_resb_output_pixels to mir_resb_width * mir_resb_height
        _mir_enforce_work(mir_resb_image.validation_work + mir_resb_output_pixels * MIR_OUTPUT_PIXEL_BASE_WORK + mir_resb_target_samples * MIR_BILINEAR_CHANNEL_WORK, mir_resb_limits, "resize_bilinear")
        set mir_resb_should_round to mir_resb_image.all_whole
        set mir_resb_first_is_list to is_list(mir_resb_image.pixels[0])
        set mir_resb_pixels to []
        set mir_resb_y to 0
        while mir_resb_y < mir_resb_height
            set mir_resb_source_y to _mir_source_coord(mir_resb_y, mir_resb_image.height, mir_resb_height)
            set mir_resb_x to 0
            while mir_resb_x < mir_resb_width
                set mir_resb_source_x to _mir_source_coord(mir_resb_x, mir_resb_image.width, mir_resb_width)
                // mir_resb_image is already fully normalized/validated above; sample
                // inline so validation work is not repeated for every pixel.
                set mir_resb_x0 to math.floor(mir_resb_source_x)
                set mir_resb_y0 to math.floor(mir_resb_source_y)
                set mir_resb_x1 to mir_resb_x0 + 1
                set mir_resb_y1 to mir_resb_y0 + 1
                if mir_resb_x0 < 0 then
                    set mir_resb_x0 to 0
                end
                if mir_resb_y0 < 0 then
                    set mir_resb_y0 to 0
                end
                if mir_resb_x0 > mir_resb_image.width - 1 then
                    set mir_resb_x0 to mir_resb_image.width - 1
                end
                if mir_resb_y0 > mir_resb_image.height - 1 then
                    set mir_resb_y0 to mir_resb_image.height - 1
                end
                if mir_resb_x1 < 0 then
                    set mir_resb_x1 to 0
                end
                if mir_resb_y1 < 0 then
                    set mir_resb_y1 to 0
                end
                if mir_resb_x1 > mir_resb_image.width - 1 then
                    set mir_resb_x1 to mir_resb_image.width - 1
                end
                if mir_resb_y1 > mir_resb_image.height - 1 then
                    set mir_resb_y1 to mir_resb_image.height - 1
                end
                set mir_resb_fx to mir_resb_source_x - mir_resb_x0
                set mir_resb_fy to mir_resb_source_y - mir_resb_y0
                if mir_resb_fx < 0 then
                    set mir_resb_fx to 0
                end
                if mir_resb_fx > 1 then
                    set mir_resb_fx to 1
                end
                if mir_resb_fy < 0 then
                    set mir_resb_fy to 0
                end
                if mir_resb_fy > 1 then
                    set mir_resb_fy to 1
                end
                set mir_resb_p00 to mir_resb_image.pixels[mir_resb_y0 * mir_resb_image.width + mir_resb_x0]
                set mir_resb_p10 to mir_resb_image.pixels[mir_resb_y0 * mir_resb_image.width + mir_resb_x1]
                set mir_resb_p01 to mir_resb_image.pixels[mir_resb_y1 * mir_resb_image.width + mir_resb_x0]
                set mir_resb_p11 to mir_resb_image.pixels[mir_resb_y1 * mir_resb_image.width + mir_resb_x1]
                if mir_resb_first_is_list then
                    set mir_resb_out to []
                    set mir_resb_channel to 0
                    while mir_resb_channel < mir_resb_channels
                        set mir_resb_top to mir_resb_p00[mir_resb_channel] * (1 - mir_resb_fx) + mir_resb_p10[mir_resb_channel] * mir_resb_fx
                        set mir_resb_bottom to mir_resb_p01[mir_resb_channel] * (1 - mir_resb_fx) + mir_resb_p11[mir_resb_channel] * mir_resb_fx
                        set mir_resb_value to mir_resb_top * (1 - mir_resb_fy) + mir_resb_bottom * mir_resb_fy
                        if mir_resb_should_round then
                            set mir_resb_value to math.round(mir_resb_value)
                        end
                        if mir_resb_value > MIR_MAX_SAMPLE_MAGNITUDE then
                            set mir_resb_value to MIR_MAX_SAMPLE_MAGNITUDE
                        end
                        if mir_resb_value < 0 - MIR_MAX_SAMPLE_MAGNITUDE then
                            set mir_resb_value to 0 - MIR_MAX_SAMPLE_MAGNITUDE
                        end
                        append("mir_resb_out", mir_resb_value)
                        set mir_resb_channel to mir_resb_channel + 1
                    end
                    append("mir_resb_pixels", mir_resb_out)
                else
                    set mir_resb_top to mir_resb_p00 * (1 - mir_resb_fx) + mir_resb_p10 * mir_resb_fx
                    set mir_resb_bottom to mir_resb_p01 * (1 - mir_resb_fx) + mir_resb_p11 * mir_resb_fx
                    set mir_resb_value to mir_resb_top * (1 - mir_resb_fy) + mir_resb_bottom * mir_resb_fy
                    if mir_resb_should_round then
                        set mir_resb_value to math.round(mir_resb_value)
                    end
                    if mir_resb_value > MIR_MAX_SAMPLE_MAGNITUDE then
                        set mir_resb_value to MIR_MAX_SAMPLE_MAGNITUDE
                    end
                    if mir_resb_value < 0 - MIR_MAX_SAMPLE_MAGNITUDE then
                        set mir_resb_value to 0 - MIR_MAX_SAMPLE_MAGNITUDE
                    end
                    append("mir_resb_pixels", mir_resb_value)
                end
                set mir_resb_x to mir_resb_x + 1
            end
            set mir_resb_y to mir_resb_y + 1
        end
        give back {width: mir_resb_width, height: mir_resb_height, pixels: mir_resb_pixels}
    end
    to crop_image(image, x, y, width, height, limits)
        set mir_crop_limits to _mir_parse_limits(limits)
        set mir_crop_image to _mir_normalize(image, mir_crop_limits)
        set mir_crop_x to _mir_nonnegative_int(x, "crop x")
        set mir_crop_y to _mir_nonnegative_int(y, "crop y")
        set mir_crop_width to _mir_positive_int(width, "crop width")
        set mir_crop_height to _mir_positive_int(height, "crop height")
        if mir_crop_x >= mir_crop_image.width then
            give back _mir_fail("crop x is outside the image")
        end
        if mir_crop_y >= mir_crop_image.height then
            give back _mir_fail("crop y is outside the image")
        end
        set mir_crop_right to mir_crop_x + mir_crop_width
        set mir_crop_bottom to mir_crop_y + mir_crop_height
        if mir_crop_right > mir_crop_image.width then
            set mir_crop_right to mir_crop_image.width
        end
        if mir_crop_bottom > mir_crop_image.height then
            set mir_crop_bottom to mir_crop_image.height
        end
        set mir_crop_out_width to mir_crop_right - mir_crop_x
        set mir_crop_out_height to mir_crop_bottom - mir_crop_y
        set mir_crop_channels to mir_crop_image.channels
        set mir_crop_validation_work to mir_crop_image.validation_work
        set mir_crop_output_pixels to mir_crop_out_width * mir_crop_out_height
        _mir_enforce_work(mir_crop_validation_work + mir_crop_output_pixels * MIR_OUTPUT_PIXEL_BASE_WORK + mir_crop_channels * mir_crop_output_pixels, mir_crop_limits, "crop_image")
        set mir_crop_pixels to []
        set mir_crop_dy to 0
        while mir_crop_dy < mir_crop_out_height
            set mir_crop_dx to 0
            while mir_crop_dx < mir_crop_out_width
                set mir_crop_source_x to mir_crop_x + mir_crop_dx
                set mir_crop_source_y to mir_crop_y + mir_crop_dy
                set mir_crop_pixel to mir_crop_image.pixels[mir_crop_source_y * mir_crop_image.width + mir_crop_source_x]
                append("mir_crop_pixels", _mir_copy_pixel(mir_crop_pixel))
                set mir_crop_dx to mir_crop_dx + 1
            end
            set mir_crop_dy to mir_crop_dy + 1
        end
        give back {width: mir_crop_out_width, height: mir_crop_out_height, pixels: mir_crop_pixels}
    end
    to rotate_image(image, degrees, expand, background, limits)
        set mir_rot_limits to _mir_parse_limits(limits)
        set mir_rot_angle to _mir_normalize_angle(degrees)
        set mir_rot_angle to _mir_snap_quadrant_angle(mir_rot_angle)
        set mir_rot_expand to yes
        if expand is not nothing then
            if not (expand is yes or expand is no) then
                give back _mir_fail("expand must be yes or no")
            end
            set mir_rot_expand to expand
        end
        // Every angle path validates the background uniformly, even though
        // exact quadrant rotations never sample outside the source canvas.
        // Exact paths normalize once, validate the background against the
        // normalized channel count, then rotate without a second image scan.
        if mir_rot_angle is 0 or mir_rot_angle is 90 or mir_rot_angle is 180 or mir_rot_angle is 270 then
            if mir_rot_angle is 0 then
                give back _mir_rotate_exact_trusted(image, 0, mir_rot_limits, mir_rot_expand, background)
            end
            if mir_rot_angle is 90 then
                give back _mir_rotate_exact_trusted(image, 1, mir_rot_limits, mir_rot_expand, background)
            end
            if mir_rot_angle is 180 then
                give back _mir_rotate_exact_trusted(image, 2, mir_rot_limits, mir_rot_expand, background)
            end
            give back _mir_rotate_exact_trusted(image, 3, mir_rot_limits, mir_rot_expand, background)
        end
        give back _mir_rotate_free_validated(image, mir_rot_angle, mir_rot_expand, background, mir_rot_limits)
    end
    export resize_bilinear, resize_nearest, crop_image, rotate_image
end
