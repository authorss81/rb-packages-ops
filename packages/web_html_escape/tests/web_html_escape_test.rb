// Tests for the web_html_escape package. They cover the nominal API, HTML5
// entity and numeric-reference edge cases, malformed inputs, safe tag
// rendering, tag stripping, and larger stress inputs.

test "web_html_escape: escape_html escapes the five markup characters"
    import web_html_escape as H
    expect H.escape_html("&<>\"'") to be "&amp;&lt;&gt;&quot;&#x27;"
    expect H.escape_html("plain text 123") to be "plain text 123"
    expect H.escape_html("") to be ""
end

test "web_html_escape: escape_html converts non-text and nothing input"
    import web_html_escape as H
    expect H.escape_html(42) to be "42"
    expect H.escape_html(yes) to be "yes"
    expect H.escape_html(nothing) to be ""
    expect H.escape_html("café 😀") to be "café 😀"
end

test "web_html_escape: escape_html does not decode existing entities"
    import web_html_escape as H
    expect H.escape_html("&amp; &lt;") to be "&amp;amp; &amp;lt;"
end

test "web_html_escape: escape_html can leave quotes alone"
    import web_html_escape as H
    expect H.escape_html("a\"b'c<&>", {quote: no}) to be "a\"b'c&lt;&amp;&gt;"
    expect H.escape_html("a\"b'c<&>", {quote: yes}) to be "a&quot;b&#x27;c&lt;&amp;&gt;"
end

test "web_html_escape: escape_html rejects unsupported containers"
    import web_html_escape as H
    set caught to no
    try
        H.escape_html([1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "web_html_escape: unescape_html resolves named references"
    import web_html_escape as H
    expect H.unescape_html("&lt;p&gt;Hello &amp; welcome&lt;/p&gt;") to be "<p>Hello & welcome</p>"
    expect H.unescape_html("&copy; &reg; &trade; &nbsp; &eacute;") to be "© ® ™ \u00a0 é"
    expect H.unescape_html("&hearts; &larr; &rarr; &infin; &sum;") to be "♥ ← → ∞ ∑"
end

test "web_html_escape: unescape_html accepts legacy names without semicolons"
    import web_html_escape as H
    expect H.unescape_html("&amp &copy 2020 &notit;") to be "& © 2020 ¬it;"
    expect H.unescape_html("&ampx") to be "&x"
    expect H.unescape_html("&AMP; &Aacute;") to be "& Á"
end

test "web_html_escape: unescape_html handles multi-codepoint entities"
    import web_html_escape as H
    expect H.unescape_html("&fjlig;") to be "fj"
    expect H.unescape_html("&acE;") to be "∾̳"
    expect H.unescape_html("&NotEqualTilde;") to be "≂̸"
    expect H.unescape_html("&ThickSpace;") to be "\u205f\u200a"
    expect H.unescape_html("&NewLine; &Tab;") to be "\n \t"
end

test "web_html_escape: unescape_html decodes decimal and hexadecimal references"
    import web_html_escape as H
    expect H.unescape_html("&#65;&#66;&#67;") to be "ABC"
    expect H.unescape_html("&#x41;&#X42;&#x43;") to be "ABC"
    expect H.unescape_html("&#128512;") to be "😀"
    expect H.unescape_html("&#x1F600;") to be "😀"
    expect H.unescape_html("&#65") to be "A"
    expect H.unescape_html("&#x41") to be "A"
end

test "web_html_escape: unescape_html replaces invalid numeric code points"
    import web_html_escape as H
    expect H.unescape_html("&#0;") to be "\uFFFD"
    expect H.unescape_html("&#xD800;") to be "\uFFFD"
    expect H.unescape_html("&#xDFFF;") to be "\uFFFD"
    expect H.unescape_html("&#x110000;") to be "\uFFFD"
    expect H.unescape_html("&#99999999999999999999;") to be "\uFFFD"
end

test "web_html_escape: unescape_html preserves controls and noncharacters per WHATWG"
    import web_html_escape as H
    expect H.unescape_html("a&#1;b&#11;c&#14;d&#127;e") to be "a\u0001b\u000Bc\u000Ed\u007Fe"
    expect H.unescape_html("a&#xFDD0;b&#xFFFE;c&#x1FFFE;d&#x10FFFF;e") to be "a\uFDD0b\uFFFEc" + bytes.text([240, 159, 191, 190]) + "d" + bytes.text([244, 143, 191, 191]) + "e"
    expect H.unescape_html("&#xFDDF;") to be "\uFDDF"
    expect H.unescape_html("&#xFDE0;") to be "\uFDE0"
    expect H.unescape_html("&#xFDEF;") to be "\uFDEF"
    expect H.unescape_html("&#xFDF0;") to be "\uFDF0"
    expect H.unescape_html("a&#xFDDF;b&#xFDE0;c&#xFDEF;d") to be "a\uFDDFb\uFDE0c\uFDEFd"
    expect H.unescape_html("a&#9;b&#10;c&#13;d") to be "a\tb\nc\rd"
end

test "web_html_escape: unescape_html applies Windows-1252 replacements"
    import web_html_escape as H
    expect H.unescape_html("&#x80;") to be "€"
    expect H.unescape_html("&#x82;&#x91;&#x92;&#x9F;") to be "‚‘’Ÿ"
    expect H.unescape_html("&#x81;") to be "\u0081"
end

test "web_html_escape: unescape_html leaves malformed and unknown references"
    import web_html_escape as H
    expect H.unescape_html("&") to be "&"
    expect H.unescape_html("&;") to be "&;"
    expect H.unescape_html("&#") to be "&#"
    expect H.unescape_html("&#;") to be "&#;"
    expect H.unescape_html("&#x;") to be "&#x;"
    expect H.unescape_html("&#xZZ;") to be "&#xZZ;"
    expect H.unescape_html("&unknown;") to be "&unknown;"
    expect H.unescape_html("&&amp;&") to be "&&&"
end

test "web_html_escape: unescape_html decodes in a single pass"
    import web_html_escape as H
    expect H.unescape_html("&amp;lt;") to be "&lt;"
    expect H.unescape_html("&amp;amp;") to be "&amp;"
end

test "web_html_escape: unescape_html handles empty and nothing input"
    import web_html_escape as H
    expect H.unescape_html("") to be ""
    expect H.unescape_html(nothing) to be ""
end

test "web_html_escape: public helpers reject unsupported containers"
    import web_html_escape as H
    set caught to no
    try
        H.escape_attr([1])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        H.unescape_html([1])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        H.strip_tags([1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "web_html_escape: escape and unescape round trip"
    import web_html_escape as H
    set original to "A & B < C > D \"quoted\" 'single' café 😀 &amp;"
    expect H.unescape_html(H.escape_html(original)) to be original
    expect H.unescape_html(H.escape_attr(original)) to be original
end

test "web_html_escape: escape_attr escapes quotes and markup"
    import web_html_escape as H
    expect H.escape_attr("a\"b'c&<>") to be "a&quot;b&#x27;c&amp;&lt;&gt;"
    expect H.escape_attr("") to be ""
    expect H.escape_attr(nothing) to be ""
    expect H.escape_attr(7) to be "7"
end

test "web_html_escape: escape_attr encodes control bytes and NUL"
    import web_html_escape as H
    expect H.escape_attr("a\tb\nc\rd\u0000e") to be "a&#x09;b&#x0A;c&#x0D;d&#xFFFD;e"
    expect H.escape_attr("a\u0001b") to be "a&#x01;b"
end

test "web_html_escape: render_tag renders elements and escapes content"
    import web_html_escape as H
    expect H.render_tag("div", {id: "x"}, "1 < 2") to be "<div id=\"x\">1 &lt; 2</div>"
    expect H.render_tag("a", {href: "/x?a=1&b=2"}, "link") to be "<a href=\"/x?a=1&amp;b=2\">link</a>"
    expect H.render_tag("p") to be "<p></p>"
    expect H.render_tag("p", nothing, nothing) to be "<p></p>"
end

test "web_html_escape: render_tag handles records, pairs, booleans and lists"
    import web_html_escape as H
    expect H.render_tag("input", {checked: yes, disabled: no, value: "a&b"}) to be "<input checked value=\"a&amp;b\">"
    expect H.render_tag("div", [["class", "a"], {name: "title", value: "x"}, "hidden"]) to be "<div class=\"a\" title=\"x\" hidden></div>"
    expect H.render_tag("div", {class: ["alpha", "beta"], data_id: 7}) to be "<div class=\"alpha beta\" data-id=\"7\"></div>"
end

test "web_html_escape: render_tag handles void and self-closing elements"
    import web_html_escape as H
    expect H.render_tag("br") to be "<br>"
    expect H.render_tag("img", {src: "a\"b", alt: nothing}) to be "<img src=\"a&quot;b\">"
    expect H.render_tag("br", nothing, nothing, {self_closing: yes}) to be "<br />"
    set web_self_close_caught to no
    try
        H.render_tag("span", nothing, nothing, {self_closing: yes})
    catch web_self_close_problem
        set web_self_close_caught to yes
    end
    expect web_self_close_caught to be yes
end

test "web_html_escape: render_tag rejects content records and supports explicit raw options"
    import web_html_escape as H
    set web_raw_record_caught to no
    try
        H.render_tag("div", {id: "x"}, {content: "<b>raw</b>", raw: yes})
    catch web_raw_record_problem
        set web_raw_record_caught to yes
    end
    expect web_raw_record_caught to be yes
    expect H.render_tag("div", {id: "x"}, "<b>raw</b>", {raw: yes}) to be "<div id=\"x\"><b>raw</b></div>"
    expect H.render_tag("div", nothing, "1 < 2", {escape_content: no}) to be "<div>1 < 2</div>"
    expect H.render_tag("div", nothing, "1 < 2", {raw: no}) to be "<div>1 &lt; 2</div>"
end

test "web_html_escape: render_tag drops unsafe attribute names"
    import web_html_escape as H
    expect H.render_tag("div", [["bad name", "x"], ["onclick=\"x", "y"], ["id", "ok"]]) to be "<div id=\"ok\"></div>"
end

test "web_html_escape: render_tag keeps the first duplicate attribute"
    import web_html_escape as H
    expect H.render_tag("div", [["id", "first"], ["id", "second"]]) to be "<div id=\"first\"></div>"
    expect H.render_tag("div", [["data_x", "first"], ["data-x", "second"]]) to be "<div data-x=\"first\"></div>"
    expect H.render_tag("div", [["ID", "first"], ["id", "second"]]) to be "<div ID=\"first\"></div>"
end

test "web_html_escape: render_tag rejects invalid tag names and attrs"
    import web_html_escape as H
    set caught to no
    try
        H.render_tag("div><script", nothing, nothing, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        H.render_tag("div", 42, nothing, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "web_html_escape: strip_tags removes ordinary markup"
    import web_html_escape as H
    expect H.strip_tags("<p>Hello <b>world</b></p>") to be "Hello world"
    expect H.strip_tags("<div><span>one</span> <em>two</em></div>") to be "one two"
    expect H.strip_tags("") to be ""
    expect H.strip_tags(nothing) to be ""
end

test "web_html_escape: strip_tags removes comments and declarations"
    import web_html_escape as H
    expect H.strip_tags("a<!-- hidden -->b") to be "ab"
    expect H.strip_tags("a<!-- unclosed") to be "a"
    expect H.strip_tags("a<!-->b") to be "ab"
    expect H.strip_tags("a<!--->b") to be "ab"
    expect H.strip_tags("a<!-- x --!>b") to be "ab"
    expect H.strip_tags("a<!-- --!>b") to be "ab"
    expect H.strip_tags("a<!-- x -->b<!-- y --!>c") to be "abc"
    expect H.strip_tags("<!DOCTYPE html><p>x</p>") to be "x"
    expect H.strip_tags("a<?xml version=\"1.0\"?>b") to be "ab"
    expect H.strip_tags("a<![CDATA[hidden]]>b") to be "ab"
    expect H.strip_tags("<!DOCTYPE html PUBLIC \"a>b\"><p>x</p>") to be "x"
    expect H.strip_tags("<?xml version=\"1.0 > x\"?><p>y</p>") to be " x&quot;?&gt;y"
    expect H.strip_tags("<!DOCTYPE html PUBLIC \"unclosed><p>x</p>") to be ""
end

test "web_html_escape: strip_tags respects quoted greater-than signs"
    import web_html_escape as H
    expect H.strip_tags("<p title=\"1 > 0\">a &amp; b</p>") to be "a & b"
    expect H.strip_tags("<p title='1 > 0'>text</p>") to be "text"
end

test "web_html_escape: strip_tags removes script and style bodies"
    import web_html_escape as H
    expect H.strip_tags("<script>alert(1)</script>safe") to be "safe"
    expect H.strip_tags("<STYLE>body { color: red }</STYLE>safe") to be "safe"
    expect H.strip_tags("a<script type=\"x\">if (1 < 2) alert('>');</script>b") to be "ab"
    expect H.strip_tags("a<script>unclosed") to be "a"
    expect H.strip_tags("<script>x</scripty>y</script>safe") to be "safe"
    expect H.strip_tags("<style>x</styley>y</style>safe") to be "safe"
    expect H.strip_tags("a</script>b") to be "ab"
    expect H.strip_tags("a</style>b") to be "ab"
    expect H.strip_tags("a</script-foo>b") to be "ab"
end

test "web_html_escape: strip_tags preserves textarea and title text"
    import web_html_escape as H
    expect H.strip_tags("<textarea><b>x</b></textarea>") to be "&lt;b&gt;x&lt;/b&gt;"
    expect H.strip_tags("<title><b>x</b></title>") to be "&lt;b&gt;x&lt;/b&gt;"
    expect H.strip_tags("<textarea>a &amp; b</textarea>") to be "a & b"
    expect H.strip_tags("<TEXTAREA>keep <i>tags</i></TEXTAREA>") to be "keep &lt;i&gt;tags&lt;/i&gt;"
    expect H.strip_tags("a<textarea>x</textarea>b") to be "axb"
    expect H.strip_tags("a<title>x</title>b") to be "axb"
end

test "web_html_escape: strip_tags keeps literal less-than signs"
    import web_html_escape as H
    expect H.strip_tags("a < b") to be "a &lt; b"
    expect H.strip_tags("1 <2 and 3 > 2") to be "1 &lt;2 and 3 &gt; 2"
    expect H.strip_tags("x</>y") to be "x&lt;/&gt;y"
    expect H.strip_tags("a <b") to be "a "
end

test "web_html_escape: strip_tags can keep entities encoded"
    import web_html_escape as H
    expect H.strip_tags("<p>a &amp; b</p>", {decode_entities: no}) to be "a &amp; b"
    expect H.strip_tags("<p>a &amp; b</p>") to be "a & b"
    expect H.strip_tags("<p>&lt;tag&gt;</p>") to be "&lt;tag&gt;"
end

test "web_html_escape: escape and unescape survive a larger mixed payload"
    import web_html_escape as H
    set parts to []
    set chunk to "<a href='?\">x&y</a> \"é😀\" &amp; "
    set repeat_index to 0
    while repeat_index < 300
        set parts to push(parts, chunk)
        set repeat_index to repeat_index + 1
    end
    set original to text.join(parts, "")
    set escaped to H.escape_html(original)
    expect length(escaped) > length(original) to be yes
    expect H.unescape_html(escaped) to be original
end

test "web_html_escape: unescape_stress pinpoints a located problem"
    import web_html_escape as H
    set numeric_parts to []
    set numeric_index to 0
    while numeric_index < 400
        set numeric_parts to push(numeric_parts, "&#x1F600;")
        set numeric_index to numeric_index + 1
    end
    set emoji_text to text.join(numeric_parts, "")
    expect length(H.unescape_html(emoji_text)) to be 400
    expect starts_with(H.unescape_html(emoji_text), "😀") to be yes

    set named_parts to []
    set named_index to 0
    while named_index < 100
        set named_parts to push(named_parts, "&amp;&copy;&eacute;")
        set named_index to named_index + 1
    end
    set named_text to text.join(named_parts, "")
    set decoded_named to H.unescape_html(named_text)
    expect length(decoded_named) to be 300
    expect starts_with(decoded_named, "&©é") to be yes
end

test "web_html_escape: render_tag stress keeps every attribute escaped"
    import web_html_escape as H
    set attrs to {title: "<>&\"'", class: ["one", "two"], data_n: 1}
    set render_index to 0
    set last_render to ""
    while render_index < 500
        set last_render to H.render_tag("span", attrs, "<b>x</b>")
        set render_index to render_index + 1
    end
    expect last_render to be "<span title=\"&lt;&gt;&amp;&quot;&#x27;\" class=\"one two\" data-n=\"1\">&lt;b&gt;x&lt;/b&gt;</span>"
end
