// web_html_sanitize - pure Redblue HTML sanitizer and tag utilities.
//
// sanitize_html parses HTML-like input, keeps an allowlist of safe elements and
// attributes, drops dangerous elements together with their raw contents, and
// escapes all remaining text. strip_tags extracts visible text, escape_attr
// serializes a value for a quoted attribute, and allow_tag reports whether a
// tag is in the active allowlist.
//
// The allowlist model follows OWASP-style sanitizers such as bluemonday
// (BSD-3-Clause), bleach (Apache-2.0), and sanitize-html (MIT). Entity and
// parsing rules follow the WHATWG HTML Standard. The implementation is original
// pure Redblue and uses no host-language bindings, filesystem, or network access.
//
// Redblue assignment reuses any live caller binding with the same name, so every
// local below carries a function-specific prefix.

module web_html_sanitize
    constant WHS_SPACE_CHARS to " \t\n\r\u000C"
    constant WHS_LETTERS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
    constant WHS_TAG_NAME_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:_-"
    constant WHS_ATTR_NAME_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:_.-"
    constant WHS_SCHEME_CHARS to "abcdefghijklmnopqrstuvwxyz0123456789+-."
    constant WHS_DIGITS to "0123456789"
    constant WHS_HEX_DIGITS to "0123456789abcdef"
    constant WHS_REPLACEMENT to "\uFFFD"

    constant WHS_VOID_TAGS to ["area", "base", "basefont", "br", "col", "embed", "frame", "hr", "img", "input", "keygen", "link", "meta", "param", "source", "track", "wbr"]

    constant WHS_GLOBAL_ATTRS to ["accesskey", "class", "contenteditable", "dir", "draggable", "hidden", "id", "lang", "role", "spellcheck", "tabindex", "title", "translate", "xml:lang"]

    constant WHS_TAG_ATTRS to [
        ["a", ["href", "hreflang", "media", "name", "rel", "target", "type", "download", "referrerpolicy"]],
        ["blockquote", ["cite"]],
        ["q", ["cite"]],
        ["del", ["cite", "datetime"]],
        ["ins", ["cite", "datetime"]],
        ["time", ["datetime"]],
        ["img", ["src", "srcset", "alt", "width", "height", "loading", "decoding", "referrerpolicy", "crossorigin", "usemap", "ismap", "sizes"]],
        ["table", ["border", "cellpadding", "cellspacing", "align", "valign", "bgcolor", "summary", "width", "height", "frame", "rules"]],
        ["caption", ["align"]],
        ["colgroup", ["span", "width", "align", "valign", "char", "charoff"]],
        ["col", ["span", "width", "align", "valign", "char", "charoff"]],
        ["thead", ["align", "valign", "char", "charoff"]],
        ["tbody", ["align", "valign", "char", "charoff"]],
        ["tfoot", ["align", "valign", "char", "charoff"]],
        ["tr", ["align", "valign", "bgcolor", "char", "charoff"]],
        ["td", ["colspan", "rowspan", "headers", "scope", "abbr", "align", "valign", "width", "height", "nowrap", "bgcolor", "char", "charoff"]],
        ["th", ["colspan", "rowspan", "headers", "scope", "abbr", "align", "valign", "width", "height", "nowrap", "bgcolor", "char", "charoff"]],
        ["ol", ["start", "reversed", "type"]],
        ["ul", ["type"]],
        ["li", ["value", "type"]],
        ["details", ["open"]],
        ["summary", []],
        ["hr", ["width", "size", "align", "noshade", "color"]],
        ["p", ["align"]],
        ["div", ["align"]],
        ["center", []],
        ["font", ["color", "face", "size"]]
    ]

    constant WHS_DEFAULT_TAGS to [
        "a", "abbr", "acronym", "address", "article", "aside", "b", "bdi", "bdo",
        "big", "blockquote", "br", "caption", "center", "cite", "code", "col",
        "colgroup", "data", "dd", "del", "details", "dfn", "div", "dl", "dt",
        "em", "figcaption", "figure", "font", "footer", "h1", "h2", "h3", "h4",
        "h5", "h6", "header", "hgroup", "hr", "i", "img", "ins", "kbd", "li",
        "main", "mark", "nav", "ol", "p", "pre", "q", "rp", "rt", "ruby", "s",
        "samp", "section", "small", "span", "strike", "strong", "sub", "summary",
        "sup", "table", "tbody", "td", "tfoot", "th", "thead", "time", "tr",
        "tt", "u", "ul", "var", "wbr"
    ]

    constant WHS_NEVER_TAGS to [
        "applet", "base", "embed", "fencedframe", "frame", "frameset", "iframe",
        "link", "listing", "math", "meta", "noembed", "noframes", "noscript",
        "object", "plaintext", "portal", "script", "style", "svg", "template",
        "textarea", "title", "xmp"
    ]

    constant WHS_DROP_CONTENT_TAGS to [
        "applet", "base", "embed", "fencedframe", "frame", "frameset", "iframe",
        "link", "listing", "math", "meta", "noembed", "noframes", "noscript",
        "object", "plaintext", "portal", "script", "style", "svg", "template",
        "textarea", "title", "xmp"
    ]

    constant WHS_URL_ATTRS to [
        "action", "background", "cite", "codebase", "data", "download", "dynsrc",
        "formaction", "href", "icon", "imagesrcset", "longdesc", "lowsrc",
        "manifest", "ping", "poster", "profile", "src", "srcset", "usemap",
        "xml:base"
    ]

    constant WHS_BOOLEAN_ATTRS to [
        "allowfullscreen", "async", "autofocus", "autoplay", "checked", "controls",
        "default", "defer", "disabled", "formnovalidate", "hidden", "ismap",
        "itemscope", "loop", "multiple", "muted", "nohref", "nomodule",
        "noresize", "noshade", "novalidate", "nowrap", "open", "playsinline",
        "readonly", "required", "reversed", "selected"
    ]

    constant WHS_SAFE_SCHEMES to [
        "bitcoin", "cid", "ftp", "ftps", "geo", "http", "https", "irc", "ircs",
        "magnet", "mailto", "mid", "news", "nntp", "sms", "tel", "webcal", "xmpp"
    ]

    // Only raster image media types are safe as inline data URLs. SVG and XML
    // variants are deliberately absent because they can carry active content.
    constant WHS_DATA_IMAGE_TYPES to [
        "apng", "avif", "bmp", "gif", "heic", "heif", "ico", "jpeg", "jpg",
        "png", "tiff", "webp", "x-icon", "x-ms-bmp", "x-png", "x-xbitmap",
        "vnd.microsoft.icon"
    ]

    constant WHS_CP1252 to ["€", nothing, "‚", "ƒ", "„", "…", "†", "‡", "ˆ", "‰", "Š", "‹", "Œ", nothing, "Ž", nothing, nothing, "‘", "’", "“", "”", "•", "–", "—", "˜", "™", "š", "›", "œ", nothing, "ž", "Ÿ"]

    constant WHS_NAMED to [
        ["AElig;", "Æ"], ["AElig", "Æ"], ["AMP;", "&"], ["AMP", "&"],
        ["Aacute;", "Á"], ["Aacute", "Á"], ["Acirc;", "Â"], ["Acirc", "Â"],
        ["Agrave;", "À"], ["Agrave", "À"], ["Aring;", "Å"], ["Aring", "Å"],
        ["Atilde;", "Ã"], ["Atilde", "Ã"], ["Auml;", "Ä"], ["Auml", "Ä"],
        ["COPY;", "©"], ["COPY", "©"], ["Ccedil;", "Ç"], ["Ccedil", "Ç"],
        ["ETH;", "Ð"], ["ETH", "Ð"], ["Eacute;", "É"], ["Eacute", "É"],
        ["Ecirc;", "Ê"], ["Ecirc", "Ê"], ["Egrave;", "È"], ["Egrave", "È"],
        ["Euml;", "Ë"], ["Euml", "Ë"], ["GT;", ">"], ["GT", ">"],
        ["Iacute;", "Í"], ["Iacute", "Í"], ["Icirc;", "Î"], ["Icirc", "Î"],
        ["Igrave;", "Ì"], ["Igrave", "Ì"], ["Iuml;", "Ï"], ["Iuml", "Ï"],
        ["LT;", "<"], ["LT", "<"], ["Ntilde;", "Ñ"], ["Ntilde", "Ñ"],
        ["Oacute;", "Ó"], ["Oacute", "Ó"], ["Ocirc;", "Ô"], ["Ocirc", "Ô"],
        ["Ograve;", "Ò"], ["Ograve", "Ò"], ["Oslash;", "Ø"], ["Oslash", "Ø"],
        ["Otilde;", "Õ"], ["Otilde", "Õ"], ["Ouml;", "Ö"], ["Ouml", "Ö"],
        ["QUOT;", "\""], ["QUOT", "\""], ["REG;", "®"], ["REG", "®"],
        ["THORN;", "Þ"], ["THORN", "Þ"], ["Uacute;", "Ú"], ["Uacute", "Ú"],
        ["Ucirc;", "Û"], ["Ucirc", "Û"], ["Ugrave;", "Ù"], ["Ugrave", "Ù"],
        ["Uuml;", "Ü"], ["Uuml", "Ü"], ["Yacute;", "Ý"], ["Yacute", "Ý"],
        ["aacute;", "á"], ["aacute", "á"], ["acirc;", "â"], ["acirc", "â"],
        ["acute;", "´"], ["acute", "´"], ["aelig;", "æ"], ["aelig", "æ"],
        ["agrave;", "à"], ["agrave", "à"], ["amp;", "&"], ["amp", "&"],
        ["apos;", "'"], ["apos", "'"], ["aring;", "å"], ["aring", "å"],
        ["ast;", "*"], ["ast", "*"], ["atilde;", "ã"], ["atilde", "ã"],
        ["auml;", "ä"], ["auml", "ä"], ["brvbar;", "¦"], ["brvbar", "¦"],
        ["bsol;", "\\"], ["bsol", "\\"], ["bull;", "•"], ["bull", "•"],
        ["cap;", "∩"], ["cap", "∩"], ["ccedil;", "ç"], ["ccedil", "ç"],
        ["cedil;", "¸"], ["cedil", "¸"], ["cent;", "¢"], ["cent", "¢"],
        ["check;", "✓"], ["clubs;", "♣"], ["colon;", ":"], ["colon", ":"],
        ["comma;", ","], ["comma", ","], ["commat;", "@"], ["commat", "@"],
        ["copy;", "©"], ["copy", "©"], ["cross;", "✗"], ["cup;", "∪"], ["cup", "∪"],
        ["curren;", "¤"], ["curren", "¤"], ["dagger;", "†"], ["Dagger;", "‡"],
        ["darr;", "↓"], ["dash;", "‐"], ["deg;", "°"], ["deg", "°"],
        ["diams;", "♦"], ["divide;", "÷"], ["divide", "÷"], ["dollar;", "$"],
        ["dollar", "$"], ["eacute;", "é"], ["eacute", "é"], ["ecirc;", "ê"],
        ["ecirc", "ê"], ["egrave;", "è"], ["egrave", "è"], ["empty;", "∅"],
        ["equals;", "="], ["equals", "="], ["equiv;", "≡"], ["euml;", "ë"],
        ["euml", "ë"], ["euro;", "€"], ["excl;", "!"], ["excl", "!"],
        ["exist;", "∃"], ["female;", "♀"], ["forall;", "∀"], ["frac12;", "½"],
        ["frac12", "½"], ["frac14;", "¼"], ["frac14", "¼"], ["frac34;", "¾"],
        ["frac34", "¾"], ["ge;", "≥"], ["grave;", "`"], ["grave", "`"],
        ["gt;", ">"], ["gt", ">"], ["harr;", "↔"], ["hearts;", "♥"],
        ["hellip;", "…"], ["hyphen;", "‐"], ["iacute;", "í"], ["iacute", "í"],
        ["icirc;", "î"], ["icirc", "î"], ["iexcl;", "¡"], ["iexcl", "¡"],
        ["igrave;", "ì"], ["igrave", "ì"], ["infin;", "∞"], ["int;", "∫"],
        ["isin;", "∈"], ["iuml;", "ï"], ["iuml", "ï"], ["larr;", "←"],
        ["laquo;", "«"], ["laquo", "«"], ["lbrack;", "["], ["lbrack", "["],
        ["lcub;", "{"], ["lcub", "{"], ["ldquo;", "“"], ["le;", "≤"],
        ["lowbar;", "_"], ["lowbar", "_"], ["lpar;", "("], ["lpar", "("],
        ["lsquo;", "‘"], ["lt;", "<"], ["lt", "<"], ["male;", "♂"],
        ["mdash;", "—"], ["micro;", "µ"], ["micro", "µ"], ["middot;", "·"],
        ["middot", "·"], ["minus;", "−"], ["nbsp;", "\u00a0"], ["nbsp", "\u00a0"],
        ["ndash;", "–"], ["ne;", "≠"], ["NewLine;", "\n"], ["NewLine", "\n"],
        ["not;", "¬"], ["not", "¬"], ["notin;", "∉"], ["num;", "#"],
        ["num", "#"], ["ntilde;", "ñ"], ["ntilde", "ñ"], ["oacute;", "ó"],
        ["oacute", "ó"], ["ocirc;", "ô"], ["ocirc", "ô"], ["ograve;", "ò"],
        ["ograve", "ò"], ["ordf;", "ª"], ["ordf", "ª"], ["ordm;", "º"],
        ["ordm", "º"], ["or;", "∨"], ["or", "∨"], ["oslash;", "ø"],
        ["oslash", "ø"], ["otilde;", "õ"], ["otilde", "õ"], ["ouml;", "ö"],
        ["ouml", "ö"], ["para;", "¶"], ["para", "¶"], ["part;", "∂"],
        ["percnt;", "%"], ["percnt", "%"], ["period;", "."], ["period", "."],
        ["permil;", "‰"], ["phone;", "☎"], ["plus;", "+"], ["plus", "+"],
        ["plusmn;", "±"], ["plusmn", "±"], ["pound;", "£"], ["pound", "£"],
        ["prime;", "′"], ["Prime;", "″"], ["prod;", "∏"], ["quest;", "?"],
        ["quest", "?"], ["quot;", "\""], ["quot", "\""], ["radic;", "√"],
        ["rarr;", "→"], ["raquo;", "»"], ["raquo", "»"], ["rbrack;", "]"],
        ["rbrack", "]"], ["rcub;", "}"], ["rcub", "}"], ["rdquo;", "”"],
        ["reg;", "®"], ["reg", "®"], ["rpar;", ")"], ["rpar", ")"],
        ["rsquo;", "’"], ["sect;", "§"], ["sect", "§"], ["semi;", ";"],
        ["semi", ";"], ["shy;", "\u00ad"], ["shy", "\u00ad"], ["sol;", "/"],
        ["sol", "/"], ["spades;", "♠"], ["star;", "☆"], ["starf;", "★"],
        ["sub;", "⊂"], ["sub", "⊂"], ["sum;", "∑"], ["sup;", "⊃"],
        ["sup", "⊃"], ["szlig;", "ß"], ["szlig", "ß"], ["Tab;", "\t"],
        ["Tab", "\t"], ["there4;", "∴"], ["times;", "×"], ["times", "×"],
        ["trade;", "™"], ["uarr;", "↑"], ["uacute;", "ú"], ["uacute", "ú"],
        ["ucirc;", "û"], ["ucirc", "û"], ["ugrave;", "ù"], ["ugrave", "ù"],
        ["uml;", "¨"], ["uml", "¨"], ["uuml;", "ü"], ["uuml", "ü"],
        ["vert;", "|"], ["vert", "|"], ["yacute;", "ý"], ["yacute", "ý"],
        ["yen;", "¥"], ["yen", "¥"], ["yuml;", "ÿ"], ["yuml", "ÿ"],
        // The remaining ISO-8859-1 legacy references and the HTML 4
        // constants below are required for longest-match decoding. Without
        // them, names such as &sup1; would incorrectly fall back to a shorter
        // prefix (&sup;) and decode as the wrong symbol.
        ["eth;", "ð"], ["eth", "ð"], ["thorn;", "þ"], ["thorn", "þ"],
        ["iquest;", "¿"], ["iquest", "¿"], ["macr;", "¯"], ["macr", "¯"],
        ["sup1;", "¹"], ["sup1", "¹"], ["sup2;", "²"], ["sup2", "²"],
        ["sup3;", "³"], ["sup3", "³"],
        ["Alpha;", "Α"], ["Beta;", "Β"], ["Gamma;", "Γ"], ["Delta;", "Δ"],
        ["Epsilon;", "Ε"], ["Zeta;", "Ζ"], ["Eta;", "Η"], ["Theta;", "Θ"],
        ["Iota;", "Ι"], ["Kappa;", "Κ"], ["Lambda;", "Λ"], ["Mu;", "Μ"],
        ["Nu;", "Ν"], ["Xi;", "Ξ"], ["Omicron;", "Ο"], ["Pi;", "Π"],
        ["Rho;", "Ρ"], ["Sigma;", "Σ"], ["Tau;", "Τ"], ["Upsilon;", "Υ"],
        ["Phi;", "Φ"], ["Chi;", "Χ"], ["Psi;", "Ψ"], ["Omega;", "Ω"],
        ["alpha;", "α"], ["beta;", "β"], ["gamma;", "γ"], ["delta;", "δ"],
        ["epsilon;", "ε"], ["zeta;", "ζ"], ["eta;", "η"], ["theta;", "θ"],
        ["iota;", "ι"], ["kappa;", "κ"], ["lambda;", "λ"], ["mu;", "μ"],
        ["nu;", "ν"], ["xi;", "ξ"], ["omicron;", "ο"], ["pi;", "π"],
        ["rho;", "ρ"], ["sigmaf;", "ς"], ["sigma;", "σ"], ["tau;", "τ"],
        ["upsilon;", "υ"], ["phi;", "φ"], ["chi;", "χ"], ["psi;", "ψ"],
        ["omega;", "ω"], ["thetasym;", "ϑ"], ["upsih;", "ϒ"], ["piv;", "ϖ"],
        ["oline;", "‾"], ["frasl;", "⁄"], ["weierp;", "℘"], ["image;", "ℑ"],
        ["real;", "ℜ"], ["alefsym;", "ℵ"], ["crarr;", "↵"], ["lArr;", "⇐"],
        ["uArr;", "⇑"], ["rArr;", "⇒"], ["dArr;", "⇓"], ["hArr;", "⇔"],
        ["nabla;", "∇"], ["ni;", "∋"], ["prop;", "∝"], ["ang;", "∠"],
        ["and;", "∧"], ["sim;", "∼"], ["cong;", "≅"], ["asymp;", "≈"],
        ["nsub;", "⊄"], ["nsup;", "⊅"], ["sube;", "⊆"], ["supe;", "⊇"],
        ["nsube;", "⊈"], ["nsupe;", "⊉"], ["subset;", "⊂"], ["supset;", "⊃"],
        ["subseteq;", "⊆"], ["supseteq;", "⊇"], ["subsetneq;", "⊊"],
        ["supsetneq;", "⊋"], ["oplus;", "⊕"], ["otimes;", "⊗"], ["perp;", "⊥"],
        ["sdot;", "⋅"], ["lceil;", "⌈"], ["rceil;", "⌉"], ["lfloor;", "⌊"],
        ["rfloor;", "⌋"], ["lang;", "⟨"], ["rang;", "⟩"], ["loz;", "◊"],
        ["centerdot;", "·"], ["copysr;", "℗"], ["parallel;", "∥"],
        ["divideontimes;", "⋇"],
        // The remaining HTML 4 punctuation and spacing constants. These are
        // terminated references only; their bare forms stay literal in the
        // same way as every other non-legacy name.
        ["OElig;", "Œ"], ["oelig;", "œ"], ["Scaron;", "Š"],
        ["scaron;", "š"], ["Yuml;", "Ÿ"], ["fnof;", "ƒ"],
        ["circ;", "ˆ"], ["tilde;", "˜"], ["lowast;", "∗"],
        ["sbquo;", "‚"], ["bdquo;", "„"], ["lsaquo;", "‹"],
        ["rsaquo;", "›"], ["ensp;", "\u2002"], ["emsp;", "\u2003"],
        ["thinsp;", "\u2009"], ["zwnj;", "\u200c"], ["zwj;", "\u200d"],
        ["lrm;", "\u200e"], ["rlm;", "\u200f"]
    ]

    // HTML only honors a semicolon-less named reference for this legacy set.
    // Keeping the list explicit lets the decoder reject unknown terminated
    // names (such as &sup9;) instead of falling back to a non-legacy prefix.
    constant WHS_LEGACY_NAMED to [
        "AElig", "AMP", "Aacute", "Acirc", "Agrave", "Aring", "Atilde", "Auml",
        "COPY", "Ccedil", "ETH", "Eacute", "Ecirc", "Egrave", "Euml", "GT",
        "Iacute", "Icirc", "Igrave", "Iuml", "LT", "Ntilde", "Oacute", "Ocirc",
        "Ograve", "Oslash", "Otilde", "Ouml", "QUOT", "REG", "THORN", "Uacute",
        "Ucirc", "Ugrave", "Uuml", "Yacute", "aacute", "acirc", "acute",
        "aelig", "agrave", "amp", "aring", "atilde", "auml", "brvbar",
        "ccedil", "cedil", "cent", "copy", "curren", "deg", "divide", "eacute",
        "ecirc", "egrave", "eth", "euml", "frac12", "frac14", "frac34", "gt",
        "iacute", "icirc", "iexcl", "igrave", "iquest", "iuml", "laquo", "lt",
        "macr", "micro", "middot", "nbsp", "not", "ntilde", "oacute", "ocirc",
        "ograve", "ordf", "ordm", "oslash", "otilde", "ouml", "para",
        "plusmn", "pound", "quot", "raquo", "reg", "sect", "shy", "sup1",
        "sup2", "sup3", "szlig", "thorn", "times", "uacute", "ucirc", "ugrave",
        "uml", "uuml", "yacute", "yen", "yuml"
    ]

    // Historical compatibility aliases accepted without a semicolon by this
    // package even though the HTML standard requires the terminator for them.
    constant WHS_BARE_NAMED to ["apos", "colon"]

    // ---------------------------------------------------------------- basics

    to _whs_fail(reason)
        assert(no, "web_html_sanitize: " + reason)
        give back nothing
    end

    to _whs_has_field(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end

    to _whs_field(record, key, fallback)
        if _whs_has_field(record, key) then
            give back collections.field(record, key)
        end
        give back fallback
    end

    to _whs_option(options, names, fallback)
        if not is_record(options) then
            give back fallback
        end
        for each whs_option_name in names
            if _whs_has_field(options, whs_option_name) then
                give back collections.field(options, whs_option_name)
            end
        end
        give back fallback
    end

    to _whs_is_yes(value)
        if value is yes then
            give back yes
        end
        if value is no or value is nothing then
            give back no
        end
        if is_number(value) then
            if value is 0 then
                give back no
            end
            give back yes
        end
        if is_text(value) then
            set whs_yes_word to lowercase(trim(value))
            if whs_yes_word is "yes" or whs_yes_word is "true" or whs_yes_word is "1" or whs_yes_word is "on" then
                give back yes
            end
        end
        give back no
    end

    to _whs_text(value, label)
        if value is nothing then
            give back ""
        end
        if is_text(value) then
            give back value
        end
        if is_number(value) or type_of(value) is "yes/no" then
            give back to_text(value)
        end
        _whs_fail(label + " must be text, a number, or a boolean")
        give back ""
    end

    to _whs_slice(source, start, count)
        set whs_slice_total to length(source)
        if start < 0 or start >= whs_slice_total or count <= 0 then
            give back ""
        end
        set whs_slice_count to count
        if whs_slice_count > whs_slice_total - start then
            set whs_slice_count to whs_slice_total - start
        end
        give back text.slice(source, start, whs_slice_count)
    end

    to _whs_list_has(items, wanted)
        for each whs_lh_item in items
            if whs_lh_item is wanted then
                give back yes
            end
        end
        give back no
    end

    to _whs_lower_list(items)
        set whs_ll_result to []
        for each whs_ll_item in items
            if is_text(whs_ll_item) then
                set whs_ll_result to push(whs_ll_result, lowercase(trim(whs_ll_item)))
            end
        end
        give back whs_ll_result
    end

    to _whs_is_space(character)
        if character is "" then
            give back no
        end
        give back text.contains(WHS_SPACE_CHARS, character)
    end

    to _whs_is_letter(character)
        if character is "" then
            give back no
        end
        give back text.contains(WHS_LETTERS, character)
    end

    to _whs_is_digit(character)
        if character is "" then
            give back no
        end
        give back text.contains(WHS_DIGITS, character)
    end

    to _whs_is_hex_digit(character)
        if character is "" then
            give back no
        end
        give back text.contains(WHS_HEX_DIGITS, lowercase(character))
    end

    to _whs_hex_value(character)
        give back text.index_of(WHS_HEX_DIGITS, lowercase(character))
    end

    to _whs_remove_controls(value)
        set whs_rc_result to ""
        set whs_rc_index to 0
        while whs_rc_index < length(value)
            set whs_rc_character to text.slice(value, whs_rc_index, 1)
            set whs_rc_bytes to bytes.from_text(whs_rc_character)
            set whs_rc_drop to no
            if length(whs_rc_bytes) is 1 then
                set whs_rc_byte to whs_rc_bytes[0]
                if whs_rc_byte < 32 or whs_rc_byte is 127 then
                    set whs_rc_drop to yes
                end
            end
            if whs_rc_drop is no then
                set whs_rc_result to whs_rc_result + whs_rc_character
            end
            set whs_rc_index to whs_rc_index + 1
        end
        give back whs_rc_result
    end

    // -------------------------------------------------------------- entities

    to _whs_utf8_text(codepoint)
        set whs_utf8_bytes to []
        if codepoint < 128 then
            set whs_utf8_bytes to push(whs_utf8_bytes, codepoint)
        else if codepoint < 2048 then
            set whs_utf8_bytes to push(whs_utf8_bytes, 192 + math.floor(codepoint / 64))
            set whs_utf8_bytes to push(whs_utf8_bytes, 128 + codepoint % 64)
        else if codepoint < 65536 then
            set whs_utf8_bytes to push(whs_utf8_bytes, 224 + math.floor(codepoint / 4096))
            set whs_utf8_bytes to push(whs_utf8_bytes, 128 + math.floor(codepoint / 64) % 64)
            set whs_utf8_bytes to push(whs_utf8_bytes, 128 + codepoint % 64)
        else
            set whs_utf8_bytes to push(whs_utf8_bytes, 240 + math.floor(codepoint / 262144))
            set whs_utf8_bytes to push(whs_utf8_bytes, 128 + math.floor(codepoint / 4096) % 64)
            set whs_utf8_bytes to push(whs_utf8_bytes, 128 + math.floor(codepoint / 64) % 64)
            set whs_utf8_bytes to push(whs_utf8_bytes, 128 + codepoint % 64)
        end
        give back bytes.text(whs_utf8_bytes)
    end

    to _whs_codepoint_text(codepoint)
        if codepoint is 0 then
            give back WHS_REPLACEMENT
        end
        if codepoint > 1114111 then
            give back WHS_REPLACEMENT
        end
        if codepoint >= 55296 and codepoint <= 57343 then
            give back WHS_REPLACEMENT
        end
        if codepoint >= 64976 and codepoint <= 65007 then
            give back ""
        end
        set whs_cp_tail to codepoint % 65536
        if whs_cp_tail is 65534 or whs_cp_tail is 65535 then
            give back ""
        end
        if codepoint >= 1 and codepoint <= 8 then
            give back ""
        end
        if codepoint is 11 then
            give back ""
        end
        if codepoint >= 14 and codepoint <= 31 then
            give back ""
        end
        if codepoint is 127 then
            give back ""
        end
        if codepoint >= 128 and codepoint <= 159 then
            set whs_cp_1252 to WHS_CP1252[codepoint - 128]
            if whs_cp_1252 is not nothing then
                give back whs_cp_1252
            end
        end
        give back _whs_utf8_text(codepoint)
    end

    to _whs_numeric_entity(source, amp_index, attribute_mode)
        set whs_ne_total to length(source)
        set whs_ne_index to amp_index + 1
        if whs_ne_index >= whs_ne_total then
            give back nothing
        end
        if text.slice(source, whs_ne_index, 1) is not "#" then
            give back nothing
        end
        set whs_ne_index to whs_ne_index + 1
        set whs_ne_hex to no
        if whs_ne_index < whs_ne_total then
            set whs_ne_marker to text.slice(source, whs_ne_index, 1)
            if whs_ne_marker is "x" or whs_ne_marker is "X" then
                set whs_ne_hex to yes
                set whs_ne_index to whs_ne_index + 1
            end
        end
        set whs_ne_base to 10
        if whs_ne_hex then
            set whs_ne_base to 16
        end
        set whs_ne_start to whs_ne_index
        set whs_ne_value to 0
        set whs_ne_overflow to no
        while whs_ne_index < whs_ne_total
            set whs_ne_character to text.slice(source, whs_ne_index, 1)
            if whs_ne_hex then
                if not _whs_is_hex_digit(whs_ne_character) then
                    break
                end
                set whs_ne_digit to _whs_hex_value(whs_ne_character)
            else
                if not _whs_is_digit(whs_ne_character) then
                    break
                end
                set whs_ne_digit to text.index_of(WHS_DIGITS, whs_ne_character)
            end
            if not whs_ne_overflow then
                set whs_ne_value to whs_ne_value * whs_ne_base + whs_ne_digit
                if whs_ne_value > 1114111 then
                    set whs_ne_overflow to yes
                end
            end
            set whs_ne_index to whs_ne_index + 1
        end
        if whs_ne_index is whs_ne_start then
            give back nothing
        end
        if whs_ne_index < whs_ne_total then
            if text.slice(source, whs_ne_index, 1) is ";" then
                set whs_ne_index to whs_ne_index + 1
            end
        end
        if whs_ne_overflow then
            give back {value: WHS_REPLACEMENT, stop: whs_ne_index}
        end
        // attribute escape_attr serializes ASCII controls as numeric
        // references. Preserve those controls when the reference is read back
        // in an attribute so a second sanitize pass is byte-identical. URL
        // checks still remove control bytes before looking at the scheme, and
        // text-mode decoding keeps its established drop behavior.
        if attribute_mode then
            if whs_ne_value >= 1 and whs_ne_value <= 8 then
                give back {value: _whs_utf8_text(whs_ne_value), stop: whs_ne_index}
            end
            if whs_ne_value is 11 or whs_ne_value is 127 then
                give back {value: _whs_utf8_text(whs_ne_value), stop: whs_ne_index}
            end
            if whs_ne_value >= 14 and whs_ne_value <= 31 then
                give back {value: _whs_utf8_text(whs_ne_value), stop: whs_ne_index}
            end
        end
        give back {value: _whs_codepoint_text(whs_ne_value), stop: whs_ne_index}
    end

    to _whs_is_entity_char(character)
        if character is "" then
            give back no
        end
        if text.contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", character) then
            give back yes
        end
        give back no
    end

    to _whs_named_lookup(name)
        for each whs_nl_pair in WHS_NAMED
            if whs_nl_pair[0] is name then
                give back whs_nl_pair[1]
            end
        end
        give back nothing
    end

    to _whs_named_entity(source, amp_index, attribute_mode)
        set whs_ename_total to length(source)
        set whs_ename_after to amp_index + 1
        set whs_ename_run to 0
        while whs_ename_after + whs_ename_run < whs_ename_total and whs_ename_run < 40
            set whs_ename_character to text.slice(source, whs_ename_after + whs_ename_run, 1)
            if not _whs_is_entity_char(whs_ename_character) then
                break
            end
            set whs_ename_run to whs_ename_run + 1
        end
        if whs_ename_run is 0 then
            give back nothing
        end
        set whs_ename_available to whs_ename_run
        set whs_ename_terminated to no
        if whs_ename_after + whs_ename_available < whs_ename_total then
            if text.slice(source, whs_ename_after + whs_ename_available, 1) is ";" then
                set whs_ename_available to whs_ename_available + 1
                set whs_ename_terminated to yes
            end
        end
        set whs_ename_length to whs_ename_available
        while whs_ename_length > 0
            set whs_ename_candidate to text.slice(source, whs_ename_after, whs_ename_length)
            set whs_ename_value to _whs_named_lookup(whs_ename_candidate)
            if whs_ename_value is not nothing then
                if text.slice(whs_ename_candidate, whs_ename_length - 1, 1) is not ";" then
                    // A terminated name only falls back to a shorter prefix
                    // when that prefix is a genuine legacy reference. Without
                    // this guard an unknown name such as &sup9; would be
                    // rewritten as &sup; plus "9;", which is not HTML.
                    if whs_ename_terminated then
                        if _whs_list_has(WHS_LEGACY_NAMED, whs_ename_candidate) is no then
                            set whs_ename_value to nothing
                        end
                    else if _whs_list_has(WHS_LEGACY_NAMED, whs_ename_candidate) is no and _whs_list_has(WHS_BARE_NAMED, whs_ename_candidate) is no then
                        // Bare non-legacy names such as &bull or &sup are
                        // literal in HTML; only the documented compatibility
                        // aliases and the legacy set may omit the semicolon.
                        set whs_ename_value to nothing
                    end
                end
            end
            if whs_ename_value is not nothing then
                set whs_ename_stop to whs_ename_after + whs_ename_length
                // In attribute values the HTML tokenizer does not honor a
                // semicolon-less legacy named reference when the following
                // character is alphanumeric or "=". Keeping such input literal
                // matches browsers and prevents query strings like "&copy=2"
                // from being silently rewritten.
                if attribute_mode then
                    if text.slice(whs_ename_candidate, whs_ename_length - 1, 1) is not ";" then
                        if whs_ename_stop < whs_ename_total then
                            set whs_ename_next to text.slice(source, whs_ename_stop, 1)
                            if _whs_is_entity_char(whs_ename_next) or whs_ename_next is "=" then
                                give back nothing
                            end
                        end
                    end
                end
                give back {value: whs_ename_value, stop: whs_ename_stop}
            end
            set whs_ename_length to whs_ename_length - 1
        end
        give back nothing
    end

    to _whs_unescape(value, attribute_mode)
        // Most text has no character references; return it without walking a
        // character at a time. When an ampersand exists the reference scanner
        // below handles it.
        if not text.contains(value, "&") then
            give back value
        end
        set whs_unescape_output to ""
        set whs_unescape_index to 0
        while whs_unescape_index < length(value)
            set whs_unescape_character to text.slice(value, whs_unescape_index, 1)
            if whs_unescape_character is not "&" then
                set whs_unescape_output to whs_unescape_output + whs_unescape_character
                set whs_unescape_index to whs_unescape_index + 1
            else
                set whs_unescape_entity to nothing
                if whs_unescape_index + 1 < length(value) then
                    if text.slice(value, whs_unescape_index + 1, 1) is "#" then
                        set whs_unescape_entity to _whs_numeric_entity(value, whs_unescape_index, attribute_mode)
                    else
                        set whs_unescape_entity to _whs_named_entity(value, whs_unescape_index, attribute_mode)
                    end
                end
                if whs_unescape_entity is nothing then
                    set whs_unescape_output to whs_unescape_output + "&"
                    set whs_unescape_index to whs_unescape_index + 1
                else
                    set whs_unescape_output to whs_unescape_output + whs_unescape_entity.value
                    set whs_unescape_index to whs_unescape_entity.stop
                end
            end
        end
        give back whs_unescape_output
    end

    // -------------------------------------------------------------- escaping

    to _whs_escape_char(character, attribute_mode)
        if character is "&" then
            give back "&amp;"
        end
        if character is "<" then
            give back "&lt;"
        end
        if character is ">" then
            give back "&gt;"
        end
        if character is "\"" then
            give back "&quot;"
        end
        if character is "'" then
            give back "&#x27;"
        end
        if attribute_mode then
            if character is "\uFFFD" then
                give back "&#xFFFD;"
            end
            set whs_ec_bytes to bytes.from_text(character)
            if length(whs_ec_bytes) is 1 then
                set whs_ec_byte to whs_ec_bytes[0]
                if whs_ec_byte is 0 then
                    give back "&#xFFFD;"
                end
                if whs_ec_byte < 32 or whs_ec_byte is 127 then
                    give back "&#x" + uppercase(hex.encode([whs_ec_byte])) + ";"
                end
            end
        end
        give back character
    end

    to _whs_escape_attr_text(value)
        set whs_eattr_source to _whs_text(value, "attribute value")
        // Ordered replacement handles every special character in a few linear
        // scans. None of the replacements introduces a byte that a later pass
        // rewrites, so the result matches the character loop exactly.
        set whs_eattr_fast to text.replace(whs_eattr_source, "&", "&amp;")
        set whs_eattr_fast to text.replace(whs_eattr_fast, "<", "&lt;")
        set whs_eattr_fast to text.replace(whs_eattr_fast, ">", "&gt;")
        set whs_eattr_fast to text.replace(whs_eattr_fast, "\"", "&quot;")
        set whs_eattr_fast to text.replace(whs_eattr_fast, "'", "&#x27;")
        if not text.contains(whs_eattr_fast, WHS_REPLACEMENT) then
            set whs_eattr_needs_loop to no
            for each whs_eattr_byte in bytes.from_text(whs_eattr_fast)
                if whs_eattr_byte < 32 or whs_eattr_byte is 127 then
                    set whs_eattr_needs_loop to yes
                    break
                end
            end
            if whs_eattr_needs_loop is no then
                give back whs_eattr_fast
            end
        end
        set whs_eattr_output to ""
        set whs_eattr_index to 0
        while whs_eattr_index < length(whs_eattr_source)
            set whs_eattr_character to text.slice(whs_eattr_source, whs_eattr_index, 1)
            set whs_eattr_output to whs_eattr_output + _whs_escape_char(whs_eattr_character, yes)
            set whs_eattr_index to whs_eattr_index + 1
        end
        give back whs_eattr_output
    end

    to _whs_escape_text(value)
        set whs_etext_source to _whs_text(value, "text")
        // The three text escapes never introduce a character that the next
        // pass would rewrite, so ordered replacement is equivalent to the
        // character loop and runs in a few linear scans instead.
        set whs_etext_output to text.replace(whs_etext_source, "&", "&amp;")
        set whs_etext_output to text.replace(whs_etext_output, "<", "&lt;")
        set whs_etext_output to text.replace(whs_etext_output, ">", "&gt;")
        give back whs_etext_output
    end

    // ------------------------------------------------------------ allowlists

    to _whs_config(options)
        set whs_cfg_tags to WHS_DEFAULT_TAGS
        set whs_cfg_global to []
        set whs_cfg_tag_attrs to []
        if is_list(options) then
            set whs_cfg_tags to _whs_lower_list(options)
        else if is_text(options) then
            set whs_cfg_tags to [lowercase(trim(options))]
        else if is_record(options) then
            set whs_cfg_tag_option to _whs_option(options, ["allow_tags", "allowed_tags", "allowedTags", "tags", "allow", "allowed", "valid_tags", "validTags"], nothing)
            if is_list(whs_cfg_tag_option) then
                set whs_cfg_tags to _whs_lower_list(whs_cfg_tag_option)
            else if is_text(whs_cfg_tag_option) then
                set whs_cfg_tags to [lowercase(trim(whs_cfg_tag_option))]
            end
            set whs_cfg_attr_option to _whs_option(options, ["allow_attributes", "allowed_attributes", "allowedAttributes", "allowedAttrs", "allow_attrs", "allowed_attrs", "attrs", "attributes"], nothing)
            if is_list(whs_cfg_attr_option) then
                for each whs_cfg_attr_item in whs_cfg_attr_option
                    if is_list(whs_cfg_attr_item) then
                        if length(whs_cfg_attr_item) >= 2 then
                            if is_list(whs_cfg_attr_item[1]) then
                                if is_text(whs_cfg_attr_item[0]) then
                                    set whs_cfg_tag_attrs to push(whs_cfg_tag_attrs, {tag: lowercase(trim(whs_cfg_attr_item[0])), attrs: _whs_lower_list(whs_cfg_attr_item[1])})
                                else if is_number(whs_cfg_attr_item[0]) then
                                    set whs_cfg_tag_attrs to push(whs_cfg_tag_attrs, {tag: to_text(whs_cfg_attr_item[0]), attrs: _whs_lower_list(whs_cfg_attr_item[1])})
                                end
                            end
                        end
                    else if is_text(whs_cfg_attr_item) then
                        set whs_cfg_global to push(whs_cfg_global, lowercase(trim(whs_cfg_attr_item)))
                    end
                end
            else if is_text(whs_cfg_attr_option) then
                set whs_cfg_global to push(whs_cfg_global, lowercase(trim(whs_cfg_attr_option)))
            else if is_record(whs_cfg_attr_option) then
                for each whs_cfg_attr_key in keys(whs_cfg_attr_option)
                    set whs_cfg_attr_value to collections.field(whs_cfg_attr_option, whs_cfg_attr_key)
                    if is_list(whs_cfg_attr_value) then
                        if whs_cfg_attr_key is "*" or whs_cfg_attr_key is "global" then
                            set whs_cfg_global to _whs_lower_list(whs_cfg_attr_value)
                        else
                            set whs_cfg_tag_attrs to push(whs_cfg_tag_attrs, {tag: lowercase(trim(whs_cfg_attr_key)), attrs: _whs_lower_list(whs_cfg_attr_value)})
                        end
                    end
                end
            end
        end
        give back collections.namedtuple(["tags", "global_attrs", "tag_attrs"], [whs_cfg_tags, whs_cfg_global, whs_cfg_tag_attrs])
    end

    to _whs_tag_allowed(name, config)
        set whs_ta_name to lowercase(name)
        if _whs_list_has(WHS_NEVER_TAGS, whs_ta_name) then
            give back no
        end
        give back _whs_list_has(config.tags, whs_ta_name)
    end

    to _whs_default_attr_allowed(tag, name)
        for each whs_daa_pair in WHS_TAG_ATTRS
            if whs_daa_pair[0] is tag then
                give back _whs_list_has(whs_daa_pair[1], name)
            end
        end
        give back no
    end

    to _whs_attr_allowed(tag, name, config)
        set whs_aa_name to lowercase(name)
        if whs_aa_name is "" then
            give back no
        end
        if _whs_valid_attr_name(whs_aa_name) is no then
            give back no
        end
        if text.starts_with(whs_aa_name, "on") then
            give back no
        end
        if whs_aa_name is "style" or whs_aa_name is "srcdoc" then
            give back no
        end
        if text.starts_with(whs_aa_name, "data-") or text.starts_with(whs_aa_name, "aria-") then
            give back yes
        end
        if _whs_list_has(WHS_GLOBAL_ATTRS, whs_aa_name) then
            give back yes
        end
        if _whs_list_has(config.global_attrs, whs_aa_name) then
            give back yes
        end
        for each whs_aa_entry in config.tag_attrs
            if whs_aa_entry.tag is tag or whs_aa_entry.tag is "*" then
                if _whs_list_has(whs_aa_entry.attrs, whs_aa_name) then
                    give back yes
                end
            end
        end
        give back _whs_default_attr_allowed(tag, whs_aa_name)
    end

    to _whs_is_void(name)
        give back _whs_list_has(WHS_VOID_TAGS, lowercase(name))
    end

    to _whs_is_boolean_attr(name)
        give back _whs_list_has(WHS_BOOLEAN_ATTRS, lowercase(name))
    end

    to _whs_is_url_attr(name)
        set whs_iua_name to lowercase(name)
        if _whs_list_has(WHS_URL_ATTRS, whs_iua_name) then
            give back yes
        end
        // SVG-style namespaced link attributes are URI-valued even though the
        // exact local name ("href", "src", ...) is hidden behind the prefix.
        // Treating every xlink:* attribute as a URL keeps custom allowlists from
        // smuggling an unchecked javascript: target through a namespaced name.
        if text.starts_with(whs_iua_name, "xlink:") then
            give back yes
        end
        give back no
    end

    to _whs_is_drop_content(name)
        give back _whs_list_has(WHS_DROP_CONTENT_TAGS, lowercase(name))
    end

    // ------------------------------------------------------------- URL rules

    to _whs_valid_scheme(scheme)
        if scheme is "" then
            give back no
        end
        if not _whs_is_letter(text.slice(scheme, 0, 1)) then
            give back no
        end
        set whs_vs_index to 0
        while whs_vs_index < length(scheme)
            if not text.contains(WHS_SCHEME_CHARS, text.slice(scheme, whs_vs_index, 1)) then
                give back no
            end
            set whs_vs_index to whs_vs_index + 1
        end
        give back yes
    end

    // A data URL may only carry an image when the media subtype is a known
    // raster type. The subtype ends at the first ';' (parameters) or ',' (data),
    // so data:image/png;base64,... and data:image/png,... are both accepted
    // while empty subtypes and every svg/xml variant are rejected.
    to _whs_safe_data_image(lower_value)
        if not text.starts_with(lower_value, "data:image/") then
            give back no
        end
        set whs_di_rest to text.slice(lower_value, 11, length(lower_value) - 11)
        set whs_di_end to length(whs_di_rest)
        set whs_di_semi to text.index_of(whs_di_rest, ";")
        set whs_di_comma to text.index_of(whs_di_rest, ",")
        if whs_di_semi is not nothing then
            if whs_di_semi < whs_di_end then
                set whs_di_end to whs_di_semi
            end
        end
        if whs_di_comma is not nothing then
            if whs_di_comma < whs_di_end then
                set whs_di_end to whs_di_comma
            end
        end
        if whs_di_end <= 0 then
            give back no
        end
        set whs_di_subtype to text.slice(whs_di_rest, 0, whs_di_end)
        if text.starts_with(whs_di_subtype, "svg") then
            give back no
        end
        if text.contains(whs_di_subtype, "+xml") then
            give back no
        end
        give back _whs_list_has(WHS_DATA_IMAGE_TYPES, whs_di_subtype)
    end

    to _whs_safe_url(value, tag, attribute)
        set whs_su_text to trim(_whs_remove_controls(value))
        if whs_su_text is "" then
            give back yes
        end
        set whs_su_lower to lowercase(whs_su_text)
        set whs_su_first to text.slice(whs_su_lower, 0, 1)
        if whs_su_first is "#" or whs_su_first is "/" or whs_su_first is "?" then
            give back yes
        end
        if text.starts_with(whs_su_lower, "./") or text.starts_with(whs_su_lower, "../") then
            give back yes
        end
        set whs_su_colon to text.index_of(whs_su_lower, ":")
        if whs_su_colon is nothing then
            give back yes
        end
        set whs_su_slash to text.index_of(whs_su_lower, "/")
        set whs_su_question to text.index_of(whs_su_lower, "?")
        set whs_su_hash to text.index_of(whs_su_lower, "#")
        set whs_su_cut to nothing
        if whs_su_slash is not nothing then
            set whs_su_cut to whs_su_slash
        end
        if whs_su_question is not nothing then
            if whs_su_cut is nothing then
                set whs_su_cut to whs_su_question
            else if whs_su_question < whs_su_cut then
                set whs_su_cut to whs_su_question
            end
        end
        if whs_su_hash is not nothing then
            if whs_su_cut is nothing then
                set whs_su_cut to whs_su_hash
            else if whs_su_hash < whs_su_cut then
                set whs_su_cut to whs_su_hash
            end
        end
        if whs_su_cut is not nothing then
            if whs_su_cut < whs_su_colon then
                give back yes
            end
        end
        set whs_su_scheme to text.slice(whs_su_lower, 0, whs_su_colon)
        if _whs_valid_scheme(whs_su_scheme) is no then
            give back no
        end
        if whs_su_scheme is "data" then
            if lowercase(tag) is "img" and lowercase(attribute) is "src" then
                give back _whs_safe_data_image(whs_su_lower)
            end
            give back no
        end
        if _whs_list_has(WHS_SAFE_SCHEMES, whs_su_scheme) then
            give back yes
        end
        give back no
    end

    // srcset carries a comma-separated list of URL plus optional descriptor
    // candidates, so every candidate URL must pass the scheme check rather than
    // only the first token of the whole attribute value.
    //
    // The HTML living standard collects the URL token until whitespace, so a
    // comma inside a data URL is part of the URL. A URL token that ends in a
    // comma is a descriptor-less candidate and parsing resumes at the top of
    // the splitting loop. Descriptors run until the next comma separator.
    to _whs_safe_srcset(value, tag)
        set whs_ss_text to trim(value)
        if whs_ss_text is "" then
            give back yes
        end
        set whs_ss_total to length(whs_ss_text)
        set whs_ss_index to 0
        set whs_ss_seen to no
        while whs_ss_index < whs_ss_total
            while whs_ss_index < whs_ss_total
                set whs_ss_char to text.slice(whs_ss_text, whs_ss_index, 1)
                if _whs_is_space(whs_ss_char) or whs_ss_char is "," then
                    set whs_ss_index to whs_ss_index + 1
                else
                    break
                end
            end
            if whs_ss_index >= whs_ss_total then
                break
            end
            set whs_ss_start to whs_ss_index
            while whs_ss_index < whs_ss_total
                set whs_ss_char to text.slice(whs_ss_text, whs_ss_index, 1)
                if _whs_is_space(whs_ss_char) then
                    break
                end
                set whs_ss_index to whs_ss_index + 1
            end
            set whs_ss_candidate to text.slice(whs_ss_text, whs_ss_start, whs_ss_index - whs_ss_start)
            set whs_ss_comma_tail to no
            set whs_ss_trimming to yes
            while whs_ss_trimming
                if whs_ss_candidate is "" then
                    set whs_ss_trimming to no
                else if text.slice(whs_ss_candidate, length(whs_ss_candidate) - 1, 1) is "," then
                    set whs_ss_candidate to text.slice(whs_ss_candidate, 0, length(whs_ss_candidate) - 1)
                    set whs_ss_comma_tail to yes
                else
                    set whs_ss_trimming to no
                end
            end
            if whs_ss_candidate is not "" then
                set whs_ss_seen to yes
                if _whs_safe_url(whs_ss_candidate, tag, "src") is no then
                    give back no
                end
            end
            if whs_ss_comma_tail is no then
                while whs_ss_index < whs_ss_total
                    set whs_ss_char to text.slice(whs_ss_text, whs_ss_index, 1)
                    set whs_ss_index to whs_ss_index + 1
                    if whs_ss_char is "," then
                        break
                    end
                end
            end
        end
        give back whs_ss_seen
    end

    // Some URL attributes carry a whitespace-separated list of URLs instead of
    // a single target. Each token must pass the scheme check so a safe first
    // URL cannot hide a dangerous later one.
    to _whs_safe_url_list(value, tag, attribute)
        set whs_sul_text to trim(value)
        if whs_sul_text is "" then
            give back yes
        end
        set whs_sul_total to length(whs_sul_text)
        set whs_sul_index to 0
        set whs_sul_seen to no
        while whs_sul_index < whs_sul_total
            while whs_sul_index < whs_sul_total and _whs_is_space(_whs_slice(whs_sul_text, whs_sul_index, 1))
                set whs_sul_index to whs_sul_index + 1
            end
            if whs_sul_index >= whs_sul_total then
                break
            end
            set whs_sul_start to whs_sul_index
            while whs_sul_index < whs_sul_total and not _whs_is_space(_whs_slice(whs_sul_text, whs_sul_index, 1))
                set whs_sul_index to whs_sul_index + 1
            end
            set whs_sul_token to _whs_slice(whs_sul_text, whs_sul_start, whs_sul_index - whs_sul_start)
            set whs_sul_seen to yes
            if _whs_safe_url(whs_sul_token, tag, attribute) is no then
                give back no
            end
        end
        give back whs_sul_seen
    end

    // --------------------------------------------------------------- parsing

    to _whs_valid_tag_name(name)
        if name is "" then
            give back no
        end
        if not _whs_is_letter(text.slice(name, 0, 1)) then
            give back no
        end
        set whs_vtn_index to 0
        while whs_vtn_index < length(name)
            if not text.contains(WHS_TAG_NAME_CHARS, text.slice(name, whs_vtn_index, 1)) then
                give back no
            end
            set whs_vtn_index to whs_vtn_index + 1
        end
        give back yes
    end

    to _whs_valid_attr_name(name)
        if name is "" then
            give back no
        end
        set whs_van_first to text.slice(name, 0, 1)
        if not _whs_is_letter(whs_van_first) then
            if whs_van_first is not "_" and whs_van_first is not ":" then
                give back no
            end
        end
        set whs_van_index to 0
        while whs_van_index < length(name)
            if not text.contains(WHS_ATTR_NAME_CHARS, text.slice(name, whs_van_index, 1)) then
                give back no
            end
            set whs_van_index to whs_van_index + 1
        end
        give back yes
    end

    to _whs_find_tag_end(source, index)
        set whs_fte_total to length(source)
        set whs_fte_index to index + 1
        set whs_fte_quote to nothing
        while whs_fte_index < whs_fte_total
            set whs_fte_character to text.slice(source, whs_fte_index, 1)
            if whs_fte_quote is not nothing then
                if whs_fte_character is whs_fte_quote then
                    set whs_fte_quote to nothing
                end
            else if whs_fte_character is "\"" or whs_fte_character is "'" then
                set whs_fte_quote to whs_fte_character
            else if whs_fte_character is ">" then
                give back whs_fte_index
            end
            set whs_fte_index to whs_fte_index + 1
        end
        give back nothing
    end

    // Closing tags and ordinary stripped tags follow the HTML tokenizer's
    // attribute states: a quote only opens a quoted value after "=". Stray
    // quotes inside an unquoted value (</p title=it's>) are parse errors in the
    // standard but do not hide the terminating ">", so they must not cause the
    // whole remainder of the input to be escaped or dropped.
    to _whs_find_value_tag_end(source, start)
        set whs_fvte_total to length(source)
        set whs_fvte_index to start + 1
        set whs_fvte_quote to nothing
        set whs_fvte_after_equals to no
        while whs_fvte_index < whs_fvte_total
            set whs_fvte_character to text.slice(source, whs_fvte_index, 1)
            if whs_fvte_quote is not nothing then
                if whs_fvte_character is whs_fvte_quote then
                    set whs_fvte_quote to nothing
                end
            else if whs_fvte_character is ">" then
                give back whs_fvte_index
            else if whs_fvte_after_equals then
                if _whs_is_space(whs_fvte_character) then
                    // Whitespace is allowed between "=" and a value.
                else if whs_fvte_character is "\"" or whs_fvte_character is "'" then
                    set whs_fvte_quote to whs_fvte_character
                    set whs_fvte_after_equals to no
                else
                    // Unquoted values may contain stray quote characters; the
                    // tokenizer keeps them as data and ">" still ends the tag.
                    set whs_fvte_after_equals to no
                end
            else if whs_fvte_character is "=" then
                set whs_fvte_after_equals to yes
            end
            set whs_fvte_index to whs_fvte_index + 1
        end
        give back nothing
    end

    // Declarations and processing instructions normally end at the first
    // unquoted ">". A DOCTYPE internal subset, however, can contain quoted
    // entity declarations, comments, conditional sections, and ">" bytes
    // before its closing "]", so track bracket depth for DOCTYPE only.
    // Nested conditional sections such as <![INCLUDE[ ... ]]> and "]" bytes
    // inside comments must not end the outer subset early. Conditional
    // comments such as <![if IE]> are deliberately not treated as subsets.
    to _whs_find_declaration_end(source, start)
        if lowercase(_whs_slice(source, start, 9)) is "<!doctype" then
            set whs_fde_total to length(source)
            set whs_fde_index to start + 2
            set whs_fde_quote to nothing
            set whs_fde_depth to 0
            while whs_fde_index < whs_fde_total
                set whs_fde_character to text.slice(source, whs_fde_index, 1)
                if whs_fde_quote is not nothing then
                    if whs_fde_character is whs_fde_quote then
                        set whs_fde_quote to nothing
                    end
                else if whs_fde_character is "\"" or whs_fde_character is "'" then
                    set whs_fde_quote to whs_fde_character
                else if whs_fde_character is "<" and _whs_slice(source, whs_fde_index, 4) is "<!--" then
                    // Comments inside the internal subset may contain "[", "]",
                    // or ">" without affecting the subset depth.
                    set whs_fde_after to whs_fde_index + 4
                    if whs_fde_after >= whs_fde_total then
                        set whs_fde_index to whs_fde_total
                    else if _whs_slice(source, whs_fde_after, 1) is ">" then
                        set whs_fde_index to whs_fde_after
                    else if _whs_slice(source, whs_fde_after, 2) is "->" then
                        set whs_fde_index to whs_fde_after + 1
                    else
                        set whs_fde_tail to _whs_slice(source, whs_fde_after, whs_fde_total - whs_fde_after)
                        set whs_fde_close to text.index_of(whs_fde_tail, "-->")
                        set whs_fde_bang to text.index_of(whs_fde_tail, "--!>")
                        if whs_fde_bang is not nothing then
                            if whs_fde_close is nothing then
                                set whs_fde_index to whs_fde_after + whs_fde_bang + 3
                            else if whs_fde_bang < whs_fde_close then
                                set whs_fde_index to whs_fde_after + whs_fde_bang + 3
                            else
                                set whs_fde_index to whs_fde_after + whs_fde_close + 2
                            end
                        else if whs_fde_close is nothing then
                            set whs_fde_index to whs_fde_total
                        else
                            set whs_fde_index to whs_fde_after + whs_fde_close + 2
                        end
                    end
                else if whs_fde_character is "[" then
                    set whs_fde_depth to whs_fde_depth + 1
                else if whs_fde_character is "]" then
                    if whs_fde_depth > 0 then
                        set whs_fde_depth to whs_fde_depth - 1
                    end
                else if whs_fde_character is ">" and whs_fde_depth is 0 then
                    give back whs_fde_index
                end
                set whs_fde_index to whs_fde_index + 1
            end
            give back nothing
        end
        give back _whs_find_tag_end(source, start)
    end

    to _whs_parse_open(source, start)
        set whs_po_total to length(source)
        set whs_po_index to start + 1
        set whs_po_name_start to whs_po_index
        while whs_po_index < whs_po_total
            set whs_po_character to text.slice(source, whs_po_index, 1)
            if _whs_is_space(whs_po_character) or whs_po_character is "/" or whs_po_character is ">" then
                break
            end
            // A character that cannot appear in a tag name makes this open tag
            // invalid immediately. Stopping here keeps adversarial runs of
            // unterminated "<" fragments linear instead of rescanning to EOF.
            if not text.contains(WHS_TAG_NAME_CHARS, whs_po_character) then
                give back nothing
            end
            set whs_po_index to whs_po_index + 1
        end
        set whs_po_name to text.slice(source, whs_po_name_start, whs_po_index - whs_po_name_start)
        if _whs_valid_tag_name(whs_po_name) is no then
            give back nothing
        end
        set whs_po_attrs to []
        set whs_po_self_closing to no
        while whs_po_index < whs_po_total
            set whs_po_character to text.slice(source, whs_po_index, 1)
            if _whs_is_space(whs_po_character) then
                set whs_po_index to whs_po_index + 1
            else if whs_po_character is ">" then
                give back {name: whs_po_name, attrs: whs_po_attrs, self_closing: whs_po_self_closing, stop: whs_po_index + 1}
            else if whs_po_character is "/" then
                if _whs_slice(source, whs_po_index + 1, 1) is ">" then
                    set whs_po_self_closing to yes
                    give back {name: whs_po_name, attrs: whs_po_attrs, self_closing: yes, stop: whs_po_index + 2}
                end
                set whs_po_index to whs_po_index + 1
            else
                set whs_po_attr_start to whs_po_index
                while whs_po_index < whs_po_total
                    set whs_po_attr_character to text.slice(source, whs_po_index, 1)
                    if _whs_is_space(whs_po_attr_character) or whs_po_attr_character is "=" or whs_po_attr_character is ">" or whs_po_attr_character is "/" then
                        break
                    end
                    set whs_po_index to whs_po_index + 1
                end
                set whs_po_attr_name to text.slice(source, whs_po_attr_start, whs_po_index - whs_po_attr_start)
                if whs_po_attr_name is "" then
                    set whs_po_index to whs_po_index + 1
                else
                    while whs_po_index < whs_po_total and _whs_is_space(_whs_slice(source, whs_po_index, 1))
                        set whs_po_index to whs_po_index + 1
                    end
                    set whs_po_attr_value to nothing
                    if whs_po_index < whs_po_total and _whs_slice(source, whs_po_index, 1) is "=" then
                        set whs_po_index to whs_po_index + 1
                        while whs_po_index < whs_po_total and _whs_is_space(_whs_slice(source, whs_po_index, 1))
                            set whs_po_index to whs_po_index + 1
                        end
                        if whs_po_index < whs_po_total then
                            set whs_po_quote to text.slice(source, whs_po_index, 1)
                            if whs_po_quote is "\"" or whs_po_quote is "'" then
                                set whs_po_index to whs_po_index + 1
                                set whs_po_value_start to whs_po_index
                                while whs_po_index < whs_po_total and _whs_slice(source, whs_po_index, 1) is not whs_po_quote
                                    set whs_po_index to whs_po_index + 1
                                end
                                set whs_po_attr_value to text.slice(source, whs_po_value_start, whs_po_index - whs_po_value_start)
                                if whs_po_index < whs_po_total then
                                    set whs_po_index to whs_po_index + 1
                                end
                            else
                                set whs_po_value_start to whs_po_index
                                while whs_po_index < whs_po_total
                                    set whs_po_value_character to text.slice(source, whs_po_index, 1)
                                    if _whs_is_space(whs_po_value_character) or whs_po_value_character is ">" then
                                        break
                                    end
                                    set whs_po_index to whs_po_index + 1
                                end
                                set whs_po_attr_value to text.slice(source, whs_po_value_start, whs_po_index - whs_po_value_start)
                            end
                        end
                    end
                    set whs_po_attrs to push(whs_po_attrs, {name: whs_po_attr_name, value: whs_po_attr_value})
                end
            end
        end
        // Reaching EOF without a terminator means this tag can never complete.
        // Callers escape the remaining input once instead of retrying every
        // following "<" against the same unterminated tail.
        give back {unterminated: yes, stop: whs_po_total}
    end

    to _whs_parse_close(source, start)
        set whs_pc_total to length(source)
        set whs_pc_index to start + 2
        while whs_pc_index < whs_pc_total and _whs_is_space(_whs_slice(source, whs_pc_index, 1))
            set whs_pc_index to whs_pc_index + 1
        end
        set whs_pc_name_start to whs_pc_index
        while whs_pc_index < whs_pc_total
            set whs_pc_character to text.slice(source, whs_pc_index, 1)
            if _whs_is_space(whs_pc_character) or whs_pc_character is ">" or whs_pc_character is "/" then
                break
            end
            // Mirror the open-tag guard: stop at the first character that can
            // never be part of a closing tag name so malformed runs stay linear.
            if not text.contains(WHS_TAG_NAME_CHARS, whs_pc_character) then
                give back nothing
            end
            set whs_pc_index to whs_pc_index + 1
        end
        set whs_pc_name to text.slice(source, whs_pc_name_start, whs_pc_index - whs_pc_name_start)
        if _whs_valid_tag_name(whs_pc_name) is no then
            give back nothing
        end
        set whs_pc_end to _whs_find_value_tag_end(source, start)
        if whs_pc_end is nothing then
            give back {unterminated: yes, stop: whs_pc_total}
        end
        give back {name: whs_pc_name, stop: whs_pc_end + 1}
    end

    to _whs_render_open(name, attrs, config, self_closing)
        set whs_ro_output to "<" + name
        set whs_ro_seen to []
        for each whs_ro_entry in attrs
            set whs_ro_attr to lowercase(trim(whs_ro_entry.name))
            if _whs_valid_attr_name(whs_ro_attr) and not (whs_ro_attr is in whs_ro_seen) then
                if _whs_attr_allowed(name, whs_ro_attr, config) then
                    set whs_ro_seen to push(whs_ro_seen, whs_ro_attr)
                    if whs_ro_entry.value is nothing then
                        if _whs_is_boolean_attr(whs_ro_attr) then
                            set whs_ro_output to whs_ro_output + " " + whs_ro_attr
                        else if _whs_is_url_attr(whs_ro_attr) then
                            set whs_ro_output to whs_ro_output + " " + whs_ro_attr + "=\"\""
                        else
                            set whs_ro_output to whs_ro_output + " " + whs_ro_attr
                        end
                    else
                        set whs_ro_decoded to _whs_unescape(whs_ro_entry.value, yes)
                        if _whs_is_url_attr(whs_ro_attr) then
                            set whs_ro_url_ok to no
                            if whs_ro_attr is "srcset" or whs_ro_attr is "imagesrcset" then
                                set whs_ro_url_ok to _whs_safe_srcset(whs_ro_decoded, name)
                            else if whs_ro_attr is "ping" then
                                set whs_ro_url_ok to _whs_safe_url_list(whs_ro_decoded, name, whs_ro_attr)
                            else if _whs_safe_url(whs_ro_decoded, name, whs_ro_attr) then
                                set whs_ro_url_ok to yes
                            end
                            if whs_ro_url_ok then
                                set whs_ro_output to whs_ro_output + " " + whs_ro_attr + "=\"" + _whs_escape_attr_text(whs_ro_decoded) + "\""
                            end
                        else if _whs_is_boolean_attr(whs_ro_attr) then
                            set whs_ro_output to whs_ro_output + " " + whs_ro_attr
                        else
                            set whs_ro_output to whs_ro_output + " " + whs_ro_attr + "=\"" + _whs_escape_attr_text(whs_ro_decoded) + "\""
                        end
                    end
                end
            end
        end
        if _whs_is_void(name) then
            give back whs_ro_output + ">"
        end
        if self_closing then
            give back whs_ro_output + "></" + name + ">"
        end
        give back whs_ro_output + ">"
    end

    to _whs_skip_comment(source, start)
        set whs_sc_total to length(source)
        set whs_sc_after to start + 4
        if whs_sc_after < whs_sc_total then
            if _whs_slice(source, whs_sc_after, 1) is ">" then
                give back whs_sc_after + 1
            end
            if _whs_slice(source, whs_sc_after, 2) is "->" then
                give back whs_sc_after + 2
            end
        end
        set whs_sc_tail to _whs_slice(source, whs_sc_after, whs_sc_total - whs_sc_after)
        set whs_sc_close to text.index_of(whs_sc_tail, "-->")
        set whs_sc_bang to text.index_of(whs_sc_tail, "--!>")
        set whs_sc_length to 3
        if whs_sc_bang is not nothing then
            if whs_sc_close is nothing then
                set whs_sc_close to whs_sc_bang
                set whs_sc_length to 4
            else if whs_sc_bang < whs_sc_close then
                set whs_sc_close to whs_sc_bang
                set whs_sc_length to 4
            end
        end
        if whs_sc_close is nothing then
            give back whs_sc_total
        end
        give back whs_sc_after + whs_sc_close + whs_sc_length
    end

    to _whs_skip_cdata(source, start)
        set whs_scd_total to length(source)
        set whs_scd_after to start + 9
        if whs_scd_after >= whs_scd_total then
            give back whs_scd_total
        end
        set whs_scd_close to text.index_of(_whs_slice(source, whs_scd_after, whs_scd_total - whs_scd_after), "]]>")
        if whs_scd_close is nothing then
            give back whs_scd_total
        end
        give back whs_scd_after + whs_scd_close + 3
    end

    to _whs_raw_close_boundary(character)
        if character is ">" or character is "/" then
            give back yes
        end
        if _whs_is_space(character) then
            give back yes
        end
        give back no
    end

    to _whs_find_raw_close_start(source, start, tag_name)
        set whs_frcs_needle to "</" + lowercase(tag_name)
        set whs_frcs_length to length(whs_frcs_needle)
        set whs_frcs_total to length(source)
        set whs_frcs_index to start
        while whs_frcs_index < whs_frcs_total
            if lowercase(_whs_slice(source, whs_frcs_index, whs_frcs_length)) is whs_frcs_needle then
                set whs_frcs_after to whs_frcs_index + whs_frcs_length
                if whs_frcs_after < whs_frcs_total then
                    if _whs_raw_close_boundary(text.slice(source, whs_frcs_after, 1)) then
                        give back whs_frcs_index
                    end
                end
            end
            set whs_frcs_index to whs_frcs_index + 1
        end
        give back nothing
    end

    to _whs_find_raw_close(source, start, tag_name)
        set whs_frc_start to _whs_find_raw_close_start(source, start, tag_name)
        if whs_frc_start is nothing then
            give back nothing
        end
        set whs_frc_end to _whs_find_value_tag_end(source, whs_frc_start)
        if whs_frc_end is nothing then
            give back length(source)
        end
        give back whs_frc_end + 1
    end

    to _whs_skip_element(source, start, tag_name)
        set whs_se_end to _whs_find_raw_close(source, start, tag_name)
        if whs_se_end is nothing then
            give back length(source)
        end
        give back whs_se_end
    end

    to _whs_starts_tag(source, index)
        set whs_sst_total to length(source)
        if index + 1 >= whs_sst_total then
            give back no
        end
        set whs_sst_next to text.slice(source, index + 1, 1)
        if _whs_is_letter(whs_sst_next) then
            give back yes
        end
        if whs_sst_next is "/" then
            if index + 2 < whs_sst_total then
                if _whs_is_letter(text.slice(source, index + 2, 1)) then
                    give back yes
                end
            end
        end
        give back no
    end

    to _whs_tag_name(source, index)
        set whs_stn_total to length(source)
        set whs_stn_index to index + 1
        if whs_stn_index < whs_stn_total then
            if text.slice(source, whs_stn_index, 1) is "/" then
                set whs_stn_index to whs_stn_index + 1
            end
        end
        set whs_stn_result to ""
        while whs_stn_index < whs_stn_total
            set whs_stn_character to text.slice(source, whs_stn_index, 1)
            if not text.contains(WHS_TAG_NAME_CHARS, whs_stn_character) then
                break
            end
            set whs_stn_result to whs_stn_result + whs_stn_character
            set whs_stn_index to whs_stn_index + 1
        end
        give back whs_stn_result
    end

    // ------------------------------------------------------------ public API

    to sanitize_html(value, options)
        set whs_san_source to _whs_text(value, "sanitize_html input")
        set whs_san_config to _whs_config(options)
        set whs_san_total to length(whs_san_source)
        set whs_san_index to 0
        set whs_san_output to ""
        while whs_san_index < whs_san_total
            set whs_san_character to text.slice(whs_san_source, whs_san_index, 1)
            if whs_san_character is not "<" then
                set whs_san_tail to _whs_slice(whs_san_source, whs_san_index, whs_san_total - whs_san_index)
                set whs_san_next_lt to text.index_of(whs_san_tail, "<")
                if whs_san_next_lt is nothing then
                    set whs_san_run to whs_san_tail
                    set whs_san_index to whs_san_total
                else
                    set whs_san_run to text.slice(whs_san_tail, 0, whs_san_next_lt)
                    set whs_san_index to whs_san_index + whs_san_next_lt
                end
                set whs_san_output to whs_san_output + _whs_escape_text(_whs_unescape(whs_san_run, no))
            else
                if _whs_slice(whs_san_source, whs_san_index, 4) is "<!--" then
                    set whs_san_index to _whs_skip_comment(whs_san_source, whs_san_index)
                else if _whs_slice(whs_san_source, whs_san_index, 9) is "<![CDATA[" then
                    set whs_san_index to _whs_skip_cdata(whs_san_source, whs_san_index)
                else if _whs_slice(whs_san_source, whs_san_index, 2) is "<!" or _whs_slice(whs_san_source, whs_san_index, 2) is "<?" then
                    set whs_san_end to _whs_find_declaration_end(whs_san_source, whs_san_index)
                    if whs_san_end is nothing then
                        set whs_san_index to whs_san_total
                    else
                        set whs_san_index to whs_san_end + 1
                    end
                else if _whs_slice(whs_san_source, whs_san_index, 2) is "</" then
                    set whs_san_close to _whs_parse_close(whs_san_source, whs_san_index)
                    if whs_san_close is nothing then
                        set whs_san_output to whs_san_output + "&lt;"
                        set whs_san_index to whs_san_index + 1
                    else if _whs_has_field(whs_san_close, "unterminated") then
                        set whs_san_output to whs_san_output + _whs_escape_text(_whs_unescape(_whs_slice(whs_san_source, whs_san_index, whs_san_total - whs_san_index), no))
                        set whs_san_index to whs_san_total
                    else
                        set whs_san_close_name to lowercase(whs_san_close.name)
                        if _whs_tag_allowed(whs_san_close_name, whs_san_config) then
                            if not _whs_is_void(whs_san_close_name) then
                                set whs_san_output to whs_san_output + "</" + whs_san_close_name + ">"
                            end
                        end
                        set whs_san_index to whs_san_close.stop
                    end
                else if _whs_is_letter(_whs_slice(whs_san_source, whs_san_index + 1, 1)) then
                    set whs_san_open to _whs_parse_open(whs_san_source, whs_san_index)
                    if whs_san_open is nothing then
                        set whs_san_output to whs_san_output + "&lt;"
                        set whs_san_index to whs_san_index + 1
                    else if _whs_has_field(whs_san_open, "unterminated") then
                        // No terminator exists for this tag, so no later "<"
                        // can begin a complete tag either. Escape the remaining
                        // input in one pass to keep malformed input linear.
                        set whs_san_output to whs_san_output + _whs_escape_text(_whs_unescape(_whs_slice(whs_san_source, whs_san_index, whs_san_total - whs_san_index), no))
                        set whs_san_index to whs_san_total
                    else
                        set whs_san_open_name to lowercase(whs_san_open.name)
                        if _whs_tag_allowed(whs_san_open_name, whs_san_config) then
                            set whs_san_output to whs_san_output + _whs_render_open(whs_san_open_name, whs_san_open.attrs, whs_san_config, whs_san_open.self_closing)
                            set whs_san_index to whs_san_open.stop
                        else if _whs_is_drop_content(whs_san_open_name) and not _whs_is_void(whs_san_open_name) then
                            if whs_san_open.self_closing then
                                // An explicitly self-closed empty container must
                                // not swallow unrelated markup that follows it.
                                set whs_san_index to whs_san_open.stop
                            else
                                set whs_san_index to _whs_skip_element(whs_san_source, whs_san_open.stop, whs_san_open_name)
                            end
                        else
                            set whs_san_index to whs_san_open.stop
                        end
                    end
                else
                    set whs_san_output to whs_san_output + "&lt;"
                    set whs_san_index to whs_san_index + 1
                end
            end
        end
        give back whs_san_output
    end

    to strip_tags(value, options)
        set whs_strip_source to _whs_text(value, "strip_tags input")
        set whs_strip_total to length(whs_strip_source)
        set whs_strip_output to ""
        set whs_strip_index to 0
        while whs_strip_index < whs_strip_total
            set whs_strip_character to text.slice(whs_strip_source, whs_strip_index, 1)
            if whs_strip_character is not "<" then
                set whs_strip_tail to _whs_slice(whs_strip_source, whs_strip_index, whs_strip_total - whs_strip_index)
                set whs_strip_next_lt to text.index_of(whs_strip_tail, "<")
                if whs_strip_next_lt is nothing then
                    set whs_strip_output to whs_strip_output + whs_strip_tail
                    set whs_strip_index to whs_strip_total
                else
                    set whs_strip_output to whs_strip_output + text.slice(whs_strip_tail, 0, whs_strip_next_lt)
                    set whs_strip_index to whs_strip_index + whs_strip_next_lt
                end
            else
                if _whs_slice(whs_strip_source, whs_strip_index, 4) is "<!--" then
                    set whs_strip_index to _whs_skip_comment(whs_strip_source, whs_strip_index)
                else if _whs_slice(whs_strip_source, whs_strip_index, 9) is "<![CDATA[" then
                    set whs_strip_index to _whs_skip_cdata(whs_strip_source, whs_strip_index)
                else if _whs_slice(whs_strip_source, whs_strip_index, 2) is "<!" or _whs_slice(whs_strip_source, whs_strip_index, 2) is "<?" then
                    set whs_strip_close to _whs_find_declaration_end(whs_strip_source, whs_strip_index)
                    if whs_strip_close is nothing then
                        set whs_strip_index to whs_strip_total
                    else
                        set whs_strip_index to whs_strip_close + 1
                    end
                else if _whs_starts_tag(whs_strip_source, whs_strip_index) then
                    set whs_strip_tag_name to _whs_tag_name(whs_strip_source, whs_strip_index)
                    set whs_strip_is_closing to _whs_slice(whs_strip_source, whs_strip_index, 2) is "</"
                    set whs_strip_close to _whs_find_value_tag_end(whs_strip_source, whs_strip_index)
                    if whs_strip_close is nothing then
                        set whs_strip_index to whs_strip_total
                    else
                        set whs_strip_index to whs_strip_close + 1
                        set whs_strip_lower_name to lowercase(whs_strip_tag_name)
                        if whs_strip_is_closing is no then
                            if whs_strip_lower_name is "script" or whs_strip_lower_name is "style" then
                                set whs_strip_raw_end to _whs_find_raw_close(whs_strip_source, whs_strip_index, whs_strip_tag_name)
                                if whs_strip_raw_end is nothing then
                                    set whs_strip_index to whs_strip_total
                                else
                                    set whs_strip_index to whs_strip_raw_end
                                end
                            else if whs_strip_lower_name is "textarea" or whs_strip_lower_name is "title" then
                                set whs_strip_raw_start to _whs_find_raw_close_start(whs_strip_source, whs_strip_index, whs_strip_tag_name)
                                if whs_strip_raw_start is nothing then
                                    set whs_strip_output to whs_strip_output + _whs_slice(whs_strip_source, whs_strip_index, whs_strip_total - whs_strip_index)
                                    set whs_strip_index to whs_strip_total
                                else
                                    set whs_strip_output to whs_strip_output + _whs_slice(whs_strip_source, whs_strip_index, whs_strip_raw_start - whs_strip_index)
                                    set whs_strip_raw_end to _whs_find_value_tag_end(whs_strip_source, whs_strip_raw_start)
                                    if whs_strip_raw_end is nothing then
                                        set whs_strip_index to whs_strip_total
                                    else
                                        set whs_strip_index to whs_strip_raw_end + 1
                                    end
                                end
                            end
                        end
                    end
                else
                    set whs_strip_output to whs_strip_output + "<"
                    set whs_strip_index to whs_strip_index + 1
                end
            end
        end
        set whs_strip_decode to _whs_option(options, ["decode_entities", "decode", "unescape"], yes)
        if _whs_is_yes(whs_strip_decode) then
            give back _whs_unescape(whs_strip_output, no)
        end
        give back whs_strip_output
    end

    to escape_attr(value, options)
        give back _whs_escape_attr_text(value)
    end

    to allow_tag(name, options)
        set whs_allow_config to _whs_config(options)
        if is_text(name) then
            set whs_allow_name to lowercase(trim(name))
        else if name is nothing then
            give back no
        else if is_number(name) or type_of(name) is "yes/no" then
            set whs_allow_name to lowercase(trim(to_text(name)))
        else
            give back no
        end
        if _whs_valid_tag_name(whs_allow_name) is no then
            give back no
        end
        give back _whs_tag_allowed(whs_allow_name, whs_allow_config)
    end

    export sanitize_html, strip_tags, escape_attr, allow_tag
end
