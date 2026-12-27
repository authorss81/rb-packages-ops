// web_http_date - pure Redblue RFC 7231 HTTP-date parsing and formatting.
//
// format_http_date always emits the preferred IMF-fixdate form in GMT with
// zero-padded day, hour, minute, and second fields and a four-digit year.
// parse_http_date accepts all three HTTP-date forms defined by RFC 7231:
//
//   Sun, 06 Nov 1994 08:49:37 GMT      IMF-fixdate
//   Sunday, 06-Nov-94 08:49:37 GMT     RFC 850 (obsolete)
//   Sun Nov  6 08:49:37 1994           asctime (obsolete)
//
// Weekday tokens, month tokens, and the GMT designator are matched
// case-insensitively. Weekdays must agree with the supplied calendar date.
// Two-digit RFC 850 years use the conventional 69/68 pivot: 69-99 map to
// 1969-1999 and 00-68 map to 2000-2068. Legacy numeric offsets such as
// +0100 or -05:00 and the common RFC 822 zone names are also accepted.
//
// The civil-date conversion is the era-based algorithm published by Howard
// Hinnant and used by several battle-tested date libraries. Parsing and
// formatting behaviour is informed by Go's net/http and time packages
// (BSD-3-Clause), Python's email.utils module (PSF-2.0), and the Rust
// httpdate crate (MIT OR Apache-2.0). This is an original pure Redblue
// implementation with no upstream source code, FFI, or native shim.

module web_http_date
    constant WHD_SECONDS_PER_DAY to 86400
    constant WHD_MAX_INPUT_LENGTH to 256
    constant WHD_MAX_TOKENS to 16
    constant WHD_MAX_TOKEN_LENGTH to 32
    constant WHD_MAX_DIGITS to 4
    constant WHD_MIN_EPOCH to -62167219200
    constant WHD_MAX_EPOCH to 253402300799
    constant WHD_MAX_OFFSET_MINUTES to 1439
    constant WHD_WHITESPACE to " \t"
    constant WHD_ALLOWED_INPUT to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 ,:+- \t"
    constant WHD_MONTH_NAMES to {jan: 1, january: 1, feb: 2, february: 2, mar: 3, march: 3, apr: 4, april: 4, may: 5, jun: 6, june: 6, jul: 7, july: 7, aug: 8, august: 8, sep: 9, sept: 9, september: 9, oct: 10, october: 10, nov: 11, november: 11, dec: 12, december: 12}
    constant WHD_WEEKDAY_NAMES to {sun: 0, sunday: 0, mon: 1, monday: 1, tue: 2, tues: 2, tuesday: 2, wed: 3, weds: 3, wednesday: 3, thu: 4, thur: 4, thurs: 4, thursday: 4, fri: 5, friday: 5, sat: 6, saturday: 6}
    constant WHD_ZONE_NAMES to {gmt: 0, utc: 0, ut: 0, z: 0, est: -300, edt: -240, cst: -360, cdt: -300, mst: -420, mdt: -360, pst: -480, pdt: -420, cet: 60, cest: 120, eet: 120, eest: 180, wet: 0, west: 60, bst: 60, jst: 540, kst: 540, ist: 330, aest: 600, aedt: 660, acst: 570, acdt: 630, awst: 480, nzst: 720, nzdt: 780}
    constant WHD_SHORT_MONTHS to ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    constant WHD_SHORT_WEEKDAYS to ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    constant WHD_MONTH_LENGTHS to [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    to _whd_fail(reason)
        assert(no, "web_http_date: " + reason)
        give back nothing
    end

    to _whd_is_finite_number(value)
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

    to _whd_is_digit(character)
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        give back text.index_of("0123456789", character) is not nothing
    end

    to _whd_is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set whd_iad_index to 0
        while whd_iad_index < length(value)
            if not _whd_is_digit(text.slice(value, whd_iad_index, 1)) then
                give back no
            end
            set whd_iad_index to whd_iad_index + 1
        end
        give back yes
    end

    to _whd_digits_to_number(value, label)
        if not is_text(value) then
            _whd_fail(label + " must be text")
        end
        if length(value) > WHD_MAX_DIGITS then
            _whd_fail(label + " has too many digits")
        end
        if not _whd_is_all_digits(value) then
            _whd_fail(label + " must contain only digits")
        end
        set whd_dtn_total to 0
        set whd_dtn_index to 0
        while whd_dtn_index < length(value)
            set whd_dtn_total to whd_dtn_total * 10 + text.index_of("0123456789", text.slice(value, whd_dtn_index, 1))
            set whd_dtn_index to whd_dtn_index + 1
        end
        give back whd_dtn_total
    end

    to _whd_mod(value, divisor)
        set whd_mod_result to value % divisor
        if whd_mod_result < 0 then
            set whd_mod_result to whd_mod_result + divisor
        end
        give back whd_mod_result
    end

    to _whd_pad(value, width)
        set whd_pad_text to to_text(value)
        while length(whd_pad_text) < width
            set whd_pad_text to "0" + whd_pad_text
        end
        give back whd_pad_text
    end

    to _whd_tokenize(value)
        if not is_text(value) then
            _whd_fail("input must be text")
        end
        if length(value) > WHD_MAX_INPUT_LENGTH then
            _whd_fail("input must be at most " + to_text(WHD_MAX_INPUT_LENGTH) + " characters")
        end
        set whd_tok_check to 0
        while whd_tok_check < length(value)
            if text.index_of(WHD_ALLOWED_INPUT, text.slice(value, whd_tok_check, 1)) is nothing then
                _whd_fail("input contains an unsupported character")
            end
            set whd_tok_check to whd_tok_check + 1
        end
        set whd_tok_text to text.trim(value)
        set whd_tok_tokens to []
        set whd_tok_current to ""
        set whd_tok_index to 0
        while whd_tok_index < length(whd_tok_text)
            set whd_tok_character to text.slice(whd_tok_text, whd_tok_index, 1)
            if text.index_of(WHD_WHITESPACE, whd_tok_character) is not nothing then
                if length(whd_tok_current) > 0 then
                    set whd_tok_tokens to push(whd_tok_tokens, whd_tok_current)
                    set whd_tok_current to ""
                end
            else
                set whd_tok_current to whd_tok_current + whd_tok_character
            end
            set whd_tok_index to whd_tok_index + 1
        end
        if length(whd_tok_current) > 0 then
            set whd_tok_tokens to push(whd_tok_tokens, whd_tok_current)
        end
        if length(whd_tok_tokens) > WHD_MAX_TOKENS then
            _whd_fail("input has too many fields")
        end
        set whd_tok_limit to 0
        while whd_tok_limit < length(whd_tok_tokens)
            if length(whd_tok_tokens[whd_tok_limit]) > WHD_MAX_TOKEN_LENGTH then
                _whd_fail("input field is too long")
            end
            set whd_tok_limit to whd_tok_limit + 1
        end
        give back whd_tok_tokens
    end

    to _whd_has_comma(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        give back text.slice(value, length(value) - 1, 1) is ","
    end

    to _whd_strip_comma(value)
        if not _whd_has_comma(value) then
            give back value
        end
        give back text.slice(value, 0, length(value) - 1)
    end

    to _whd_month_number(token)
        if not is_text(token) then
            give back nothing
        end
        set whd_mn_text to lowercase(token)
        if whd_mn_text is in keys(WHD_MONTH_NAMES) then
            give back collections.field(WHD_MONTH_NAMES, whd_mn_text)
        end
        give back nothing
    end

    to _whd_weekday_number(token)
        if not is_text(token) then
            give back nothing
        end
        set whd_wn_text to lowercase(token)
        if whd_wn_text is in keys(WHD_WEEKDAY_NAMES) then
            give back collections.field(WHD_WEEKDAY_NAMES, whd_wn_text)
        end
        give back nothing
    end

    to _whd_is_leap(year)
        if year % 4 is not 0 then
            give back no
        end
        if year % 100 is not 0 then
            give back yes
        end
        give back year % 400 is 0
    end

    to _whd_days_in_month(year, month)
        if month < 1 or month > 12 then
            _whd_fail("month must be 01-12")
        end
        if month is 2 then
            if _whd_is_leap(year) then
                give back 29
            end
            give back 28
        end
        give back WHD_MONTH_LENGTHS[month - 1]
    end

    to _whd_days_from_civil(year, month, day)
        set whd_dfc_year to year
        if month <= 2 then
            set whd_dfc_year to year - 1
        end
        set whd_dfc_era to math.floor(whd_dfc_year / 400)
        set whd_dfc_yoe to whd_dfc_year - whd_dfc_era * 400
        set whd_dfc_mp to month + 9
        if month > 2 then
            set whd_dfc_mp to month - 3
        end
        set whd_dfc_doy to math.floor((153 * whd_dfc_mp + 2) / 5) + day - 1
        set whd_dfc_doe to whd_dfc_yoe * 365 + math.floor(whd_dfc_yoe / 4) - math.floor(whd_dfc_yoe / 100) + whd_dfc_doy
        give back whd_dfc_era * 146097 + whd_dfc_doe - 719468
    end

    to _whd_civil_from_days(days)
        set whd_cfd_z to days + 719468
        set whd_cfd_era to math.floor(whd_cfd_z / 146097)
        set whd_cfd_doe to whd_cfd_z - whd_cfd_era * 146097
        set whd_cfd_yoe to math.floor((whd_cfd_doe - math.floor(whd_cfd_doe / 1460) + math.floor(whd_cfd_doe / 36524) - math.floor(whd_cfd_doe / 146096)) / 365)
        set whd_cfd_year to whd_cfd_yoe + whd_cfd_era * 400
        set whd_cfd_doy to whd_cfd_doe - (365 * whd_cfd_yoe + math.floor(whd_cfd_yoe / 4) - math.floor(whd_cfd_yoe / 100))
        set whd_cfd_mp to math.floor((5 * whd_cfd_doy + 2) / 153)
        set whd_cfd_day to whd_cfd_doy - math.floor((153 * whd_cfd_mp + 2) / 5) + 1
        set whd_cfd_month to whd_cfd_mp + 3
        if whd_cfd_mp >= 10 then
            set whd_cfd_month to whd_cfd_mp - 9
        end
        if whd_cfd_month <= 2 then
            set whd_cfd_year to whd_cfd_year + 1
        end
        give back {year: whd_cfd_year, month: whd_cfd_month, day: whd_cfd_day}
    end

    to _whd_parse_time(token)
        if not is_text(token) then
            _whd_fail("time-of-day must be text")
        end
        if length(token) is not 8 then
            _whd_fail("time-of-day must use HH:MM:SS")
        end
        if text.slice(token, 2, 1) is not ":" or text.slice(token, 5, 1) is not ":" then
            _whd_fail("time-of-day must use HH:MM:SS")
        end
        set whd_pt_hour_text to text.slice(token, 0, 2)
        set whd_pt_minute_text to text.slice(token, 3, 2)
        set whd_pt_second_text to text.slice(token, 6, 2)
        if not _whd_is_all_digits(whd_pt_hour_text) or not _whd_is_all_digits(whd_pt_minute_text) or not _whd_is_all_digits(whd_pt_second_text) then
            _whd_fail("time-of-day must use HH:MM:SS")
        end
        set whd_pt_hour to _whd_digits_to_number(whd_pt_hour_text, "hour")
        set whd_pt_minute to _whd_digits_to_number(whd_pt_minute_text, "minute")
        set whd_pt_second to _whd_digits_to_number(whd_pt_second_text, "second")
        if whd_pt_hour > 23 then
            _whd_fail("hour must be 00-23")
        end
        if whd_pt_minute > 59 then
            _whd_fail("minute must be 00-59")
        end
        if whd_pt_second > 59 then
            _whd_fail("second must be 00-59")
        end
        give back {hour: whd_pt_hour, minute: whd_pt_minute, second: whd_pt_second}
    end

    to _whd_parse_offset_body(body, label)
        if not _whd_is_all_digits(body) then
            _whd_fail(label + " must contain digits")
        end
        set whd_pob_hours to 0
        set whd_pob_minutes to 0
        if length(body) is 2 then
            set whd_pob_hours to _whd_digits_to_number(body, label + " hours")
        else if length(body) is 4 then
            set whd_pob_hours to _whd_digits_to_number(text.slice(body, 0, 2), label + " hours")
            set whd_pob_minutes to _whd_digits_to_number(text.slice(body, 2, 2), label + " minutes")
        else
            _whd_fail(label + " must be HH, HHMM, or HH:MM")
        end
        if whd_pob_hours > 23 then
            _whd_fail(label + " hours must be 00-23")
        end
        if whd_pob_minutes > 59 then
            _whd_fail(label + " minutes must be 00-59")
        end
        give back whd_pob_hours * 60 + whd_pob_minutes
    end

    to _whd_parse_zone(token)
        if not is_text(token) then
            _whd_fail("timezone must be text")
        end
        set whd_pz_text to lowercase(token)
        if whd_pz_text is in keys(WHD_ZONE_NAMES) then
            give back collections.field(WHD_ZONE_NAMES, whd_pz_text)
        end
        if length(token) >= 2 then
            set whd_pz_sign to text.slice(token, 0, 1)
            if whd_pz_sign is "+" or whd_pz_sign is "-" then
                set whd_pz_body to text.slice(token, 1, length(token) - 1)
                set whd_pz_colon to text.index_of(whd_pz_body, ":")
                if whd_pz_colon is not nothing then
                    if whd_pz_colon is not 2 then
                        _whd_fail("numeric timezone must use +HH:MM")
                    end
                    set whd_pz_hour_text to text.slice(whd_pz_body, 0, 2)
                    set whd_pz_minute_text to text.slice(whd_pz_body, 3, length(whd_pz_body) - 3)
                    if length(whd_pz_body) is not 5 then
                        _whd_fail("numeric timezone must use +HH:MM")
                    end
                    set whd_pz_minutes to _whd_parse_offset_body(whd_pz_hour_text + whd_pz_minute_text, "numeric timezone")
                else
                    set whd_pz_minutes to _whd_parse_offset_body(whd_pz_body, "numeric timezone")
                end
                if whd_pz_sign is "-" then
                    set whd_pz_minutes to -whd_pz_minutes
                end
                give back whd_pz_minutes
            end
        end
        _whd_fail("unrecognised timezone '" + token + "'")
        give back nothing
    end

    to _whd_make_epoch(year, month, day, hour, minute, second, offset_minutes, expected_weekday)
        if year < 0 or year > 9999 then
            _whd_fail("year must be 0000-9999")
        end
        if month < 1 or month > 12 then
            _whd_fail("month must be 01-12")
        end
        if day < 1 or day > _whd_days_in_month(year, month) then
            _whd_fail("impossible calendar date")
        end
        if hour < 0 or hour > 23 then
            _whd_fail("hour must be 00-23")
        end
        if minute < 0 or minute > 59 then
            _whd_fail("minute must be 00-59")
        end
        if second < 0 or second > 59 then
            _whd_fail("second must be 00-59")
        end
        if offset_minutes < -WHD_MAX_OFFSET_MINUTES or offset_minutes > WHD_MAX_OFFSET_MINUTES then
            _whd_fail("timezone offset is out of range")
        end
        set whd_me_days to _whd_days_from_civil(year, month, day)
        set whd_me_weekday to _whd_mod(whd_me_days + 4, 7)
        if expected_weekday is not nothing and expected_weekday is not whd_me_weekday then
            _whd_fail("weekday does not match the calendar date")
        end
        set whd_me_local to whd_me_days * WHD_SECONDS_PER_DAY + hour * 3600 + minute * 60 + second
        set whd_me_epoch to whd_me_local - offset_minutes * 60
        if whd_me_epoch < WHD_MIN_EPOCH or whd_me_epoch > WHD_MAX_EPOCH then
            _whd_fail("date is outside the supported 0000-9999 range in UTC")
        end
        give back whd_me_epoch
    end

    to _whd_parse_day(token, label)
        if not is_text(token) then
            _whd_fail(label + " must be text")
        end
        if not _whd_is_all_digits(token) then
            _whd_fail(label + " must contain only digits")
        end
        give back _whd_digits_to_number(token, label)
    end

    to _whd_parse_year4(token)
        if not is_text(token) then
            _whd_fail("year must be text")
        end
        if length(token) is not 4 or not _whd_is_all_digits(token) then
            _whd_fail("year must be four digits")
        end
        give back _whd_digits_to_number(token, "year")
    end

    to _whd_parse_year2(token)
        if not is_text(token) then
            _whd_fail("two-digit year must be text")
        end
        if length(token) is not 2 or not _whd_is_all_digits(token) then
            _whd_fail("two-digit year must be two digits")
        end
        set whd_py2_value to _whd_digits_to_number(token, "two-digit year")
        if whd_py2_value >= 69 then
            give back 1900 + whd_py2_value
        end
        give back 2000 + whd_py2_value
    end

    to parse_imf_fixdate(value)
        set whd_imf_tokens to _whd_tokenize(value)
        if length(whd_imf_tokens) is not 6 then
            _whd_fail("IMF-fixdate must have six fields")
        end
        if not _whd_has_comma(whd_imf_tokens[0]) then
            _whd_fail("IMF-fixdate weekday must be followed by a comma")
        end
        set whd_imf_weekday to _whd_weekday_number(_whd_strip_comma(whd_imf_tokens[0]))
        if whd_imf_weekday is nothing then
            _whd_fail("invalid weekday name")
        end
        if length(whd_imf_tokens[1]) is not 2 then
            _whd_fail("IMF-fixdate day must be two digits")
        end
        set whd_imf_day to _whd_parse_day(whd_imf_tokens[1], "day")
        set whd_imf_month to _whd_month_number(whd_imf_tokens[2])
        if whd_imf_month is nothing then
            _whd_fail("invalid month name")
        end
        set whd_imf_year to _whd_parse_year4(whd_imf_tokens[3])
        set whd_imf_time to _whd_parse_time(whd_imf_tokens[4])
        set whd_imf_offset to _whd_parse_zone(whd_imf_tokens[5])
        give back _whd_make_epoch(whd_imf_year, whd_imf_month, whd_imf_day, whd_imf_time.hour, whd_imf_time.minute, whd_imf_time.second, whd_imf_offset, whd_imf_weekday)
    end

    to parse_rfc850(value)
        set whd_r85_tokens to _whd_tokenize(value)
        if length(whd_r85_tokens) is not 4 then
            _whd_fail("RFC 850 date must have four fields")
        end
        if not _whd_has_comma(whd_r85_tokens[0]) then
            _whd_fail("RFC 850 weekday must be followed by a comma")
        end
        set whd_r85_weekday to _whd_weekday_number(_whd_strip_comma(whd_r85_tokens[0]))
        if whd_r85_weekday is nothing then
            _whd_fail("invalid weekday name")
        end
        set whd_r85_parts to text.split(whd_r85_tokens[1], "-")
        if length(whd_r85_parts) is not 3 then
            _whd_fail("RFC 850 date must use DD-Mon-YY")
        end
        if length(whd_r85_parts[0]) is not 2 then
            _whd_fail("RFC 850 day must be two digits")
        end
        set whd_r85_day to _whd_parse_day(whd_r85_parts[0], "day")
        set whd_r85_month to _whd_month_number(whd_r85_parts[1])
        if whd_r85_month is nothing then
            _whd_fail("invalid month name")
        end
        set whd_r85_year to _whd_parse_year2(whd_r85_parts[2])
        set whd_r85_time to _whd_parse_time(whd_r85_tokens[2])
        set whd_r85_offset to _whd_parse_zone(whd_r85_tokens[3])
        give back _whd_make_epoch(whd_r85_year, whd_r85_month, whd_r85_day, whd_r85_time.hour, whd_r85_time.minute, whd_r85_time.second, whd_r85_offset, whd_r85_weekday)
    end

    to parse_asctime(value)
        set whd_asc_tokens to _whd_tokenize(value)
        if length(whd_asc_tokens) is not 5 and length(whd_asc_tokens) is not 6 then
            _whd_fail("asctime date must have five or six fields")
        end
        if _whd_has_comma(whd_asc_tokens[0]) then
            _whd_fail("asctime weekday must not be followed by a comma")
        end
        set whd_asc_weekday to _whd_weekday_number(whd_asc_tokens[0])
        if whd_asc_weekday is nothing then
            _whd_fail("invalid weekday name")
        end
        set whd_asc_month to _whd_month_number(whd_asc_tokens[1])
        if whd_asc_month is nothing then
            _whd_fail("invalid month name")
        end
        if length(whd_asc_tokens[2]) > 2 then
            _whd_fail("asctime day must be one or two digits")
        end
        set whd_asc_day to _whd_parse_day(whd_asc_tokens[2], "day")
        set whd_asc_time to _whd_parse_time(whd_asc_tokens[3])
        set whd_asc_year to _whd_parse_year4(whd_asc_tokens[4])
        set whd_asc_offset to 0
        if length(whd_asc_tokens) is 6 then
            set whd_asc_offset to _whd_parse_zone(whd_asc_tokens[5])
        end
        give back _whd_make_epoch(whd_asc_year, whd_asc_month, whd_asc_day, whd_asc_time.hour, whd_asc_time.minute, whd_asc_time.second, whd_asc_offset, whd_asc_weekday)
    end

    to parse_http_date(value)
        set whd_phd_tokens to _whd_tokenize(value)
        set whd_phd_count to length(whd_phd_tokens)
        if whd_phd_count is 6 then
            if _whd_has_comma(whd_phd_tokens[0]) then
                give back parse_imf_fixdate(value)
            end
            give back parse_asctime(value)
        end
        if whd_phd_count is 4 then
            if text.index_of(whd_phd_tokens[1], "-") is not nothing then
                give back parse_rfc850(value)
            end
        end
        if whd_phd_count is 5 then
            give back parse_asctime(value)
        end
        _whd_fail("not a recognised HTTP-date")
        give back nothing
    end

    to format_http_date(epoch)
        if not is_number(epoch) then
            _whd_fail("epoch seconds must be a number")
        end
        if not _whd_is_finite_number(epoch) then
            _whd_fail("epoch seconds must be a finite number")
        end
        set whd_fmt_epoch to math.floor(epoch)
        if whd_fmt_epoch < WHD_MIN_EPOCH or whd_fmt_epoch > WHD_MAX_EPOCH then
            _whd_fail("epoch is outside the supported 0000-9999 year range")
        end
        set whd_fmt_days to math.floor(whd_fmt_epoch / WHD_SECONDS_PER_DAY)
        set whd_fmt_remainder to whd_fmt_epoch - whd_fmt_days * WHD_SECONDS_PER_DAY
        set whd_fmt_civil to _whd_civil_from_days(whd_fmt_days)
        if whd_fmt_civil.year < 0 or whd_fmt_civil.year > 9999 then
            _whd_fail("epoch is outside the supported 0000-9999 year range")
        end
        set whd_fmt_weekday to _whd_mod(whd_fmt_days + 4, 7)
        set whd_fmt_hour to math.floor(whd_fmt_remainder / 3600)
        set whd_fmt_after_hour to whd_fmt_remainder - whd_fmt_hour * 3600
        set whd_fmt_minute to math.floor(whd_fmt_after_hour / 60)
        set whd_fmt_second to whd_fmt_after_hour - whd_fmt_minute * 60
        set whd_fmt_text to WHD_SHORT_WEEKDAYS[whd_fmt_weekday] + ", " + _whd_pad(whd_fmt_civil.day, 2) + " " + WHD_SHORT_MONTHS[whd_fmt_civil.month - 1] + " " + _whd_pad(whd_fmt_civil.year, 4) + " " + _whd_pad(whd_fmt_hour, 2) + ":" + _whd_pad(whd_fmt_minute, 2) + ":" + _whd_pad(whd_fmt_second, 2) + " GMT"
        give back whd_fmt_text
    end

    export format_http_date, parse_http_date, parse_imf_fixdate, parse_rfc850, parse_asctime
end
