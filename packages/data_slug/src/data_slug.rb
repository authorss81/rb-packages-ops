// data_slug - pure Redblue slug and text normalizer.
//
// slugify_text turns arbitrary text into an ASCII slug. normalize_whitespace
// collapses every run of Unicode whitespace to one space and trims the ends.
// strip_diacritics replaces precomposed Latin letters with their base ASCII
// letters and removes combining diacritical marks.
//
// Every local carries a function-specific prefix so an assignment cannot land
// in a caller's same-named binding.

module data_slug
    constant DS_ACCENTS to "ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝàáâãäåçèéêëìíîïðñòóôõöøùúûüýÿĀāĂăĄąĆćĈĉĊċČčĎďĐđĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĦħĨĩĪīĬĭĮįİıĴĵĶķĹĺĻļĽľŁłŃńŅņŇňŊŋŌōŎŏŐőŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŦŧŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽžſƀƁƂƃƇƈƋƌƑƒƘƙƚƞƠơƤƥƧƨƬƭƯưƳƴƵƶǍǎǏǐǑǒǓǔǕǖǗǘǙǚǛǜǞǟǠǡǤǥǦǧǨǩǪǫǬǭǮǯǰǴǵǸǹǺǻȀȁȂȃȄȅȆȇȈȉȊȋȌȍȎȏȐȑȒȓȔȕȖȗȘșȚțȜȝȞȟȠȦȧȨȩȪȫȬȭȮȯȰȱȲȳȽḀḁḂḃḄḅḆḇḈḉḊḋḌḍḎḏḐḑḒḓḔḕḖḗḘḙḚḛḜḝḞḟḠḡḢḣḤḥḦḧḨḩḪḫḬḭḮḯḰḱḲḳḴḵḶḷḸḹḺḻḼḽḾḿṀṁṂṃṄṅṆṇṈṉṊṋṌṍṎṏṐṑṒṓṔṕṖṗṘṙṚṛṜṝṞṟṠṡṢṣṤṥṦṧṨṩṪṫṬṭṮṯṰṱṲṳṴṵṶṷṸṹṺṻṼṽṾṿẀẁẂẃẄẅẆẇẈẉẊẋẌẍẎẏẐẑẒẓẔẕẖẗẘẙẛẠạẢảẤấẦầẨẩẪẫẬậẮắẰằẲẳẴẵẶặẸẹẺẻẼẽẾếỀềỂểỄễỆệỈỉỊịỌọỎỏỐốỒồỔổỖỗỘộỚớỜờỞởỠỡỢợỤụỦủỨứỪừỬửỮữỰựỲỳỴỵỶỷỸỹ"

    constant DS_BASES to "AAAAAACEEEEIIIIDNOOOOOOUUUUYaaaaaaceeeeiiiidnoooooouuuuyyAaAaAaCcCcCcCcDdDdEeEeEeEeEeGgGgGgGgHhHhIiIiIiIiIiJjKkLlLlLlLlNnNnNnNnOoOoOoRrRrRrSsSsSsSsTtTtTtUuUuUuUuUuUuWwYyYZzZzZzsbBBbCcDdFfKklnOoPpSsTtUuYyZzAaIiOoUuUuUuUuUuAaAaGgGgKkOoOoZzjGgNnAaAaAaEeEeIiIiOoOoRrRrUuUuSsTtYyHhNAaEeOoOoOoOoYyLAaBbBbBbCcDdDdDdDdDdEeEeEeEeEeFfGgHhHhHhHhHhIiIiKkKkKkLlLlLlLlMmMmMmNnNnNnNnOoOoOoOoPpPpRrRrRrRrSsSsSsSsSsTtTtTtTtUuUuUuUuUuVvVvWwWwWwWwWwXxXxYyZzZzZzhtwysAaAaAaAaAaAaAaAaAaAaAaAaEeEeEeEeEeEeEeEeIiIiOoOoOoOoOoOoOoOoOoOoOoOoUuUuUuUuUuUuUuYyYyYyYy"

    constant DS_EXPANSIONS to [
        ["Æ", "AE"],
        ["Þ", "TH"],
        ["ß", "ss"],
        ["æ", "ae"],
        ["þ", "th"],
        ["Ĳ", "IJ"],
        ["ĳ", "ij"],
        ["Œ", "OE"],
        ["œ", "oe"],
        ["ƕ", "hv"],
        ["Ǆ", "DZ"],
        ["ǅ", "Dz"],
        ["ǆ", "dz"],
        ["Ǉ", "LJ"],
        ["ǈ", "Lj"],
        ["ǉ", "lj"],
        ["Ǌ", "NJ"],
        ["ǋ", "Nj"],
        ["ǌ", "nj"],
        ["Ǳ", "DZ"],
        ["ǲ", "Dz"],
        ["ǳ", "dz"],
        ["Ƕ", "HV"],
        ["ẞ", "SS"]
    ]

    constant DS_COMBINING to "\u0300\u0301\u0302\u0303\u0304\u0305\u0306\u0307\u0308\u0309\u030a\u030b\u030c\u030d\u030e\u030f\u0310\u0311\u0312\u0313\u0314\u0315\u0316\u0317\u0318\u0319\u031a\u031b\u031c\u031d\u031e\u031f\u0320\u0321\u0322\u0323\u0324\u0325\u0326\u0327\u0328\u0329\u032a\u032b\u032c\u032d\u032e\u032f\u0330\u0331\u0332\u0333\u0334\u0335\u0336\u0337\u0338\u0339\u033a\u033b\u033c\u033d\u033e\u033f\u0340\u0341\u0342\u0343\u0344\u0345\u0346\u0347\u0348\u0349\u034a\u034b\u034c\u034d\u034e\u034f\u0350\u0351\u0352\u0353\u0354\u0355\u0356\u0357\u0358\u0359\u035a\u035b\u035c\u035d\u035e\u035f\u0360\u0361\u0362\u0363\u0364\u0365\u0366\u0367\u0368\u0369\u036a\u036b\u036c\u036d\u036e\u036f"

    constant DS_WHITESPACE to " \t\n\r\u000b\u000c\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000"

    to _ds_fail(reason)
        assert(no, "data_slug: " + reason)
        give back nothing
    end

    to _ds_require_text(value, label)
        if not is_text(value) then
            _ds_fail(label + " must be text")
        end
        give back value
    end

    to _ds_is_whitespace(character)
        if text.index_of(DS_WHITESPACE, character) is not nothing then
            give back yes
        end
        give back no
    end

    to _ds_map_character(character)
        for each ds_pair in DS_EXPANSIONS
            if character is ds_pair[0] then
                give back ds_pair[1]
            end
        end

        set ds_map_index to text.index_of(DS_ACCENTS, character)
        if ds_map_index is not nothing then
            give back text.slice(DS_BASES, ds_map_index, 1)
        end

        if text.index_of(DS_COMBINING, character) is not nothing then
            give back ""
        end

        give back character
    end

    to _ds_is_slug_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyz0123456789", character) is not nothing then
            give back yes
        end
        give back no
    end

    to strip_diacritics(value)
        set ds_sd_text to _ds_require_text(value, "strip_diacritics text")
        set ds_sd_result to ""
        set ds_sd_index to 0
        while ds_sd_index is less than length(ds_sd_text)
            set ds_sd_character to text.slice(ds_sd_text, ds_sd_index, 1)
            set ds_sd_result to ds_sd_result + _ds_map_character(ds_sd_character)
            set ds_sd_index to ds_sd_index + 1
        end
        give back ds_sd_result
    end

    to normalize_whitespace(value)
        set ds_nw_text to _ds_require_text(value, "normalize_whitespace text")
        set ds_nw_result to ""
        set ds_nw_pending_space to no
        set ds_nw_index to 0
        while ds_nw_index is less than length(ds_nw_text)
            set ds_nw_character to text.slice(ds_nw_text, ds_nw_index, 1)
            if _ds_is_whitespace(ds_nw_character) then
                if ds_nw_result is not "" then
                    set ds_nw_pending_space to yes
                end
            else
                if ds_nw_pending_space then
                    set ds_nw_result to ds_nw_result + " "
                    set ds_nw_pending_space to no
                end
                set ds_nw_result to ds_nw_result + ds_nw_character
            end
            set ds_nw_index to ds_nw_index + 1
        end
        give back ds_nw_result
    end

    to slugify_text(value)
        set ds_sg_text to _ds_require_text(value, "slugify_text text")
        set ds_sg_text to lowercase(strip_diacritics(ds_sg_text))
        set ds_sg_result to ""
        set ds_sg_pending_hyphen to no
        set ds_sg_index to 0
        while ds_sg_index is less than length(ds_sg_text)
            set ds_sg_character to text.slice(ds_sg_text, ds_sg_index, 1)
            if _ds_is_slug_character(ds_sg_character) then
                if ds_sg_pending_hyphen and ds_sg_result is not "" then
                    set ds_sg_result to ds_sg_result + "-"
                end
                set ds_sg_pending_hyphen to no
                set ds_sg_result to ds_sg_result + ds_sg_character
            else
                if ds_sg_result is not "" then
                    set ds_sg_pending_hyphen to yes
                end
            end
            set ds_sg_index to ds_sg_index + 1
        end
        give back ds_sg_result
    end

    export slugify_text, normalize_whitespace, strip_diacritics
end
