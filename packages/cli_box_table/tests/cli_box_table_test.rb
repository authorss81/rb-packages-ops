// Tests for the cli_box_table package.

test "pad_cell pads text on the left, right and centre"
    import cli_box_table as B
    expect B.pad_cell("x", 3) to be "x  "
    expect B.pad_cell("x", 3, "left") to be "x  "
    expect B.pad_cell("x", 3, "right") to be "  x"
    expect B.pad_cell("x", 3, "start") to be "x  "
    expect B.pad_cell("x", 3, "end") to be "  x"
    expect B.pad_cell("x", 4, "center") to be " x  "
    expect B.pad_cell("x", 4, "centre") to be " x  "
    expect B.pad_cell("x", 4, "middle") to be " x  "
end

test "pad_cell handles empty, exact-width, overflowing and Unicode cells"
    import cli_box_table as B
    expect B.pad_cell("", 0) to be ""
    expect B.pad_cell("", 3) to be "   "
    expect B.pad_cell("abc", 3) to be "abc"
    expect B.pad_cell("abcd", 2) to be "abcd"
    expect B.pad_cell("café", 5) to be "café "
    expect B.pad_cell("世界", 5, "right") to be " 世界"
end

test "pad_cell converts scalar values and accepts a custom fill"
    import cli_box_table as B
    expect B.pad_cell(42, 4, "right") to be "  42"
    expect B.pad_cell(1.5, 5) to be "1.5  "
    expect B.pad_cell(yes, 5) to be "true "
    expect B.pad_cell(no, 6, "right") to be " false"
    expect B.pad_cell(nothing, 3) to be "   "
    expect B.pad_cell("x", 3, "left", ".") to be "x.."
    expect B.pad_cell("x", 3, "center", "-") to be "-x-"
end

test "align_right is a right-aligned pad_cell"
    import cli_box_table as B
    expect B.align_right("x", 5) to be "    x"
    expect B.align_right("hello", 3) to be "hello"
    expect B.align_right(7, 3) to be "  7"
    expect B.align_right("x", 3, "0") to be "00x"
    expect B.align_right("", 0) to be ""
end

test "divider draws plain rules of a requested width"
    import cli_box_table as B
    expect B.divider(5) to be "─────"
    expect B.divider(0) to be ""
    expect B.divider(4, {style: "double"}) to be "════"
    expect B.divider(3, "heavy") to be "━━━"
    expect B.divider(3, {style: "ascii"}) to be "---"
    expect B.divider(3, {fill: "="}) to be "==="
    expect B.divider(3, {style: "none"}) to be "   "
end

test "divider joins column widths with frame junctions"
    import cli_box_table as B
    expect B.divider([3, 2]) to be "├───┼──┤"
    expect B.divider([3, 2], {position: "top"}) to be "┌───┬──┐"
    expect B.divider([3, 2], {position: "bottom"}) to be "└───┴──┘"
    expect B.divider([3, 2], {position: "row"}) to be "├───┼──┤"
    expect B.divider([1, 2], {style: "ascii", position: "top"}) to be "+-+--+"
    expect B.divider([1, 1], {style: "double", position: "bottom"}) to be "╚═╩═╝"
    expect B.divider([], {position: "top"}) to be ""
end

test "render_box draws a tight single-line frame by default"
    import cli_box_table as B
    expect B.render_box("hi") to be "┌──┐\n│hi│\n└──┘"
    expect B.render_box("") to be "┌┐\n││\n└┘"
    expect B.render_box("世界") to be "┌────┐\n│世界│\n└────┘"
    expect B.render_box("café") to be "┌────┐\n│café│\n└────┘"
end

test "render_box supports multiple lines and numeric line content"
    import cli_box_table as B
    expect B.render_box(["a", "bbb"]) to be "┌───┐\n│a  │\n│bbb│\n└───┘"
    expect B.render_box("one\r\ntwo") to be "┌───┐\n│one│\n│two│\n└───┘"
    expect B.render_box([1, 2]) to be "┌─┐\n│1│\n│2│\n└─┘"
    expect B.render_box(["a\nb", "c"]) to be "┌─┐\n│a│\n│b│\n│c│\n└─┘"
end

test "render_box applies padding, fixed width and alignment"
    import cli_box_table as B
    expect B.render_box("hi", {padding: 1}) to be "┌────┐\n│    │\n│ hi │\n│    │\n└────┘"
    expect B.render_box("hi", {padding: {left: 2, right: 1}}) to be "┌─────┐\n│  hi │\n└─────┘"
    expect B.render_box("hi", {padding: [1, 2]}) to be "┌──────┐\n│      │\n│  hi  │\n│      │\n└──────┘"
    expect B.render_box("hi", {width: 5, align: "right"}) to be "┌─────┐\n│   hi│\n└─────┘"
    expect B.render_box("hi", {width: 5, align: "center"}) to be "┌─────┐\n│ hi  │\n└─────┘"
    expect B.render_box("hi", {width: 5, fill: "."}) to be "┌─────┐\n│hi...│\n└─────┘"
end

test "render_box supports titles and alternate border styles"
    import cli_box_table as B
    expect B.render_box("hi", {width: 6, title: "T"}) to be "┌ T ───┐\n│hi    │\n└──────┘"
    expect B.render_box("hi", {width: 6, title: "T", title_align: "center"}) to be "┌─ T ──┐\n│hi    │\n└──────┘"
    expect B.render_box("hi", {width: 6, title: "T", title_align: "right"}) to be "┌─── T ┐\n│hi    │\n└──────┘"
    expect B.render_box("hi", {style: "double"}) to be "╔══╗\n║hi║\n╚══╝"
    expect B.render_box("hi", {style: "round"}) to be "╭──╮\n│hi│\n╰──╯"
    expect B.render_box("hi", {style: "heavy"}) to be "┏━━┓\n┃hi┃\n┗━━┛"
    expect B.render_box("hi", {style: "ascii"}) to be "+--+\n|hi|\n+--+"
end

test "render_box accepts a custom style record"
    import cli_box_table as B
    set custom to {h: "-", v: "|", tl: "+", tr: "+", bl: "+", br: "+", ml: "+", mr: "+", tm: "+", bm: "+", mm: "+"}
    expect B.render_box("x", {style: custom}) to be "+-+\n|x|\n+-+"
end

test "render_table renders a header, data rows and default single borders"
    import cli_box_table as B
    set rows to [["Name", "Age"], ["Ada", 36], ["Bob", 7]]
    set expected to "┌──────┬─────┐\n│ Name │ Age │\n├──────┼─────┤\n│ Ada  │ 36  │\n│ Bob  │ 7   │\n└──────┴─────┘"
    expect B.render_table(rows) to be expected
end

test "render_table accepts table records and explicit headers"
    import cli_box_table as B
    set expected to "┌──────┬─────┐\n│ Name │ Age │\n├──────┼─────┤\n│ Ada  │ 36  │\n└──────┴─────┘"
    expect B.render_table({headers: ["Name", "Age"], rows: [["Ada", 36]]}) to be expected
    expect B.render_table({header: ["Name", "Age"], rows: [["Ada", 36]]}) to be expected
    expect B.render_table([["Ada", 36]], {header: ["Name", "Age"]}) to be expected
    expect B.render_table([["ignored"], ["Ada", 36]], {header: ["Name", "Age"]}) to be "┌─────────┬─────┐\n│ Name    │ Age │\n├─────────┼─────┤\n│ ignored │     │\n│ Ada     │ 36  │\n└─────────┴─────┘"
end

test "render_table can omit the header and treat every row as data"
    import cli_box_table as B
    set expected to "┌───┬───┐\n│ a │ b │\n│ c │ d │\n└───┴───┘"
    expect B.render_table([["a", "b"], ["c", "d"]], {has_header: no}) to be expected
    expect B.render_table({rows: [["a", "b"], ["c", "d"]]}) to be expected
    expect B.render_table([["a", "b"], ["c", "d"]], {has_header: "no"}) to be expected
end

test "render_table handles empty tables and header-only tables"
    import cli_box_table as B
    expect B.render_table([]) to be ""
    expect B.render_table([], {has_header: no}) to be ""
    expect B.render_table([["A", "B"]]) to be "┌───┬───┐\n│ A │ B │\n└───┴───┘"
    expect B.render_table([["A", "B"]], {show_header: no}) to be ""
    expect B.render_table([["A", "B"], ["x", "y"]], {show_header: no}) to be "┌───┬───┐\n│ x │ y │\n└───┴───┘"
end

test "render_table pads ragged rows and expands to the widest row"
    import cli_box_table as B
    set rendered to B.render_table([["A", "B"], ["x"], ["y", "z", "extra"]])
    expect rendered to be "┌───┬───┬───────┐\n│ A │ B │       │\n├───┼───┼───────┤\n│ x │   │       │\n│ y │ z │ extra │\n└───┴───┴───────┘"
end

test "render_table aligns columns independently and can align the header"
    import cli_box_table as B
    set rows to [["Name", "Score"], ["Ada", 100], ["Bob", 5]]
    set rendered to B.render_table(rows, {align: ["left", "right"]})
    expect rendered to be "┌──────┬───────┐\n│ Name │ Score │\n├──────┼───────┤\n│ Ada  │   100 │\n│ Bob  │     5 │\n└──────┴───────┘"
    set centered to B.render_table(rows, {align: "left", header_align: "center"})
    expect centered to be "┌──────┬───────┐\n│ Name │ Score │\n├──────┼───────┤\n│ Ada  │ 100   │\n│ Bob  │ 5     │\n└──────┴───────┘"
end

test "render_table honours explicit column widths, padding and row separators"
    import cli_box_table as B
    set wide to B.render_table([["A"], ["long"]], {has_header: no, column_widths: [6]})
    expect wide to be "┌────────┐\n│ A      │\n│ long   │\n└────────┘"
    set compact to B.render_table([["A", "B"], ["x", "y"]], {has_header: no, padding: 0})
    expect compact to be "┌─┬─┐\n│A│B│\n│x│y│\n└─┴─┘"
    set separated to B.render_table([["A"], ["x"], ["y"]], {has_header: no, row_separators: yes})
    expect separated to be "┌───┐\n│ A │\n├───┤\n│ x │\n├───┤\n│ y │\n└───┘"
end

test "render_table supports alternate styles and multi-line padding"
    import cli_box_table to B
    expect B.render_table([["A", "B"], ["x", "y"]], {has_header: no, style: "double"}) to be "╔═══╦═══╗\n║ A ║ B ║\n║ x ║ y ║\n╚═══╩═══╝"
    expect B.render_table([["A"], ["x"]], {has_header: no, padding: [1, 1]}) to be "┌───┐\n│   │\n│ A │\n│   │\n│   │\n│ x │\n│   │\n└───┘"
end

test "render_table converts scalar cells and keeps Unicode widths"
    import cli_box_table as B
    set rendered to B.render_table([["Name", "OK", "Value"], ["café", yes, nothing], ["世界", no, 1.5]])
    expect rendered to be "┌──────┬───────┬───────┐\n│ Name │ OK    │ Value │\n├──────┼───────┼───────┤\n│ café │ true  │       │\n│ 世界 │ false │ 1.5   │\n└──────┴───────┴───────┘"
end

test "render_table rejects invalid table shapes and cells"
    import cli_box_table as B
    set caught to no
    try
        B.render_table("not a table")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table({headers: ["A"]})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"], "not a row"])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"], [["nested"]]])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"]], {headers: "nope"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"], ["b"]], {strict_width: yes, headers: ["A", "B"]})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "render_table rejects invalid options"
    import cli_box_table as B
    set caught to no
    try
        B.render_table([["A"]], {padding: -1})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"]], {padding: 1.5})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"]], {align: "sideways"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"]], {style: "fancy"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"]], {column_widths: [-1]})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["long"]], {has_header: no, column_widths: [2]})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"]], {column_widths: 3})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "render_box rejects invalid content and options"
    import cli_box_table as B
    expect B.render_box(42) to be "┌──┐\n│42│\n└──┘"

    set caught to no
    try
        B.render_box([["nested"]])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {width: 0})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {width: 1.5})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {align: "sideways"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {fill: ".."})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {title: "too wide"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {title: "bad\nline"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "pad_cell, align_right and divider reject invalid arguments"
    import cli_box_table as B
    set caught to no
    try
        B.pad_cell("x", -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.pad_cell("x", 2, "middle-ish")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.pad_cell([], 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.align_right("x", 2, "ab")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.divider(-1)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.divider(1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.divider([2, -1])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.divider([1], {position: "diagonal"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.divider("x")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "pad_cell measures ANSI, emoji and zero-width sequences by visible columns"
    import cli_box_table as B
    expect B.pad_cell("\u001b[31mred\u001b[0m", 5) to be "\u001b[31mred\u001b[0m  "
    expect B.pad_cell("👍🏽", 3) to be "👍🏽 "
    expect B.pad_cell("👨‍👩‍👧", 3) to be "👨‍👩‍👧 "
    expect B.pad_cell("❤️", 3) to be "❤️ "
    expect B.pad_cell("1️⃣", 3) to be "1️⃣ "
    expect B.pad_cell("🇺🇸", 3) to be "🇺🇸 "
    expect B.pad_cell("a\u200eb", 3) to be "a\u200eb "
    expect B.pad_cell("a\u2060b", 3) to be "a\u2060b "
    expect B.pad_cell("a\ufeffb", 3) to be "a\ufeffb "
    expect B.pad_cell("a\u200db", 3) to be "a\u200db "
end

test "render_table aligns cells containing ANSI escape sequences"
    import cli_box_table as B
    set rendered to B.render_table([["A", "B"], ["\u001b[31mred\u001b[0m", "z"]])
    expect rendered to be "┌─────┬───┐\n│ A   │ B │\n├─────┼───┤\n│ \u001b[31mred\u001b[0m │ z │\n└─────┴───┘"
end

test "render_table rejects control characters and line breaks in cells"
    import cli_box_table as B
    set caught to no
    try
        B.render_table([["A\nB"]])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A\rB"]])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"], ["x\ty"]])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A"], ["x\u0008y"]])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([["A\tB"]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "render_box rejects control characters but still allows line breaks"
    import cli_box_table as B
    expect B.render_box("a\nb") to be "┌─┐\n│a│\n│b│\n└─┘"
    set caught to no
    try
        B.render_box("a\tb")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("a\u0008b")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {title: "a\tb"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "empty tables and dividers still validate their options"
    import cli_box_table as B
    set caught to no
    try
        B.render_table([], {align: "sideways"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([], {header_align: ["sideways"]})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([], {strict_width: "maybe"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([], {row_separators: "maybe"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([], {column_widths: [-1]})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_table([], {column_widths: 3})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.divider([], {position: "diagonal"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "partial padding records keep the table horizontal default"
    import cli_box_table as B
    set rendered to B.render_table([["A"], ["x"]], {has_header: no, padding: {top: 1}})
    expect rendered to be "┌───┐\n│   │\n│ A │\n│   │\n│ x │\n└───┘"
    set compact to B.render_table([["A"], ["x"]], {has_header: no, padding: {x: 0}})
    expect compact to be "┌─┐\n│A│\n│x│\n└─┘"
end

test "hidden headers do not control columns, widths or strictness"
    import cli_box_table as B
    expect B.render_table([["A", "B", "C"], ["x"]], {show_header: no}) to be "┌───┐\n│ x │\n└───┘"
    expect B.render_table([["A", "B", "C"], ["x"]], {show_header: no, strict_width: yes}) to be "┌───┐\n│ x │\n└───┘"
    expect B.render_table([["AAAA", "B"], ["x"]], {show_header: no, column_widths: [1]}) to be "┌───┐\n│ x │\n└───┘"
end

test "render_box treats nothing as empty content"
    import cli_box_table as B
    expect B.render_box(nothing) to be "┌┐\n││\n└┘"
    expect B.render_box(nothing, {width: 5}) to be "┌─────┐\n│     │\n└─────┘"
end

test "render_table supports data records, charset aliases and rejects record cells"
    import cli_box_table as B
    expect B.render_table({headers: ["A", "B"], data: [["x", "y"]]}) to be "┌───┬───┐\n│ A │ B │\n├───┼───┤\n│ x │ y │\n└───┴───┘"
    expect B.render_box("hi", {charset: "double"}) to be "╔══╗\n║hi║\n╚══╝"
    expect B.render_table([["A"], ["x"]], {has_header: no, charset: "ascii"}) to be "+---+\n| A |\n| x |\n+---+"
    set caught to no
    try
        B.render_table([["A"], [{x: 1}]])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box([{x: 1}])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "custom styles reject characters that are not one visible column"
    import cli_box_table as B
    set caught to no
    try
        B.render_box("x", {style: {h: "ab"}})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {style: {h: "世界"}})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        B.render_box("x", {style: {h: 1}})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "render_table rejects escape sequences that carry control characters"
    import cli_box_table as B
    to cbt_test_rejected(action)
        try
            action()
        catch problem
            give back yes
        end
        give back no
    end
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["a\u001b\nb"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["a\u001b\tb"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["a\u001b\u0007b"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["\u001b]0;x\ny\u0007"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["\u001b]0;x\ty\u0007"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["\u001b]8;;https://x\ny\u0007"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["\u001b[2Jx"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["\u001b[10Ax"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["\u001b[?25lx"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["a\u001bb"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["a\u001b[31"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["\u009b2Jx"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["\u001bPdata\u001b\\"]])
    end) to be yes
end

test "render_box rejects escape sequences that carry control characters"
    import cli_box_table as B
    to cbt_test_rejected(action)
        try
            action()
        catch problem
            give back yes
        end
        give back no
    end
    expect cbt_test_rejected(to()
        give back B.render_box("x", {width: 8, title: "a\u001b\nb"})
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_box("x", {title: "a\u001b\tb"})
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_box("x", {title: "\u001b]0;x\ny\u0007"})
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_box("x", {title: "\u001b[2Jt"})
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_box("x", {title: "a\u001bb"})
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_box("x", {title: "a\u001b[31"})
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_box("\u001b]0;x\ny\u0007")
    end) to be yes
end

test "pad_cell recognises complete East Asian wide and emoji ranges"
    import cli_box_table as B
    for each cbt_wide_char in ["⌚", "⚡", "☔", "🀄", "🃏", "🅰", "🪐", "🧿", "𖿠", "𛀀"]
        expect B.pad_cell(cbt_wide_char, 2) to be cbt_wide_char
    end
    expect B.pad_cell("⌚", 3) to be "⌚ "
    expect B.pad_cell("☀", 2) to be "☀ "
    expect B.render_table([["x"], ["⌚"]], {has_header: no}) to be "┌────┐\n│ x  │\n│ ⌚ │\n└────┘"
end

test "line and paragraph separators are rejected in cells and titles"
    import cli_box_table as B
    to cbt_test_rejected(action)
        try
            action()
        catch problem
            give back yes
        end
        give back no
    end
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["x\u2028y"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_table([["A"], ["x\u2029y"]])
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_box("x", {title: "a\u2028b"})
    end) to be yes
    expect cbt_test_rejected(to()
        give back B.render_box("x", {title: "a\u2029b"})
    end) to be yes
    expect B.render_box("x\u2028y") to be "┌─┐\n│x│\n│y│\n└─┘"
    expect B.render_box("a\u2029b") to be "┌─┐\n│a│\n│b│\n└─┘"
    expect B.render_box(["x\u2028y", "z"]) to be "┌─┐\n│x│\n│y│\n│z│\n└─┘"
end

test "explicit padding fields override shorthand in boxes and tables"
    import cli_box_table as B
    expect B.render_box("x", {padding: {left: 3, horizontal: 1}}) to be "┌─────┐\n│   x │\n└─────┘"
    expect B.render_box("x", {padding: {top: 2, vertical: 1}}) to be "┌─┐\n│ │\n│ │\n│x│\n│ │\n└─┘"
    expect B.render_box("x", {padding: {right: 2, x: 1}}) to be "┌────┐\n│ x  │\n└────┘"
    expect B.render_table([["A"]], {has_header: no, padding: {left: 3, horizontal: 0}}) to be "┌────┐\n│   A│\n└────┘"
    expect B.render_table([["A"]], {has_header: no, padding: {top: 2, vertical: 0}}) to be "┌───┐\n│   │\n│   │\n│ A │\n└───┘"
end

test "titled empty boxes use the title width without an explicit width"
    import cli_box_table as B
    expect B.render_box("", {title: "Status"}) to be "┌ Status ┐\n│        │\n└────────┘"
    expect B.render_box(nothing, {title: "Status"}) to be "┌ Status ┐\n│        │\n└────────┘"
    expect B.render_box("", {title: "Status", width: 10}) to be "┌ Status ──┐\n│          │\n└──────────┘"
end
