// Tests for the web_html_sanitize package. They cover the nominal allowlist,
// dangerous elements and attributes, URL schemes, entity handling, text
// escaping, tag stripping, malformed markup, and custom allowlists.

test "web_html_sanitize: keeps safe markup"
    import web_html_sanitize as S
    expect S.sanitize_html("<p>Hello <b>world</b></p>") to be "<p>Hello <b>world</b></p>"
    expect S.sanitize_html("<div><span>one</span> <em>two</em></div>") to be "<div><span>one</span> <em>two</em></div>"
    expect S.sanitize_html("<h1>Title</h1><ul><li>a</li><li>b</li></ul>") to be "<h1>Title</h1><ul><li>a</li><li>b</li></ul>"
    expect S.sanitize_html("<table><tr><td>1</td></tr></table>") to be "<table><tr><td>1</td></tr></table>"
end

test "web_html_sanitize: escapes plain text"
    import web_html_sanitize as S
    expect S.sanitize_html("Tom & Jerry") to be "Tom &amp; Jerry"
    expect S.sanitize_html("1 < 2 > 0") to be "1 &lt; 2 &gt; 0"
    expect S.sanitize_html("<p>1 < 2</p>") to be "<p>1 &lt; 2</p>"
    expect S.sanitize_html("") to be ""
    expect S.sanitize_html(nothing) to be ""
    expect S.sanitize_html(42) to be "42"
end

test "web_html_sanitize: decodes and re-escapes entities"
    import web_html_sanitize as S
    expect S.sanitize_html("&amp; &lt; &gt; &quot; &#x27;") to be "&amp; &lt; &gt; \" '"
    expect S.sanitize_html("<p>&copy; &#169; &#x1F600;</p>") to be "<p>© © 😀</p>"
    expect S.sanitize_html("&notit; &ampx") to be "¬it; &amp;x"
end

test "web_html_sanitize: removes script and style with their contents"
    import web_html_sanitize as S
    expect S.sanitize_html("<script>alert(1)</script>") to be ""
    expect S.sanitize_html("before<script>alert(1)</script>after") to be "beforeafter"
    expect S.sanitize_html("<style>body{color:red}</style>safe") to be "safe"
    expect S.sanitize_html("<div><script>evil()</script>safe</div>") to be "<div>safe</div>"
    expect S.sanitize_html("<SCRIPT>alert(1)</SCRIPT>") to be ""
    expect S.sanitize_html("<script>unclosed") to be ""
end

test "web_html_sanitize: drops dangerous containers and unknown tags"
    import web_html_sanitize as S
    expect S.sanitize_html("<iframe src=\"https://x\">fallback</iframe>ok") to be "ok"
    expect S.sanitize_html("<object data=\"x\">fallback</object>ok") to be "ok"
    expect S.sanitize_html("<svg><script>alert(1)</script></svg>ok") to be "ok"
    expect S.sanitize_html("<unknown>text</unknown>") to be "text"
    expect S.sanitize_html("<form><p>x</p></form>") to be "<p>x</p>"
end

test "web_html_sanitize: removes event handlers and unsafe attributes"
    import web_html_sanitize as S
    expect S.sanitize_html("<p onclick=\"alert(1)\">hi</p>") to be "<p>hi</p>"
    expect S.sanitize_html("<img src=\"x\" onerror=\"alert(1)\">") to be "<img src=\"x\">"
    expect S.sanitize_html("<div style=\"color:red\" id=\"x\">y</div>") to be "<div id=\"x\">y</div>"
    expect S.sanitize_html("<a href=\"x\" onmouseover=\"bad()\">link</a>") to be "<a href=\"x\">link</a>"
end

test "web_html_sanitize: filters dangerous URL schemes"
    import web_html_sanitize as S
    expect S.sanitize_html("<a href=\"javascript:alert(1)\">x</a>") to be "<a>x</a>"
    expect S.sanitize_html("<a href=\"JaVaScRiPt:alert(1)\">x</a>") to be "<a>x</a>"
    expect S.sanitize_html("<a href=\"java&#x73;cript:alert(1)\">x</a>") to be "<a>x</a>"
    expect S.sanitize_html("<a href=\"java\tscript:alert(1)\">x</a>") to be "<a>x</a>"
    expect S.sanitize_html("<img src=\"javascript:alert(1)\" alt=\"x\">") to be "<img alt=\"x\">"
    expect S.sanitize_html("<a href=\"vbscript:msgbox(1)\">x</a>") to be "<a>x</a>"
    expect S.sanitize_html("<a href=\"data:text/html,<script>alert(1)</script>\">x</a>") to be "<a>x</a>"
end

test "web_html_sanitize: keeps harmless URL schemes and relative URLs"
    import web_html_sanitize as S
    expect S.sanitize_html("<a href=\"https://example.com/a?b=1&amp;c=2\">x</a>") to be "<a href=\"https://example.com/a?b=1&amp;c=2\">x</a>"
    expect S.sanitize_html("<a href=\"/path\">x</a>") to be "<a href=\"/path\">x</a>"
    expect S.sanitize_html("<a href=\"#anchor\">x</a>") to be "<a href=\"#anchor\">x</a>"
    expect S.sanitize_html("<a href=\"mailto:a@example.com\">x</a>") to be "<a href=\"mailto:a@example.com\">x</a>"
    expect S.sanitize_html("<img src=\"data:image/png;base64,AAAA\" alt=\"x\">") to be "<img src=\"data:image/png;base64,AAAA\" alt=\"x\">"
    expect S.sanitize_html("<img src=\"data:image/svg+xml,<svg/>\" alt=\"x\">") to be "<img alt=\"x\">"
end

test "web_html_sanitize: escapes attribute values"
    import web_html_sanitize as S
    expect S.sanitize_html("<div title=\"a&quot;b&lt;c&amp;d\">x</div>") to be "<div title=\"a&quot;b&lt;c&amp;d\">x</div>"
    expect S.sanitize_html("<div data-x=\"a'b\">x</div>") to be "<div data-x=\"a&#x27;b\">x</div>"
end

test "web_html_sanitize: normalizes void and self-closing elements"
    import web_html_sanitize as S
    expect S.sanitize_html("<br>") to be "<br>"
    expect S.sanitize_html("<br/>") to be "<br>"
    expect S.sanitize_html("<img src=\"x\"/>") to be "<img src=\"x\">"
    expect S.sanitize_html("<div/>") to be "<div></div>"
end

test "web_html_sanitize: removes comments declarations and CDATA"
    import web_html_sanitize as S
    expect S.sanitize_html("a<!-- hidden -->b") to be "ab"
    expect S.sanitize_html("a<!-- unclosed") to be "a"
    expect S.sanitize_html("<!DOCTYPE html><p>x</p>") to be "<p>x</p>"
    expect S.sanitize_html("a<?xml version=\"1.0\"?>b") to be "ab"
    expect S.sanitize_html("a<![CDATA[hidden]]>b") to be "ab"
end

test "web_html_sanitize: preserves lowercase tag names and first duplicate attribute"
    import web_html_sanitize as S
    expect S.sanitize_html("<DIV ID=\"a\" id=\"b\">x</DIV>") to be "<div id=\"a\">x</div>"
    expect S.sanitize_html("<p class=\"a\" class=\"b\">x</p>") to be "<p class=\"a\">x</p>"
end

test "web_html_sanitize: supports custom tag allowlists"
    import web_html_sanitize as S
    expect S.sanitize_html("<p>x</p><b>y</b>", {allow_tags: ["b"]}) to be "x<b>y</b>"
    expect S.sanitize_html("<custom>x</custom>", {allow_tags: ["custom"]}) to be "<custom>x</custom>"
    expect S.sanitize_html("<script>x</script>", {allow_tags: ["script"]}) to be ""
end

test "web_html_sanitize: supports custom attribute allowlists"
    import web_html_sanitize as S
    expect S.sanitize_html("<p custom=\"1\">x</p>") to be "<p>x</p>"
    expect S.sanitize_html("<p custom=\"1\">x</p>", {allow_attributes: ["custom"]}) to be "<p custom=\"1\">x</p>"
    expect S.sanitize_html("<p custom=\"1\">x</p>", {allow_attributes: {p: ["custom"]}}) to be "<p custom=\"1\">x</p>"
    expect S.sanitize_html("<div data-x=\"1\" title=\"t\">x</div>") to be "<div data-x=\"1\" title=\"t\">x</div>"
end

test "web_html_sanitize: allow_tag reports the active allowlist"
    import web_html_sanitize as S
    expect S.allow_tag("p") to be yes
    expect S.allow_tag("b") to be yes
    expect S.allow_tag("IMG") to be yes
    expect S.allow_tag("script") to be no
    expect S.allow_tag("iframe") to be no
    expect S.allow_tag("custom") to be no
    expect S.allow_tag("custom", {allow_tags: ["custom"]}) to be yes
    expect S.allow_tag("") to be no
end

test "web_html_sanitize: strip_tags removes markup and keeps text"
    import web_html_sanitize as S
    expect S.strip_tags("<p>Hello <b>world</b></p>") to be "Hello world"
    expect S.strip_tags("<div><span>one</span> <em>two</em></div>") to be "one two"
    expect S.strip_tags("a<!-- hidden -->b") to be "ab"
    expect S.strip_tags("a<!-- unclosed") to be "a"
    expect S.strip_tags("<!DOCTYPE html><p>x</p>") to be "x"
    expect S.strip_tags("a<?xml version=\"1.0\"?>b") to be "ab"
    expect S.strip_tags("a<![CDATA[hidden]]>b") to be "ab"
    expect S.strip_tags("<p title=\"1 > 0\">a &amp; b</p>") to be "a & b"
    expect S.strip_tags("<script>alert(1)</script>safe") to be "safe"
    expect S.strip_tags("<style>x</style>safe") to be "safe"
    expect S.strip_tags("<textarea><b>x</b></textarea>") to be "<b>x</b>"
    expect S.strip_tags("") to be ""
    expect S.strip_tags(nothing) to be ""
end

test "web_html_sanitize: strip_tags can keep entities encoded"
    import web_html_sanitize as S
    expect S.strip_tags("<p>a &amp; b</p>", {decode_entities: no}) to be "a &amp; b"
    expect S.strip_tags("<p>a &amp; b</p>") to be "a & b"
end

test "web_html_sanitize: escape_attr escapes quotes markup and controls"
    import web_html_sanitize as S
    expect S.escape_attr("a\"b'c&<>") to be "a&quot;b&#x27;c&amp;&lt;&gt;"
    expect S.escape_attr("") to be ""
    expect S.escape_attr(nothing) to be ""
    expect S.escape_attr(7) to be "7"
    expect S.escape_attr("a\tb\nc\rd\u0000e") to be "a&#x09;b&#x0A;c&#x0D;d&#xFFFD;e"
end

test "web_html_sanitize: rejects unsupported input containers"
    import web_html_sanitize as S
    set caught to no
    try
        S.sanitize_html([1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        S.strip_tags([1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        S.escape_attr([1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "web_html_sanitize: handles malformed markup safely"
    import web_html_sanitize as S
    expect S.sanitize_html("<p") to be "&lt;p"
    expect S.sanitize_html("<p>unclosed") to be "<p>unclosed"
    expect S.sanitize_html("<p title=\"unclosed>x") to be "&lt;p title=\"unclosed&gt;x"
    expect S.sanitize_html("</b>") to be "</b>"
    expect S.sanitize_html("<>") to be "&lt;&gt;"
end

test "web_html_sanitize: nested and mixed-case markup"
    import web_html_sanitize as S
    expect S.sanitize_html("<DiV><ScRiPt>x</sCrIpT><B>y</B></DiV>") to be "<div><b>y</b></div>"
    expect S.sanitize_html("<p><b>x</p></b>") to be "<p><b>x</p></b>"
end

test "web_html_sanitize: void dangerous elements do not swallow following content"
    import web_html_sanitize as S
    expect S.sanitize_html("<meta charset=\"utf-8\"><p>hi</p>") to be "<p>hi</p>"
    expect S.sanitize_html("<link rel=\"x\"><p>hi</p>") to be "<p>hi</p>"
    expect S.sanitize_html("<base href=\"x\"><p>hi</p>") to be "<p>hi</p>"
    expect S.sanitize_html("<embed src=\"x\"><p>hi</p>") to be "<p>hi</p>"
end

test "web_html_sanitize: URL filtering handles query and fragment forms"
    import web_html_sanitize as S
    expect S.sanitize_html("<a href=\"foo?bar:baz\">x</a>") to be "<a href=\"foo?bar:baz\">x</a>"
    expect S.sanitize_html("<a href=\"foo#bar:baz\">x</a>") to be "<a href=\"foo#bar:baz\">x</a>"
    expect S.sanitize_html("<a href=\"foo/bar:baz\">x</a>") to be "<a href=\"foo/bar:baz\">x</a>"
    expect S.sanitize_html("<a href=\"  javascript:alert(1)\">x</a>") to be "<a>x</a>"
end

test "web_html_sanitize: accepts a bare list of allowed tags"
    import web_html_sanitize as S
    expect S.sanitize_html("<p>x</p><b>y</b>", ["p"]) to be "<p>x</p>y"
    expect S.allow_tag("b", ["b"]) to be yes
    expect S.allow_tag("p", ["b"]) to be no
end

test "web_html_sanitize: validates every srcset candidate URL"
    import web_html_sanitize as S
    expect S.sanitize_html("<img srcset=\"/a.png 1x, /b.png 2x\" alt=\"x\">") to be "<img srcset=\"/a.png 1x, /b.png 2x\" alt=\"x\">"
    expect S.sanitize_html("<img srcset=\"javascript:alert(1) 1x\" alt=\"x\">") to be "<img alt=\"x\">"
    expect S.sanitize_html("<img srcset=\"/a.png 1x, javascript:alert(1) 2x\" alt=\"x\">") to be "<img alt=\"x\">"
    expect S.sanitize_html("<img srcset=\"data:image/png;base64,AAAA 1x\" alt=\"x\">") to be "<img srcset=\"data:image/png;base64,AAAA 1x\" alt=\"x\">"
    expect S.sanitize_html("<img srcset=\"data:image/svg+xml,<svg/> 1x\" alt=\"x\">") to be "<img alt=\"x\">"
end

test "web_html_sanitize: entity encoded URL schemes stay blocked"
    import web_html_sanitize as S
    expect S.sanitize_html("<a href=\"&#106;avascript:alert(1)\">x</a>") to be "<a>x</a>"
    expect S.sanitize_html("<a href=\"javascript&#58;alert(1)\">x</a>") to be "<a>x</a>"
    expect S.sanitize_html("<a href=\"javascript&colon;alert(1)\">x</a>") to be "<a>x</a>"
    expect S.sanitize_html("<a href=\" &#x0A;javascript:alert(1)\">x</a>") to be "<a>x</a>"
end
